CREATE OR REPLACE FUNCTION public.form_schema_contains_field(_schema jsonb)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
SET search_path TO 'public'
AS $function$
  WITH roots AS (
    SELECT _schema AS sections
    WHERE jsonb_typeof(_schema) = 'array'
    UNION ALL
    SELECT _schema->'sections'
    WHERE jsonb_typeof(_schema) = 'object'
      AND jsonb_typeof(_schema->'sections') = 'array'
  ),
  section_items AS (
    SELECT s.value AS section
    FROM roots r
    CROSS JOIN LATERAL jsonb_array_elements(r.sections) s
  ),
  direct_fields AS (
    SELECT f.value AS field
    FROM section_items si
    CROSS JOIN LATERAL jsonb_array_elements(
      CASE WHEN jsonb_typeof(si.section->'fields') = 'array'
        THEN si.section->'fields' ELSE '[]'::jsonb END
    ) f
  ),
  row_items AS (
    SELECT r.value AS row
    FROM section_items si
    CROSS JOIN LATERAL jsonb_array_elements(
      CASE WHEN jsonb_typeof(si.section->'rows') = 'array'
        THEN si.section->'rows' ELSE '[]'::jsonb END
    ) r
  ),
  row_fields AS (
    SELECT f.value AS field
    FROM row_items ri
    CROSS JOIN LATERAL jsonb_array_elements(
      CASE WHEN jsonb_typeof(ri.row->'fields') = 'array'
        THEN ri.row->'fields' ELSE '[]'::jsonb END
    ) f
  )
  SELECT EXISTS (SELECT 1 FROM direct_fields WHERE jsonb_typeof(field) = 'object')
      OR EXISTS (SELECT 1 FROM row_fields WHERE jsonb_typeof(field) = 'object');
$function$;

CREATE OR REPLACE FUNCTION public.form_version_require_field()
RETURNS trigger
LANGUAGE plpgsql
SET search_path TO 'public'
AS $function$
BEGIN
  IF NOT public.form_schema_contains_field(NEW.schema_snapshot) THEN
    RAISE EXCEPTION 'Please add at least one field before saving the form.' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END
$function$;

DROP TRIGGER IF EXISTS trg_form_version_require_field ON public.form_versions;
CREATE TRIGGER trg_form_version_require_field
BEFORE INSERT OR UPDATE OF schema_snapshot ON public.form_versions
FOR EACH ROW EXECUTE FUNCTION public.form_version_require_field();

CREATE OR REPLACE FUNCTION public.form_save_draft(_template_id uuid, _fields jsonb, _change_notes text DEFAULT NULL, _version_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_version record; v_f jsonb; v_def_id uuid; v_next int; v_key text;
BEGIN
  PERFORM public.wb_require('form_management','edit');
  IF _fields IS NOT NULL AND NOT EXISTS (
    SELECT 1
    FROM jsonb_array_elements(
      CASE WHEN jsonb_typeof(_fields) = 'array' THEN _fields ELSE '[]'::jsonb END
    ) f
    WHERE jsonb_typeof(f.value) = 'object'
  ) THEN
    RAISE EXCEPTION 'Please add at least one field before saving the form.' USING ERRCODE = '23514';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.form_templates WHERE id = _template_id) THEN
    RAISE EXCEPTION 'Form definition not found';
  END IF;

  IF _version_id IS NOT NULL THEN
    SELECT * INTO v_version FROM public.form_versions WHERE id = _version_id FOR UPDATE;
    IF v_version.status = 'published' THEN
      RAISE EXCEPTION 'Published form versions are immutable; branch a new version instead';
    END IF;
  ELSE
    SELECT * INTO v_version FROM public.form_versions
      WHERE template_id = _template_id AND status = 'draft'
      ORDER BY version DESC LIMIT 1 FOR UPDATE;
  END IF;

  IF v_version.id IS NULL THEN
    SELECT COALESCE(MAX(version),0) + 1 INTO v_next FROM public.form_versions WHERE template_id = _template_id;
    INSERT INTO public.form_versions (template_id, version, status, change_notes, created_by, schema_snapshot)
    VALUES (_template_id, v_next, 'draft', _change_notes, auth.uid(), COALESCE(_fields,'[]'::jsonb))
    RETURNING * INTO v_version;
  ELSE
    UPDATE public.form_versions
       SET schema_snapshot = COALESCE(_fields, schema_snapshot),
           change_notes = COALESCE(_change_notes, change_notes)
     WHERE id = v_version.id RETURNING * INTO v_version;
    DELETE FROM public.form_fields WHERE version_id = v_version.id;
  END IF;

  FOR v_f IN SELECT * FROM jsonb_array_elements(COALESCE(_fields,'[]'::jsonb)) LOOP
    v_key := COALESCE(NULLIF(v_f->>'field_key',''), NULLIF(v_f->>'field_name',''));
    v_def_id := NULL;
    IF v_key IS NOT NULL THEN
      SELECT id INTO v_def_id FROM public.form_field_definitions
       WHERE template_id = _template_id AND field_key = v_key;
      IF v_def_id IS NULL THEN
        INSERT INTO public.form_field_definitions (template_id, field_key, data_concept_id, label_hint)
        VALUES (_template_id, v_key, NULLIF(v_f->>'data_concept_id','')::uuid, v_f->>'label')
        RETURNING id INTO v_def_id;
      ELSE
        UPDATE public.form_field_definitions
           SET data_concept_id = COALESCE(NULLIF(v_f->>'data_concept_id','')::uuid, data_concept_id),
               label_hint = COALESCE(v_f->>'label', label_hint)
         WHERE id = v_def_id;
      END IF;
    END IF;

    INSERT INTO public.form_fields (version_id, form_field_definition_id, section_id, section_title,
      section_order, field_type, label, field_name, required, placeholder, help_text, default_value,
      options, validation, sort_order, calculated_expression)
    VALUES (v_version.id, v_def_id, v_f->>'section_id', v_f->>'section_title',
      COALESCE((v_f->>'section_order')::int,0), COALESCE(v_f->>'field_type','text'), v_f->>'label', v_key,
      COALESCE((v_f->>'required')::boolean,false), v_f->>'placeholder', v_f->>'help_text', v_f->>'default_value',
      v_f->'options', v_f->'validation', COALESCE((v_f->>'sort_order')::int,0), v_f->>'calculated_expression');
  END LOOP;

  PERFORM public.create_audit_log(auth.uid(),'form.definition.updated','form_version', v_version.id::text, NULL,
    jsonb_build_object('template_id',_template_id,'version',v_version.version), NULL);
  RETURN jsonb_build_object('success',true,'version_id',v_version.id,'version',v_version.version);
END $$;