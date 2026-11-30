-- D3-F1: manual "Run detection" delegates to the canonical scorer used on complaint creation.
CREATE OR REPLACE FUNCTION public.detect_complaint_duplicates(_complaint_id uuid DEFAULT NULL::uuid, _window_days integer DEFAULT 30)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_inserted int := 0; r record;
BEGIN
  IF v_uid IS NOT NULL AND NOT (public.has_complaint_perm(v_uid,'triage') OR public.has_complaint_perm(v_uid,'view_all')) THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;
  FOR r IN SELECT id FROM public.complaints
     WHERE created_at >= now() - make_interval(days => _window_days)
       AND (_complaint_id IS NULL OR id = _complaint_id)
     ORDER BY created_at LOOP
    v_inserted := v_inserted + COALESCE(public.generate_complaint_duplicate_candidates(r.id), 0);
  END LOOP;
  RETURN jsonb_build_object('detected', v_inserted, 'ran_at', now());
END; $function$;
