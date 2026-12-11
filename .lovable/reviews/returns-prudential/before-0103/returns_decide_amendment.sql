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
END $function$
;
