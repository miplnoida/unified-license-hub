CREATE OR REPLACE FUNCTION public.supervisory_calculation_config_carry_forward(_methodology_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _m public.supervisory_methodology; _p public.supervisory_methodology;
        _src public.supervisory_calculation_config; _id uuid;
BEGIN
  _uid := public.supervisory_spine_require(ARRAY['aml_supervision.manage_config',
            'supervisory_spine.manage_config','prudential_supervision.manage_config']);
  SELECT * INTO _m FROM public.supervisory_methodology WHERE id = _methodology_id;
  IF _m.id IS NULL THEN RAISE EXCEPTION 'not_found: methodology' USING ERRCODE = '22023'; END IF;
  PERFORM public.supervisory_methodology_require_manage(_methodology_id);
  IF _m.supersedes_id IS NULL THEN
    RAISE EXCEPTION 'no_previous_version: this methodology version was not created from an earlier version, so there is no scoring set-up to carry forward'
      USING ERRCODE = '22023';
  END IF;
  IF EXISTS (SELECT 1 FROM public.supervisory_calculation_config WHERE methodology_id = _methodology_id) THEN
    RAISE EXCEPTION 'already_configured: this methodology version already has a scoring set-up; open it instead'
      USING ERRCODE = '22023';
  END IF;
  SELECT * INTO _p FROM public.supervisory_methodology WHERE id = _m.supersedes_id;
  SELECT * INTO _src FROM public.supervisory_calculation_config c
   WHERE c.methodology_id = _m.supersedes_id AND c.status IN ('ACTIVE','APPROVED')
   ORDER BY (c.status = 'ACTIVE') DESC, c.config_version DESC LIMIT 1;
  IF _src.id IS NULL THEN
    RAISE EXCEPTION 'no_previous_setup: version % of % has no active or approved scoring set-up to carry forward', _p.version, _p.code
      USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.supervisory_calculation_config(
    methodology_id, config_version, status, effective_from, aggregation_method, min_answered_questions,
    na_denominator_handling, evidence_insufficiency_handling, critical_question_handling, rounding_mode,
    rounding_decimals, inherent_direction, recommendation_policy, recommendation_threshold, override_threshold,
    notes, created_by, completeness_mode)
  VALUES (_methodology_id, 1, 'DRAFT', NULL, _src.aggregation_method, _src.min_answered_questions,
    _src.na_denominator_handling, _src.evidence_insufficiency_handling, _src.critical_question_handling, _src.rounding_mode,
    _src.rounding_decimals, _src.inherent_direction, _src.recommendation_policy, _src.recommendation_threshold, _src.override_threshold,
    _src.notes, _uid, _src.completeness_mode)
  RETURNING id INTO _id;

  INSERT INTO public.supervisory_calculation_response_score(config_id, response_code, score, meaning, excluded_from_denominator, sort_order)
  SELECT _id, response_code, score, meaning, excluded_from_denominator, sort_order
    FROM public.supervisory_calculation_response_score WHERE config_id = _src.id;
  INSERT INTO public.supervisory_calculation_band(config_id, band_kind, band_code, min_score, max_score, sort_order)
  SELECT _id, band_kind, band_code, min_score, max_score, sort_order
    FROM public.supervisory_calculation_band WHERE config_id = _src.id;
  INSERT INTO public.supervisory_calculation_matrix_cell(config_id, inherent_band, control_band, residual_rating)
  SELECT _id, inherent_band, control_band, residual_rating
    FROM public.supervisory_calculation_matrix_cell WHERE config_id = _src.id;
  INSERT INTO public.supervisory_calculation_dimension_weight(config_id, dimension_code, methodology_dimension_id, contributes_to, weight, min_completeness_pct, aggregation_method)
  SELECT _id, w.dimension_code, nd.id, w.contributes_to, w.weight, w.min_completeness_pct, w.aggregation_method
    FROM public.supervisory_calculation_dimension_weight w
    JOIN public.supervisory_methodology_dimension nd ON nd.methodology_id = _methodology_id AND nd.dimension_code = w.dimension_code
   WHERE w.config_id = _src.id;
  INSERT INTO public.supervisory_calculation_question_weight(config_id, question_code, methodology_question_id, participation, weight, is_critical)
  SELECT _id, w.question_code, nq.id, w.participation, w.weight, w.is_critical
    FROM public.supervisory_calculation_question_weight w
    JOIN public.supervisory_methodology_question nq ON nq.methodology_id = _methodology_id AND nq.question_code = w.question_code
   WHERE w.config_id = _src.id;
  INSERT INTO public.supervisory_calculation_fact_rule(config_id, fact_code, fact_requirement_id, data_type, unit, direction, missing_handling, requires_period, requires_ratio_provenance, target_dimension_code, weight, notes)
  SELECT _id, r.fact_code, nf.id, r.data_type, r.unit, r.direction, r.missing_handling, r.requires_period, r.requires_ratio_provenance, r.target_dimension_code, r.weight, r.notes
    FROM public.supervisory_calculation_fact_rule r
    JOIN public.supervisory_methodology_fact_requirement nf ON nf.methodology_id = _methodology_id AND nf.fact_code = r.fact_code
   WHERE r.config_id = _src.id;
  -- A fact rule without its threshold bands is incomplete, so the bands travel with it.
  INSERT INTO public.supervisory_calculation_fact_threshold(fact_rule_id, band_code, min_value, max_value, score, sort_order)
  SELECT nr.id, t.band_code, t.min_value, t.max_value, t.score, t.sort_order
    FROM public.supervisory_calculation_fact_threshold t
    JOIN public.supervisory_calculation_fact_rule orr ON orr.id = t.fact_rule_id AND orr.config_id = _src.id
    JOIN public.supervisory_calculation_fact_rule nr ON nr.config_id = _id AND nr.fact_code = orr.fact_code;
  INSERT INTO public.supervisory_calculation_materiality_rule(config_id, parameter_code, fact_code, comparator, threshold_value, unit, adjustment_kind, adjustment_band, rationale, dimension_code, methodology_dimension_id, fact_requirement_id, when_missing, when_not_material)
  SELECT _id, r.parameter_code, r.fact_code, r.comparator, r.threshold_value, r.unit, r.adjustment_kind, r.adjustment_band, r.rationale, r.dimension_code, nd.id, nf.id, r.when_missing, r.when_not_material
    FROM public.supervisory_calculation_materiality_rule r
    LEFT JOIN public.supervisory_methodology_dimension nd ON nd.methodology_id = _methodology_id AND nd.dimension_code = r.dimension_code
    LEFT JOIN public.supervisory_methodology_fact_requirement nf ON nf.methodology_id = _methodology_id AND nf.fact_code = r.fact_code
   WHERE r.config_id = _src.id
     AND (r.dimension_code IS NULL OR nd.id IS NOT NULL)
     AND (r.fact_code IS NULL OR nf.id IS NOT NULL);
  INSERT INTO public.supervisory_calculation_applicability_rule(config_id, dimension_code, methodology_dimension_id, basis, sector_codes, fact_code, fact_requirement_id, operator, threshold_value, when_missing, rationale)
  SELECT _id, r.dimension_code, nd.id, r.basis, r.sector_codes, r.fact_code, nf.id, r.operator, r.threshold_value, r.when_missing, r.rationale
    FROM public.supervisory_calculation_applicability_rule r
    JOIN public.supervisory_methodology_dimension nd ON nd.methodology_id = _methodology_id AND nd.dimension_code = r.dimension_code
    LEFT JOIN public.supervisory_methodology_fact_requirement nf ON nf.methodology_id = _methodology_id AND nf.fact_code = r.fact_code
   WHERE r.config_id = _src.id
     AND (r.fact_code IS NULL OR nf.id IS NOT NULL);

  INSERT INTO public.supervisory_calculation_event(config_id, event_type, to_status, actor_id, rationale, detail)
  VALUES (_id, 'DRAFT_CREATED', 'DRAFT', _uid,
    'draft scoring set-up carried forward from ' || _p.code || ' v' || _p.version || ' (set-up v' || _src.config_version || '); it requires review and independent approval',
    jsonb_build_object('carried_from_config_id', _src.id, 'carried_from_methodology_id', _p.id));
  RETURN _id;
END $function$;
