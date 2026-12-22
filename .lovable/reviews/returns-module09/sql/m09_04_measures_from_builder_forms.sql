-- Module 09: measures were never recorded for returns whose form was built in the
-- Form Builder, because the published form keeps its fields in the version snapshot
-- and not in form_fields. Both readers now take the fields of the pinned version
-- from one place: form_fields when present, otherwise the version snapshot.
CREATE OR REPLACE FUNCTION public.returns_form_version_fields(_form_version_id uuid)
 RETURNS TABLE(id uuid, field_name text, form_field_definition_id uuid, section_order integer, sort_order integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT ff.id, ff.field_name, ff.form_field_definition_id, ff.section_order, ff.sort_order
    FROM public.form_fields ff
   WHERE ff.version_id = _form_version_id
  UNION ALL
  SELECT NULL::uuid,
         COALESCE(fld.value->>'fieldName', fld.value->>'field_name'),
         NULL::uuid,
         sec.ordinality::integer,
         fld.ordinality::integer
    FROM public.form_versions v
    CROSS JOIN LATERAL jsonb_array_elements(CASE WHEN jsonb_typeof(v.schema_snapshot) = 'array'
                                                 THEN v.schema_snapshot ELSE '[]'::jsonb END)
               WITH ORDINALITY AS sec(value, ordinality)
    CROSS JOIN LATERAL jsonb_array_elements(CASE WHEN jsonb_typeof(sec.value->'fields') = 'array'
                                                 THEN sec.value->'fields' ELSE '[]'::jsonb END)
               WITH ORDINALITY AS fld(value, ordinality)
   WHERE v.id = _form_version_id
     AND COALESCE(fld.value->>'fieldName', fld.value->>'field_name') IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.form_fields x WHERE x.version_id = _form_version_id);
