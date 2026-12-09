-- Returns form checks managed on screen (RET-07), 2026-12-07. No business rows are changed.
-- Rollback: .lovable/reviews/returns-prudential-fix/0091-form-checks.ROLLBACK.sql
--
-- RET-07  The financial checks that submission enforces (return_form_validation_rules, read by
--         returns_validate_filing) could only be seeded by migration; the "Validations" screen edited the
--         legacy table instead. These two commands let configuration staff maintain the enforced checks,
--         with validation and an audit record of every change.

CREATE OR REPLACE FUNCTION public.returns_save_form_check(
  _id uuid,
  _form_template_id uuid,
  _rule_code text,
  _label text,
  _message_template text,
  _lhs_field text,
  _rhs_fields text[],
  _tolerance numeric DEFAULT 0.01,
  _severity text DEFAULT 'ERROR',
  _is_blocking boolean DEFAULT true,
  _is_active boolean DEFAULT true)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_before jsonb; v_id uuid; v_rhs text[]; v_code text := upper(btrim(COALESCE(_rule_code, '')));
        v_known text[]; v_unknown text[];
BEGIN
  PERFORM public.returns_require('manage_config');

  IF _form_template_id IS NULL OR NOT EXISTS (SELECT 1 FROM public.form_templates WHERE id = _form_template_id) THEN
    RAISE EXCEPTION 'Choose the form this check applies to' USING ERRCODE = '22023';
  END IF;
  IF v_code !~ '^[A-Z0-9_]{2,40}$' THEN
    RAISE EXCEPTION 'The check code must be 2 to 40 letters, digits or underscores' USING ERRCODE = '22023';
  END IF;
  IF COALESCE(length(btrim(_label)), 0) < 3 THEN
    RAISE EXCEPTION 'Give the check a name of at least 3 characters' USING ERRCODE = '22023';
  END IF;
  IF COALESCE(length(btrim(_message_template)), 0) < 10 THEN
    RAISE EXCEPTION 'Write the message the filer sees (at least 10 characters)' USING ERRCODE = '22023';
  END IF;
  IF COALESCE(btrim(_lhs_field), '') = '' THEN
    RAISE EXCEPTION 'Choose the total field to check' USING ERRCODE = '22023';
  END IF;
  SELECT array_agg(DISTINCT btrim(x)) INTO v_rhs FROM unnest(COALESCE(_rhs_fields, '{}'::text[])) x WHERE btrim(x) <> '';
  IF v_rhs IS NULL OR cardinality(v_rhs) = 0 THEN
    RAISE EXCEPTION 'List at least one field that should add up to the total' USING ERRCODE = '22023';
  END IF;
  IF btrim(_lhs_field) = ANY (v_rhs) THEN
    RAISE EXCEPTION 'The total field cannot also be one of the parts' USING ERRCODE = '22023';
  END IF;
  IF _tolerance IS NULL OR _tolerance < 0 THEN
    RAISE EXCEPTION 'The tolerance cannot be negative' USING ERRCODE = '22023';
  END IF;
  IF _severity NOT IN ('ERROR','WARNING') THEN
    RAISE EXCEPTION 'Severity must be ERROR or WARNING' USING ERRCODE = '22023';
  END IF;
  IF _severity = 'WARNING' AND _is_blocking THEN
    RAISE EXCEPTION 'A warning cannot block submission; use ERROR for a blocking check' USING ERRCODE = '22023';
  END IF;

  -- When the form's fields are catalogued, every named field must exist on it.
  SELECT array_agg(fd.field_key) INTO v_known
    FROM public.form_field_definitions fd WHERE fd.template_id = _form_template_id AND fd.is_active;
  IF v_known IS NOT NULL THEN
    SELECT array_agg(f) INTO v_unknown FROM unnest(array_append(v_rhs, btrim(_lhs_field))) f WHERE NOT (f = ANY (v_known));
    IF v_unknown IS NOT NULL THEN
      RAISE EXCEPTION 'These fields are not on the selected form: %', array_to_string(v_unknown, ', ') USING ERRCODE = '22023';
    END IF;
  END IF;

  IF _id IS NOT NULL THEN
    SELECT to_jsonb(r) INTO v_before FROM public.return_form_validation_rules r WHERE r.id = _id FOR UPDATE;
    IF v_before IS NULL THEN RAISE EXCEPTION 'Form check not found'; END IF;
    UPDATE public.return_form_validation_rules
       SET form_template_id = _form_template_id, rule_code = v_code, label = btrim(_label),
           message_template = btrim(_message_template), lhs_field = btrim(_lhs_field), rhs_fields = v_rhs,
           expression = btrim(_lhs_field) || ' = ' || array_to_string(v_rhs, ' + '),
           tolerance = _tolerance, severity = _severity, is_blocking = _is_blocking,
           is_active = COALESCE(_is_active, true), updated_at = now()
     WHERE id = _id
    RETURNING id INTO v_id;
  ELSE
    INSERT INTO public.return_form_validation_rules(form_template_id, rule_code, label, message_template, expression,
        lhs_field, rhs_fields, tolerance, severity, is_blocking, is_active)
    VALUES (_form_template_id, v_code, btrim(_label), btrim(_message_template),
            btrim(_lhs_field) || ' = ' || array_to_string(v_rhs, ' + '),
            btrim(_lhs_field), v_rhs, _tolerance, _severity, _is_blocking, COALESCE(_is_active, true))
    RETURNING id INTO v_id;
  END IF;

  PERFORM public.create_audit_log('return_form_validation_rule', v_id,
    CASE WHEN _id IS NULL THEN 'CREATE' ELSE 'UPDATE' END,
    jsonb_build_object('before', v_before,
                       'after', (SELECT to_jsonb(r) FROM public.return_form_validation_rules r WHERE r.id = v_id)));
  RETURN v_id;
EXCEPTION WHEN unique_violation THEN
  RAISE EXCEPTION 'A check with code % already exists on this form', v_code USING ERRCODE = '23505';
END $$;
REVOKE ALL ON FUNCTION public.returns_save_form_check(uuid, uuid, text, text, text, text, text[], numeric, text, boolean, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_save_form_check(uuid, uuid, text, text, text, text, text[], numeric, text, boolean, boolean) TO authenticated;

CREATE OR REPLACE FUNCTION public.returns_set_form_check_active(_id uuid, _is_active boolean, _reason text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_old boolean;
BEGIN
  PERFORM public.returns_require('manage_config');
  IF COALESCE(length(btrim(_reason)), 0) < 10 THEN
    RAISE EXCEPTION 'Please record a reason of at least 10 characters' USING ERRCODE = '22023';
  END IF;
  SELECT is_active INTO v_old FROM public.return_form_validation_rules WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Form check not found'; END IF;
  UPDATE public.return_form_validation_rules SET is_active = _is_active, updated_at = now() WHERE id = _id;
  PERFORM public.create_audit_log('return_form_validation_rule', _id,
    CASE WHEN _is_active THEN 'ACTIVATE' ELSE 'DEACTIVATE' END,
    jsonb_build_object('was_active', v_old, 'reason', btrim(_reason)));
END $$;
REVOKE ALL ON FUNCTION public.returns_set_form_check_active(uuid, boolean, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_set_form_check_active(uuid, boolean, text) TO authenticated;
