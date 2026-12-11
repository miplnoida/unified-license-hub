-- Fix 4 of 12 - Returns filing workflow (RET-08, RET-11, RET-12, RET-13).
-- No business rows change. Rollback: .lovable/reviews/returns-prudential/rollback-0103.sql

-- One overdue rule for filings: a filing that already has an accepted version is never
-- overdue while an amendment is being prepared.
CREATE OR REPLACE FUNCTION public.returns_filing_is_overdue(_status text, _accepted_version_id uuid, _due_date date)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  SELECT _accepted_version_id IS NULL
     AND upper(COALESCE(_status, '')) NOT IN ('ACCEPTED','WITHDRAWN','REJECTED')
     AND _due_date IS NOT NULL
     AND _due_date < CURRENT_DATE;
$function$;

-- RET-11: module permission plus the shared regulatory scope rule for the institution.
CREATE OR REPLACE FUNCTION public.returns_staff_scope_require(_action text, _entity_id uuid, _owner_id uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.returns_require(_action);
  IF NOT public.regulatory_scope_allows(auth.uid(), 'returns_management', _action,
                                        NULL::uuid, NULL::uuid, NULL::uuid, _entity_id, _owner_id) THEN
    RAISE EXCEPTION 'This return is outside your regulatory scope' USING ERRCODE='42501';
  END IF;
END $function$;
REVOKE ALL ON FUNCTION public.returns_staff_scope_require(text, uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_staff_scope_require(text, uuid, uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.returns_open_filing(_period_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE p record; o record; d record; v_filing public.return_filings;
        v_version_id uuid; v_ref text; v_seq int;
BEGIN
  SELECT * INTO p FROM public.reporting_periods WHERE id = _period_id;
  IF p.id IS NULL THEN RAISE EXCEPTION 'Reporting period not found'; END IF;
  SELECT * INTO o FROM public.entity_reporting_obligations WHERE id = p.entity_reporting_obligation_id;
  SELECT * INTO d FROM public.return_definitions WHERE id = o.return_definition_id;

  IF NOT public.returns_can_prepare_obligation(o.id) THEN
    RAISE EXCEPTION 'You are not authorised to prepare returns for this entity' USING ERRCODE='42501';
  END IF;
  IF o.status <> 'ACTIVE' THEN RAISE EXCEPTION 'This reporting obligation is not active'; END IF;
  IF p.status = 'WAIVED' THEN RAISE EXCEPTION 'This period has been waived'; END IF;

  SELECT * INTO v_filing FROM public.return_filings WHERE reporting_period_id = _period_id;
  IF v_filing.id IS NULL THEN
    SELECT count(*) + 1 INTO v_seq FROM public.return_filings WHERE entity_id = o.entity_id;
    v_ref := 'FIL-' || to_char(now(),'YYYY') || '-' || lpad(v_seq::text, 6, '0') || '-' ||
             substr(replace(gen_random_uuid()::text,'-',''), 1, 4);
    INSERT INTO public.return_filings(
      filing_reference, entity_id, entity_reporting_obligation_id, reporting_period_id,
      return_definition_id, status, created_by)
    VALUES (v_ref, o.entity_id, o.id, p.id, d.id, 'DRAFT', auth.uid())
    RETURNING * INTO v_filing;
  END IF;

  -- F7-B: snapshot the authoritative filing currency at the canonical open point.
  PERFORM public.returns_snapshot_filing_currency(v_filing.id);

  SELECT id INTO v_version_id FROM public.return_filing_versions
   WHERE return_filing_id = v_filing.id AND status IN ('DRAFT','CORRECTION_REQUESTED')
   ORDER BY version_number DESC LIMIT 1;

  IF v_version_id IS NULL THEN
    INSERT INTO public.return_filing_versions(return_filing_id, version_number, status)
    VALUES (v_filing.id,
      COALESCE((SELECT max(version_number) FROM public.return_filing_versions
                 WHERE return_filing_id = v_filing.id), 0) + 1, 'DRAFT')
    RETURNING id INTO v_version_id;

    UPDATE public.return_filings
       SET current_version_number = (SELECT max(version_number) FROM public.return_filing_versions
                                      WHERE return_filing_id = v_filing.id),
           status = CASE WHEN status = 'ACCEPTED' THEN status ELSE 'DRAFT' END,
           updated_at = now()
     WHERE id = v_filing.id;

    INSERT INTO public.return_filing_form_requirements(
      return_filing_version_id, form_template_id, form_version_id, is_required, sequence, tab_name)
    SELECT v_version_id, df.form_template_id, fv.id, df.is_required, df.sequence,
           COALESCE(df.tab_name, df.section_label)
      FROM public.return_definition_forms df
      JOIN LATERAL (
        SELECT v.id FROM public.form_versions v
         WHERE v.template_id = df.form_template_id AND v.status = 'published'
           AND (v.effective_from IS NULL OR v.effective_from::date <= p.period_end)
         ORDER BY v.version DESC LIMIT 1) fv ON true
     WHERE df.return_definition_id = d.id
       AND df.effective_from <= p.period_end
       AND (df.effective_to IS NULL OR df.effective_to >= p.period_end)
    ON CONFLICT DO NOTHING;
  END IF;

  PERFORM public.create_audit_log('return_filing', v_filing.id, 'OPEN',
    jsonb_build_object('version_id', v_version_id, 'period', p.period_label));

  RETURN jsonb_build_object('filing_id', v_filing.id, 'filing_reference', v_filing.filing_reference,
                            'version_id', v_version_id);
END $function$;

CREATE OR REPLACE FUNCTION public.returns_attach_evidence(_version_id uuid, _document_name text, _storage_path text, _file_type text DEFAULT NULL::text, _file_size bigint DEFAULT NULL::bigint, _description text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v record; v_id uuid; v_internal boolean;
BEGIN
  IF COALESCE(length(trim(_document_name)),0) = 0 OR COALESCE(length(trim(_storage_path)),0) = 0 THEN
    RAISE EXCEPTION 'A document name and stored file are required';
  END IF;
  SELECT v2.id, v2.status, v2.return_filing_id, f.entity_id,
         f.entity_reporting_obligation_id AS obligation_id
    INTO v FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;

  -- Only genuine internal staff act as regulator-side document handlers; an
  -- external portal user holding the upload permission is still an entity user.
  v_internal := public.is_super_admin(auth.uid())
             OR (public.sec_is_internal_user(auth.uid())
                 AND NOT public.has_external_role(auth.uid())
                 AND public.has_permission(auth.uid(),'returns_management','upload_documents'));

  IF NOT v_internal THEN
    IF NOT public.returns_can_prepare_obligation(v.obligation_id) THEN
      RAISE EXCEPTION 'You are not authorised to attach evidence to this return' USING ERRCODE='42501';
    END IF;
    IF v.status NOT IN ('DRAFT','CORRECTION_REQUESTED') THEN
      RAISE EXCEPTION 'Evidence can only be added while the return is open for filing';
    END IF;
  END IF;

  INSERT INTO public.return_filing_evidence(
    return_filing_id, return_filing_version_id, entity_id, document_name, storage_path,
    file_type, file_size, description, uploaded_by)
  VALUES (v.return_filing_id, _version_id, v.entity_id, trim(_document_name), trim(_storage_path),
          _file_type, _file_size, _description, auth.uid())
  RETURNING id INTO v_id;

  PERFORM public.create_audit_log('return_filing', v.return_filing_id, 'RETURN_EVIDENCE_ATTACHED',
    jsonb_build_object('evidence_id', v_id, 'version_id', _version_id, 'document_name', trim(_document_name)));
  RETURN v_id;
END $function$;

CREATE OR REPLACE FUNCTION public.returns_withdraw_evidence(_evidence_id uuid, _reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE e record; v_status text; v_internal boolean;
BEGIN
  IF COALESCE(length(trim(_reason)),0) < 5 THEN
    RAISE EXCEPTION 'Please record why this document is being withdrawn';
  END IF;
  SELECT ev.*, v2.status AS version_status, f.entity_reporting_obligation_id AS obligation_id
    INTO e FROM public.return_filing_evidence ev
    JOIN public.return_filing_versions v2 ON v2.id = ev.return_filing_version_id
    JOIN public.return_filings f ON f.id = ev.return_filing_id
   WHERE ev.id = _evidence_id;
  IF e.id IS NULL THEN RAISE EXCEPTION 'Document not found'; END IF;
  IF e.withdrawn_at IS NOT NULL THEN RAISE EXCEPTION 'This document has already been withdrawn'; END IF;

  v_internal := public.is_super_admin(auth.uid())
             OR (public.sec_is_internal_user(auth.uid())
                 AND NOT public.has_external_role(auth.uid())
                 AND public.has_permission(auth.uid(),'returns_management','upload_documents'));

  -- Once the return is submitted nobody can withdraw evidence.
  IF e.version_status NOT IN ('DRAFT','CORRECTION_REQUESTED') THEN
    RAISE EXCEPTION 'Submitted evidence is durable regulatory record and cannot be withdrawn';
  END IF;

  IF NOT v_internal THEN
    -- Submit capability: any evidence on the open return. Prepare capability: own uploads only.
    IF public.returns_can_file_obligation(e.obligation_id) THEN
      NULL;
    ELSIF public.returns_can_prepare_obligation(e.obligation_id) THEN
      IF e.uploaded_by IS DISTINCT FROM auth.uid() THEN
        RAISE EXCEPTION 'You can withdraw only documents you uploaded yourself' USING ERRCODE='42501';
      END IF;
    ELSE
      RAISE EXCEPTION 'You are not authorised to withdraw this document' USING ERRCODE='42501';
    END IF;
  END IF;

  UPDATE public.return_filing_evidence
     SET withdrawn_at = now(), withdrawn_by = auth.uid(), withdrawn_reason = trim(_reason)
   WHERE id = _evidence_id;

  PERFORM public.create_audit_log('return_filing', e.return_filing_id, 'RETURN_EVIDENCE_WITHDRAWN',
    jsonb_build_object('evidence_id', _evidence_id, 'reason', trim(_reason)));
END $function$;

CREATE OR REPLACE FUNCTION public.returns_review_filing(_version_id uuid, _action text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v record; v_new_version uuid; v_superseded uuid[];
BEGIN
  IF _action NOT IN ('START_REVIEW','ACCEPT','REJECT','REQUEST_CORRECTION') THEN
    RAISE EXCEPTION 'Unsupported review action';
  END IF;
  IF _action IN ('ACCEPT','REJECT') THEN
    PERFORM public.returns_require('approve');
  ELSE
    PERFORM public.returns_require('review');
  END IF;
  IF _action IN ('REJECT','REQUEST_CORRECTION') AND COALESCE(length(trim(_reason)),0) < 10 THEN
    RAISE EXCEPTION 'Please record a reason of at least 10 characters';
  END IF;

  SELECT v2.id, v2.status, v2.return_filing_id, v2.version_number, v2.submitted_by, f.entity_id,
         f.assigned_reviewer_id
    INTO v FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id FOR UPDATE;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;
  -- RET-11: the reviewer must also cover this institution under the shared scope rule.
  PERFORM public.returns_staff_scope_require(
    CASE WHEN _action IN ('ACCEPT','REJECT') THEN 'approve' ELSE 'review' END,
    v.entity_id, v.assigned_reviewer_id);
  IF v.status NOT IN ('SUBMITTED','UNDER_REVIEW') THEN
    RAISE EXCEPTION 'Only a submitted filing version can be reviewed';
  END IF;

  -- Maker-checker: the person who filed a return can never decide it.
  IF _action IN ('ACCEPT','REJECT','REQUEST_CORRECTION')
     AND v.submitted_by IS NOT NULL AND v.submitted_by = auth.uid() THEN
    RAISE EXCEPTION 'The person who submitted this return cannot decide it' USING ERRCODE='42501';
  END IF;

  IF _action = 'START_REVIEW' THEN
    UPDATE public.return_filing_versions SET status = 'UNDER_REVIEW' WHERE id = _version_id;
    UPDATE public.return_filings SET status = 'UNDER_REVIEW', updated_at = now() WHERE id = v.return_filing_id;
  ELSIF _action = 'ACCEPT' THEN
    -- RET-12: one accepted version per filing; earlier accepted versions become superseded.
    WITH old AS (
      UPDATE public.return_filing_versions
         SET status = 'SUPERSEDED'
       WHERE return_filing_id = v.return_filing_id AND id <> _version_id AND status = 'ACCEPTED'
      RETURNING id)
    SELECT array_agg(id) INTO v_superseded FROM old;
    UPDATE public.return_filing_versions
       SET status = 'ACCEPTED', accepted_at = now(), accepted_by = auth.uid(), is_immutable = true
     WHERE id = _version_id;
    UPDATE public.return_filings
       SET status = 'ACCEPTED', accepted_at = now(), accepted_version_id = _version_id, updated_at = now()
     WHERE id = v.return_filing_id;
  ELSIF _action = 'REJECT' THEN
    UPDATE public.return_filing_versions
       SET status = 'REJECTED', rejected_at = now(), rejected_by = auth.uid(),
           rejection_reason = _reason, is_immutable = true
     WHERE id = _version_id;
    UPDATE public.return_filings
       SET status = 'REJECTED', rejected_at = now(), updated_at = now()
     WHERE id = v.return_filing_id;
  ELSE
    UPDATE public.return_filing_versions SET status = 'SUPERSEDED', is_immutable = true WHERE id = _version_id;
    INSERT INTO public.return_filing_versions(return_filing_id, version_number, status, supersedes_version_id)
    VALUES (v.return_filing_id, v.version_number + 1, 'DRAFT', _version_id)
    RETURNING id INTO v_new_version;

    INSERT INTO public.return_filing_form_requirements(
      return_filing_version_id, form_template_id, form_version_id, is_required, sequence, tab_name, completion_status)
    SELECT v_new_version, r.form_template_id, r.form_version_id, r.is_required, r.sequence, r.tab_name, 'PENDING'
      FROM public.return_filing_form_requirements r
     WHERE r.return_filing_version_id = _version_id;

    UPDATE public.return_filings
       SET status = 'CORRECTION_REQUESTED', current_version_number = v.version_number + 1, updated_at = now()
     WHERE id = v.return_filing_id;

    INSERT INTO public.return_filing_requests(
      return_filing_id, return_filing_version_id, request_kind, message, status, created_by)
    VALUES (v.return_filing_id, _version_id, 'CORRECTION', _reason, 'OPEN', auth.uid());
  END IF;

  PERFORM public.create_audit_log('return_filing', v.return_filing_id, 'RETURN_REVIEW_' || _action,
    jsonb_strip_nulls(jsonb_build_object('version_id', _version_id, 'reason', _reason,
      'superseded_version_ids', to_jsonb(v_superseded))));

  IF _action = 'ACCEPT' THEN
    PERFORM public.returns_notify('return.approved', v.return_filing_id,
      jsonb_build_object('version_id', _version_id), 'v' || v.version_number::text);
  ELSIF _action = 'REJECT' THEN
    PERFORM public.returns_notify('return.rejected', v.return_filing_id,
      jsonb_build_object('version_id', _version_id, 'reason', _reason), 'v' || v.version_number::text);
  ELSIF _action = 'REQUEST_CORRECTION' THEN
    PERFORM public.returns_notify('return.resubmission_requested', v.return_filing_id,
      jsonb_build_object('version_id', _version_id, 'new_version_id', v_new_version, 'reason', _reason),
      'v' || v.version_number::text);
  ELSE
    PERFORM public.returns_notify('return.workflow_action_taken', v.return_filing_id,
      jsonb_build_object('version_id', _version_id, 'action', _action), 'v' || v.version_number::text || ':review');
  END IF;

  RETURN jsonb_build_object('action', _action, 'new_version_id', v_new_version);
END $function$;

CREATE OR REPLACE FUNCTION public.returns_decide_amendment(_request_id uuid, _decision text, _reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE q record; v_prev record; v_new_version uuid; v_next int;
BEGIN
  PERFORM public.returns_require('approve');
  IF _decision NOT IN ('APPROVE','REFUSE') THEN RAISE EXCEPTION 'Unsupported amendment decision'; END IF;
  IF COALESCE(length(trim(_reason)),0) < 10 THEN
    RAISE EXCEPTION 'Please record a decision reason of at least 10 characters';
  END IF;

  SELECT q2.*, f.entity_id, f.current_version_number
    INTO q FROM public.return_filing_requests q2
    JOIN public.return_filings f ON f.id = q2.return_filing_id
   WHERE q2.id = _request_id AND q2.request_kind = 'AMENDMENT' FOR UPDATE;
  IF q.id IS NULL THEN RAISE EXCEPTION 'Amendment request not found'; END IF;
  PERFORM public.returns_staff_scope_require('approve', q.entity_id, NULL::uuid);
  IF q.status <> 'OPEN' THEN RAISE EXCEPTION 'This amendment request has already been decided'; END IF;
  IF q.created_by IS NOT NULL AND q.created_by = auth.uid() THEN
    RAISE EXCEPTION 'The requester cannot decide their own amendment request' USING ERRCODE='42501';
  END IF;

  IF _decision = 'REFUSE' THEN
    UPDATE public.return_filing_requests
       SET status = 'CANCELLED', response_text = trim(_reason), responded_at = now(),
           responded_by = auth.uid(), updated_at = now()
     WHERE id = _request_id;
    PERFORM public.create_audit_log('return_filing', q.return_filing_id, 'RETURN_AMENDMENT_REFUSED',
      jsonb_build_object('request_id', _request_id, 'reason', trim(_reason)));
    PERFORM public.returns_notify('return.workflow_action_taken', q.return_filing_id,
      jsonb_build_object('request_id', _request_id, 'action', 'AMENDMENT_REFUSED', 'reason', trim(_reason)),
      _request_id::text || ':refused');
    RETURN jsonb_build_object('decision','REFUSE','new_version_id', NULL);
  END IF;

  SELECT * INTO v_prev FROM public.return_filing_versions
   WHERE return_filing_id = q.return_filing_id ORDER BY version_number DESC LIMIT 1;

  v_next := COALESCE(v_prev.version_number, 0) + 1;
  INSERT INTO public.return_filing_versions(
    return_filing_id, version_number, status, supersedes_version_id)
  VALUES (q.return_filing_id, v_next, 'DRAFT', v_prev.id)
  RETURNING id INTO v_new_version;

  INSERT INTO public.return_filing_form_requirements(
    return_filing_version_id, form_template_id, form_version_id, is_required, sequence, tab_name, completion_status)
  SELECT v_new_version, r.form_template_id, r.form_version_id, r.is_required, r.sequence, r.tab_name, 'PENDING'
    FROM public.return_filing_form_requirements r
   WHERE r.return_filing_version_id = v_prev.id;

  UPDATE public.return_filings
     SET status = 'CORRECTION_REQUESTED', current_version_number = v_next, updated_at = now()
   WHERE id = q.return_filing_id;

  UPDATE public.return_filing_requests
     SET status = 'RESOLVED', response_text = trim(_reason), responded_at = now(),
         responded_by = auth.uid(), updated_at = now()
   WHERE id = _request_id;

  PERFORM public.create_audit_log('return_filing', q.return_filing_id, 'RETURN_AMENDMENT_APPROVED',
    jsonb_build_object('request_id', _request_id, 'new_version_id', v_new_version, 'reason', trim(_reason)));
  PERFORM public.returns_notify('return.resubmission_requested', q.return_filing_id,
    jsonb_build_object('request_id', _request_id, 'new_version_id', v_new_version, 'kind', 'AMENDMENT'),
    _request_id::text || ':approved');

  RETURN jsonb_build_object('decision','APPROVE','new_version_id', v_new_version);
END $function$;

CREATE OR REPLACE FUNCTION public.returns_decide_extension(_extension_id uuid, _decision text, _reason text, _granted_due_date date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE e record; v_granted date;
BEGIN
  PERFORM public.returns_require('approve');
  IF _decision NOT IN ('GRANT','REFUSE') THEN RAISE EXCEPTION 'Unsupported extension decision'; END IF;
  IF COALESCE(length(trim(_reason)),0) < 10 THEN
    RAISE EXCEPTION 'Please record a decision reason of at least 10 characters';
  END IF;

  SELECT * INTO e FROM public.return_filing_extensions WHERE id = _extension_id FOR UPDATE;
  IF e.id IS NULL THEN RAISE EXCEPTION 'Extension request not found'; END IF;
  PERFORM public.returns_staff_scope_require('approve', e.entity_id, NULL::uuid);
  IF e.status <> 'REQUESTED' THEN RAISE EXCEPTION 'This extension request has already been decided'; END IF;
  IF e.requested_by IS NOT NULL AND e.requested_by = auth.uid() THEN
    RAISE EXCEPTION 'The requester cannot decide their own extension request' USING ERRCODE='42501';
  END IF;

  IF _decision = 'REFUSE' THEN
    UPDATE public.return_filing_extensions
       SET status = 'REFUSED', decision_reason = trim(_reason), decided_by = auth.uid(), decided_at = now()
     WHERE id = _extension_id;
    PERFORM public.create_audit_log('return_filing_extension', _extension_id, 'REFUSED',
      jsonb_build_object('reason', trim(_reason)));
    IF e.return_filing_id IS NOT NULL THEN
      PERFORM public.returns_notify('return.workflow_action_taken', e.return_filing_id,
        jsonb_build_object('extension_id', _extension_id, 'action', 'EXTENSION_REFUSED', 'reason', trim(_reason)),
        _extension_id::text || ':refused');
    END IF;
    RETURN jsonb_build_object('decision','REFUSE');
  END IF;

  v_granted := COALESCE(_granted_due_date, e.requested_due_date);
  IF v_granted <= e.original_due_date THEN
    RAISE EXCEPTION 'A granted deadline must be later than the original deadline';
  END IF;

  UPDATE public.return_filing_extensions
     SET status = 'GRANTED', granted_due_date = v_granted, decision_reason = trim(_reason),
         decided_by = auth.uid(), decided_at = now()
   WHERE id = _extension_id;

  UPDATE public.reporting_periods SET due_date = v_granted WHERE id = e.reporting_period_id;

  PERFORM public.create_audit_log('return_filing_extension', _extension_id, 'GRANTED',
    jsonb_build_object('original_due_date', e.original_due_date, 'granted_due_date', v_granted,
                       'reason', trim(_reason), 'period_id', e.reporting_period_id));
  IF e.return_filing_id IS NOT NULL THEN
    PERFORM public.returns_notify('return.workflow_action_taken', e.return_filing_id,
      jsonb_build_object('extension_id', _extension_id, 'action', 'EXTENSION_GRANTED',
                         'granted_due_date', v_granted),
      _extension_id::text || ':granted');
  END IF;
  RETURN jsonb_build_object('decision','GRANT','granted_due_date', v_granted);
END $function$;

CREATE OR REPLACE FUNCTION public.returns_metric_series(_entity_id uuid, _metric_codes text[] DEFAULT NULL::text[], _limit integer DEFAULT 24)
 RETURNS TABLE(metric_code text, metric_name text, unit text, period_label text, period_end date, value_numeric numeric, availability text, source_kind text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  -- One value per metric and period: the filing's accepted version, otherwise its latest
  -- submitted (or under review) version.
  WITH pick AS (
    SELECT COALESCE(f.accepted_version_id,
             (SELECT v.id FROM public.return_filing_versions v
               WHERE v.return_filing_id = f.id AND v.status IN ('SUBMITTED','UNDER_REVIEW')
               ORDER BY v.version_number DESC LIMIT 1)) AS version_id
      FROM public.return_filings f
     WHERE f.entity_id = _entity_id
  )
  SELECT m.code, m.name, m.unit, p.period_label, p.period_end,
         mv.value_numeric, mv.availability, mv.source_kind
    FROM public.return_metric_values mv
    JOIN pick ON pick.version_id = mv.return_filing_version_id
    JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
    JOIN public.reporting_periods p ON p.id = mv.reporting_period_id
   WHERE mv.entity_id = _entity_id
     AND (_metric_codes IS NULL OR m.code = ANY(_metric_codes))
     AND (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view'))
          OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view'))
   ORDER BY m.code, p.period_end DESC
   LIMIT GREATEST(COALESCE(_limit, 24), 1) * 40;
$function$;

CREATE OR REPLACE FUNCTION public.returns_respond_to_request(_request_id uuid, _response text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE q record;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501';
  END IF;
  IF COALESCE(length(trim(_response)),0) < 10 THEN
    RAISE EXCEPTION 'Please provide a response of at least 10 characters';
  END IF;

  SELECT rq.id, rq.status, rq.request_kind, rq.return_filing_id, rq.return_filing_version_id, f.entity_id
    INTO q FROM public.return_filing_requests rq
    JOIN public.return_filings f ON f.id = rq.return_filing_id
   WHERE rq.id = _request_id FOR UPDATE OF rq;
  IF q.id IS NULL THEN RAISE EXCEPTION 'Request not found'; END IF;

  -- Only the institution answers its own requests: respond capability on a current
  -- membership. Staff permissions do not qualify (Super Administrator excepted).
  IF NOT (public.is_super_admin(auth.uid())
          OR (public.entity_membership_capability(auth.uid(), q.entity_id, 'returns.respond')
              AND public.returns_entitlement_ok(auth.uid(), q.entity_id))) THEN
    RAISE EXCEPTION 'You are not authorised to respond to requests for this institution' USING ERRCODE='42501';
  END IF;

  IF q.request_kind NOT IN ('RFI','CORRECTION') THEN
    RAISE EXCEPTION 'This kind of request cannot be answered here';
  END IF;
  IF q.status <> 'OPEN' THEN
    RAISE EXCEPTION 'This request is no longer open and cannot be answered';
  END IF;

  UPDATE public.return_filing_requests
     SET response_text = trim(_response), status = 'RESPONDED', responded_at = now(),
         responded_by = auth.uid(), updated_at = now()
   WHERE id = _request_id;

  PERFORM public.create_audit_log('return_filing', q.return_filing_id, 'RETURN_REQUEST_RESPONDED',
    jsonb_build_object('request_id', _request_id, 'request_kind', q.request_kind,
                       'version_id', q.return_filing_version_id, 'responded_by', auth.uid()));
  PERFORM public.returns_notify('return.workflow_action_taken', q.return_filing_id,
    jsonb_build_object('request_id', _request_id, 'action', 'REQUEST_RESPONDED',
                       'request_kind', q.request_kind),
    _request_id::text || ':responded');
END $function$;

CREATE OR REPLACE FUNCTION public.returns_overdue_sweep(_as_of date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_tz text := public.returns_local_time_zone();
        v_today date := public.returns_local_today();
        v_as_of date;
        v_started date; v_first boolean := false; v_summary jsonb;
        v_recorded int := 0; v_baseline int := 0; v_notices int := 0; v_escalations int := 0;
        r record; s record; v_days int; v_is_base boolean; v_event uuid; v_esc uuid; v_reason text;
BEGIN
  IF auth.uid() IS NOT NULL THEN
    PERFORM public.returns_require('workflow_action');
  ELSIF NOT public.is_trusted_service_request() THEN
    RAISE EXCEPTION 'Not authorised to run the overdue sweep' USING ERRCODE='42501';
  END IF;

  -- Local date of the regulator; a caller can look back but never ahead of today.
  v_as_of := LEAST(COALESCE(_as_of, v_today), v_today);

  SELECT (js.value->>'started_on')::date INTO v_started
    FROM public.returns_job_state js WHERE js.key = 'overdue_staging';

  IF v_started IS NULL THEN
    v_first := true;
    v_started := v_as_of;
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
             'reporting_period_id', p.id, 'period_label', p.period_label,
             'entity_id', o.entity_id,
             'entity_name', (SELECT l.name FROM public.licensees l WHERE l.id = o.entity_id),
             'return_name', d.name, 'due_date', p.due_date, 'days_late', (v_as_of - p.due_date),
             'return_filing_id', f.id, 'filing_status', COALESCE(f.status, 'NOT_STARTED'))
             ORDER BY p.due_date), '[]'::jsonb)
      INTO v_summary
      FROM public.reporting_periods p
      JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
      LEFT JOIN public.return_definitions d ON d.id = o.return_definition_id
      LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
     WHERE p.status IN ('OPEN','SCHEDULED')
       AND p.due_date IS NOT NULL
       AND (v_as_of - p.due_date) >= 30
       AND COALESCE(f.status,'NONE') NOT IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','WITHDRAWN')
       AND f.accepted_version_id IS NULL;

    INSERT INTO public.returns_job_state(key, value)
    VALUES ('overdue_staging', jsonb_build_object(
              'started_on', v_started, 'recorded_at', now(),
              'late_30_plus_count', jsonb_array_length(v_summary),
              'late_30_plus_at_start', v_summary))
    ON CONFLICT (key) DO NOTHING;

    PERFORM public.create_audit_log('return_overdue_sweep', gen_random_uuid(), 'BASELINE',
      jsonb_build_object('started_on', v_started,
                         'late_30_plus_count', jsonb_array_length(v_summary),
                         'late_30_plus', v_summary,
                         'note', 'Returns already 30 or more days late when staged tracking started. Recorded as baseline: no notice and no escalation were created. For manual supervisory review.'));
  END IF;

  FOR r IN
    SELECT p.id AS period_id, p.due_date, p.period_label,
           (p.created_at AT TIME ZONE v_tz)::date AS created_on,
           p.entity_reporting_obligation_id AS obligation_id,
           o.entity_id, o.return_definition_id, f.id AS filing_id, f.status AS filing_status,
           d.name AS return_name
      FROM public.reporting_periods p
      JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
      LEFT JOIN public.return_definitions d ON d.id = o.return_definition_id
      LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
     WHERE p.status IN ('OPEN','SCHEDULED')
       AND p.due_date IS NOT NULL
       AND p.due_date < v_as_of
       AND COALESCE(f.status,'NONE') NOT IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','WITHDRAWN')
       AND f.accepted_version_id IS NULL
       -- A pending extension request pauses the stages. A granted one has already moved
       -- p.due_date; a refused or withdrawn one leaves the original date in force.
       AND NOT EXISTS (SELECT 1 FROM public.return_filing_extensions x
                        WHERE x.reporting_period_id = p.id AND x.status = 'REQUESTED')
  LOOP
    v_days := v_as_of - r.due_date;

    FOR s IN
      SELECT t.stage, t.day_n
        FROM (VALUES ('LATE', 1), ('FOLLOW_UP', 7), ('ESCALATED', 30)) AS t(stage, day_n)
       WHERE t.day_n <= v_days
       ORDER BY t.day_n
    LOOP
      CONTINUE WHEN EXISTS (SELECT 1 FROM public.return_overdue_events e
                             WHERE e.reporting_period_id = r.period_id AND e.stage = s.stage);

      -- Baseline: the stage date fell before the period existed or before staged tracking started.
      v_is_base := (r.due_date + s.day_n) < GREATEST(r.created_on, v_started);

      v_event := NULL;
      INSERT INTO public.return_overdue_events(
        reporting_period_id, entity_reporting_obligation_id, entity_id, return_definition_id,
        return_filing_id, effective_due_date, as_of_date, days_late, filing_status, stage, is_baseline)
      VALUES (r.period_id, r.obligation_id, r.entity_id, r.return_definition_id, r.filing_id,
              r.due_date, v_as_of, v_days, COALESCE(r.filing_status,'NOT_STARTED'), s.stage, v_is_base)
      ON CONFLICT DO NOTHING
      RETURNING id INTO v_event;
      CONTINUE WHEN v_event IS NULL;

      v_recorded := v_recorded + 1;
      IF v_is_base THEN
        v_baseline := v_baseline + 1;
        CONTINUE;
      END IF;

      -- One notice per stage per period.
      IF r.filing_id IS NOT NULL THEN
        PERFORM public.returns_notify('return.overdue', r.filing_id,
          jsonb_build_object('stage', s.stage, 'days_late', v_days, 'as_of', v_as_of,
                             'effective_due_date', r.due_date),
          s.stage);
      ELSE
        PERFORM public.notification_enqueue_event('return.overdue', 'reporting_period', r.period_id,
          jsonb_build_object('entity_id', r.entity_id, 'period_id', r.period_id, 'stage', s.stage,
                             'effective_due_date', r.due_date, 'days_late', v_days,
                             'module','returns_management','route','/entity/returns'),
          s.stage);
      END IF;
      v_notices := v_notices + 1;

      -- Day 30: one prudential escalation for the institution, linked to the reporting period.
      IF s.stage = 'ESCALATED'
         AND NOT EXISTS (SELECT 1 FROM public.prudential_escalations pe
                          WHERE pe.related_type = 'reporting_period' AND pe.related_id = r.period_id
                            AND pe.escalation_type = 'late_return') THEN
        v_reason := format('Return "%s" for period %s is %s days late (due %s) and has not been filed.',
                           COALESCE(r.return_name, 'return'), r.period_label, v_days,
                           to_char(r.due_date, 'DD Mon YYYY'));
        v_esc := NULL;
        INSERT INTO public.prudential_escalations(
          entity_id, escalation_type, reason, related_type, related_id, priority, evidence, status, created_by)
        VALUES (r.entity_id, 'late_return', v_reason, 'reporting_period', r.period_id, 'high',
                jsonb_strip_nulls(jsonb_build_object(
                  'source', 'returns_overdue_sweep', 'stage', 'ESCALATED',
                  'reporting_period_id', r.period_id, 'period_label', r.period_label,
                  'entity_reporting_obligation_id', r.obligation_id,
                  'return_definition_id', r.return_definition_id,
                  'return_filing_id', r.filing_id,
                  'due_date', r.due_date, 'days_late', v_days, 'as_of', v_as_of,
                  'overdue_event_id', v_event)),
                'open', NULL)
        RETURNING id INTO v_esc;

        UPDATE public.return_overdue_events SET prudential_escalation_id = v_esc WHERE id = v_event;
        PERFORM public.prudential_audit_event('prudential_escalation_raised', 'prudential_escalation', v_esc,
          NULL, NULL,
          jsonb_build_object('entity_id', r.entity_id, 'related_type', 'reporting_period',
                             'related_id', r.period_id, 'automatic', true),
          v_reason, 'CREATE');
        v_escalations := v_escalations + 1;
      END IF;
    END LOOP;
  END LOOP;

  PERFORM public.create_audit_log('return_overdue_sweep', gen_random_uuid(), 'RUN',
    jsonb_build_object('as_of', v_as_of, 'recorded', v_recorded, 'baseline', v_baseline,
                       'notices', v_notices, 'escalations', v_escalations, 'first_run', v_first));
  RETURN jsonb_build_object('as_of', v_as_of, 'recorded', v_recorded, 'baseline', v_baseline,
                            'notices', v_notices, 'escalations', v_escalations, 'first_run', v_first);
END $function$;

CREATE OR REPLACE FUNCTION public.returns_daily_run()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_today date := public.returns_local_today();
        v_days int := public.returns_due_soon_days();
        v_opened int := 0; v_generated int := 0; v_reminded int := 0;
        o record; p record; v_step interval; v_last date; v_res jsonb; v_q uuid; v_key text; v_sweep jsonb;
BEGIN
  IF auth.uid() IS NOT NULL OR NOT public.is_trusted_service_request() THEN
    RAISE EXCEPTION 'Not authorised to run the returns daily job' USING ERRCODE='42501';
  END IF;

  -- 1. Open periods that have ended.
  UPDATE public.reporting_periods rp
     SET status = 'OPEN', opened_at = COALESCE(rp.opened_at, now())
   WHERE rp.status = 'SCHEDULED' AND rp.period_end <= v_today
     AND EXISTS (SELECT 1 FROM public.entity_reporting_obligations eo
                  WHERE eo.id = rp.entity_reporting_obligation_id AND eo.status = 'ACTIVE');
  GET DIAGNOSTICS v_opened = ROW_COUNT;

  -- 2. Generate the current and next period for active calendar obligations (forward only).
  FOR o IN
    SELECT eo.id, eo.frequency, eo.effective_from
      FROM public.entity_reporting_obligations eo
     WHERE eo.status = 'ACTIVE'
       AND eo.frequency NOT IN ('EVENT_DRIVEN','AD_HOC')
       AND eo.effective_from <= v_today
       AND (eo.effective_to IS NULL OR eo.effective_to >= v_today)
  LOOP
    v_step := CASE o.frequency
      WHEN 'MONTHLY' THEN interval '1 month'
      WHEN 'QUARTERLY' THEN interval '3 months'
      WHEN 'SEMI_ANNUAL' THEN interval '6 months'
      ELSE interval '1 year' END;
    SELECT max(rp.period_start) INTO v_last
      FROM public.reporting_periods rp WHERE rp.entity_reporting_obligation_id = o.id;
    v_res := public.returns_generate_periods_internal(
      o.id, (v_today + v_step)::date, COALESCE(v_last, GREATEST(o.effective_from, v_today)));
    v_generated := v_generated + COALESCE((v_res->>'created')::int, 0);
  END LOOP;

  -- 3. One "due soon" reminder per period (existing Return Due Reminder event and templates).
  FOR p IN
    SELECT rp.id, rp.period_label, rp.due_date, eo.entity_id, d.name AS return_name, d.code AS return_code,
           (SELECT l.name FROM public.licensees l WHERE l.id = eo.entity_id) AS entity_name
      FROM public.reporting_periods rp
      JOIN public.entity_reporting_obligations eo ON eo.id = rp.entity_reporting_obligation_id
      LEFT JOIN public.return_definitions d ON d.id = eo.return_definition_id
     WHERE rp.status IN ('OPEN','SCHEDULED')
       AND rp.due_soon_notified_at IS NULL
       AND rp.due_date IS NOT NULL
       AND rp.due_date >= v_today
       AND rp.due_date <= v_today + v_days
       AND eo.status = 'ACTIVE'
       AND NOT EXISTS (SELECT 1 FROM public.return_filings f
                        WHERE f.reporting_period_id = rp.id
                          AND (f.status IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','WITHDRAWN')
                               OR f.accepted_version_id IS NOT NULL))
  LOOP
    v_q := public.notification_enqueue_event('compliance.return_due', 'reporting_period', p.id,
      jsonb_build_object('entity_id', p.entity_id, 'licensee_id', p.entity_id, 'entity_name', p.entity_name,
                         'period_id', p.id, 'period_label', p.period_label,
                         'return_name', COALESCE(p.return_name, 'Return'), 'return_code', p.return_code,
                         'due_date', p.due_date, 'days_before_due', (p.due_date - v_today),
                         'module', 'returns_management', 'route', '/entity/returns',
                         'cta_url', '/entity/returns', 'cta_label', 'Open returns'),
      'due_soon');
    v_key := concat_ws('#', 'compliance.return_due', 'reporting_period', p.id::text, 'due_soon', '-');
    IF v_q IS NOT NULL
       OR EXISTS (SELECT 1 FROM public.notification_event_queue q WHERE q.idempotency_key = v_key) THEN
      UPDATE public.reporting_periods SET due_soon_notified_at = now() WHERE id = p.id;
      v_reminded := v_reminded + 1;
    END IF;
  END LOOP;

  -- 4. Staged overdue sweep.
  v_sweep := public.returns_overdue_sweep(NULL);

  PERFORM public.create_audit_log('returns_daily_run', gen_random_uuid(), 'RUN',
    jsonb_build_object('local_date', v_today, 'periods_opened', v_opened, 'periods_generated', v_generated,
                       'due_soon_reminders', v_reminded, 'due_soon_days', v_days, 'overdue_sweep', v_sweep));
  RETURN jsonb_build_object('local_date', v_today, 'periods_opened', v_opened,
                            'periods_generated', v_generated, 'due_soon_reminders', v_reminded,
                            'overdue_sweep', v_sweep);
END $function$;

CREATE OR REPLACE FUNCTION public.returns_entity_calendar(_entity_id uuid)
 RETURNS TABLE(obligation_id uuid, period_id uuid, definition_code text, definition_name text, frequency text, period_label text, period_start date, period_end date, due_date date, period_status text, filing_id uuid, filing_reference text, filing_status text, current_version_id uuid, is_overdue boolean, days_remaining integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT o.id, p.id, d.code, d.name, o.frequency, p.period_label, p.period_start,
         p.period_end, p.due_date, p.status, f.id, f.filing_reference, f.status,
         (SELECT v.id FROM public.return_filing_versions v
           WHERE v.return_filing_id = f.id ORDER BY v.version_number DESC LIMIT 1),
         (p.due_date < CURRENT_DATE AND COALESCE(f.status,'DRAFT') NOT IN ('ACCEPTED','SUBMITTED','UNDER_REVIEW')
          AND f.accepted_version_id IS NULL),
         (p.due_date - CURRENT_DATE)
    FROM public.entity_reporting_obligations o
    JOIN public.reporting_periods p ON p.entity_reporting_obligation_id = o.id
    JOIN public.return_definitions d ON d.id = o.return_definition_id
    LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
   WHERE o.entity_id = _entity_id
     AND o.status = 'ACTIVE'
     AND (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view'))
          OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view'))
   ORDER BY p.due_date DESC
   LIMIT 300;
$function$;

CREATE OR REPLACE FUNCTION public.returns_new_return_options(_entity_id uuid)
 RETURNS TABLE(sector_id uuid, sector_name text, reporting_year integer, definition_id uuid, definition_code text, definition_name text, frequency text, obligation_id uuid, period_id uuid, period_label text, period_start date, period_end date, due_date date, period_status text, filing_id uuid, filing_reference text, filing_status text, current_version_id uuid, is_overdue boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH allowed AS (
    SELECT (public.is_super_admin(auth.uid())
            OR (public.sec_is_internal_user(auth.uid())
                AND NOT public.has_external_role(auth.uid())
                AND public.has_permission(auth.uid(),'returns_management','view'))
            OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view')) AS ok
  ),
  eligible AS (
    -- Canonical licence entitlement resolver: only sectors of licences that
    -- currently permit new regulated activity, resolved through the alias map.
    SELECT DISTINCT
      e.sector_id,
      public.sector_effective_id(e.sector_id) AS effective_sector_id,
      e.sub_sector_id
    FROM public.entity_license_entitlements(_entity_id) e
    WHERE e.is_eligible_for_new_activity
      AND e.sector_id IS NOT NULL
  ),
  obligations AS (
    SELECT o.id AS obligation_id,
           o.return_definition_id,
           o.frequency,
           r.sector_id AS rule_sector_id,
           r.sub_sector_id AS rule_sub_sector_id
      FROM public.entity_reporting_obligations o
      LEFT JOIN public.reporting_obligation_rules r ON r.id = o.source_rule_id
     WHERE o.entity_id = _entity_id
       AND o.status = 'ACTIVE'
  ),
  scoped AS (
    -- Obligations carrying a sector rule must match an eligible licensed sector.
    SELECT ob.obligation_id, ob.return_definition_id, ob.frequency,
           el.sector_id, ob.rule_sub_sector_id AS sub_sector_id
      FROM obligations ob
      JOIN eligible el
        ON public.sector_effective_id(ob.rule_sector_id) = el.effective_sector_id
     WHERE ob.rule_sector_id IS NOT NULL
    UNION ALL
    -- Legacy obligations without a sector rule are attributed to the entity's
    -- eligible licensed sector(s) so nothing currently filable disappears.
    SELECT ob.obligation_id, ob.return_definition_id, ob.frequency,
           el.sector_id, NULL::uuid
      FROM obligations ob
      CROSS JOIN eligible el
     WHERE ob.rule_sector_id IS NULL
  )
  SELECT s.sector_id,
         sec.name,
         EXTRACT(YEAR FROM p.period_end)::int,
         d.id, d.code, d.name,
         COALESCE(s.frequency, d.frequency),
         s.obligation_id,
         p.id, p.period_label, p.period_start, p.period_end, p.due_date, p.status,
         f.id, f.filing_reference, f.status,
         (SELECT v.id FROM public.return_filing_versions v
           WHERE v.return_filing_id = f.id ORDER BY v.version_number DESC LIMIT 1),
         (p.due_date < CURRENT_DATE
          AND COALESCE(f.status,'DRAFT') NOT IN ('ACCEPTED','SUBMITTED','UNDER_REVIEW')
          AND f.accepted_version_id IS NULL)
    FROM scoped s
    JOIN public.return_definitions d ON d.id = s.return_definition_id
    JOIN public.reporting_periods p ON p.entity_reporting_obligation_id = s.obligation_id
    LEFT JOIN public.sectors sec ON sec.id = s.sector_id
    LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
   WHERE (SELECT ok FROM allowed)
     AND COALESCE(p.status,'OPEN') <> 'WAIVED'
     AND public.returns_entitlement_ok(auth.uid(), _entity_id, s.sector_id, s.sub_sector_id)
   ORDER BY 3 DESC, d.name, p.period_start;
$function$;

CREATE OR REPLACE FUNCTION public.returns_filing_queue(_status text DEFAULT NULL::text, _entity_id uuid DEFAULT NULL::uuid, _limit integer DEFAULT 200)
 RETURNS TABLE(filing_id uuid, filing_reference text, entity_id uuid, entity_name text, definition_code text, definition_name text, frequency text, period_label text, period_end date, due_date date, status text, current_version_number integer, current_version_id uuid, submitted_at timestamp with time zone, is_overdue boolean, days_late integer, blocking_errors bigint, open_requests bigint)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT f.id, f.filing_reference, f.entity_id, l.name, d.code, d.name, o.frequency,
         p.period_label, p.period_end, p.due_date, f.status, f.current_version_number,
         (SELECT v.id FROM public.return_filing_versions v
           WHERE v.return_filing_id = f.id ORDER BY v.version_number DESC LIMIT 1),
         f.submitted_at,
         (f.status NOT IN ('ACCEPTED','WITHDRAWN') AND f.accepted_version_id IS NULL AND p.due_date < CURRENT_DATE),
         GREATEST(0, (COALESCE(f.submitted_at::date, CURRENT_DATE) - p.due_date)),
         (SELECT count(*) FROM public.return_filing_validation_results r
           WHERE r.return_filing_id = f.id AND r.is_blocking),
         (SELECT count(*) FROM public.return_filing_requests rq
           WHERE rq.return_filing_id = f.id AND rq.status = 'OPEN')
    FROM public.return_filings f
    JOIN public.reporting_periods p ON p.id = f.reporting_period_id
    JOIN public.entity_reporting_obligations o ON o.id = f.entity_reporting_obligation_id
    JOIN public.return_definitions d ON d.id = f.return_definition_id
    LEFT JOIN public.licensees l ON l.id = f.entity_id
   WHERE (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view'))
          OR public.entity_membership_capability(auth.uid(), f.entity_id, 'returns.view'))
     AND (_status IS NULL OR f.status = _status)
     AND (_entity_id IS NULL OR f.entity_id = _entity_id)
   ORDER BY p.due_date DESC
   LIMIT LEAST(COALESCE(_limit, 200), 500);
$function$;

CREATE OR REPLACE FUNCTION public.returns_entity_summary(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_obl int; v_next jsonb; v_overdue int; v_recent jsonb; v_metrics jsonb; v_corr int;
BEGIN
  IF NOT public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view') THEN
    PERFORM public.returns_require('view');
  END IF;

  SELECT count(*) INTO v_obl FROM public.entity_reporting_obligations
   WHERE entity_id = _entity_id AND status = 'ACTIVE';

  SELECT to_jsonb(x) INTO v_next FROM (
    SELECT d.code AS definition_code, d.name AS definition_name, p.period_label, p.due_date
      FROM public.reporting_periods p
      JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
      JOIN public.return_definitions d ON d.id = o.return_definition_id
     WHERE o.entity_id = _entity_id AND o.status = 'ACTIVE' AND p.due_date >= CURRENT_DATE
       AND NOT EXISTS (SELECT 1 FROM public.return_filings f WHERE f.reporting_period_id = p.id AND f.status = 'ACCEPTED')
     ORDER BY p.due_date ASC LIMIT 1) x;

  SELECT count(*) INTO v_overdue FROM public.reporting_periods p
    JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
   WHERE o.entity_id = _entity_id AND o.status = 'ACTIVE' AND p.due_date < CURRENT_DATE
     AND NOT EXISTS (SELECT 1 FROM public.return_filings f WHERE f.reporting_period_id = p.id
                        AND (f.status IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED')
                             OR f.accepted_version_id IS NOT NULL));

  SELECT COALESCE(jsonb_agg(to_jsonb(y) ORDER BY y.period_end DESC), '[]'::jsonb) INTO v_recent FROM (
    SELECT f.id AS filing_id, f.filing_reference, f.status, f.current_version_number,
           d.code AS definition_code, d.name AS definition_name, p.period_label, p.period_end, p.due_date, f.submitted_at
      FROM public.return_filings f
      JOIN public.return_definitions d ON d.id = f.return_definition_id
      JOIN public.reporting_periods p ON p.id = f.reporting_period_id
     WHERE f.entity_id = _entity_id ORDER BY p.period_end DESC LIMIT 8) y;

  SELECT COALESCE(jsonb_agg(to_jsonb(z) ORDER BY z.code), '[]'::jsonb) INTO v_metrics FROM (
    SELECT DISTINCT ON (m.code) m.code, m.name, m.unit, mv.value_numeric, mv.availability, p.period_label, p.period_end
      FROM public.return_metric_values mv
      JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
      JOIN public.return_filing_versions v ON v.id = mv.return_filing_version_id
      JOIN public.return_filings f ON f.id = v.return_filing_id
      JOIN public.reporting_periods p ON p.id = f.reporting_period_id
     WHERE mv.entity_id = _entity_id AND f.accepted_version_id = v.id
     ORDER BY m.code, p.period_end DESC) z;

  SELECT count(*) INTO v_corr FROM public.return_filings WHERE entity_id = _entity_id AND status = 'CORRECTION_REQUESTED';

  RETURN jsonb_build_object('entity_id', _entity_id, 'active_obligations', v_obl, 'next_due', v_next,
    'overdue_count', v_overdue, 'correction_requested_count', v_corr,
    'recent_filings', v_recent, 'latest_accepted_metrics', v_metrics);
END $function$;

CREATE OR REPLACE VIEW public.v_return_filing_workflow_state WITH (security_invoker=true) AS
 WITH base AS (
         SELECT f.id AS filing_id,
            f.filing_reference,
            f.entity_id,
            l.name AS entity_name,
            f.return_definition_id,
            d.code AS definition_code,
            d.name AS definition_name,
            COALESCE(o.frequency, d.frequency) AS frequency,
            d.review_sla_days,
            d.requires_declaration,
            f.reporting_period_id,
            p.period_label,
            p.period_start,
            p.period_end,
            p.due_date,
            f.status,
            f.current_version_number,
            f.accepted_version_id,
            f.submitted_at,
            f.accepted_at,
            f.rejected_at,
            f.updated_at,
            f.assigned_reviewer_id AS owner_user_id,
            pr.full_name AS owner_name,
            f.assigned_team AS team,
            cv.id AS current_version_id,
            cv.status AS current_version_status,
            cv.declaration_accepted_at,
            ( SELECT count(*) AS count
                   FROM public.return_filing_validation_results r
                  WHERE r.return_filing_id = f.id AND r.is_blocking) AS blocking_validation_count,
            ( SELECT count(*) AS count
                   FROM public.return_filing_requests rq
                  WHERE rq.return_filing_id = f.id AND rq.status = 'OPEN'::text) AS open_request_count,
            ( SELECT count(*) AS count
                   FROM public.return_filing_form_requirements fr
                  WHERE fr.return_filing_version_id = cv.id AND fr.is_required AND COALESCE(fr.completion_status, ''::text) <> 'COMPLETED'::text) AS incomplete_required_forms
           FROM public.return_filings f
             JOIN public.reporting_periods p ON p.id = f.reporting_period_id
             JOIN public.return_definitions d ON d.id = f.return_definition_id
             LEFT JOIN public.entity_reporting_obligations o ON o.id = f.entity_reporting_obligation_id
             LEFT JOIN public.licensees l ON l.id = f.entity_id
             LEFT JOIN public.profiles pr ON pr.id = f.assigned_reviewer_id
             LEFT JOIN LATERAL ( SELECT v.id,
                    v.status,
                    v.declaration_accepted_at
                   FROM public.return_filing_versions v
                  WHERE v.return_filing_id = f.id
                  ORDER BY v.version_number DESC
                 LIMIT 1) cv ON true
        ), staged AS (
         SELECT b.filing_id,
            b.filing_reference,
            b.entity_id,
            b.entity_name,
            b.return_definition_id,
            b.definition_code,
            b.definition_name,
            b.frequency,
            b.review_sla_days,
            b.requires_declaration,
            b.reporting_period_id,
            b.period_label,
            b.period_start,
            b.period_end,
            b.due_date,
            b.status,
            b.current_version_number,
            b.accepted_version_id,
            b.submitted_at,
            b.accepted_at,
            b.rejected_at,
            b.updated_at,
            b.owner_user_id,
            b.owner_name,
            b.team,
            b.current_version_id,
            b.current_version_status,
            b.declaration_accepted_at,
            b.blocking_validation_count,
            b.open_request_count,
            b.incomplete_required_forms,
                CASE b.status
                    WHEN 'DRAFT'::text THEN 'ENTITY_PREPARATION'::text
                    WHEN 'CORRECTION_REQUESTED'::text THEN 'CORRECTION'::text
                    WHEN 'SUBMITTED'::text THEN 'SUBMITTED_INTAKE'::text
                    WHEN 'UNDER_REVIEW'::text THEN 'REGULATOR_REVIEW'::text
                    WHEN 'ACCEPTED'::text THEN 'CLOSED'::text
                    WHEN 'REJECTED'::text THEN 'CLOSED'::text
                    WHEN 'WITHDRAWN'::text THEN 'CLOSED'::text
                    ELSE 'ENTITY_PREPARATION'::text
                END AS stage,
                CASE b.status
                    WHEN 'DRAFT'::text THEN 'ENTITY'::text
                    WHEN 'CORRECTION_REQUESTED'::text THEN 'ENTITY'::text
                    WHEN 'SUBMITTED'::text THEN 'REGULATOR'::text
                    WHEN 'UNDER_REVIEW'::text THEN
                    CASE
                        WHEN b.open_request_count > 0 THEN 'ENTITY'::text
                        ELSE 'REGULATOR'::text
                    END
                    ELSE 'NOBODY'::text
                END AS waiting_on,
            public.returns_filing_is_overdue(b.status, b.accepted_version_id, b.due_date) AS is_overdue,
            GREATEST(0, COALESCE(b.submitted_at::date, CURRENT_DATE) - b.due_date) AS days_late,
                CASE
                    WHEN b.status = ANY (ARRAY['ACCEPTED'::text, 'REJECTED'::text, 'WITHDRAWN'::text]) THEN NULL::timestamp with time zone
                    WHEN b.status = ANY (ARRAY['SUBMITTED'::text, 'UNDER_REVIEW'::text]) THEN COALESCE(b.submitted_at, b.updated_at) + make_interval(days => COALESCE(b.review_sla_days, 10))
                    ELSE (b.due_date + 1)::timestamp with time zone
                END AS sla_due_at
           FROM base b
        )
 SELECT filing_id,
    filing_reference,
    entity_id,
    entity_name,
    return_definition_id,
    definition_code,
    definition_name,
    frequency,
    review_sla_days,
    requires_declaration,
    reporting_period_id,
    period_label,
    period_start,
    period_end,
    due_date,
    status,
    current_version_number,
    accepted_version_id,
    submitted_at,
    accepted_at,
    rejected_at,
    updated_at,
    owner_user_id,
    owner_name,
    team,
    current_version_id,
    current_version_status,
    declaration_accepted_at,
    blocking_validation_count,
    open_request_count,
    incomplete_required_forms,
    stage,
    waiting_on,
    is_overdue,
    days_late,
    sla_due_at,
        CASE stage
            WHEN 'ENTITY_PREPARATION'::text THEN 'Entity preparation'::text
            WHEN 'CORRECTION'::text THEN 'Correction'::text
            WHEN 'SUBMITTED_INTAKE'::text THEN 'Submitted — intake'::text
            WHEN 'REGULATOR_REVIEW'::text THEN 'Regulator review'::text
            WHEN 'CLOSED'::text THEN 'Closed'::text
            ELSE NULL::text
        END AS stage_label,
        CASE status
            WHEN 'DRAFT'::text THEN 'Draft'::text
            WHEN 'SUBMITTED'::text THEN 'Submitted'::text
            WHEN 'UNDER_REVIEW'::text THEN 'Under review'::text
            WHEN 'CORRECTION_REQUESTED'::text THEN 'Correction requested'::text
            WHEN 'ACCEPTED'::text THEN 'Accepted'::text
            WHEN 'REJECTED'::text THEN 'Rejected'::text
            WHEN 'WITHDRAWN'::text THEN 'Withdrawn'::text
            ELSE status
        END AS status_label,
        CASE
            WHEN sla_due_at IS NULL THEN 'NOT_APPLICABLE'::text
            WHEN sla_due_at < now() THEN 'BREACHED'::text
            WHEN sla_due_at < (now() + '3 days'::interval) THEN 'DUE_SOON'::text
            ELSE 'ON_TRACK'::text
        END AS sla_state,
    blocking_validation_count + open_request_count +
        CASE
            WHEN status = ANY (ARRAY['DRAFT'::text, 'CORRECTION_REQUESTED'::text]) THEN incomplete_required_forms
            ELSE 0::bigint
        END +
        CASE
            WHEN (status = ANY (ARRAY['DRAFT'::text, 'CORRECTION_REQUESTED'::text])) AND requires_declaration AND declaration_accepted_at IS NULL THEN 1
            ELSE 0
        END AS blocker_count,
        CASE
            WHEN status = ANY (ARRAY['ACCEPTED'::text, 'REJECTED'::text, 'WITHDRAWN'::text]) THEN 'NONE'::text
            WHEN sla_due_at IS NOT NULL AND sla_due_at < now() THEN 'CRITICAL'::text
            WHEN is_overdue THEN 'CRITICAL'::text
            WHEN blocking_validation_count > 0 THEN 'HIGH'::text
            WHEN sla_due_at IS NOT NULL AND sla_due_at < (now() + '3 days'::interval) THEN 'HIGH'::text
            WHEN open_request_count > 0 THEN 'MEDIUM'::text
            ELSE 'NORMAL'::text
        END AS priority,
        CASE
            WHEN status = ANY (ARRAY['ACCEPTED'::text, 'REJECTED'::text, 'WITHDRAWN'::text]) THEN 'Filing closed'::text
            WHEN sla_due_at IS NOT NULL AND sla_due_at < now() THEN 'Service level breached'::text
            WHEN is_overdue THEN 'Past the regulatory due date'::text
            WHEN blocking_validation_count > 0 THEN 'Blocking validation findings outstanding'::text
            WHEN sla_due_at IS NOT NULL AND sla_due_at < (now() + '3 days'::interval) THEN 'Service level due within three days'::text
            WHEN open_request_count > 0 THEN 'Open correction request awaiting the entity'::text
            ELSE 'Within service level'::text
        END AS priority_reason,
    GREATEST(updated_at, COALESCE(submitted_at, updated_at)) AS last_activity_at,
        CASE status
            WHEN 'SUBMITTED'::text THEN 'START_REVIEW'::text
            WHEN 'UNDER_REVIEW'::text THEN
            CASE
                WHEN blocking_validation_count > 0 THEN 'RESOLVE_VALIDATION'::text
                WHEN open_request_count > 0 THEN 'AWAIT_ENTITY_RESPONSE'::text
                ELSE 'DECIDE'::text
            END
            WHEN 'CORRECTION_REQUESTED'::text THEN 'AWAIT_ENTITY_CORRECTION'::text
            WHEN 'DRAFT'::text THEN 'AWAIT_ENTITY_SUBMISSION'::text
            ELSE 'NONE'::text
        END AS next_action,
        CASE status
            WHEN 'SUBMITTED'::text THEN 'Start regulatory review'::text
            WHEN 'UNDER_REVIEW'::text THEN
            CASE
                WHEN blocking_validation_count > 0 THEN 'Resolve blocking validation findings'::text
                WHEN open_request_count > 0 THEN 'Awaiting the entity''s response to a correction request'::text
                ELSE 'Accept or reject the filing'::text
            END
            WHEN 'CORRECTION_REQUESTED'::text THEN 'Awaiting corrected submission from the entity'::text
            WHEN 'DRAFT'::text THEN 'Awaiting submission by the entity'::text
            ELSE 'No action required'::text
        END AS next_action_label,
    '/returns/filings/'::text || filing_id::text AS next_action_href,
        CASE status
            WHEN 'SUBMITTED'::text THEN 'returns_management.review'::text
            WHEN 'UNDER_REVIEW'::text THEN
            CASE
                WHEN blocking_validation_count > 0 OR open_request_count > 0 THEN 'returns_management.review'::text
                ELSE 'returns_management.approve'::text
            END
            ELSE NULL::text
        END AS next_action_permission
   FROM staged s;

CREATE OR REPLACE FUNCTION public.sup_dashboard_summary()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
declare
  u uuid := public.sup_read_guard();
  can_pru boolean := public.sup_can_read_domain(u,'prudential');
  can_con boolean := public.sup_can_read_domain(u,'conduct');
  can_lic boolean := public.sup_can_read_domain(u,'licensing');
  res jsonb := jsonb_build_object('generated_at', now(),
    'domains', jsonb_build_object('prudential', can_pru, 'conduct', can_con, 'licensing', can_lic));
  v_returns_overdue bigint;
begin
  -- Same server overdue rule as the filing queue; null (unavailable) when it cannot be read.
  if can_pru then
    begin
      select count(*) into v_returns_overdue
        from public.return_filings f
        join public.reporting_periods rp on rp.id = f.reporting_period_id
       where public.returns_filing_is_overdue(f.status, f.accepted_version_id, rp.due_date);
    exception when others then v_returns_overdue := null;
    end;
  end if;
  if can_pru then
    res := res || (
      select jsonb_build_object('prudential', jsonb_build_object(
        'current_breaches', count(*) filter (where level = 'breach'),
        'current_ewis', count(*) filter (where level <> 'breach'),
        'awaiting_acknowledgement', count(*) filter (where acknowledged_at is null),
        'entities_with_signals', count(distinct entity_id),
        'open_plan_actions', (select count(*) from public.supervisory_plan_actions where status <> 'completed')
      ))
      from public.v_prudential_current_breaches
    ) || jsonb_build_object('returns', jsonb_build_object(
      'awaiting_review', (select count(*) from public.return_filings where upper(status) in ('SUBMITTED','UNDER_REVIEW')),
      'overdue', v_returns_overdue,
      'due_next_30_days', (select count(*) from public.reporting_periods rp
         where rp.due_date between current_date and current_date + 30 and rp.closed_at is null),
      'accepted_last_30_days', (select count(*) from public.return_filings
         where accepted_at >= now() - interval '30 days')
    ));
  end if;

  if can_con then
    res := res || jsonb_build_object('conduct', jsonb_build_object(
      'open_complaints', (select count(*) from public.complaints where closed_at is null),
      'complaints_sla_breached', (select count(*) from public.complaints
         where closed_at is null and sla_due_at is not null and sla_due_at < now()),
      'open_alerts', (select count(*) from public.conduct_alerts where closed_at is null),
      'open_investigations', (select count(*) from public.conduct_investigations where closed_at is null),
      'open_thematic_reviews', (select count(*) from public.thematic_reviews where closed_at is null),
      'open_thematic_actions', (select count(*) from public.thematic_review_actions where status <> 'completed'),
      'overdue_conduct_actions', (select count(*) from public.conduct_actions
         where status not in ('completed','cancelled') and due_date < current_date),
      'open_enforcement', (select count(*) from public.enforcement_actions where closed_at is null)
    ));
  end if;

  if can_lic then
    res := res || jsonb_build_object('licensing', jsonb_build_object(
      'in_flight_applications', (select count(*) from public.applications
         where status in ('submitted','under_review','pending_approval')),
      'decided_last_30_days', (select count(*) from public.decision_artifacts
         where issued_at >= now() - interval '30 days'),
      'artifacts_total', (select count(*) from public.decision_artifacts)
    ));
  end if;

  return res;
end;
$function$;

CREATE OR REPLACE FUNCTION public.sup_entity_supervisory_state(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
declare
  u uuid := public.sup_read_guard();
  can_pru boolean := public.sup_can_read_domain(u,'prudential');
  can_con boolean := public.sup_can_read_domain(u,'conduct');
  can_lic boolean := public.sup_can_read_domain(u,'licensing');
  res jsonb;
  v_filings_overdue bigint;
begin
  if _entity_id is null then raise exception 'entity_id required'; end if;

  -- Same server overdue rule as the filing queue; null (unavailable) when it cannot be read.
  begin
    select count(*) into v_filings_overdue
      from public.return_filings f
      join public.reporting_periods rp on rp.id = f.reporting_period_id
     where f.entity_id = _entity_id
       and public.returns_filing_is_overdue(f.status, f.accepted_version_id, rp.due_date);
  exception when others then v_filings_overdue := null;
  end;

  res := jsonb_build_object(
    'entity_id', _entity_id,
    'sections', jsonb_build_object('prudential', can_pru, 'conduct', can_con, 'licensing', can_lic),
    'generated_at', now()
  );

  res := res || jsonb_build_object('returns', jsonb_build_object(
    'obligations_active', (select count(*) from public.entity_reporting_obligations o
       where o.entity_id = _entity_id and lower(o.status) = 'active'),
    'filings_total', (select count(*) from public.return_filings f where f.entity_id = _entity_id),
    'filings_awaiting_review', (select count(*) from public.return_filings f
       where f.entity_id = _entity_id and upper(f.status) in ('SUBMITTED','UNDER_REVIEW')),
    'filings_overdue', v_filings_overdue,
    'next_due', (select jsonb_build_object('period_label', rp.period_label, 'due_date', rp.due_date)
       from public.reporting_periods rp
       join public.entity_reporting_obligations o on o.id = rp.entity_reporting_obligation_id
       where o.entity_id = _entity_id and rp.due_date >= current_date
       order by rp.due_date limit 1),
    'latest_accepted_filing', (select jsonb_build_object('id', f.id, 'reference', f.filing_reference,
         'accepted_at', f.accepted_at, 'version', f.current_version_number)
       from public.return_filings f
       where f.entity_id = _entity_id and f.accepted_at is not null
       order by f.accepted_at desc limit 1)
  ));

  if can_pru then
    res := res || jsonb_build_object('prudential', jsonb_build_object(
      'current_breaches', (select count(*) from public.v_prudential_current_breaches b
         where b.entity_id = _entity_id and b.level = 'breach'),
      'current_ewis', (select count(*) from public.v_prudential_current_breaches b
         where b.entity_id = _entity_id and b.level <> 'breach'),
      'unacknowledged', (select count(*) from public.v_prudential_current_breaches b
         where b.entity_id = _entity_id and b.acknowledged_at is null),
      'signals', coalesce((select jsonb_agg(s.x order by s.detected_at desc) from (
          select jsonb_build_object('id', b.id, 'metric_key', b.metric_key, 'level', b.level,
            'value', b.value, 'threshold_value', b.threshold_value, 'comparator', b.comparator,
            'detected_at', b.detected_at, 'detection_source', b.detection_source,
            'detection_run_id', b.detection_run_id, 'return_filing_id', b.return_filing_id,
            'acknowledged_at', b.acknowledged_at, 'escalated_enforcement_id', b.escalated_enforcement_id,
            'directives', coalesce((select jsonb_agg(jsonb_build_object(
                 'id', pact.id, 'reference', pact.action_reference, 'action_type', pact.action_type,
                 'title', pact.title, 'status', pact.status, 'severity', pact.severity,
                 'due_date', pact.due_date) order by pact.created_at desc)
               from public.prudential_actions pact
               where pact.source_type = 'return_breach' and pact.source_id = b.id), '[]'::jsonb)) x,
            b.detected_at
          from public.v_prudential_current_breaches b where b.entity_id = _entity_id
          order by b.detected_at desc limit 25) s), '[]'::jsonb),
      'latest_approved_assessment', (select jsonb_build_object('id', pa.id, 'period_end', pa.period_end,
           'overall_rating', pa.overall_rating, 'status', pa.status, 'approved_at', pa.approved_at)
         from public.prudential_assessments pa
         where pa.entity_id = _entity_id and pa.approved_at is not null
         order by pa.approved_at desc limit 1),
      'open_directives', (select count(*) from public.prudential_actions pact
         where pact.entity_id = _entity_id and pact.status not in ('completed','cancelled','closed')),
      'open_plan_actions', (select count(*) from public.supervisory_plan_actions sa
         join public.supervisory_plans sp on sp.id = sa.plan_id
         where sp.entity_id = _entity_id and sa.status <> 'completed')
    ));
  end if;

  if can_con then
    res := res || jsonb_build_object('conduct', jsonb_build_object(
      'open_complaints', (select count(*) from public.complaints c
         where c.licensee_id = _entity_id and c.closed_at is null),
      'open_alerts', (select count(*) from public.conduct_alerts a
         where a.licensee_id = _entity_id and a.closed_at is null),
      'alerts', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'title', a.title,
           'kind', a.kind, 'severity', a.severity, 'status', a.status, 'created_at', a.created_at,
           'investigation_id', a.investigation_id))
         from public.conduct_alerts a where a.licensee_id = _entity_id
           and a.created_at >= now() - interval '365 days'), '[]'::jsonb),
      'open_investigations', (select count(*) from public.conduct_investigations i
         where i.licensee_id = _entity_id and i.closed_at is null),
      'investigations', coalesce((select jsonb_agg(jsonb_build_object('id', i.id, 'code', i.code,
           'status', i.status, 'severity', i.severity, 'outcome', i.outcome, 'closed_at', i.closed_at))
         from public.conduct_investigations i where i.licensee_id = _entity_id), '[]'::jsonb),
      'open_conduct_actions', (select count(*) from public.conduct_actions ca
         where ca.entity_id = _entity_id and ca.status not in ('completed','cancelled')),
      'conduct_actions', coalesce((select jsonb_agg(jsonb_build_object('id', ca.id, 'title', ca.title,
           'action_type', ca.action_type, 'status', ca.status, 'due_date', ca.due_date))
         from public.conduct_actions ca where ca.entity_id = _entity_id), '[]'::jsonb),
      'thematic_reviews_in_scope', (select count(distinct tre.review_id)
         from public.thematic_review_entities tre where tre.licensee_id = _entity_id),
      'thematic_findings', (select count(*) from public.thematic_review_findings tf
         where tf.licensee_id = _entity_id
            or tf.review_id in (select tre.review_id from public.thematic_review_entities tre
                                 where tre.licensee_id = _entity_id)),
      'open_thematic_actions', (select count(*) from public.thematic_review_actions ta
         where ta.licensee_id = _entity_id and ta.status <> 'completed'),
      'thematic', coalesce((select jsonb_agg(jsonb_build_object('review_id', tr.id, 'code', tr.code,
           'title', tr.title, 'status', tr.status, 'closure_state', tr.closure_state,
           'closed_at', tr.closed_at,
           'findings', (select count(*) from public.thematic_review_findings f where f.review_id = tr.id),
           'actions_open', (select count(*) from public.thematic_review_actions a
              where a.review_id = tr.id and a.status <> 'completed')))
         from public.thematic_reviews tr
         where tr.id in (select tre.review_id from public.thematic_review_entities tre
                          where tre.licensee_id = _entity_id)
            or tr.id in (select ta.review_id from public.thematic_review_actions ta
                          where ta.licensee_id = _entity_id)), '[]'::jsonb),
      'open_enforcement', (select count(*) from public.enforcement_actions ea
         where ea.entity_id = _entity_id and ea.closed_at is null)
    ));
  end if;

  if can_lic then
    res := res || jsonb_build_object('licensing', jsonb_build_object(
      'open_applications', (select count(*) from public.applications a
         where a.entity_id = _entity_id and a.status not in ('approved','rejected','withdrawn','closed')),
      'decision_artifacts', (select count(*) from public.decision_artifacts da
         join public.applications a on a.id = da.application_id where a.entity_id = _entity_id),
      'artifacts', coalesce((select jsonb_agg(jsonb_build_object('id', da.id, 'artifact_type', da.artifact_type,
           'version', da.version, 'decision', da.decision, 'issued_at', da.issued_at,
           'checksum', da.checksum, 'application_id', da.application_id) order by da.issued_at desc)
         from public.decision_artifacts da
         join public.applications a on a.id = da.application_id
         where a.entity_id = _entity_id), '[]'::jsonb),
      'latest_decision_artifact', (select jsonb_build_object('id', da.id, 'artifact_type', da.artifact_type,
           'version', da.version, 'decision', da.decision, 'issued_at', da.issued_at)
         from public.decision_artifacts da
         join public.applications a on a.id = da.application_id
         where a.entity_id = _entity_id order by da.issued_at desc limit 1)
    ));
  end if;

  return res;
end;
$function$;