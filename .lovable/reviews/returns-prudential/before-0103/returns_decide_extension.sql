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
END $function$
;
