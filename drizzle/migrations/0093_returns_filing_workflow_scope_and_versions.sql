-- Returns filing workflow (RET-08, RET-11, RET-12, RET-13), 2026-12-07. No business rows are changed.
-- Rollback: .lovable/reviews/returns-prudential-fix/0093-filing-workflow.ROLLBACK.sql
--
-- RET-08  A Preparer could not open a return or attach evidence (the check required the submit capability).
-- RET-11  Review, amendment and extension decisions checked only the module permission; they now use the
--         shared regulatory scope rule (regulatory_scope_allows) for the filing's institution.
-- RET-12  Accepting an amended version left two ACCEPTED versions; the earlier one is now superseded. A period
--         whose filing was accepted is no longer counted overdue while an amendment is prepared, and the metric
--         series shows one value per period (the accepted version, else the latest submitted one).
-- RET-13  Responding to a request accepted any request kind, ignored the respond capability, wrote no audit and
--         silently did nothing when the request was not open.
-- CREATE OR REPLACE keeps each routine's existing execute grants.

CREATE OR REPLACE FUNCTION public.returns_respond_to_request(_request_id uuid, _response text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE q record;
BEGIN
  IF COALESCE(length(trim(_response)),0) < 10 THEN
    RAISE EXCEPTION 'Please provide a response of at least 10 characters';
  END IF;
  SELECT q2.id, q2.status, q2.request_kind, q2.return_filing_id, f.entity_id
    INTO q FROM public.return_filing_requests q2
    JOIN public.return_filings f ON f.id = q2.return_filing_id
   WHERE q2.id = _request_id
   FOR UPDATE OF q2;
  IF q.id IS NULL THEN RAISE EXCEPTION 'Request not found'; END IF;
  IF NOT (public.returns_can_prepare(q.entity_id)
          OR (public.entity_membership_capability(auth.uid(), q.entity_id, 'returns.respond')
              AND public.returns_entitlement_ok(auth.uid(), q.entity_id))) THEN
    RAISE EXCEPTION 'You are not authorised to respond for this entity' USING ERRCODE='42501';
  END IF;
  IF q.request_kind NOT IN ('RFI','CORRECTION') THEN
    RAISE EXCEPTION 'Only a request for information or a correction request can be answered here';
  END IF;
  IF q.status <> 'OPEN' THEN
    RAISE EXCEPTION 'This request is no longer open';
  END IF;

  UPDATE public.return_filing_requests
     SET response_text = trim(_response), status = 'RESPONDED', responded_at = now(),
         responded_by = auth.uid(), updated_at = now()
   WHERE id = _request_id;

  PERFORM public.create_audit_log('return_filing', q.return_filing_id, 'RETURN_REQUEST_RESPONDED',
    jsonb_build_object('request_id', _request_id, 'request_kind', q.request_kind));
  PERFORM public.returns_notify('return.workflow_action_taken', q.return_filing_id,
    jsonb_build_object('request_id', _request_id, 'action', 'REQUEST_RESPONDED', 'request_kind', q.request_kind),
    _request_id::text || ':responded');
END $$;
REVOKE ALL ON FUNCTION public.returns_respond_to_request(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_respond_to_request(uuid, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.returns_metric_series(
  _entity_id uuid, _metric_codes text[] DEFAULT NULL, _limit int DEFAULT 24)
RETURNS TABLE(metric_code text, metric_name text, unit text, period_label text,
              period_end date, value_numeric numeric, availability text, source_kind text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT s.code, s.name, s.unit, s.period_label, s.period_end, s.value_numeric, s.availability, s.source_kind
    FROM (
      SELECT DISTINCT ON (m.code, p.id)
             m.code, m.name, m.unit, p.period_label, p.period_end,
             mv.value_numeric, mv.availability, mv.source_kind
        FROM public.return_metric_values mv
        JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
        JOIN public.reporting_periods p ON p.id = mv.reporting_period_id
        JOIN public.return_filing_versions v ON v.id = mv.return_filing_version_id
        JOIN public.return_filings f ON f.id = v.return_filing_id
       WHERE mv.entity_id = _entity_id
         AND v.status IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','SUPERSEDED')
         AND (_metric_codes IS NULL OR m.code = ANY(_metric_codes))
         AND public.returns_can_view_filing_scope(_entity_id)
       ORDER BY m.code, p.id, (v.id = f.accepted_version_id) DESC, (v.status = 'SUPERSEDED') ASC,
                v.version_number DESC
    ) s
   ORDER BY s.code, s.period_end DESC
   LIMIT GREATEST(COALESCE(_limit, 24), 1) * 40;
$$;
REVOKE ALL ON FUNCTION public.returns_metric_series(uuid, text[], int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_metric_series(uuid, text[], int) TO authenticated;

-- RET-12: a period whose filing was already accepted is not overdue while an amendment is being prepared.
-- (based on drizzle/migrations/0004_returns_entity_summary_member_access.sql)
CREATE OR REPLACE FUNCTION public.returns_entity_summary(_entity_id uuid)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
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
                        AND (f.status IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','WITHDRAWN')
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

-- RET-08: a Preparer (prepare_filing capability) may open and draft a return; submission stays submit-only.
-- (based on supabase/migrations/20260829201933_ab503436-f736-4d5d-a808-c022518c8b8a.sql)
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

-- RET-08: a Preparer may attach evidence while the return is open for filing.
-- (based on supabase/migrations/20260829213755_8703749d-4f04-478b-b638-9d5172969f31.sql)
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

-- RET-11: review decisions are scoped to the institution; RET-12: accepting a version supersedes the previously accepted one.
-- (based on supabase/migrations/20260829200628_c8ed603b-98a4-4953-a92b-6ae144a241b1.sql)
CREATE OR REPLACE FUNCTION public.returns_review_filing(_version_id uuid, _action text, _reason text DEFAULT NULL::text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v record; v_new_version uuid;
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

  SELECT v2.id, v2.status, v2.return_filing_id, v2.version_number, v2.submitted_by, f.entity_id
    INTO v FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id FOR UPDATE;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;
  IF v.status NOT IN ('SUBMITTED','UNDER_REVIEW') THEN
    RAISE EXCEPTION 'Only a submitted filing version can be reviewed';
  END IF;

  -- RET-11: the decision is limited to institutions in the decider's regulatory scope.
  IF NOT public.regulatory_scope_allows(auth.uid(), 'returns_management', CASE WHEN _action IN ('ACCEPT','REJECT') THEN 'approve' ELSE 'review' END, NULL, NULL, NULL, v.entity_id, NULL) THEN
    RAISE EXCEPTION 'This return belongs to an institution outside your regulatory scope' USING ERRCODE = '42501';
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
    -- RET-12: only one accepted version per filing; an amended acceptance supersedes the earlier one.
    UPDATE public.return_filing_versions SET status = 'SUPERSEDED'
     WHERE return_filing_id = v.return_filing_id AND status = 'ACCEPTED' AND id <> _version_id;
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
    jsonb_build_object('version_id', _version_id, 'reason', _reason));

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
END $$;

-- RET-11: amendment decisions are scoped to the institution.
-- (based on supabase/migrations/20260829200628_c8ed603b-98a4-4953-a92b-6ae144a241b1.sql)
CREATE OR REPLACE FUNCTION public.returns_decide_amendment(
  _request_id uuid, _decision text, _reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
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
  IF q.status <> 'OPEN' THEN RAISE EXCEPTION 'This amendment request has already been decided'; END IF;

  -- RET-11: the decision is limited to institutions in the decider's regulatory scope.
  IF NOT public.regulatory_scope_allows(auth.uid(), 'returns_management', 'approve', NULL, NULL, NULL, q.entity_id, NULL) THEN
    RAISE EXCEPTION 'This return belongs to an institution outside your regulatory scope' USING ERRCODE = '42501';
  END IF;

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
END $$;

-- RET-11: extension decisions are scoped to the institution.
-- (based on supabase/migrations/20260829200628_c8ed603b-98a4-4953-a92b-6ae144a241b1.sql)
CREATE OR REPLACE FUNCTION public.returns_decide_extension(
  _extension_id uuid, _decision text, _reason text, _granted_due_date date DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE e record; v_granted date;
BEGIN
  PERFORM public.returns_require('approve');
  IF _decision NOT IN ('GRANT','REFUSE') THEN RAISE EXCEPTION 'Unsupported extension decision'; END IF;
  IF COALESCE(length(trim(_reason)),0) < 10 THEN
    RAISE EXCEPTION 'Please record a decision reason of at least 10 characters';
  END IF;

  SELECT * INTO e FROM public.return_filing_extensions WHERE id = _extension_id FOR UPDATE;
  IF e.id IS NULL THEN RAISE EXCEPTION 'Extension request not found'; END IF;
  IF e.status <> 'REQUESTED' THEN RAISE EXCEPTION 'This extension request has already been decided'; END IF;

  -- RET-11: the decision is limited to institutions in the decider's regulatory scope.
  IF NOT public.regulatory_scope_allows(auth.uid(), 'returns_management', 'approve', NULL, NULL, NULL, (SELECT o.entity_id FROM public.reporting_periods p
                JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
               WHERE p.id = e.reporting_period_id), NULL) THEN
    RAISE EXCEPTION 'This return belongs to an institution outside your regulatory scope' USING ERRCODE = '42501';
  END IF;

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
END $$;

