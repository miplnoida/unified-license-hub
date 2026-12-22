-- T11-02-A: questions of a risk factor the pinned calculation settings leave out
-- (not applicable, or not material with EXCLUDE) are Not Applicable for the assessment:
-- not mandatory, not answerable, not scored. Answers already given are kept; scope
-- returns when the underlying fact changes. Nothing is stored: the state is derived.
CREATE OR REPLACE FUNCTION public.supervisory_assessment_factor_excluded_internal(_assessment_id uuid, _dimension_code text)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $function$
  SELECT COALESCE((
    SELECT (e->'by_dimension'->upper(_dimension_code)->>'outcome') IN ('EXCLUDED_NOT_MATERIAL','NOT_APPLICABLE')
      FROM (SELECT public.supervisory_assessment_factor_evaluation_internal(_assessment_id) AS e) s
     WHERE s.e->>'status' = 'GOVERNED'), false);
$function$;
REVOKE ALL ON FUNCTION public.supervisory_assessment_factor_excluded_internal(uuid, text) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.supervisory_assessment_question_plan_state(_assessment_id uuid, _question_id uuid)
 RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $function$
  SELECT CASE WHEN COALESCE(o.to_state, p.plan_state) LIKE 'INCLUDED%'
               AND public.supervisory_assessment_factor_excluded_internal(p.assessment_id, p.dimension_code)
              THEN 'NOT_APPLICABLE' ELSE COALESCE(o.to_state, p.plan_state) END
    FROM public.supervisory_assessment_question_plan p
    LEFT JOIN public.supervisory_assessment_question_plan_override o
      ON o.assessment_id = p.assessment_id AND o.question_id = p.question_id AND o.status = 'APPLIED'
   WHERE p.assessment_id = _assessment_id AND p.question_id = _question_id;
$function$;

