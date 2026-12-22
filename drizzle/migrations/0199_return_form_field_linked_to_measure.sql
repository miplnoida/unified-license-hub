CREATE OR REPLACE FUNCTION public.returns_bind_form_field_metric(_form_template_id uuid, _field_name text, _metric_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE v_field record; v_metric record; v_def uuid; v_other text;
BEGIN
  PERFORM public.returns_config_scope_require(_form_template_id);
  IF COALESCE(btrim(_field_name), '') = '' THEN
    RAISE EXCEPTION 'FIELD_REQUIRED: choose the form field that reports this measure' USING ERRCODE = '22023';
  END IF;
  SELECT f.field_type, f.label INTO v_field
    FROM public.returns_form_check_fields(_form_template_id) f
   WHERE f.field_name = _field_name LIMIT 1;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'FIELD_NOT_FOUND: this field is not on the published version of the form' USING ERRCODE = '22023';
  END IF;

  IF _metric_id IS NOT NULL THEN
    SELECT m.id, m.code, m.data_type, m.is_calculated, m.is_active INTO v_metric
      FROM public.regulatory_metrics m WHERE m.id = _metric_id;
    IF v_metric.id IS NULL THEN
      RAISE EXCEPTION 'MEASURE_NOT_FOUND: the measure does not exist' USING ERRCODE = '22023';
    END IF;
    IF NOT v_metric.is_active THEN
      RAISE EXCEPTION 'MEASURE_INACTIVE: an inactive measure cannot be linked to a form field' USING ERRCODE = '22023';
    END IF;
    IF v_metric.is_calculated THEN
      RAISE EXCEPTION 'MEASURE_CALCULATED: a calculated measure takes its value from its formula, not from a form field' USING ERRCODE = '22023';
    END IF;
    IF v_metric.data_type IN ('NUMERIC','INTEGER','PERCENTAGE','CURRENCY')
       AND COALESCE(v_field.field_type, '') NOT IN ('number','decimal','currency','calculated','percentage') THEN
      RAISE EXCEPTION 'FIELD_TYPE_MISMATCH: a number measure needs a number field' USING ERRCODE = '22023';
    END IF;
  END IF;

  SELECT d.id INTO v_def FROM public.form_field_definitions d
   WHERE d.template_id = _form_template_id AND d.field_key = _field_name;
  IF v_def IS NULL THEN
    IF _metric_id IS NULL THEN
      RETURN jsonb_build_object('linked', false);
    END IF;
    INSERT INTO public.form_field_definitions(template_id, field_key, label_hint, is_published, is_active)
    VALUES (_form_template_id, _field_name, v_field.label, true, true)
    RETURNING id INTO v_def;
  END IF;

  IF _metric_id IS NOT NULL THEN
    SELECT d.field_key INTO v_other FROM public.form_field_definitions d
     WHERE d.template_id = _form_template_id AND d.regulatory_metric_id = _metric_id AND d.id <> v_def LIMIT 1;
    IF v_other IS NOT NULL THEN
      RAISE EXCEPTION 'MEASURE_ALREADY_LINKED: this measure is already reported by another field of the same form (%)', v_other
        USING ERRCODE = '23505';
    END IF;
  END IF;

  UPDATE public.form_field_definitions
     SET regulatory_metric_id = _metric_id, updated_at = now()
   WHERE id = v_def;
  PERFORM public.create_audit_log('form_field_definition', v_def,
    CASE WHEN _metric_id IS NULL THEN 'UNBIND_METRIC' ELSE 'BIND_METRIC' END,
    jsonb_build_object('regulatory_metric_id', _metric_id, 'form_template_id', _form_template_id, 'field_name', _field_name));
  RETURN jsonb_build_object('linked', _metric_id IS NOT NULL, 'field_definition_id', v_def);
END $function$;

REVOKE ALL ON FUNCTION public.returns_bind_form_field_metric(uuid, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_bind_form_field_metric(uuid, text, uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.returns_metric_field_links(_metric_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.returns_require('manage_config');
  RETURN (
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
             'form_template_id', d.template_id, 'form_name', t.name,
             'field_name', d.field_key, 'label', d.label_hint) ORDER BY t.name, d.field_key), '[]'::jsonb)
      FROM public.form_field_definitions d
      JOIN public.form_templates t ON t.id = d.template_id
     WHERE d.regulatory_metric_id = _metric_id AND d.is_active);
END $function$;

REVOKE ALL ON FUNCTION public.returns_metric_field_links(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_metric_field_links(uuid) TO authenticated;