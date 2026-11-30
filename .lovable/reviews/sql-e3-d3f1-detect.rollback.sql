-- Restores the previous fixed-weight implementation (verbatim, captured 2026-11-30 12:1x UTC).
CREATE OR REPLACE FUNCTION public.detect_complaint_duplicates(_complaint_id uuid DEFAULT NULL::uuid, _window_days integer DEFAULT 30)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_inserted int := 0; v_score int; v_matched jsonb;
  c1 public.complaints%ROWTYPE; c2 public.complaints%ROWTYPE;
BEGIN
  IF v_uid IS NOT NULL AND NOT (public.has_complaint_perm(v_uid,'triage') OR public.has_complaint_perm(v_uid,'view_all')) THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;
  FOR c1 IN SELECT * FROM public.complaints
     WHERE created_at >= now() - make_interval(days => _window_days)
       AND (_complaint_id IS NULL OR id = _complaint_id) LOOP
    FOR c2 IN SELECT * FROM public.complaints
       WHERE id <> c1.id
         AND created_at >= c1.created_at - make_interval(days => _window_days)
         AND created_at <= c1.created_at + make_interval(days => _window_days) LOOP
      v_score := 0; v_matched := '[]'::jsonb;
      IF c1.email IS NOT NULL AND LOWER(c1.email) = LOWER(COALESCE(c2.email,'')) THEN
        v_score := v_score + 40;
        v_matched := v_matched || jsonb_build_object('field','Email','detail','Exact match','strength','exact');
      END IF;
      IF c1.complainant_id IS NOT NULL AND c1.complainant_id = c2.complainant_id THEN
        v_score := v_score + 30;
        v_matched := v_matched || jsonb_build_object('field','Complainant','detail','Same account','strength','exact');
      END IF;
      IF c1.licensee_id IS NOT NULL AND c1.licensee_id = c2.licensee_id THEN
        v_score := v_score + 15;
        v_matched := v_matched || jsonb_build_object('field','Institution','detail','Exact match','strength','exact');
      END IF;
      IF c1.product_id IS NOT NULL AND c1.product_id = c2.product_id THEN
        v_score := v_score + 10;
        v_matched := v_matched || jsonb_build_object('field','Product','detail','Exact match','strength','exact');
      END IF;
      IF c1.complaint_type_id IS NOT NULL AND c1.complaint_type_id = c2.complaint_type_id THEN
        v_score := v_score + 5;
        v_matched := v_matched || jsonb_build_object('field','Issue','detail','Same complaint type','strength','partial');
      END IF;
      IF v_score >= 50 THEN
        INSERT INTO public.complaint_duplicate_pairs (primary_complaint_id, candidate_complaint_id, similarity_score, matched, recommendation, status)
        VALUES (c1.id, c2.id, LEAST(v_score,100), v_matched,
                CASE WHEN v_score >= 80 THEN 'merge' ELSE 'link' END, 'pending')
        ON CONFLICT (primary_complaint_id, candidate_complaint_id) DO NOTHING;
        IF FOUND THEN v_inserted := v_inserted + 1; END IF;
      END IF;
    END LOOP;
  END LOOP;
  RETURN jsonb_build_object('detected', v_inserted, 'ran_at', now());
END; $function$;
