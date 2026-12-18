CREATE OR REPLACE FUNCTION public.returns_validate_filing(_version_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v record; v_errors int; v_warnings int; v_rows int; v_uid uuid := auth.uid();
BEGIN
  SELECT v2.id, v2.status, v2.return_filing_id, f.entity_id INTO v
    FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;

  -- Sealed versions are never recalculated: return what is on record.
  IF v.status NOT IN ('DRAFT','CORRECTION_REQUESTED') THEN
    IF NOT public.returns_can_view_filing_scope(v.entity_id) THEN
      RAISE EXCEPTION 'Not authorised to view this filing' USING ERRCODE = '42501';
    END IF;
    SELECT count(*) FILTER (WHERE severity = 'ERROR'), count(*) FILTER (WHERE severity = 'WARNING'), count(*)
      INTO v_errors, v_warnings, v_rows
      FROM public.return_filing_validation_results WHERE return_filing_version_id = _version_id;
    RETURN jsonb_build_object('errors', v_errors, 'warnings', v_warnings,
                              'can_submit', v_errors = 0,
                              'sealed', true, 'results_on_record', v_rows > 0);
  END IF;

  -- Unsealed versions: only someone who may file, prepare or review this institution's return.
  IF NOT (public.is_super_admin(v_uid)
          OR public.returns_can_file(v.entity_id)
          OR public.returns_can_prepare(v.entity_id)
          OR (public.sec_is_internal_user(v_uid)
              AND NOT public.has_external_role(v_uid)
              AND public.has_permission(v_uid,'returns_management','review'))) THEN
    RAISE EXCEPTION 'Not authorised to validate this filing' USING ERRCODE = '42501';
  END IF;

  DELETE FROM public.return_filing_validation_results WHERE return_filing_version_id = _version_id;

  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope,
    form_template_id, message, is_blocking)
  SELECT v.return_filing_id, _version_id, 'ERROR', 'REQUIRED_FORM_INCOMPLETE', 'FORM',
         r.form_template_id,
         'A required part of this return has not been completed: ' || COALESCE(t.name, 'form'), true
    FROM public.return_filing_form_requirements r
    LEFT JOIN public.form_templates t ON t.id = r.form_template_id
   WHERE r.return_filing_version_id = _version_id
     AND r.is_required AND (r.form_response_id IS NULL OR r.completion_status <> 'COMPLETED');

  -- Mandatory fields of a required form must hold an answer (hidden conditional
  -- fields are not counted; same rules as the screen via form_missing_required_items).
  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope,
    form_template_id, message, is_blocking)
  SELECT v.return_filing_id, _version_id, 'ERROR', 'REQUIRED_FIELD_MISSING', 'FORM',
         m.form_template_id,
         'Mandatory fields are blank in ' || COALESCE(m.template_name, 'form') || ': '
           || (SELECT string_agg(x.value->>'label', ', ' ORDER BY x.ord)
                 FROM jsonb_array_elements(m.missing) WITH ORDINALITY AS x(value, ord) WHERE x.ord <= 5)
           || CASE WHEN jsonb_array_length(m.missing) > 5
                   THEN ' and ' || (jsonb_array_length(m.missing) - 5)::text || ' more' ELSE '' END,
         true
    FROM (
      SELECT r.form_template_id, t.name AS template_name,
             public.form_missing_required_items(fv.schema_snapshot, resp.response_data)->'missing' AS missing
        FROM public.return_filing_form_requirements r
        JOIN public.form_responses resp ON resp.id = r.form_response_id
        JOIN public.form_versions fv ON fv.id = r.form_version_id
        LEFT JOIN public.form_templates t ON t.id = r.form_template_id
       WHERE r.return_filing_version_id = _version_id AND r.is_required
    ) m
   WHERE jsonb_typeof(m.missing) = 'array' AND jsonb_array_length(m.missing) > 0;

  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope,
    form_template_id, message, is_blocking)
  SELECT v.return_filing_id, _version_id, 'ERROR', 'DECLARATION_DATE_PAST', 'FORM',
         r.form_template_id,
         'Declaration date cannot be in the past: ' || COALESCE(t.name, 'form'), true
    FROM public.return_filing_form_requirements r
    JOIN public.form_responses resp ON resp.id = r.form_response_id
    LEFT JOIN public.form_templates t ON t.id = r.form_template_id
   WHERE r.return_filing_version_id = _version_id
     AND public.declaration_date_answer_error(resp.version_id, resp.response_data) IS NOT NULL;

  -- Configured financial rules (e.g. balance sheet accounting equation)
  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope,
    form_template_id, message, is_blocking)
  SELECT v.return_filing_id, _version_id, e.severity, e.rule_code, 'FORM',
         e.form_template_id,
         replace(replace(replace(e.message_template,
           '{lhs}', to_char(e.lhs, 'FM999,999,999,999,990.00')),
           '{rhs}', to_char(e.rhs, 'FM999,999,999,999,990.00')),
           '{diff}', to_char(abs(e.lhs - e.rhs), 'FM999,999,999,999,990.00')),
         e.is_blocking
    FROM (
      SELECT rule.rule_code, rule.severity, rule.is_blocking, rule.message_template,
             r.form_template_id,
             COALESCE(public.returns_parse_numeric(resp.response_data->>rule.lhs_field), 0) AS lhs,
             COALESCE((
               SELECT sum(COALESCE(public.returns_parse_numeric(resp.response_data->>fk), 0))
                 FROM unnest(rule.rhs_fields) AS fk
             ), 0) AS rhs,
             rule.tolerance
        FROM public.return_filing_form_requirements r
        JOIN public.return_form_validation_rules rule
          ON rule.form_template_id = r.form_template_id AND rule.is_active
        JOIN public.form_responses resp ON resp.id = r.form_response_id
       WHERE r.return_filing_version_id = _version_id
    ) e
   WHERE abs(e.lhs - e.rhs) > e.tolerance;

  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope,
    regulatory_metric_id, message, is_blocking)
  SELECT v.return_filing_id, _version_id, 'WARNING', 'METRIC_NOT_AVAILABLE', 'METRIC',
         mv.regulatory_metric_id,
         'A measurement could not be determined for this period: ' || m.name, false
    FROM public.return_metric_values mv
    JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
   WHERE mv.return_filing_version_id = _version_id AND mv.availability <> 'AVAILABLE';

  SELECT count(*) FILTER (WHERE severity = 'ERROR'), count(*) FILTER (WHERE severity = 'WARNING')
    INTO v_errors, v_warnings
    FROM public.return_filing_validation_results WHERE return_filing_version_id = _version_id;

  RETURN jsonb_build_object('errors', v_errors, 'warnings', v_warnings,
                            'can_submit', v_errors = 0,
                            'sealed', false, 'results_on_record', true);
END $function$;
