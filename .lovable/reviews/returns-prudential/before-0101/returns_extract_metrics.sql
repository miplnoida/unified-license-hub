CREATE OR REPLACE FUNCTION public.returns_extract_metrics(_version_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
END $function$
;
