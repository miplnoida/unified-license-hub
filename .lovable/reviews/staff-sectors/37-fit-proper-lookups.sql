-- Personal details of people under a Fit & Proper check are returned only to those who may read that person's record. The
-- duplicate search, the comparison with an earlier case and the regulator positions checked the regulator only, or nothing.

CREATE OR REPLACE FUNCTION public.fp_find_duplicate_candidates(_full_name text, _date_of_birth date DEFAULT NULL::date, _national_id text DEFAULT NULL::text, _limit integer DEFAULT 10)
 RETURNS TABLE(id uuid, full_name text, date_of_birth date, national_id text, status text, name_similarity numeric, dob_match boolean, id_match boolean, match_score numeric, match_reason text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT i.id, i.full_name, i.date_of_birth, i.national_id, i.status,
         round(similarity(lower(coalesce(i.full_name,'')), lower(coalesce(_full_name,'')))::numeric, 3) AS name_similarity,
         (_date_of_birth IS NOT NULL AND i.date_of_birth = _date_of_birth) AS dob_match,
         (_national_id IS NOT NULL AND nullif(trim(_national_id),'') IS NOT NULL
            AND lower(trim(i.national_id)) = lower(trim(_national_id))) AS id_match,
         round((
           0.6 * similarity(lower(coalesce(i.full_name,'')), lower(coalesce(_full_name,'')))::numeric
           + CASE WHEN _date_of_birth IS NOT NULL AND i.date_of_birth = _date_of_birth THEN 0.25 ELSE 0 END
           + CASE WHEN _national_id IS NOT NULL AND nullif(trim(_national_id),'') IS NOT NULL
                    AND lower(trim(i.national_id)) = lower(trim(_national_id)) THEN 0.15 ELSE 0 END
         )::numeric, 3) AS match_score,
         concat_ws(' + ',
           CASE WHEN similarity(lower(coalesce(i.full_name,'')), lower(coalesce(_full_name,''))) >= 0.35
                THEN 'similar name' END,
           CASE WHEN _date_of_birth IS NOT NULL AND i.date_of_birth = _date_of_birth THEN 'same date of birth' END,
           CASE WHEN _national_id IS NOT NULL AND nullif(trim(_national_id),'') IS NOT NULL
                     AND lower(trim(i.national_id)) = lower(trim(_national_id)) THEN 'same identifier' END
         ) AS match_reason
  FROM public.fp_individuals i
  WHERE public.fp_staff_covers_individual(auth.uid(), i.id)
    AND public.can_read_fp_individual(auth.uid(), i.id)
    AND (
      similarity(lower(coalesce(i.full_name,'')), lower(coalesce(_full_name,''))) >= 0.35
      OR (_date_of_birth IS NOT NULL AND i.date_of_birth = _date_of_birth)
      OR (_national_id IS NOT NULL AND nullif(trim(_national_id),'') IS NOT NULL
          AND lower(trim(i.national_id)) = lower(trim(_national_id)))
    )
  ORDER BY match_score DESC, i.full_name
  LIMIT greatest(coalesce(_limit,10), 1);
$function$;

CREATE OR REPLACE FUNCTION public.fp_assessment_comparison(_assessment_id uuid)
 RETURNS TABLE(check_type text, title text, change_class text, current_severity text, prior_severity text, current_finding_id uuid, prior_finding_id uuid, prior_assessment_id uuid)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_individual uuid;
  v_created timestamptz;
  v_prior uuid;
BEGIN
  SELECT a.individual_id, a.created_at INTO v_individual, v_created
  FROM public.fp_assessments a
  WHERE a.id = _assessment_id
    AND public.fp_staff_covers_assessment(auth.uid(), a.id)
    AND public.can_read_fp_individual(auth.uid(), a.individual_id);
  IF v_individual IS NULL THEN
    RETURN;
  END IF;

  SELECT a.id INTO v_prior
  FROM public.fp_assessments a
  WHERE a.individual_id = v_individual
    AND a.id <> _assessment_id
    AND a.created_at < v_created
  ORDER BY a.created_at DESC
  LIMIT 1;

  RETURN QUERY
  WITH sev AS (
    SELECT * FROM (VALUES ('high',3),('medium',2),('low',1),('none',0)) s(name, rank)
  ),
  cur AS (
    SELECT f.id, coalesce(f.check_type,'other') AS check_type, coalesce(f.title,'(untitled)') AS title,
           coalesce(f.severity,'none') AS severity
    FROM public.fp_findings f WHERE f.assessment_id = _assessment_id
  ),
  pri AS (
    SELECT f.id, coalesce(f.check_type,'other') AS check_type, coalesce(f.title,'(untitled)') AS title,
           coalesce(f.severity,'none') AS severity
    FROM public.fp_findings f WHERE v_prior IS NOT NULL AND f.assessment_id = v_prior
  )
  SELECT coalesce(c.check_type, p.check_type),
         coalesce(c.title, p.title),
         CASE
           WHEN p.id IS NULL THEN 'new'
           WHEN c.id IS NULL THEN 'resolved'
           WHEN (SELECT rank FROM sev WHERE name = c.severity) >
                (SELECT rank FROM sev WHERE name = p.severity) THEN 'worsened'
           WHEN c.severity IS DISTINCT FROM p.severity THEN 'changed'
           ELSE 'unchanged'
         END,
         c.severity, p.severity, c.id, p.id, v_prior
  FROM cur c
  FULL OUTER JOIN pri p ON p.check_type = c.check_type AND p.title = c.title
  ORDER BY 1, 2;
END;
$function$;

CREATE OR REPLACE FUNCTION public.fp_regulator_positions(_individual_id uuid)
 RETURNS TABLE(regulator_id uuid, regulator_name text, determination_id uuid, outcome text, rationale text, determined_by uuid, determined_at timestamp with time zone, effective_from date, condition_count integer, coordination_state text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_distinct integer;
  v_regulators integer;
  v_pending boolean;
  v_state text;
BEGIN
  IF auth.uid() IS NOT NULL AND NOT (public.can_read_fp_individual(auth.uid(), _individual_id) AND public.fp_row_in_scope(NULL::uuid, _individual_id)) THEN
    RAISE EXCEPTION 'You may not read this person''s Fit & Proper record' USING ERRCODE='42501';
  END IF;
  CREATE TEMP TABLE _fp_pos ON COMMIT DROP AS
  SELECT d.regulator_id, d.id AS determination_id, d.outcome, d.rationale,
         d.determined_by, d.determined_at, d.effective_from
  FROM public.fp_determinations d
  WHERE d.individual_id = _individual_id AND d.is_current;

  SELECT count(DISTINCT p.outcome), count(DISTINCT p.regulator_id) INTO v_distinct, v_regulators FROM _fp_pos p;

  SELECT EXISTS (
    SELECT 1 FROM public.coordination_cases c
    WHERE c.subject_type = 'fp_individual' AND c.subject_id = _individual_id
      AND c.status <> 'closed'
  ) INTO v_pending;

  IF v_regulators <= 1 THEN
    v_state := 'SINGLE_REGULATOR';
  ELSIF v_distinct > 1 THEN
    v_state := CASE WHEN v_pending THEN 'COORDINATION_PENDING' ELSE 'DISAGREEMENT' END;
  ELSE
    v_state := 'ALIGNED';
  END IF;

  RETURN QUERY
  SELECT p.regulator_id,
         r.name::text,
         p.determination_id, p.outcome, p.rationale, p.determined_by,
         p.determined_at, p.effective_from,
         (SELECT count(*)::int FROM public.fp_conditions fc WHERE fc.determination_id = p.determination_id),
         v_state
  FROM _fp_pos p
  LEFT JOIN public.regulators r ON r.id = p.regulator_id
  WHERE public.fp_regulator_visible(p.regulator_id)
  ORDER BY p.determined_at DESC NULLS LAST;
END;
$function$;