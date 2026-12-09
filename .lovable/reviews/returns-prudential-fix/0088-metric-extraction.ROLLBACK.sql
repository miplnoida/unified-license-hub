-- Rollback for drizzle migration 0088_returns_metric_extraction_and_answer_lock.
-- Restores the previous extraction, calculation and attach routines and removes the answer lock.
-- Execute rights stay service_role-only for extraction and calculation (never re-granted to authenticated).

-- previous definition from supabase/migrations/20260820095743_a294aca2-8683-4a10-9fe3-8bbab5cfc74f.sql
CREATE OR REPLACE FUNCTION public.returns_extract_metrics(_version_id uuid)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v record; v_count int := 0;
BEGIN
  SELECT v2.id, f.entity_id, f.reporting_period_id INTO v
    FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;

  DELETE FROM public.return_metric_values
   WHERE return_filing_version_id = _version_id AND source_kind <> 'LEGACY_EVIDENCE';

  INSERT INTO public.return_metric_values(
    return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id,
    value_numeric, value_text, value_boolean, value_date, availability, source_kind,
    source_form_response_id, source_form_version_id, source_field_definition_id)
  SELECT DISTINCT ON (fd.regulatory_metric_id)
         _version_id, v.entity_id, fd.regulatory_metric_id, v.reporting_period_id,
         sv.value_number, sv.value_text, sv.value_boolean, sv.value_date,
         CASE WHEN sv.value_number IS NULL AND sv.value_text IS NULL
                   AND sv.value_boolean IS NULL AND sv.value_date IS NULL
              THEN 'NOT_AVAILABLE' ELSE 'AVAILABLE' END,
         'REPORTED', sv.response_id, sv.form_version_id, fd.id
    FROM public.return_filing_form_requirements r
    JOIN public.form_submission_values sv ON sv.response_id = r.form_response_id
    JOIN public.form_field_definitions fd ON fd.id = sv.form_field_definition_id
   WHERE r.return_filing_version_id = _version_id
     AND fd.regulatory_metric_id IS NOT NULL
     AND COALESCE(sv.repeat_index, 0) = 0
   ORDER BY fd.regulatory_metric_id, sv.created_at DESC
  ON CONFLICT (return_filing_version_id, regulatory_metric_id) DO NOTHING;

  SELECT count(*) INTO v_count FROM public.return_metric_values
   WHERE return_filing_version_id = _version_id;
  RETURN v_count;
END $$;

-- previous definition from supabase/migrations/20260820095743_a294aca2-8683-4a10-9fe3-8bbab5cfc74f.sql
CREATE OR REPLACE FUNCTION public.returns_calculate_metrics(_version_id uuid)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v record; rule record; dep text; v_expr text; v_val numeric;
        v_missing boolean; v_dep_val numeric; v_count int := 0;
