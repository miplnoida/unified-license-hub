-- T11-03-A: every AML/CFT structured fact carries auditable provenance.
-- Source-bound facts need a valid source reference, a source version and a governed
-- evidence record of the same assessment; manual facts only where the approved
-- configuration lists manual entry, with the officer's reason.
ALTER TABLE public.supervisory_assessment_fact
  ADD COLUMN IF NOT EXISTS source_version text,
  ADD COLUMN IF NOT EXISTS evidence_id uuid REFERENCES public.supervisory_assessment_evidence_basis(id);
CREATE INDEX IF NOT EXISTS supervisory_assessment_fact_evidence_idx ON public.supervisory_assessment_fact (evidence_id);

CREATE OR REPLACE FUNCTION public.supervisory_assessment_fact_set(_assessment_id uuid, _payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _a public.supervisory_assessment;
        _fr public.supervisory_methodology_fact_requirement;
        _typed jsonb; _src text; _auto boolean; _id uuid; _num numeric; _den numeric;
        _existing public.supervisory_assessment_fact; _sysval jsonb; _gov jsonb;
        _ref text; _ver text; _evid uuid; _manual boolean; _bound text; _ev public.supervisory_assessment_evidence_basis;
BEGIN
  _uid := public.supervisory_assessment_execution_require_edit(_assessment_id);
  SELECT * INTO _a FROM public.supervisory_assessment WHERE id = _assessment_id;

  IF NULLIF(_payload->>'fact_requirement_id','') IS NOT NULL THEN
    SELECT * INTO _fr FROM public.supervisory_methodology_fact_requirement
     WHERE id = (_payload->>'fact_requirement_id')::uuid;
  ELSIF NULLIF(_payload->>'fact_code','') IS NOT NULL AND _a.methodology_id IS NOT NULL THEN
    SELECT * INTO _fr FROM public.supervisory_methodology_fact_requirement
     WHERE methodology_id = _a.methodology_id AND fact_code = _payload->>'fact_code';
  END IF;
  IF _fr.id IS NULL THEN
    RAISE EXCEPTION 'validation_required: the fact is not defined by the methodology version attached to this assessment'
      USING ERRCODE = '22023';
  END IF;
  IF _a.methodology_id IS NOT NULL AND _fr.methodology_id <> _a.methodology_id THEN
    RAISE EXCEPTION 'validation_required: the fact requirement belongs to a different methodology version'
      USING ERRCODE = '22023';
  END IF;

  _typed := public.supervisory_assessment_fact_typed_value(_fr.data_type, _payload);

  _num := NULLIF(_payload->>'numerator','')::numeric;
  _den := NULLIF(_payload->>'denominator','')::numeric;
  IF (_fr.numerator_basis IS NOT NULL OR _fr.denominator_basis IS NOT NULL)
     AND (_num IS NULL OR _den IS NULL) THEN
    RAISE EXCEPTION 'validation_required: this fact requires a numerator and a denominator, not a bare ratio'
      USING ERRCODE = '22023';
  END IF;
  IF _den IS NOT NULL AND _den = 0 THEN
    RAISE EXCEPTION 'validation_required: a denominator of zero cannot support a ratio' USING ERRCODE = '22023';
  END IF;

  _src := upper(btrim(COALESCE(_payload->>'source_type','')));
  IF _src = '' THEN
    RAISE EXCEPTION 'validation_required: state where this value came from' USING ERRCODE = '22023';
  END IF;
  IF _fr.source_type_expectation IS NOT NULL AND array_length(_fr.source_type_expectation,1) > 0
     AND NOT (_src = ANY (_fr.source_type_expectation)) THEN
    RAISE EXCEPTION 'validation_required: % is not an accepted source for %', _src, _fr.fact_code
      USING ERRCODE = '22023';
  END IF;

  -- AML-CLOSE-02: pinned sector overlay / fact configuration / source binding
  _gov := public.supervisory_assessment_fact_governance_internal(_assessment_id, _fr.fact_code, _fr.data_type, _src);

  _auto := COALESCE((_payload->>'auto_prefilled')::boolean, false);
  IF _auto AND NOT COALESCE(_fr.auto_prefill_allowed, false) THEN
    RAISE EXCEPTION 'validation_required: the methodology does not permit auto-prefill for %', _fr.fact_code
      USING ERRCODE = '22023';
  END IF;

  -- T11-03-A provenance
  _ref := NULLIF(btrim(COALESCE(_payload->>'source_reference','')),'');
  _ver := NULLIF(btrim(COALESCE(_payload->>'source_version','')),'');
  _manual := _src IN ('MANUAL','OFFICER_ENTERED');
  BEGIN
    _evid := NULLIF(btrim(COALESCE(_payload->>'evidence_id','')),'')::uuid;
  EXCEPTION WHEN invalid_text_representation THEN
    RAISE EXCEPTION 'evidence_invalid: the supporting evidence reference is not a governed evidence record' USING ERRCODE = '22023';
  END;
  IF _a.domain_code = 'AML_CFT' AND NOT _auto THEN
    IF _manual THEN
      IF NOT (COALESCE(_src = ANY (_fr.source_type_expectation), false)
              OR upper(COALESCE(_gov->'source_binding'->>'source_kind','')) = _src) THEN
        RAISE EXCEPTION 'manual_entry_not_permitted: the approved configuration does not allow % to be entered manually', _fr.fact_code
          USING ERRCODE = '22023';
      END IF;
      IF length(btrim(COALESCE(_payload->>'note',''))) < 10 THEN
        RAISE EXCEPTION 'manual_reason_required: a manually entered fact needs a reason of at least 10 characters' USING ERRCODE = '22023';
      END IF;
    ELSE
      IF _ref IS NULL THEN
        RAISE EXCEPTION 'source_reference_required: % must cite the source record its value was taken from', _fr.fact_code USING ERRCODE = '22023';
      END IF;
      _bound := NULLIF(btrim(COALESCE(_gov->'source_binding'->>'source_reference','')),'');
      IF _bound IS NOT NULL AND position(lower(_bound) in lower(_ref)) <> 1 THEN
        RAISE EXCEPTION 'source_reference_invalid: the approved source settings accept only "%" as the source of %', _bound, _fr.fact_code
          USING ERRCODE = '22023';
      END IF;
      IF _ver IS NULL THEN
        RAISE EXCEPTION 'source_version_required: state which version or period of the source the value was taken from' USING ERRCODE = '22023';
      END IF;
      IF _evid IS NULL THEN
        RAISE EXCEPTION 'evidence_required: a source-bound fact must be supported by evidence recorded on this assessment' USING ERRCODE = '22023';
      END IF;
    END IF;
  END IF;
  IF _evid IS NOT NULL THEN
    SELECT * INTO _ev FROM public.supervisory_assessment_evidence_basis WHERE id = _evid;
    IF _ev.id IS NULL THEN
      RAISE EXCEPTION 'evidence_invalid: the supporting evidence is not a governed evidence record' USING ERRCODE = '22023';
    END IF;
    IF _ev.entity_id IS DISTINCT FROM _a.entity_id THEN
      RAISE EXCEPTION 'evidence_not_permitted: that evidence belongs to another institution and cannot support this fact' USING ERRCODE = '42501';
    END IF;
    IF _ev.assessment_id <> _assessment_id THEN
      RAISE EXCEPTION 'evidence_invalid: the supporting evidence must be recorded on this assessment' USING ERRCODE = '22023';
    END IF;
  END IF;

  SELECT * INTO _existing FROM public.supervisory_assessment_fact
   WHERE assessment_id = _assessment_id AND fact_code = _fr.fact_code;

  _sysval := CASE WHEN _auto THEN jsonb_build_object(
      'value', _payload->>'value', 'numerator', _num, 'denominator', _den,
      'source_type', _src, 'source_reference', _payload->>'source_reference',
      'as_of_date', _payload->>'as_of_date',
      'extraction_timestamp', COALESCE(NULLIF(_payload->>'extraction_timestamp','')::timestamptz, now()))
    ELSE _existing.system_value END;

  INSERT INTO public.supervisory_assessment_fact(
    assessment_id, entity_id, methodology_id, fact_requirement_id, fact_code, data_type, unit,
    value_numeric, value_text, value_date, value_boolean, numerator, denominator,
    period_start, period_end, as_of_date, source_type, source_reference, source_object_type,
    source_object_id, source_timestamp, extraction_timestamp, auto_prefilled, system_value,
    provenance, note, recorded_by, source_version, evidence_id)
  VALUES (_assessment_id, _a.entity_id, _fr.methodology_id, _fr.id, _fr.fact_code, _fr.data_type,
    COALESCE(NULLIF(_payload->>'unit',''), _fr.unit),
    (_typed->>'value_numeric')::numeric, _typed->>'value_text',
    (_typed->>'value_date')::date, (_typed->>'value_boolean')::boolean, _num, _den,
    NULLIF(_payload->>'period_start','')::date, NULLIF(_payload->>'period_end','')::date,
    NULLIF(_payload->>'as_of_date','')::date, _src,
    NULLIF(btrim(COALESCE(_payload->>'source_reference','')),''),
    NULLIF(_payload->>'source_object_type',''), NULLIF(_payload->>'source_object_id','')::uuid,
    NULLIF(_payload->>'source_timestamp','')::timestamptz,
    COALESCE(NULLIF(_payload->>'extraction_timestamp','')::timestamptz, CASE WHEN _auto THEN now() END),
    _auto, _sysval,
    jsonb_build_object('recorded_by', _uid, 'recorded_at', now(), 'basis',
      CASE WHEN _auto THEN 'AUTO_PREFILL' WHEN _manual THEN 'OFFICER_MANUAL' ELSE 'OFFICER_RECORDED' END,
      'manual_reason', CASE WHEN _manual THEN NULLIF(btrim(COALESCE(_payload->>'note','')),'') END,
      'source_version', _ver, 'evidence_id', _evid, 'governance', _gov),
    NULLIF(btrim(COALESCE(_payload->>'note','')),''), _uid, _ver, _evid)
  ON CONFLICT (assessment_id, fact_code) DO UPDATE
    SET fact_requirement_id = EXCLUDED.fact_requirement_id,
        data_type = EXCLUDED.data_type, unit = EXCLUDED.unit,
        value_numeric = EXCLUDED.value_numeric, value_text = EXCLUDED.value_text,
        value_date = EXCLUDED.value_date, value_boolean = EXCLUDED.value_boolean,
        numerator = EXCLUDED.numerator, denominator = EXCLUDED.denominator,
        period_start = EXCLUDED.period_start, period_end = EXCLUDED.period_end,
        as_of_date = EXCLUDED.as_of_date, source_type = EXCLUDED.source_type,
        source_reference = EXCLUDED.source_reference,
        source_object_type = EXCLUDED.source_object_type,
        source_object_id = EXCLUDED.source_object_id,
        source_timestamp = EXCLUDED.source_timestamp,
        extraction_timestamp = EXCLUDED.extraction_timestamp,
        auto_prefilled = EXCLUDED.auto_prefilled,
        system_value = EXCLUDED.system_value,
        provenance = EXCLUDED.provenance, note = EXCLUDED.note,
        source_version = EXCLUDED.source_version, evidence_id = EXCLUDED.evidence_id,
        recorded_by = EXCLUDED.recorded_by, updated_at = now()
  RETURNING id INTO _id;

  INSERT INTO public.supervisory_assessment_event(assessment_id, event_type, rationale, detail, actor_id)
  VALUES (_assessment_id, CASE WHEN _auto THEN 'FACT_AUTO_PREFILLED' ELSE 'FACT_RECORDED' END,
    format('%s recorded', _fr.fact_code),
    jsonb_build_object('fact_id', _id, 'fact_code', _fr.fact_code, 'source_type', _src,
      'source_reference', _ref, 'source_version', _ver, 'evidence_id', _evid,
      'auto_prefilled', _auto, 'governance', _gov), _uid);

  RETURN jsonb_build_object('fact_id', _id, 'fact_code', _fr.fact_code,
    'auto_prefilled', _auto, 'response_recorded', false, 'governance', _gov);
END $function$;

CREATE OR REPLACE FUNCTION public.supervisory_assessment_fact_register(_assessment_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _out jsonb; _a public.supervisory_assessment;
BEGIN
  IF auth.uid() IS NULL OR NOT public.supervisory_assessment_question_readable(auth.uid(), _assessment_id) THEN
    RAISE EXCEPTION 'not_authorized: assessment outside your supervisory authority' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO _a FROM public.supervisory_assessment WHERE id = _assessment_id;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'fact_requirement_id', fr.id, 'fact_code', fr.fact_code, 'label', fr.label,
    'description', fr.description, 'data_type', fr.data_type, 'unit', COALESCE(f.unit, fr.unit),
    'is_required', COALESCE(fr.is_required,false),
    'auto_prefill_allowed', COALESCE(fr.auto_prefill_allowed,false),
    'officer_edit_allowed', COALESCE(fr.officer_edit_allowed,true),
    'numerator_basis', fr.numerator_basis, 'denominator_basis', fr.denominator_basis,
    'source_type_expectation', COALESCE(to_jsonb(fr.source_type_expectation),'null'::jsonb),
    'definition_status', fr.definition_status,
    'fact_id', f.id, 'recorded', f.id IS NOT NULL,
    'value', COALESCE(f.value_numeric::text, f.value_text, f.value_date::text, f.value_boolean::text),
    'value_numeric', f.value_numeric, 'value_text', f.value_text,
    'value_date', f.value_date, 'value_boolean', f.value_boolean,
    'numerator', f.numerator, 'denominator', f.denominator,
    'period_start', f.period_start, 'period_end', f.period_end, 'as_of_date', f.as_of_date,
    'source_type', f.source_type, 'source_reference', f.source_reference,
    'extraction_timestamp', f.extraction_timestamp, 'auto_prefilled', f.auto_prefilled,
    'system_value', f.system_value, 'officer_overridden', f.officer_overridden,
    'override_reason', f.override_reason, 'overridden_at', f.overridden_at,
    'note', f.note, 'updated_at', f.updated_at,
    'source_version', f.source_version, 'evidence_id', f.evidence_id,
    'evidence_title', (SELECT COALESCE(b.title, b.source_reference) FROM public.supervisory_assessment_evidence_basis b WHERE b.id = f.evidence_id),
    'recorded_by', f.recorded_by,
    'recorded_by_name', (SELECT p.full_name FROM public.profiles p WHERE p.id = f.recorded_by),
    'provenance_basis', f.provenance->>'basis'
  ) ORDER BY fr.fact_code), '[]'::jsonb) INTO _out
    FROM public.supervisory_methodology_fact_requirement fr
    LEFT JOIN public.supervisory_assessment_fact f
      ON f.assessment_id = _assessment_id AND f.fact_code = fr.fact_code
   WHERE fr.methodology_id = _a.methodology_id;

  RETURN _out;