CREATE OR REPLACE FUNCTION public.supervisory_assessment_question_gaps_internal(_assessment_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH a AS (SELECT * FROM public.supervisory_assessment WHERE id = _assessment_id),
  q AS (
    SELECT qq.*, d.dimension_code, d.dimension_group, d.label AS dimension_label
      FROM public.supervisory_methodology_question qq
      JOIN public.supervisory_methodology_dimension d ON d.id = qq.methodology_dimension_id
      JOIN a ON a.methodology_id = qq.methodology_id
     WHERE qq.active AND qq.mandatory AND d.active
       AND NOT public.supervisory_assessment_factor_excluded_internal(_assessment_id, d.dimension_code)
       AND (NOT EXISTS (SELECT 1 FROM public.supervisory_assessment_question_plan pp
                         WHERE pp.assessment_id = _assessment_id)
            OR COALESCE(public.supervisory_assessment_question_plan_state(_assessment_id, qq.id),'')
               LIKE 'INCLUDED%')
  ),
  gaps AS (
    SELECT q.dimension_code, q.dimension_group, q.dimension_label, q.question_code,
           q.prompt AS question_text, q.id AS question_id,
           CASE
             WHEN r.id IS NULL THEN 'unanswered'
             WHEN q.requires_observation
                  AND length(btrim(COALESCE(r.observation,''))) < 10
                  AND r.response <> 'NOT_APPLICABLE' THEN 'observation_missing'
             WHEN r.response = 'NOT_APPLICABLE' AND q.na_requires_rationale
                  AND length(btrim(COALESCE(r.observation,''))) < 10 THEN 'na_rationale_missing'
             WHEN q.requires_evidence AND r.response <> 'NOT_APPLICABLE'
                  AND public.supervisory_assessment_question_evidence_count(_assessment_id, q.id)
                      < GREATEST(q.min_evidence_count,1)
                  THEN 'evidence_missing'
             ELSE NULL
           END AS reason
      FROM q
      LEFT JOIN public.supervisory_assessment_question_response r
        ON r.assessment_id = _assessment_id AND r.methodology_question_id = q.id
  )
  SELECT COALESCE(jsonb_agg(to_jsonb(g) ORDER BY g.dimension_group, g.dimension_code, g.question_code), '[]'::jsonb)
    FROM gaps g WHERE g.reason IS NOT NULL;
$function$;

CREATE OR REPLACE FUNCTION public.supervisory_assessment_fact_gaps_internal(_assessment_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _base jsonb; _fc jsonb; _extra jsonb;
BEGIN
  WITH a AS (SELECT * FROM public.supervisory_assessment WHERE id = _assessment_id),
  scoped AS (
    SELECT qq.id AS question_id, qq.question_code
      FROM public.supervisory_methodology_question qq
      JOIN a ON a.methodology_id = qq.methodology_id
      JOIN public.supervisory_methodology_dimension dd ON dd.id = qq.methodology_dimension_id
     WHERE qq.active
       AND NOT public.supervisory_assessment_factor_excluded_internal(_assessment_id, dd.dimension_code)
       AND (NOT EXISTS (SELECT 1 FROM public.supervisory_assessment_question_plan pp
                         WHERE pp.assessment_id = _assessment_id)
            OR COALESCE(public.supervisory_assessment_question_plan_state(_assessment_id, qq.id),'')
               LIKE 'INCLUDED%')
  ),
  required AS (
    SELECT DISTINCT fr.id AS fact_requirement_id, fr.fact_code, fr.label, s.question_code
      FROM public.supervisory_methodology_question_fact qf
      JOIN scoped s ON s.question_id = qf.question_id
      JOIN public.supervisory_methodology_fact_requirement fr ON fr.id = qf.fact_requirement_id
     WHERE COALESCE(qf.is_required, false) AND COALESCE(fr.is_required, false)
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'fact_requirement_id', r.fact_requirement_id, 'fact_code', r.fact_code,
           'label', r.label, 'question_code', r.question_code, 'reason', 'fact_missing')
           ORDER BY r.fact_code), '[]'::jsonb) INTO _base
    FROM required r
   WHERE NOT EXISTS (SELECT 1 FROM public.supervisory_assessment_fact f
                      WHERE f.assessment_id = _assessment_id AND f.fact_code = r.fact_code);

  _fc := public.supervisory_assessment_pinned_component_internal(_assessment_id, 'FACT_CONFIG');
  IF _fc->>'status' <> 'GOVERNED' THEN RETURN _base; END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'fact_requirement_id', fr.id, 'fact_code', fr.fact_code, 'label', fr.label,
           'question_code', NULL, 'reason', 'fact_missing',
           'required_by', format('%s %s', _fc->>'code', _fc->>'component_version'))
           ORDER BY fr.fact_code), '[]'::jsonb) INTO _extra
    FROM jsonb_array_elements(COALESCE(_fc->'content'->'facts','[]'::jsonb)) x
    JOIN public.supervisory_assessment a ON a.id = _assessment_id
    JOIN public.supervisory_methodology_fact_requirement fr
      ON fr.methodology_id = a.methodology_id AND upper(fr.fact_code) = upper(btrim(x->>'fact_code'))
   WHERE COALESCE((x->>'is_required')::boolean, false)
     AND NOT EXISTS (SELECT 1 FROM public.supervisory_assessment_fact f
                      WHERE f.assessment_id = _assessment_id AND f.fact_code = fr.fact_code)
     AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(_base) b WHERE b->>'fact_code' = fr.fact_code);
  RETURN _base || _extra;
END $function$;

