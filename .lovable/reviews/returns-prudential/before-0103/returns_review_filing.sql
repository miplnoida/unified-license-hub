CREATE OR REPLACE FUNCTION public.returns_review_filing(_version_id uuid, _action text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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

  -- Maker-checker: the person who filed a return can never decide it.
  IF _action IN ('ACCEPT','REJECT','REQUEST_CORRECTION')
     AND v.submitted_by IS NOT NULL AND v.submitted_by = auth.uid() THEN
    RAISE EXCEPTION 'The person who submitted this return cannot decide it' USING ERRCODE='42501';
  END IF;

  IF _action = 'START_REVIEW' THEN
    UPDATE public.return_filing_versions SET status = 'UNDER_REVIEW' WHERE id = _version_id;
    UPDATE public.return_filings SET status = 'UNDER_REVIEW', updated_at = now() WHERE id = v.return_filing_id;
  ELSIF _action = 'ACCEPT' THEN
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
END $function$
;
