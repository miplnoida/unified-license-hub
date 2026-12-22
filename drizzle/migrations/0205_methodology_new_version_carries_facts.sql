CREATE OR REPLACE FUNCTION public.supervisory_methodology_new_version(_methodology_id uuid, _new_version text, _rationale text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _src public.supervisory_methodology; _new_id uuid;
BEGIN
  _uid := public.supervisory_methodology_require_manage(_methodology_id);
  SELECT * INTO _src FROM public.supervisory_methodology WHERE id = _methodology_id;
  IF length(btrim(COALESCE(_rationale,''))) < 10 THEN
    RAISE EXCEPTION 'a rationale of at least 10 characters is required' USING ERRCODE = '22023'; END IF;

  INSERT INTO public.supervisory_methodology(
    code, domain_code, name, title, version, status, sector_id, regulator_id,
    definition, assessment_frequency_months, applicable_entity_types, applicable_sector_ids,
    scoring_scale, override_threshold, approval_required, next_review_rule,
    calculation_guidance, supersedes_id, origin, created_by)
  VALUES (_src.code, _src.domain_code, _src.name, _src.title, _new_version, 'DRAFT',
    _src.sector_id, _src.regulator_id, _src.definition, _src.assessment_frequency_months,
    _src.applicable_entity_types, _src.applicable_sector_ids, _src.scoring_scale,
    _src.override_threshold, _src.approval_required, _src.next_review_rule,
    _src.calculation_guidance, _src.id, _src.origin, _uid)
  RETURNING id INTO _new_id;

  INSERT INTO public.supervisory_methodology_dimension(
    methodology_id, dimension_code, dimension_group, dimension_kind, label, description,
    weight, evidence_required, sort_order, active, scoring_guidance, mandatory_questions,
    data_sources, evidence_requirements, min_evidence_count)
  SELECT _new_id, dimension_code, dimension_group, dimension_kind, label, description,
         weight, evidence_required, sort_order, active, scoring_guidance, mandatory_questions,
         data_sources, evidence_requirements, min_evidence_count
    FROM public.supervisory_methodology_dimension WHERE methodology_id = _methodology_id;

  -- Semantic profiles are version-scoped, so the new draft receives its own copy.
  INSERT INTO public.supervisory_methodology_semantic_profile(
    methodology_id, domain_code, semantic_code, label, description, response_meaning, active, profile_version, provenance)
  SELECT _new_id, domain_code, semantic_code, label, description, response_meaning, active,
         profile_version, COALESCE(provenance,'{}'::jsonb) || jsonb_build_object('carried_from_version', _src.version)
    FROM public.supervisory_methodology_semantic_profile WHERE methodology_id = _methodology_id;

  INSERT INTO public.supervisory_methodology_question(
    methodology_id, methodology_dimension_id, question_code, prompt, guidance,
    response_options, mandatory, requires_observation, requires_evidence,
    min_evidence_count, allow_not_applicable, na_requires_rationale,
    question_version, sort_order, active,
    axis, effectiveness_focus, question_class, response_semantics_code, response_semantics_profile_id,
    calculation_participation, trigger_condition, applicability_rule, supervisory_intent,
    na_conditions, minimum_evidence_note, evidence_basis_types,
    supervisory_judgement_required, factual_auto_prefill_possible,
    standards_reference, standards_reference_strength, standards_reference_review,
    sector_classification, sector_notes, sector_applicability,
    change_classification, predecessor_mapping, provenance)
  SELECT _new_id, nd.id, q.question_code, q.prompt, q.guidance,
         q.response_options, q.mandatory, q.requires_observation, q.requires_evidence,
         q.min_evidence_count, q.allow_not_applicable, q.na_requires_rationale,
         q.question_version, q.sort_order, q.active,
         q.axis, q.effectiveness_focus, q.question_class, q.response_semantics_code, np.id,
         q.calculation_participation, q.trigger_condition, q.applicability_rule, q.supervisory_intent,
         q.na_conditions, q.minimum_evidence_note, q.evidence_basis_types,
         q.supervisory_judgement_required, q.factual_auto_prefill_possible,
         q.standards_reference, q.standards_reference_strength, q.standards_reference_review,
         q.sector_classification, q.sector_notes, q.sector_applicability,
         q.change_classification, q.predecessor_mapping, q.provenance
    FROM public.supervisory_methodology_question q
    JOIN public.supervisory_methodology_dimension od ON od.id = q.methodology_dimension_id
    JOIN public.supervisory_methodology_dimension nd
      ON nd.methodology_id = _new_id AND nd.dimension_code = od.dimension_code
    LEFT JOIN public.supervisory_methodology_semantic_profile np
      ON np.methodology_id = _new_id AND np.semantic_code = q.response_semantics_code
   WHERE q.methodology_id = _methodology_id
  ON CONFLICT (methodology_dimension_id, question_code) DO NOTHING;

  -- Fact definitions, the question-fact links, question rules and parameters are version-scoped too:
  -- without them a new version silently loses its structured facts and every rule that names one.
  INSERT INTO public.supervisory_methodology_fact_requirement(
    methodology_id, fact_code, label, data_type, unit, numerator_basis, denominator_basis,
    period_expectation, source_type_expectation, materiality_parameter_code, is_required,
    auto_prefill_allowed, officer_edit_allowed, attribute_source, definition_status, provenance, description)
  SELECT _new_id, f.fact_code, f.label, f.data_type, f.unit, f.numerator_basis, f.denominator_basis,
         f.period_expectation, f.source_type_expectation, f.materiality_parameter_code, f.is_required,
         f.auto_prefill_allowed, f.officer_edit_allowed, f.attribute_source, f.definition_status, f.provenance, f.description
    FROM public.supervisory_methodology_fact_requirement f WHERE f.methodology_id = _methodology_id
  ON CONFLICT (methodology_id, fact_code) DO NOTHING;

  INSERT INTO public.supervisory_methodology_question_fact(question_id, fact_requirement_id, is_required)
  SELECT nq.id, nf.id, qf.is_required
    FROM public.supervisory_methodology_question_fact qf
    JOIN public.supervisory_methodology_question oq ON oq.id = qf.question_id AND oq.methodology_id = _methodology_id
    JOIN public.supervisory_methodology_dimension od ON od.id = oq.methodology_dimension_id
    JOIN public.supervisory_methodology_fact_requirement ofr ON ofr.id = qf.fact_requirement_id
    JOIN public.supervisory_methodology_dimension nd ON nd.methodology_id = _new_id AND nd.dimension_code = od.dimension_code
    JOIN public.supervisory_methodology_question nq ON nq.methodology_dimension_id = nd.id AND nq.question_code = oq.question_code
    JOIN public.supervisory_methodology_fact_requirement nf ON nf.methodology_id = _new_id AND nf.fact_code = ofr.fact_code
  ON CONFLICT (question_id, fact_requirement_id) DO NOTHING;

  INSERT INTO public.supervisory_methodology_question_rule(
    methodology_id, question_id, rule_kind, rule_version, rule_definition, rule_summary, active, sort_order, provenance, created_by)
  SELECT _new_id, nq.id, r.rule_kind, r.rule_version, r.rule_definition, r.rule_summary, r.active, r.sort_order, r.provenance, _uid
    FROM public.supervisory_methodology_question_rule r
    JOIN public.supervisory_methodology_question oq ON oq.id = r.question_id
    JOIN public.supervisory_methodology_dimension od ON od.id = oq.methodology_dimension_id
    JOIN public.supervisory_methodology_dimension nd ON nd.methodology_id = _new_id AND nd.dimension_code = od.dimension_code
    JOIN public.supervisory_methodology_question nq ON nq.methodology_dimension_id = nd.id AND nq.question_code = oq.question_code
   WHERE r.methodology_id = _methodology_id;

  INSERT INTO public.supervisory_methodology_parameter(
    methodology_id, parameter_code, parameter_kind, label, data_type, unit, value_numeric, value_text,
    approval_status, provenance, description, intended_usage, applicability_guidance)
  SELECT _new_id, p.parameter_code, p.parameter_kind, p.label, p.data_type, p.unit, p.value_numeric, p.value_text,
         p.approval_status, p.provenance, p.description, p.intended_usage, p.applicability_guidance
    FROM public.supervisory_methodology_parameter p WHERE p.methodology_id = _methodology_id
  ON CONFLICT (methodology_id, parameter_code) DO NOTHING;

  INSERT INTO public.supervisory_methodology_event(methodology_id, event_type, to_status, rationale, actor_id, detail)
  VALUES (_new_id, 'VERSION_CREATED', 'DRAFT', btrim(_rationale), _uid,
          jsonb_build_object('supersedes_id', _methodology_id, 'version', _new_version));

  RETURN _new_id;
END $function$;