BEGIN
  SELECT v2.id, f.entity_id, f.reporting_period_id INTO v
    FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;

  FOR rule IN
    SELECT mcr.*, rm.id AS metric_id FROM public.metric_calculation_rules mcr
      JOIN public.regulatory_metrics rm ON rm.id = mcr.regulatory_metric_id
     WHERE mcr.is_active AND rm.is_active
     ORDER BY array_length(mcr.dependency_metric_codes, 1) NULLS FIRST
  LOOP
    v_expr := rule.expression; v_missing := false;
    FOREACH dep IN ARRAY rule.dependency_metric_codes LOOP
      SELECT mv.value_numeric INTO v_dep_val
        FROM public.return_metric_values mv
        JOIN public.regulatory_metrics m2 ON m2.id = mv.regulatory_metric_id
       WHERE mv.return_filing_version_id = _version_id AND m2.code = dep
         AND mv.availability = 'AVAILABLE';
      IF v_dep_val IS NULL THEN v_missing := true; EXIT; END IF;
      v_expr := regexp_replace(v_expr, '\m' || dep || '\M', '(' || v_dep_val::text || ')', 'gi');
    END LOOP;

    IF v_missing THEN
      INSERT INTO public.return_metric_values(
        return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id,
        availability, availability_reason, source_kind, calculation_rule_id, calculated_at)
      VALUES (_version_id, v.entity_id, rule.metric_id, v.reporting_period_id,
        CASE WHEN rule.on_missing_dependency = 'ERROR' THEN 'ERROR' ELSE 'NOT_AVAILABLE' END,
        'A required input measurement was not reported for this period',
        'CALCULATED', rule.id, now())
      ON CONFLICT (return_filing_version_id, regulatory_metric_id) DO UPDATE
        SET availability = EXCLUDED.availability,
            availability_reason = EXCLUDED.availability_reason,
            calculation_rule_id = EXCLUDED.calculation_rule_id,
            calculated_at = now();
      CONTINUE;
    END IF;

    IF v_expr !~ '^[0-9+\-*/(). ]+$' THEN
      RAISE EXCEPTION 'Formula for metric % could not be resolved safely', rule.metric_id;
    END IF;

    BEGIN
      EXECUTE format('SELECT (%s)::numeric', v_expr) INTO v_val;
    EXCEPTION WHEN OTHERS THEN
      v_val := NULL;
    END;

    INSERT INTO public.return_metric_values(
      return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id,
      value_numeric, availability, availability_reason, source_kind,
      calculation_rule_id, calculation_inputs, calculated_at)
    VALUES (_version_id, v.entity_id, rule.metric_id, v.reporting_period_id, v_val,
      CASE WHEN v_val IS NULL THEN 'ERROR' ELSE 'AVAILABLE' END,
      CASE WHEN v_val IS NULL THEN 'The formula could not be evaluated for this period' END,
      'CALCULATED', rule.id,
      jsonb_build_object('expression', rule.expression, 'resolved', v_expr), now())
    ON CONFLICT (return_filing_version_id, regulatory_metric_id) DO UPDATE
      SET value_numeric = EXCLUDED.value_numeric,
          availability = EXCLUDED.availability,
          availability_reason = EXCLUDED.availability_reason,
          calculation_rule_id = EXCLUDED.calculation_rule_id,
          calculation_inputs = EXCLUDED.calculation_inputs,
          calculated_at = now();
    v_count := v_count + 1;
  END LOOP;

  RETURN v_count;
END $$;

-- previous definition from supabase/migrations/20260825065750_457e4a73-2241-4004-a836-625d3cd8a736.sql
CREATE OR REPLACE FUNCTION public.returns_attach_form_response(_requirement_id uuid, _form_response_id uuid, _completion text DEFAULT 'COMPLETED'::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_entity uuid; v_status text; v_obligation uuid;
BEGIN
  SELECT f.entity_id, v.status, f.entity_reporting_obligation_id INTO v_entity, v_status, v_obligation
    FROM public.return_filing_form_requirements r
    JOIN public.return_filing_versions v ON v.id = r.return_filing_version_id
    JOIN public.return_filings f ON f.id = v.return_filing_id
   WHERE r.id = _requirement_id;
  IF v_entity IS NULL THEN RAISE EXCEPTION 'Form requirement not found'; END IF;
  IF NOT public.returns_can_prepare_obligation(v_obligation) THEN
    RAISE EXCEPTION 'You are not authorised to prepare returns for this entity' USING ERRCODE='42501';
  END IF;
  IF v_status NOT IN ('DRAFT','CORRECTION_REQUESTED') THEN
    RAISE EXCEPTION 'This filing version is no longer editable';
  END IF;

  UPDATE public.return_filing_form_requirements
     SET form_response_id = _form_response_id,
         completion_status = COALESCE(_completion, 'COMPLETED')
   WHERE id = _requirement_id;
END $function$;

DROP TRIGGER IF EXISTS trg_form_responses_return_lock ON public.form_responses;
DROP FUNCTION IF EXISTS public.tg_form_responses_return_lock();
DROP FUNCTION IF EXISTS public.returns_requirement_editable(uuid);
DROP FUNCTION IF EXISTS public.returns_try_date(text);
REVOKE EXECUTE ON FUNCTION public.returns_extract_metrics(uuid) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.returns_calculate_metrics(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_extract_metrics(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.returns_calculate_metrics(uuid) TO service_role;
REVOKE ALL ON FUNCTION public.returns_attach_form_response(uuid, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_attach_form_response(uuid, uuid, text) TO authenticated;