$function$;
REVOKE ALL ON FUNCTION public.returns_form_version_fields(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_form_version_fields(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.returns_extract_metrics(_version_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v record; a record; v_count int := 0;
        v_num numeric; v_text text; v_bool boolean; v_date date; v_raw text;
BEGIN
  SELECT v2.id, f.entity_id, f.reporting_period_id INTO v
    FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;

  DELETE FROM public.return_metric_values
   WHERE return_filing_version_id = _version_id AND source_kind <> 'LEGACY_EVIDENCE';

  -- Source 1 (priority): normalised submission values.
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

  -- Source 2: the answers (form_responses.response_data) of each part of this version,
  -- through the field-to-metric binding of the form version pinned on that part.
  FOR a IN
    SELECT DISTINCT ON (fd.regulatory_metric_id)
           fd.regulatory_metric_id AS metric_id, fd.id AS field_definition_id,
           m.data_type, resp.id AS response_id, r.form_version_id,
           CASE WHEN jsonb_typeof(resp.response_data -> ff.field_name) IN ('object','array','null')
                THEN NULL ELSE NULLIF(btrim(resp.response_data ->> ff.field_name), '') END AS raw
      FROM public.return_filing_form_requirements r
      JOIN public.form_responses resp ON resp.id = r.form_response_id
      JOIN LATERAL public.returns_form_version_fields(r.form_version_id) ff ON true
      JOIN public.form_field_definitions fd
        ON (fd.id = ff.form_field_definition_id
            OR (ff.form_field_definition_id IS NULL
                AND fd.template_id = r.form_template_id AND fd.field_key = ff.field_name))
      JOIN public.regulatory_metrics m ON m.id = fd.regulatory_metric_id
     WHERE r.return_filing_version_id = _version_id
       AND fd.regulatory_metric_id IS NOT NULL
     ORDER BY fd.regulatory_metric_id,
              (CASE WHEN jsonb_typeof(resp.response_data -> ff.field_name) IN ('object','array','null')
                    THEN NULL ELSE NULLIF(btrim(resp.response_data ->> ff.field_name), '') END) IS NULL,
              r.sequence, ff.section_order, ff.sort_order, ff.id
  LOOP
    v_num := NULL; v_text := NULL; v_bool := NULL; v_date := NULL; v_raw := a.raw;
    IF v_raw IS NOT NULL THEN
      IF a.data_type IN ('NUMERIC','INTEGER','PERCENTAGE','CURRENCY') THEN
        v_num := public.returns_parse_numeric(v_raw);
      ELSIF a.data_type = 'BOOLEAN' THEN
        v_bool := CASE WHEN lower(v_raw) IN ('true','yes','y','1') THEN true
                       WHEN lower(v_raw) IN ('false','no','n','0') THEN false END;
      ELSIF a.data_type = 'DATE' THEN
        BEGIN
          v_date := v_raw::date;
        EXCEPTION WHEN OTHERS THEN
          v_date := NULL;
        END;
      ELSE
        v_text := v_raw;
      END IF;
    END IF;

    INSERT INTO public.return_metric_values(
      return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id,
      value_numeric, value_text, value_boolean, value_date, availability, availability_reason,
      source_kind, source_form_response_id, source_form_version_id, source_field_definition_id)
    VALUES (_version_id, v.entity_id, a.metric_id, v.reporting_period_id,
      v_num, v_text, v_bool, v_date,
      CASE WHEN v_num IS NULL AND v_text IS NULL AND v_bool IS NULL AND v_date IS NULL
           THEN 'NOT_AVAILABLE' ELSE 'AVAILABLE' END,
      CASE WHEN v_num IS NULL AND v_text IS NULL AND v_bool IS NULL AND v_date IS NULL
           THEN 'No usable answer was entered for this measurement' END,
      'REPORTED', a.response_id, a.form_version_id, a.field_definition_id)
    ON CONFLICT (return_filing_version_id, regulatory_metric_id) DO NOTHING;
  END LOOP;

  SELECT count(*) INTO v_count FROM public.return_metric_values
   WHERE return_filing_version_id = _version_id;
  RETURN v_count;
END $function$;

CREATE OR REPLACE FUNCTION public.returns_calculate_metrics(_version_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v record; rule record; dep text; v_expr text; v_val numeric;
        v_missing boolean; v_dep_val numeric; v_count int := 0;
        v_cands jsonb; v_reported text[]; v_scope uuid[]; v_next uuid[];
        v_scope_codes text[]; v_done text[] := '{}'; v_progress boolean;
BEGIN
  SELECT v2.id, f.entity_id, f.reporting_period_id, p.period_end INTO v
    FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
    JOIN public.reporting_periods p ON p.id = f.reporting_period_id
   WHERE v2.id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;

  -- One rule per metric: the latest active version, for metrics effective on the period end.
  SELECT COALESCE(jsonb_agg(to_jsonb(c)), '[]'::jsonb) INTO v_cands
    FROM (
      SELECT DISTINCT ON (mcr.regulatory_metric_id)
             mcr.id, mcr.regulatory_metric_id AS metric_id, rm.code,
             mcr.dependency_metric_codes AS deps, mcr.expression,
             mcr.on_missing_dependency AS on_missing
        FROM public.metric_calculation_rules mcr
        JOIN public.regulatory_metrics rm ON rm.id = mcr.regulatory_metric_id
       WHERE mcr.is_active AND rm.is_active
         AND rm.effective_from <= v.period_end
         AND (rm.effective_to IS NULL OR rm.effective_to >= v.period_end)
       ORDER BY mcr.regulatory_metric_id, mcr.version DESC
    ) c;

  -- Metrics this return collects: bound to a field of a form pinned on this version,
  -- or already holding a reported / evidence value on this version.
  SELECT COALESCE(array_agg(DISTINCT x.code), '{}') INTO v_reported
    FROM (
      SELECT m.code
        FROM public.return_filing_form_requirements r
        JOIN LATERAL public.returns_form_version_fields(r.form_version_id) ff ON true
        JOIN public.form_field_definitions fd
          ON (fd.id = ff.form_field_definition_id
              OR (ff.form_field_definition_id IS NULL
                  AND fd.template_id = r.form_template_id AND fd.field_key = ff.field_name))
        JOIN public.regulatory_metrics m ON m.id = fd.regulatory_metric_id
       WHERE r.return_filing_version_id = _version_id
      UNION
      SELECT m.code
        FROM public.return_metric_values mv
        JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
       WHERE mv.return_filing_version_id = _version_id AND mv.source_kind <> 'CALCULATED'
    ) x;

  -- Rules in scope: every input is collected by this return or produced by another rule in scope.
  SELECT COALESCE(array_agg(c.id), '{}') INTO v_scope
    FROM jsonb_to_recordset(v_cands) AS c(id uuid);
  LOOP
    SELECT COALESCE(array_agg(c.id), '{}') INTO v_next
      FROM jsonb_to_recordset(v_cands) AS c(id uuid, code text, deps text[])
     WHERE c.id = ANY(v_scope)
       AND NOT EXISTS (
         SELECT 1 FROM unnest(c.deps) d
          WHERE d <> ALL(v_reported)
            AND NOT EXISTS (
              SELECT 1 FROM jsonb_to_recordset(v_cands) AS c2(id uuid, code text)
               WHERE c2.id = ANY(v_scope) AND c2.code = d));
    EXIT WHEN cardinality(v_next) = cardinality(v_scope);
    v_scope := v_next;
  END LOOP;

  SELECT COALESCE(array_agg(c.code), '{}') INTO v_scope_codes
    FROM jsonb_to_recordset(v_cands) AS c(id uuid, code text)
   WHERE c.id = ANY(v_scope);

  -- Dependency order: a rule runs once every calculated input it uses has been run.
  LOOP
    v_progress := false;
    FOR rule IN
      SELECT c.id, c.metric_id, c.code, c.deps, c.expression, c.on_missing
        FROM jsonb_to_recordset(v_cands)
               AS c(id uuid, metric_id uuid, code text, deps text[], expression text, on_missing text)
       WHERE c.id = ANY(v_scope)
         AND c.code <> ALL(v_done)
         AND NOT EXISTS (SELECT 1 FROM unnest(c.deps) d
                          WHERE d = ANY(v_scope_codes) AND d <> ALL(v_done))
       ORDER BY c.code
    LOOP
      v_progress := true;
      v_done := v_done || rule.code;
      v_expr := rule.expression; v_missing := false;
      FOREACH dep IN ARRAY rule.deps LOOP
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
          CASE WHEN rule.on_missing = 'ERROR' THEN 'ERROR' ELSE 'NOT_AVAILABLE' END,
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

      -- PRU-32: evaluated in decimal arithmetic only (no integer division, no dynamic SQL).
      BEGIN
        v_val := public.returns_eval_arithmetic(v_expr);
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
    EXIT WHEN NOT v_progress;
  END LOOP;

  -- Whatever is left depends on itself through other calculated metrics.
  FOR rule IN
    SELECT c.id, c.metric_id, c.code
      FROM jsonb_to_recordset(v_cands) AS c(id uuid, metric_id uuid, code text)
     WHERE c.id = ANY(v_scope) AND c.code <> ALL(v_done)
  LOOP
    INSERT INTO public.return_metric_values(
      return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id,
      availability, availability_reason, source_kind, calculation_rule_id, calculated_at)
    VALUES (_version_id, v.entity_id, rule.metric_id, v.reporting_period_id,
      'ERROR', 'The calculation rule for this measurement depends on itself (circular rule)',
      'CALCULATED', rule.id, now())
    ON CONFLICT (return_filing_version_id, regulatory_metric_id) DO UPDATE
      SET availability = EXCLUDED.availability,
          availability_reason = EXCLUDED.availability_reason,
          calculation_rule_id = EXCLUDED.calculation_rule_id,
          calculated_at = now();
  END LOOP;

  RETURN v_count;
END $function$;
