-- Fix 5 of 12 — Returns form checks (RET-07).
-- Two governed commands for return_form_validation_rules. No table, policy,
-- table grant or business row is changed. returns_validate_filing is untouched.

-- Fields of the form version that is serving now (mirrors pickServedVersion):
-- published, start date reached, highest version inside its window, else the
-- highest started one. A draft or scheduled version is never used.
CREATE OR REPLACE FUNCTION public.returns_form_check_fields(_form_template_id uuid)
RETURNS TABLE(form_version_id uuid, field_name text, field_type text, label text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
  WITH served AS (
    SELECT v.id, v.schema_snapshot
      FROM public.form_versions v
     WHERE v.template_id = _form_template_id
       AND v.status = 'published'
       AND (v.effective_from IS NULL OR v.effective_from <= now())
     ORDER BY (v.effective_until IS NULL OR v.effective_until::date >= CURRENT_DATE) DESC,
              v.version DESC
     LIMIT 1
  )
  SELECT s.id,
         COALESCE(fld->>'fieldName', fld->>'field_name'),
         COALESCE(fld->>'type', fld->>'field_type'),
         fld->>'label'
    FROM served s,
         jsonb_array_elements(CASE WHEN jsonb_typeof(s.schema_snapshot) = 'array'
                                   THEN s.schema_snapshot ELSE '[]'::jsonb END) sec,
         jsonb_array_elements(CASE WHEN jsonb_typeof(sec->'fields') = 'array'
                                   THEN sec->'fields' ELSE '[]'::jsonb END) fld
   WHERE COALESCE(fld->>'fieldName', fld->>'field_name') IS NOT NULL;
$fn$;
REVOKE ALL ON FUNCTION public.returns_form_check_fields(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_form_check_fields(uuid) TO service_role;

-- Permission plus regulator scope for the regulator that owns the form.
CREATE OR REPLACE FUNCTION public.returns_config_scope_require(_form_template_id uuid)
RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
DECLARE v_regulator uuid; v_found boolean;
BEGIN
  PERFORM public.returns_require('manage_config');
  SELECT true, t.regulator_id INTO v_found, v_regulator
    FROM public.form_templates t WHERE t.id = _form_template_id;
  IF v_found IS NOT TRUE THEN
    RAISE EXCEPTION 'The form for this check was not found' USING ERRCODE = 'P0002';
  END IF;
  IF public.is_super_admin(auth.uid()) THEN RETURN; END IF;
  IF v_regulator IS NULL THEN
    RAISE EXCEPTION 'This form has no regulator recorded; only a Super Administrator can manage its checks'
      USING ERRCODE = '42501';
  END IF;
  IF NOT public.regulatory_scope_allows(auth.uid(), 'returns_management', 'manage_config',
                                        v_regulator, NULL::uuid, NULL::uuid, NULL::uuid, NULL::uuid) THEN
    RAISE EXCEPTION 'This form belongs to a regulator outside your scope' USING ERRCODE = '42501';
  END IF;
END $fn$;
REVOKE ALL ON FUNCTION public.returns_config_scope_require(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_config_scope_require(uuid) TO service_role;

-- Numeric field options of the serving version, for the Form checks dialog.
CREATE OR REPLACE FUNCTION public.returns_form_check_field_options(_form_template_id uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
DECLARE v_fields jsonb;
BEGIN
  PERFORM public.returns_config_scope_require(_form_template_id);
  SELECT COALESCE(jsonb_agg(jsonb_build_object('field_name', f.field_name, 'field_type', f.field_type,
                                               'label', f.label) ORDER BY f.field_name)
                  FILTER (WHERE f.field_type IN ('number','decimal','calculated')), '[]'::jsonb)
    INTO v_fields
    FROM public.returns_form_check_fields(_form_template_id) f;
  RETURN jsonb_build_object(
    'has_published_version', EXISTS (
      SELECT 1 FROM public.form_versions v
       WHERE v.template_id = _form_template_id AND v.status = 'published'
         AND (v.effective_from IS NULL OR v.effective_from <= now())),
    'fields', v_fields);
END $fn$;
REVOKE ALL ON FUNCTION public.returns_form_check_field_options(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_form_check_field_options(uuid) TO authenticated, service_role;

-- Create or edit a form check.
CREATE OR REPLACE FUNCTION public.returns_save_form_check(_payload jsonb)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $fn$
DECLARE
  v_id uuid := NULLIF(_payload->>'id','')::uuid;
  v_before public.return_form_validation_rules%ROWTYPE;
  v_after  public.return_form_validation_rules%ROWTYPE;
  v_form uuid;
  v_form_type text;
  v_code text;
  v_label text := btrim(COALESCE(_payload->>'label',''));
  v_message text := btrim(COALESCE(_payload->>'message_template',''));
  v_lhs text := btrim(COALESCE(_payload->>'lhs_field',''));
  v_rhs text[];
  v_tolerance numeric;
  v_severity text := upper(btrim(COALESCE(_payload->>'severity','ERROR')));
  v_field text;
  v_type text;
BEGIN
  PERFORM public.returns_require('manage_config');
  IF _payload IS NULL OR jsonb_typeof(_payload) <> 'object' THEN
    RAISE EXCEPTION 'Form check details are required' USING ERRCODE = '22023';
  END IF;

  IF v_id IS NOT NULL THEN
    SELECT * INTO v_before FROM public.return_form_validation_rules WHERE id = v_id FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'This form check was not found' USING ERRCODE = 'P0002';
    END IF;
    v_form := v_before.form_template_id;
    v_code := v_before.rule_code;
    IF NULLIF(_payload->>'form_template_id','') IS NOT NULL
       AND (_payload->>'form_template_id')::uuid <> v_form THEN
      RAISE EXCEPTION 'The form of an existing check cannot be changed' USING ERRCODE = '22023';
    END IF;
    IF NULLIF(btrim(_payload->>'rule_code'),'') IS NOT NULL
       AND upper(btrim(_payload->>'rule_code')) <> v_code THEN
      RAISE EXCEPTION 'The code of an existing check cannot be changed' USING ERRCODE = '22023';
    END IF;
  ELSE
    v_form := NULLIF(_payload->>'form_template_id','')::uuid;
    IF v_form IS NULL THEN
      RAISE EXCEPTION 'A form is required' USING ERRCODE = '22023';
    END IF;
    v_code := upper(btrim(COALESCE(_payload->>'rule_code','')));
  END IF;

  PERFORM public.returns_config_scope_require(v_form);

  SELECT t.form_type INTO v_form_type FROM public.form_templates t WHERE t.id = v_form;
  IF v_form_type NOT IN ('return','returns') THEN
    RAISE EXCEPTION 'Form checks can only be added to return forms' USING ERRCODE = '22023';
  END IF;

  IF v_id IS NULL THEN
    IF v_code !~ '^[A-Z][A-Z0-9_]{2,63}$' THEN
      RAISE EXCEPTION 'Code must be 3 to 64 characters: capital letters, digits and underscores, starting with a letter'
        USING ERRCODE = '22023';
    END IF;
    IF EXISTS (SELECT 1 FROM public.return_form_validation_rules
                WHERE form_template_id = v_form AND rule_code = v_code) THEN
      RAISE EXCEPTION 'A check with code % already exists on this form', v_code USING ERRCODE = '23505';
    END IF;
  END IF;

  IF length(v_label) < 3 OR length(v_label) > 200 THEN
    RAISE EXCEPTION 'Name must be between 3 and 200 characters' USING ERRCODE = '22023';
  END IF;
  IF length(v_message) < 10 OR length(v_message) > 1000 THEN
    RAISE EXCEPTION 'Message must be between 10 and 1000 characters' USING ERRCODE = '22023';
  END IF;
  IF v_severity NOT IN ('ERROR','WARNING') THEN
    RAISE EXCEPTION 'Severity must be ERROR or WARNING' USING ERRCODE = '22023';
  END IF;

  BEGIN
    v_tolerance := COALESCE(NULLIF(btrim(_payload->>'tolerance'),'')::numeric, 0.01);
  EXCEPTION WHEN others THEN
    RAISE EXCEPTION 'Tolerance must be a number' USING ERRCODE = '22023';
  END;
  IF v_tolerance < 0 OR v_tolerance > 1000000000 THEN
    RAISE EXCEPTION 'Tolerance must be zero or more' USING ERRCODE = '22023';
  END IF;

  IF v_lhs = '' THEN
    RAISE EXCEPTION 'A total field is required' USING ERRCODE = '22023';
  END IF;
  IF jsonb_typeof(_payload->'rhs_fields') IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'At least one field to add up is required' USING ERRCODE = '22023';
  END IF;
  SELECT array_agg(btrim(x) ORDER BY ord) INTO v_rhs
    FROM jsonb_array_elements_text(_payload->'rhs_fields') WITH ORDINALITY AS e(x, ord)
   WHERE btrim(x) <> '';
  IF v_rhs IS NULL OR cardinality(v_rhs) < 1 THEN
    RAISE EXCEPTION 'At least one field to add up is required' USING ERRCODE = '22023';
  END IF;
  IF cardinality(v_rhs) > 20 THEN
    RAISE EXCEPTION 'No more than 20 fields can be added up in one check' USING ERRCODE = '22023';
  END IF;
  IF (SELECT count(DISTINCT x) FROM unnest(v_rhs) x) <> cardinality(v_rhs) THEN
    RAISE EXCEPTION 'A field can be added up only once' USING ERRCODE = '22023';
  END IF;
  IF v_lhs = ANY (v_rhs) THEN
    RAISE EXCEPTION 'The total field ''%'' cannot also be one of the fields added up', v_lhs
      USING ERRCODE = '22023';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.form_versions v
                  WHERE v.template_id = v_form AND v.status = 'published'
                    AND (v.effective_from IS NULL OR v.effective_from <= now())) THEN
    RAISE EXCEPTION 'This form has no published version' USING ERRCODE = '22023';
  END IF;
  FOREACH v_field IN ARRAY array_prepend(v_lhs, v_rhs) LOOP
    v_type := NULL;
    SELECT f.field_type INTO v_type
      FROM public.returns_form_check_fields(v_form) f WHERE f.field_name = v_field LIMIT 1;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Field ''%'' is not on the published version of this form', v_field
        USING ERRCODE = '22023';
    END IF;
    IF v_type IS NULL OR v_type NOT IN ('number','decimal','calculated') THEN
      RAISE EXCEPTION 'Field ''%'' is not a number field', v_field USING ERRCODE = '22023';
    END IF;
  END LOOP;

  IF v_id IS NULL THEN
    INSERT INTO public.return_form_validation_rules(
      form_template_id, rule_code, label, message_template, expression,
      lhs_field, rhs_fields, tolerance, severity, is_blocking, is_active)
    VALUES (v_form, v_code, v_label, v_message,
            v_lhs || ' = ' || array_to_string(v_rhs, ' + '),
            v_lhs, v_rhs, v_tolerance, v_severity, v_severity = 'ERROR',
            COALESCE((_payload->>'is_active')::boolean, true))
    RETURNING * INTO v_after;
    PERFORM public.create_audit_log('return_form_check', v_after.id, 'RETURN_FORM_CHECK_CREATED',
      jsonb_build_object('form_template_id', v_form, 'rule_code', v_code,
                         'before', NULL, 'after', to_jsonb(v_after)));
    RETURN v_after.id;
  END IF;

  IF v_before.label = v_label AND v_before.message_template = v_message
     AND v_before.lhs_field = v_lhs AND v_before.rhs_fields = v_rhs
     AND v_before.tolerance = v_tolerance AND v_before.severity = v_severity
     AND v_before.is_blocking = (v_severity = 'ERROR')
     AND v_before.expression = v_lhs || ' = ' || array_to_string(v_rhs, ' + ') THEN
    RAISE EXCEPTION 'Nothing was changed' USING ERRCODE = '22023';
  END IF;

  UPDATE public.return_form_validation_rules SET
    label = v_label, message_template = v_message,
    expression = v_lhs || ' = ' || array_to_string(v_rhs, ' + '),
    lhs_field = v_lhs, rhs_fields = v_rhs, tolerance = v_tolerance,
    severity = v_severity, is_blocking = (v_severity = 'ERROR')
   WHERE id = v_id
  RETURNING * INTO v_after;
  PERFORM public.create_audit_log('return_form_check', v_id, 'RETURN_FORM_CHECK_UPDATED',
    jsonb_build_object('form_template_id', v_form, 'rule_code', v_code,
                       'before', to_jsonb(v_before), 'after', to_jsonb(v_after)));
  RETURN v_id;
END $fn$;
REVOKE ALL ON FUNCTION public.returns_save_form_check(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_save_form_check(jsonb) TO authenticated, service_role;

-- Activate or deactivate a form check. Deactivating needs a reason.
CREATE OR REPLACE FUNCTION public.returns_set_form_check_active(
  _check_id uuid, _active boolean, _reason text DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $fn$
DECLARE
  v_row public.return_form_validation_rules%ROWTYPE;
  v_reason text := NULLIF(btrim(COALESCE(_reason,'')), '');
BEGIN
  PERFORM public.returns_require('manage_config');
  IF _check_id IS NULL OR _active IS NULL THEN
    RAISE EXCEPTION 'A form check and the wanted state are required' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_row FROM public.return_form_validation_rules WHERE id = _check_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'This form check was not found' USING ERRCODE = 'P0002';
  END IF;
  PERFORM public.returns_config_scope_require(v_row.form_template_id);
  IF v_row.is_active = _active THEN
    RAISE EXCEPTION 'This form check is already %', CASE WHEN _active THEN 'active' ELSE 'inactive' END
      USING ERRCODE = '22023';
  END IF;
  IF NOT _active AND (v_reason IS NULL OR length(v_reason) < 10) THEN
    RAISE EXCEPTION 'A reason of at least 10 characters is required to deactivate a form check'
      USING ERRCODE = '22023';
  END IF;
  IF length(COALESCE(v_reason,'')) > 1000 THEN
    RAISE EXCEPTION 'The reason must be 1000 characters or fewer' USING ERRCODE = '22023';
  END IF;
  UPDATE public.return_form_validation_rules SET is_active = _active WHERE id = _check_id;
  PERFORM public.create_audit_log('return_form_check', _check_id,
    CASE WHEN _active THEN 'RETURN_FORM_CHECK_ACTIVATED' ELSE 'RETURN_FORM_CHECK_DEACTIVATED' END,
    jsonb_build_object('form_template_id', v_row.form_template_id, 'rule_code', v_row.rule_code,
                       'before', jsonb_build_object('is_active', v_row.is_active),
                       'after', jsonb_build_object('is_active', _active),
                       'reason', v_reason));
END $fn$;
REVOKE ALL ON FUNCTION public.returns_set_form_check_active(uuid, boolean, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_set_form_check_active(uuid, boolean, text) TO authenticated, service_role;