CREATE OR REPLACE FUNCTION public.supervisory_assessment_question_plan_summary(_assessment_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH a AS (SELECT * FROM public.supervisory_assessment WHERE id = _assessment_id),
  eff AS (
    SELECT p.*, CASE WHEN COALESCE(o.to_state, p.plan_state) LIKE 'INCLUDED%'
                     AND p.dimension_code = ANY (xf.codes)
                    THEN 'NOT_APPLICABLE' ELSE COALESCE(o.to_state, p.plan_state) END AS effective_state
      FROM public.supervisory_assessment_question_plan p
      CROSS JOIN (SELECT COALESCE(array_agg(DISTINCT pp.dimension_code), '{}') AS codes
                    FROM (SELECT DISTINCT dimension_code FROM public.supervisory_assessment_question_plan
                           WHERE assessment_id = _assessment_id) pp
                   WHERE public.supervisory_assessment_factor_excluded_internal(_assessment_id, pp.dimension_code)) xf
      LEFT JOIN public.supervisory_assessment_question_plan_override o
        ON o.assessment_id = p.assessment_id AND o.question_id = p.question_id AND o.status = 'APPLIED'
     WHERE p.assessment_id = _assessment_id),
  ans AS (
    SELECT e.question_id, r.id AS response_id
      FROM eff e LEFT JOIN public.supervisory_assessment_question_response r
        ON r.assessment_id = _assessment_id AND r.methodology_question_id = e.question_id
     WHERE e.effective_state LIKE 'INCLUDED%')
  SELECT jsonb_build_object(
    'assessment_id', _assessment_id,
    'mode', CASE WHEN NOT EXISTS (SELECT 1 FROM eff) THEN 'LEGACY_UNMATERIALISED'
                 ELSE COALESCE((SELECT max(resolution_mode) FROM eff), 'STRUCTURED') END,
    'legacy_mode', COALESCE((SELECT bool_or(resolution_mode = 'LEGACY_METHODOLOGY_COMPATIBILITY') FROM eff), false),
    'methodology_total', (SELECT count(*) FROM public.supervisory_methodology_question q
                            JOIN public.supervisory_methodology_dimension d ON d.id = q.methodology_dimension_id
                            JOIN a ON a.methodology_id = q.methodology_id
                           WHERE q.active AND d.active),
    'planned_total', (SELECT count(*) FROM eff),
    'included_total', (SELECT count(*) FROM eff WHERE effective_state LIKE 'INCLUDED%'),
    'included_core', (SELECT count(*) FROM eff WHERE effective_state = 'INCLUDED_CORE'),
    'included_conditional', (SELECT count(*) FROM eff WHERE effective_state = 'INCLUDED_CONDITIONAL'),
    'included_enhanced', (SELECT count(*) FROM eff WHERE effective_state = 'INCLUDED_ENHANCED'),
    'not_triggered', (SELECT count(*) FROM eff WHERE effective_state = 'NOT_TRIGGERED'),
    'not_applicable', (SELECT count(*) FROM eff WHERE effective_state = 'NOT_APPLICABLE'),
    'out_of_scope', (SELECT count(*) FROM eff WHERE effective_state = 'OUT_OF_SCOPE'),
    'answered', (SELECT count(*) FROM ans WHERE response_id IS NOT NULL),
    'unanswered_in_scope', (SELECT count(*) FROM ans WHERE response_id IS NULL));
$function$;

CREATE OR REPLACE FUNCTION public.supervisory_assessment_question_plan(_assessment_id uuid, _search text DEFAULT NULL::text, _dimension_id uuid DEFAULT NULL::uuid, _question_class text DEFAULT NULL::text, _plan_state text DEFAULT NULL::text, _limit integer DEFAULT 500, _offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _rows jsonb; _total integer;
BEGIN
  _uid := auth.uid();
  IF _uid IS NULL THEN RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE='42501'; END IF;
  IF NOT public.supervisory_assessment_question_readable(_uid, _assessment_id) THEN
    RAISE EXCEPTION 'not_authorized: this assessment is not within your supervisory scope' USING ERRCODE='42501'; END IF;

  WITH eff AS (
    SELECT p.*, CASE WHEN COALESCE(o.to_state, p.plan_state) LIKE 'INCLUDED%'
                     AND p.dimension_code = ANY (xf.codes)
                    THEN 'NOT_APPLICABLE' ELSE COALESCE(o.to_state, p.plan_state) END AS effective_state, o.reason AS override_reason,
           q.prompt, q.allow_not_applicable, q.na_requires_rationale, q.requires_evidence,
           d.label AS dimension_label, r.response, r.id AS response_id
      FROM public.supervisory_assessment_question_plan p
      CROSS JOIN (SELECT COALESCE(array_agg(DISTINCT pp.dimension_code), '{}') AS codes
                    FROM (SELECT DISTINCT dimension_code FROM public.supervisory_assessment_question_plan
                           WHERE assessment_id = _assessment_id) pp
                   WHERE public.supervisory_assessment_factor_excluded_internal(_assessment_id, pp.dimension_code)) xf
      JOIN public.supervisory_methodology_question q ON q.id = p.question_id
      LEFT JOIN public.supervisory_methodology_dimension d ON d.id = p.dimension_id
      LEFT JOIN public.supervisory_assessment_question_plan_override o
        ON o.assessment_id = p.assessment_id AND o.question_id = p.question_id AND o.status = 'APPLIED'
      LEFT JOIN public.supervisory_assessment_question_response r
        ON r.assessment_id = p.assessment_id AND r.methodology_question_id = p.question_id
     WHERE p.assessment_id = _assessment_id
       AND (_dimension_id IS NULL OR p.dimension_id = _dimension_id)
       AND (_question_class IS NULL OR COALESCE(p.question_class,'CORE') = upper(_question_class))
       AND (_plan_state IS NULL OR CASE WHEN COALESCE(o.to_state, p.plan_state) LIKE 'INCLUDED%'
                     AND p.dimension_code = ANY (xf.codes)
                    THEN 'NOT_APPLICABLE' ELSE COALESCE(o.to_state, p.plan_state) END = upper(_plan_state))
       AND (_search IS NULL OR btrim(_search) = ''
            OR p.question_code ILIKE '%'||_search||'%' OR q.prompt ILIKE '%'||_search||'%'))
  SELECT count(*)::int,
         COALESCE(jsonb_agg(jsonb_build_object(
           'question_id', e.question_id, 'question_code', e.question_code, 'prompt', e.prompt,
           'dimension_id', e.dimension_id, 'dimension_code', e.dimension_code, 'dimension_label', e.dimension_label,
           'question_class', COALESCE(e.question_class,'CORE'),
           'plan_state', e.plan_state, 'effective_state', e.effective_state,
           'overridden', (e.override_reason IS NOT NULL), 'override_reason', e.override_reason,
           'reason_code', CASE WHEN e.effective_state = 'NOT_APPLICABLE' THEN 'RISK_FACTOR_EXCLUDED' ELSE e.reason_code END,
           'reason_text', CASE WHEN e.effective_state = 'NOT_APPLICABLE'
                               THEN 'Not applicable: the calculation settings in force leave this risk factor out for this institution. Any answer already given is kept and is not scored.'
                               ELSE e.reason_text END,
           'rule_summary', (SELECT rr.rule_summary FROM public.supervisory_methodology_question_rule rr WHERE rr.id = e.rule_id),
           'included', (e.effective_state LIKE 'INCLUDED%'),
           'allow_not_applicable', e.allow_not_applicable,
           'na_requires_rationale', e.na_requires_rationale,
           'requires_evidence', e.requires_evidence,
           'response', e.response,
           'response_status', CASE WHEN e.response_id IS NOT NULL THEN 'ANSWERED'
                                   WHEN e.effective_state LIKE 'INCLUDED%' THEN 'UNANSWERED' ELSE 'NOT_REQUIRED' END,
           'evaluated_inputs', e.evaluated_inputs
         ) ORDER BY e.dimension_code, e.question_code), '[]'::jsonb)
    INTO _total, _rows
    FROM (SELECT * FROM eff ORDER BY dimension_code, question_code
           LIMIT GREATEST(COALESCE(_limit,500),1) OFFSET GREATEST(COALESCE(_offset,0),0)) e;

  RETURN jsonb_build_object(
    'summary', public.supervisory_assessment_question_plan_summary(_assessment_id),
    'rows', _rows,
    'row_count', _total,
    'legacy_mode', COALESCE((SELECT bool_or(resolution_mode='LEGACY_METHODOLOGY_COMPATIBILITY')
                               FROM public.supervisory_assessment_question_plan
                              WHERE assessment_id = _assessment_id), false),
    'validation', jsonb_build_object('findings','[]'::jsonb),
    'note', 'Question scope is resolved by the server from the exact methodology version and assessment programme bound to this assessment.');
END $function$;

