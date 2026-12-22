-- The screen states that redress verification is independent; the server did not enforce it.
CREATE OR REPLACE FUNCTION public.complaint_redress_verify(_redress_id uuid, _note text, _expected_row_version integer DEFAULT NULL::integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r public.complaint_redress;
BEGIN
  SELECT * INTO r FROM public.complaint_redress WHERE id=_redress_id FOR UPDATE;
  IF r.id IS NULL THEN RAISE EXCEPTION 'redress_not_found' USING ERRCODE='P0002'; END IF;
  PERFORM public.mc03_guard(r.complaint_id,'edit');
  IF r.status <> 'COMPLETED' THEN RAISE EXCEPTION 'redress_not_completed' USING ERRCODE='22023'; END IF;
  -- Verification belongs to an officer other than the one who recorded completion (no Super Administrator exception).
  IF r.completed_by IS NOT NULL AND r.completed_by = auth.uid() THEN
    RAISE EXCEPTION 'not_authorized: redress is verified by an officer other than the one who recorded its completion'
      USING ERRCODE='42501'; END IF;
  IF coalesce(length(btrim(_note)),0) < 5 THEN
    RAISE EXCEPTION 'verification_note_required' USING ERRCODE='22023'; END IF;
  IF _expected_row_version IS NOT NULL AND _expected_row_version <> r.row_version THEN
    RAISE EXCEPTION 'stale_state' USING ERRCODE='40001'; END IF;

  UPDATE public.complaint_redress
     SET status='VERIFIED', verification_note=btrim(_note),
         verified_by=auth.uid(), verified_at=now(),
         row_version=r.row_version+1, updated_by=auth.uid()
   WHERE id=_redress_id;

  INSERT INTO public.audit_logs(user_id,action,entity_type,entity_id,new_value)
  VALUES (auth.uid(),'complaint.redress.verified','complaint',r.complaint_id,
          jsonb_build_object('redress_id',_redress_id));
END; $function$

;
