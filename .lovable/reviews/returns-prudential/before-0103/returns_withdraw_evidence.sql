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

  IF NOT v_internal THEN
    IF NOT public.returns_can_file_obligation(e.obligation_id) THEN
      RAISE EXCEPTION 'You are not authorised to withdraw this document' USING ERRCODE='42501';
    END IF;
    IF e.version_status NOT IN ('DRAFT','CORRECTION_REQUESTED') THEN
      RAISE EXCEPTION 'Submitted evidence is durable regulatory record and cannot be withdrawn';
    END IF;
  END IF;

  UPDATE public.return_filing_evidence
     SET withdrawn_at = now(), withdrawn_by = auth.uid(), withdrawn_reason = trim(_reason)
   WHERE id = _evidence_id;

  PERFORM public.create_audit_log('return_filing', e.return_filing_id, 'RETURN_EVIDENCE_WITHDRAWN',
    jsonb_build_object('evidence_id', _evidence_id, 'reason', trim(_reason)));
END $function$
;
