CREATE OR REPLACE FUNCTION public.returns_calculate_metrics(_version_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
END $function$
;
