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
     AND (c.complainant_id = v_uid
          OR ((public.has_complaint_perm(v_uid,'view_all') OR public.has_complaint_perm(v_uid,'triage'))
              -- same regulator narrowing as the complaint list: a portfolio-limited officer opens only their regulators' complaints
              AND (public.is_super_admin(v_uid)
                   OR (c.internal_created_by IS NOT NULL AND c.internal_created_by = v_uid)
                   OR public.complaint_read_within_portfolio(v_uid, c.regulator_id, c.licensee_id))));
  IF v_row IS NULL THEN RAISE EXCEPTION 'Complaint not found or access denied' USING ERRCODE = 'P0002'; END IF;
  RETURN v_row;
END; $function$

;