END $function$;

CREATE OR REPLACE FUNCTION public.supervisory_assessment_readiness_internal(_assessment_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _a public.supervisory_assessment; _gaps jsonb; _facts jsonb;
        _plan_rows int; _checks jsonb := '[]'::jsonb; _blocking int := 0;
        _unanswered jsonb; _obs jsonb; _ev jsonb; _dim_total int; _dim_done int;
        _dq int; _ovr int; _pol jsonb; _pol_items jsonb; _pol_blocking int; _fac jsonb;
BEGIN
  SELECT * INTO _a FROM public.supervisory_assessment WHERE id = _assessment_id;
  IF _a.id IS NULL THEN RAISE EXCEPTION 'not_found: assessment' USING ERRCODE = '22023'; END IF;

  _gaps := public.supervisory_assessment_question_gaps_internal(_assessment_id);
  _facts := public.supervisory_assessment_fact_gaps_internal(_assessment_id);
  SELECT count(*) INTO _plan_rows FROM public.supervisory_assessment_question_plan
   WHERE assessment_id = _assessment_id;

  SELECT COALESCE(jsonb_agg(g), '[]'::jsonb) INTO _unanswered
    FROM jsonb_array_elements(_gaps) g WHERE g->>'reason' = 'unanswered';
  SELECT COALESCE(jsonb_agg(g), '[]'::jsonb) INTO _obs
    FROM jsonb_array_elements(_gaps) g WHERE g->>'reason' IN ('observation_missing','na_rationale_missing');
  SELECT COALESCE(jsonb_agg(g), '[]'::jsonb) INTO _ev
    FROM jsonb_array_elements(_gaps) g WHERE g->>'reason' = 'evidence_missing';

  SELECT count(*), count(*) FILTER (WHERE residual_rating IS NOT NULL OR score IS NOT NULL)
    INTO _dim_total, _dim_done
    FROM public.supervisory_assessment_dimension
   WHERE assessment_id = _assessment_id AND COALESCE(is_applicable, true);

  SELECT count(*) FILTER (WHERE CASE
           WHEN _a.domain_code = 'AML_CFT' AND NOT auto_prefilled AND source_type IN ('MANUAL','OFFICER_ENTERED')
             THEN length(btrim(COALESCE(note,''))) < 10
           WHEN _a.domain_code = 'AML_CFT' AND NOT auto_prefilled
             THEN source_reference IS NULL OR source_version IS NULL OR evidence_id IS NULL
           ELSE source_reference IS NULL AND source_object_id IS NULL END),
         count(*) FILTER (WHERE officer_overridden)
    INTO _dq, _ovr
    FROM public.supervisory_assessment_fact WHERE assessment_id = _assessment_id;

  _pol := public.supervisory_assessment_evidence_policy_internal(_assessment_id);
  SELECT COALESCE(jsonb_agg(x), '[]'::jsonb) INTO _pol_items
    FROM jsonb_array_elements(_pol->'decisions') x WHERE (x->>'blocking')::boolean;
  _pol_blocking := public.jsonb_array_len_safe(_pol_items);

  _fac := public.supervisory_assessment_factor_evaluation_internal(_assessment_id);

  _checks := jsonb_build_array(
    jsonb_build_object('key','METHODOLOGY_BINDING',
      'label','Methodology version attached',
      'status', CASE WHEN _a.methodology_id IS NOT NULL THEN 'OK' ELSE 'ATTENTION' END,
      'blocking', false, 'count', 0,
      'detail', CASE WHEN _a.methodology_id IS NOT NULL THEN 'Bound to the exact methodology version used at creation.'
                     ELSE 'No methodology version is attached to this assessment.' END,
      'items','[]'::jsonb),
    jsonb_build_object('key','QUESTION_PLAN',
      'label','Governed question plan',
      'status', CASE WHEN _plan_rows > 0 THEN 'OK' ELSE 'ATTENTION' END,
      'blocking', false, 'count', _plan_rows,
      'detail', CASE WHEN _plan_rows > 0
                     THEN format('%s question(s) resolved in the governed plan.', _plan_rows)
                     ELSE 'No governed question plan is resolved; all mandatory methodology questions apply.' END,
      'items','[]'::jsonb),
    jsonb_build_object('key','QUESTION_ANSWERS','label','Questions answered',
      'status', CASE WHEN public.jsonb_array_len_safe(_unanswered) = 0 THEN 'OK' ELSE 'BLOCKING' END,
      'blocking', public.jsonb_array_len_safe(_unanswered) > 0,
      'count', public.jsonb_array_len_safe(_unanswered),
      'detail','Every mandatory question in scope must carry a supervisory answer.',
      'items', _unanswered),
    jsonb_build_object('key','OBSERVATIONS','label','Observations and not-applicable reasons',
      'status', CASE WHEN public.jsonb_array_len_safe(_obs) = 0 THEN 'OK' ELSE 'BLOCKING' END,
      'blocking', public.jsonb_array_len_safe(_obs) > 0,
      'count', public.jsonb_array_len_safe(_obs),
      'detail','A written observation or not-applicable reason is required where the methodology says so.',
      'items', _obs),
    jsonb_build_object('key','EVIDENCE','label','Governed evidence basis',
      'status', CASE WHEN public.jsonb_array_len_safe(_ev) = 0 THEN 'OK' ELSE 'BLOCKING' END,
      'blocking', public.jsonb_array_len_safe(_ev) > 0,
      'count', public.jsonb_array_len_safe(_ev),
      'detail','Questions the methodology marks as evidence-based must cite governed evidence.',
      'items', _ev),
    jsonb_build_object('key','EVIDENCE_POLICY','label','Evidence policy of the governing profile',
      'status', CASE WHEN (_pol->>'status') <> 'EVALUATED' THEN 'UNKNOWN'
                     WHEN _pol_blocking = 0 THEN 'OK' ELSE 'BLOCKING' END,
      'blocking', _pol_blocking > 0,
      'count', _pol_blocking,
      'detail', CASE WHEN (_pol->>'status') <> 'EVALUATED' THEN _pol->>'reason'
                     ELSE format('Evidence policy %s %s decided %s requirement(s) for this assessment.',
                                 COALESCE(_pol->>'policy_component_code','(policy)'),
                                 COALESCE(_pol->>'policy_component_version',''),
                                 COALESCE(_pol->>'decision_count','0')) END,
      'items', _pol_items),
    jsonb_build_object('key','REQUIRED_FACTS','label','Required structured facts',
      'status', CASE WHEN public.jsonb_array_len_safe(_facts) = 0 THEN 'OK' ELSE 'BLOCKING' END,
      'blocking', public.jsonb_array_len_safe(_facts) > 0,
      'count', public.jsonb_array_len_safe(_facts),
      'detail','Facts the methodology requires for questions in scope must be recorded with provenance.',
      'items', _facts),
    jsonb_build_object('key','DIMENSION_RATINGS','label','Dimension ratings recorded',
      'status', CASE WHEN _dim_total = 0 THEN 'UNKNOWN'
                     WHEN _dim_done >= _dim_total THEN 'OK' ELSE 'ATTENTION' END,
      'blocking', false, 'count', GREATEST(_dim_total - _dim_done, 0),
      'detail', format('%s of %s applicable dimension(s) rated.', _dim_done, _dim_total),
      'items','[]'::jsonb),
    jsonb_build_object('key','DATA_QUALITY','label','Fact provenance and officer changes',
      'status', CASE WHEN _dq > 0 AND _a.domain_code = 'AML_CFT' THEN 'BLOCKING' WHEN _dq > 0 THEN 'ATTENTION' ELSE 'OK' END,
      'blocking', (_dq > 0 AND _a.domain_code = 'AML_CFT'), 'count', _dq,
      'detail', format('%s recorded fact(s) without complete provenance (source reference, source version and supporting evidence, or a reason for a manual entry); %s officer change(s) on prefilled values.', _dq, _ovr),
      'items','[]'::jsonb),
    jsonb_build_object('key','FACTOR_INFORMATION','label','Risk factor applicability and materiality',
      'status', CASE WHEN _fac->>'status' <> 'GOVERNED' THEN 'OK'
                     WHEN COALESCE((_fac->>'pending_count')::int,0) > 0 THEN 'BLOCKING' ELSE 'OK' END,
      'blocking', _fac->>'status' = 'GOVERNED' AND COALESCE((_fac->>'pending_count')::int,0) > 0,
      'count', COALESCE((_fac->>'pending_count')::int,0),
      'detail', CASE WHEN _fac->>'status' <> 'GOVERNED'
                     THEN 'The calculation settings in force publish no factor applicability or materiality rule.'
                     ELSE format('%s risk factor(s) cannot be decided until the listed facts are recorded.',
                                 COALESCE(_fac->>'pending_count','0')) END,
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object('dimension_code', f->>'dimension_code',
                           'missing_facts', f->'missing_facts', 'reason', f->>'calculation_effect'))
                           FROM jsonb_array_elements(COALESCE(_fac->'factors','[]'::jsonb)) f
                          WHERE f->>'outcome' = 'PENDING_INFORMATION'), '[]'::jsonb))
  );

  SELECT count(*) INTO _blocking FROM jsonb_array_elements(_checks) c
   WHERE (c->>'blocking')::boolean;

  RETURN jsonb_build_object(
    'assessment_id', _assessment_id,
    'status', _a.status,
    'methodology_id', _a.methodology_id,
    'plan_mode', CASE WHEN _plan_rows > 0 THEN 'GOVERNED_PLAN' ELSE 'LEGACY_ALL_MANDATORY' END,
    'checks', _checks,
    'blocking_check_count', _blocking,
    'outstanding_question_count', public.jsonb_array_len_safe(_gaps),
    'outstanding_fact_count', public.jsonb_array_len_safe(_facts),
    'evidence_policy', _pol - 'decisions',
    'evidence_policy_status', _pol->>'status',
    'evidence_policy_blocking_count', _pol_blocking,
    'can_submit', _blocking = 0,
    'submission_gate', CASE WHEN _blocking = 0 THEN 'READY' ELSE 'BLOCKED' END,
    'evaluated_at', now());
END $function$;

