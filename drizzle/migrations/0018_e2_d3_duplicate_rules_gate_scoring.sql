CREATE OR REPLACE FUNCTION public.generate_complaint_duplicate_candidates(_complaint_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  cfg RECORD;
  src RECORD;
  cand RECORD;
  score numeric;
  s_subj numeric;
  s_desc numeric;
  matched jsonb;
  created_count integer := 0;
  lo uuid;
  hi uuid;
  -- D3: a disabled duplicate rule drops its mapped scoring component; a rule
  -- with no row keeps its component (previous behaviour). Weights unchanged.
  on_email boolean := COALESCE((SELECT enabled FROM public.complaint_duplicate_rules WHERE code = 'exact_email' LIMIT 1), true);
  on_licensee boolean := COALESCE((SELECT enabled FROM public.complaint_duplicate_rules WHERE code = 'same_institution_product' LIMIT 1), true);
  on_desc boolean := COALESCE((SELECT enabled FROM public.complaint_duplicate_rules WHERE code = 'keyword_overlap' LIMIT 1), true);
BEGIN
  SELECT * INTO cfg FROM public.complaint_duplicate_scoring_config
    WHERE active = true ORDER BY updated_at DESC LIMIT 1;
  IF NOT FOUND THEN RETURN 0; END IF;

  SELECT id, regulator_id, licensee_id, email, subject, description, created_at
    INTO src FROM public.complaints WHERE id = _complaint_id;
  IF NOT FOUND THEN RETURN 0; END IF;

  FOR cand IN
    SELECT id, licensee_id, email, subject, description
    FROM public.complaints c
    WHERE c.id <> src.id
      AND c.regulator_id IS NOT DISTINCT FROM src.regulator_id
      AND c.created_at >= src.created_at - (cfg.time_window_days || ' days')::interval
      AND c.created_at <= src.created_at + (cfg.time_window_days || ' days')::interval
  LOOP
    score := 0;
    matched := '[]'::jsonb;

    IF on_email AND src.email IS NOT NULL AND cand.email IS NOT NULL
       AND lower(src.email) = lower(cand.email) THEN
      score := score + cfg.weight_email;
      matched := matched || jsonb_build_object('field','email','strength','exact');
    END IF;

    IF on_licensee AND src.licensee_id IS NOT NULL AND cand.licensee_id IS NOT NULL
       AND src.licensee_id = cand.licensee_id THEN
      score := score + cfg.weight_licensee;
      matched := matched || jsonb_build_object('field','licensee','strength','exact');
    END IF;

    IF src.subject IS NOT NULL AND cand.subject IS NOT NULL THEN
      s_subj := similarity(src.subject, cand.subject);
      IF s_subj >= 0.4 THEN
        score := score + (cfg.weight_subject_trgm * s_subj);
        matched := matched || jsonb_build_object('field','subject','strength','fuzzy','similarity',round(s_subj,2));
      END IF;
    END IF;

    IF on_desc AND src.description IS NOT NULL AND cand.description IS NOT NULL
       AND length(src.description) > 20 AND length(cand.description) > 20 THEN
      s_desc := similarity(src.description, cand.description);
      IF s_desc >= 0.3 THEN
        score := score + (cfg.weight_description_trgm * s_desc);
        matched := matched || jsonb_build_object('field','description','strength','fuzzy','similarity',round(s_desc,2));
      END IF;
    END IF;

    IF score < cfg.min_score THEN CONTINUE; END IF;

    lo := LEAST(src.id, cand.id);
    hi := GREATEST(src.id, cand.id);

    IF EXISTS (
      SELECT 1 FROM public.complaint_duplicate_pairs
      WHERE LEAST(primary_complaint_id, candidate_complaint_id) = lo
        AND GREATEST(primary_complaint_id, candidate_complaint_id) = hi
    ) THEN
      CONTINUE;
    END IF;

    INSERT INTO public.complaint_duplicate_pairs(
      primary_complaint_id, candidate_complaint_id,
      similarity_score, matched, recommendation, status, detected_at
    ) VALUES (
      lo, hi,
      LEAST(100, round(score))::integer,
      matched,
      CASE WHEN score >= 80 THEN 'merge' WHEN score >= 60 THEN 'link' ELSE 'review' END,
      'pending', now()
    )
    ON CONFLICT DO NOTHING;

    created_count := created_count + 1;
  END LOOP;

  RETURN created_count;
END;
$function$;