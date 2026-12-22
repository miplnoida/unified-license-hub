CREATE OR REPLACE FUNCTION public.get_complaint(_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_row jsonb;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  SELECT to_jsonb(c.*) || jsonb_build_object(
           'sla_status', public.complaint_sla_status(c.created_at,c.sla_due_at,c.sla_days,c.resolved_at))
    INTO v_row
    FROM public.complaints c
   WHERE c.id = _id
     AND (public.has_complaint_perm(v_uid,'view_all') OR public.has_complaint_perm(v_uid,'triage')
          OR c.complainant_id = v_uid);
  IF v_row IS NULL THEN RAISE EXCEPTION 'Complaint not found or access denied' USING ERRCODE = 'P0002'; END IF;
  RETURN v_row;
END; $function$

;
