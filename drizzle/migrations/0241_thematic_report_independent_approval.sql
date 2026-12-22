-- A thematic review report cannot be approved by the person who prepared it (same rule as closure approval).
CREATE OR REPLACE FUNCTION public.thematic_report_approve(_report_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_rev uuid; v_status text; v_prepared uuid;
BEGIN
  SELECT review_id, status, prepared_by INTO v_rev, v_status, v_prepared FROM public.thematic_review_reports WHERE id=_report_id;
  IF v_rev IS NULL THEN RAISE EXCEPTION 'Report not found' USING ERRCODE='P0002'; END IF;
  IF NOT public.can_approve_thematic_closure(v_rev) THEN
    RAISE EXCEPTION 'Not authorised to approve this report' USING ERRCODE='42501'; END IF;
  IF v_status <> 'in_review' THEN
    RAISE EXCEPTION 'Report is not awaiting approval' USING ERRCODE='22023'; END IF;
  IF v_prepared IS NOT NULL AND v_prepared = auth.uid() AND NOT public.is_trusted_service_request() THEN
    RAISE EXCEPTION 'The report must be approved by someone other than the person who prepared it' USING ERRCODE='42501'; END IF;

  UPDATE public.thematic_review_reports
     SET status='approved', approved_by=auth.uid(), approved_at=now()
   WHERE id=_report_id;

  PERFORM public.log_compliance_audit('APPROVE','thematic_review_report', _report_id::text,
    jsonb_build_object('status',v_status), jsonb_build_object('status','approved'),
    NULL, NULL, NULL, jsonb_build_object('module','market_conduct'));
END $function$;
