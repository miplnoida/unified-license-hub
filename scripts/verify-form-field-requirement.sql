\set ON_ERROR_STOP on

BEGIN;

DO $verify$
DECLARE
  v_template_id uuid := gen_random_uuid();
  v_version_id uuid := gen_random_uuid();
  v_saved jsonb := '[{"id":"section-1","title":"Details","fields":[{"id":"field-1","type":"text","fieldName":"applicant_name"}],"rows":[]}]'::jsonb;
  v_empty jsonb := '[{"id":"section-1","title":"Details","fields":[],"rows":[]}]'::jsonb;
  v_rejected boolean;
BEGIN
  IF public.form_schema_contains_field(v_empty) THEN
    RAISE EXCEPTION 'Empty sections were accepted';
  END IF;
  IF NOT public.form_schema_contains_field(v_saved) THEN
    RAISE EXCEPTION 'A section field was not recognized';
  END IF;
  IF NOT public.form_schema_contains_field('{"sections":[{"fields":[],"rows":[{"fields":[null,{"id":"field-1"}]}]}]}'::jsonb) THEN
    RAISE EXCEPTION 'A nested row field was not recognized';
  END IF;
  IF NOT public.form_schema_contains_field('[{"field_name":"applicant_name","field_type":"text"}]'::jsonb) THEN
    RAISE EXCEPTION 'The existing flat server-save field format was not recognized';
  END IF;

  INSERT INTO public.form_templates (id, name)
  VALUES (v_template_id, 'Temporary form-field rule verification');

  v_rejected := false;
  BEGIN
    INSERT INTO public.form_versions (id, template_id, version, schema_snapshot)
    VALUES (gen_random_uuid(), v_template_id, 1, v_empty);
  EXCEPTION WHEN OTHERS THEN
    v_rejected := SQLERRM = 'Please add at least one field before saving the form.';
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'Creating an empty version was not refused with the required message';
  END IF;

  INSERT INTO public.form_versions (id, template_id, version, schema_snapshot)
  VALUES (v_version_id, v_template_id, 1, v_saved);

  v_rejected := false;
  BEGIN
    UPDATE public.form_versions SET schema_snapshot = v_empty WHERE id = v_version_id;
  EXCEPTION WHEN OTHERS THEN
    v_rejected := SQLERRM = 'Please add at least one field before saving the form.';
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'Removing the last field was not refused with the required message';
  END IF;

  IF (SELECT schema_snapshot FROM public.form_versions WHERE id = v_version_id) IS DISTINCT FROM v_saved THEN
    RAISE EXCEPTION 'The previously saved version changed after the refused save';
  END IF;
END
$verify$;

ROLLBACK;
