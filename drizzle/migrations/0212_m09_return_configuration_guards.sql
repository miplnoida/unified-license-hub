CREATE OR REPLACE FUNCTION public.returns_save_definition(_payload jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_id uuid := NULLIF(_payload->>'id','')::uuid;
BEGIN
  PERFORM public.returns_require('manage_config');
  IF COALESCE(_payload->>'code','') = '' OR COALESCE(_payload->>'name','') = '' THEN
    RAISE EXCEPTION 'Code and name are required';
  END IF;
  IF _payload->>'frequency' IS NOT NULL AND _payload->>'frequency' NOT IN
     ('MONTHLY','QUARTERLY','SEMI_ANNUAL','ANNUAL','EVENT_DRIVEN','AD_HOC') THEN
    RAISE EXCEPTION 'FREQUENCY_INVALID: choose a frequency from the list' USING ERRCODE = '22023';
  END IF;
  IF _payload->>'due_days_after_period_end' IS NOT NULL
     AND ((_payload->>'due_days_after_period_end') !~ '^[0-9]{1,4}$') THEN
    RAISE EXCEPTION 'DUE_DAYS_INVALID: due days must be a whole number from 0 to 9999' USING ERRCODE = '22023';
  END IF;
  IF NULLIF(_payload->>'effective_to','') IS NOT NULL
     AND NULLIF(_payload->>'effective_to','')::date
         < COALESCE(NULLIF(_payload->>'effective_from','')::date,
                    (SELECT d.effective_from FROM public.return_definitions d WHERE d.id = v_id), CURRENT_DATE) THEN
    RAISE EXCEPTION 'EFFECTIVE_DATES_INVALID: the end date cannot be before the start date' USING ERRCODE = '22023';
  END IF;
  IF EXISTS (SELECT 1 FROM public.return_definitions d
              WHERE d.code = upper(_payload->>'code') AND (v_id IS NULL OR d.id <> v_id)) THEN
    RAISE EXCEPTION 'DEFINITION_CODE_TAKEN: another return already uses the code %', upper(_payload->>'code')
      USING ERRCODE = '23505';
  END IF;

  IF v_id IS NULL THEN
    INSERT INTO public.return_definitions(
      code, name, description, regulator_id, frequency, filing_basis, consolidation_basis,
      currency_basis, due_days_after_period_end, requires_declaration, declaration_text,
      status, effective_from, effective_to, created_by)
    VALUES (
      upper(_payload->>'code'), _payload->>'name', _payload->>'description',
      NULLIF(_payload->>'regulator_id','')::uuid,
      COALESCE(_payload->>'frequency','QUARTERLY'),
      COALESCE(_payload->>'filing_basis','SOLO'),
      _payload->>'consolidation_basis', _payload->>'currency_basis',
      COALESCE((_payload->>'due_days_after_period_end')::int, 30),
      COALESCE((_payload->>'requires_declaration')::boolean, true),
      _payload->>'declaration_text',
      COALESCE(_payload->>'status','DRAFT'),
      COALESCE(NULLIF(_payload->>'effective_from','')::date, CURRENT_DATE),
      NULLIF(_payload->>'effective_to','')::date, auth.uid())
    RETURNING id INTO v_id;
  ELSE
    IF EXISTS (SELECT 1 FROM public.return_definitions d
                WHERE d.id = v_id AND d.code <> upper(_payload->>'code')
                  AND EXISTS (SELECT 1 FROM public.return_filings f WHERE f.return_definition_id = v_id)) THEN
      RAISE EXCEPTION 'Definition code is immutable once filings exist';
    END IF;
    UPDATE public.return_definitions SET
      code = upper(_payload->>'code'), name = _payload->>'name',
      description = _payload->>'description',
      regulator_id = NULLIF(_payload->>'regulator_id','')::uuid,
      frequency = COALESCE(_payload->>'frequency', frequency),
      filing_basis = COALESCE(_payload->>'filing_basis', filing_basis),
      consolidation_basis = _payload->>'consolidation_basis',
      currency_basis = _payload->>'currency_basis',
      due_days_after_period_end = COALESCE((_payload->>'due_days_after_period_end')::int, due_days_after_period_end),
      requires_declaration = COALESCE((_payload->>'requires_declaration')::boolean, requires_declaration),
      declaration_text = _payload->>'declaration_text',
      status = COALESCE(_payload->>'status', status),
      is_active = COALESCE((_payload->>'is_active')::boolean, is_active),
      effective_from = COALESCE(NULLIF(_payload->>'effective_from','')::date, effective_from),
      effective_to = NULLIF(_payload->>'effective_to','')::date,
      updated_at = now()
    WHERE id = v_id;
  END IF;

  IF _payload ? 'forms' THEN
    DELETE FROM public.return_definition_forms WHERE return_definition_id = v_id;
    INSERT INTO public.return_definition_forms(
      return_definition_id, form_template_id, sequence, is_required, section_label, tab_name)
    SELECT v_id, (f->>'form_template_id')::uuid,
           COALESCE((f->>'sequence')::int, 1),
           COALESCE((f->>'is_required')::boolean, true),
           f->>'section_label', f->>'tab_name'
      FROM jsonb_array_elements(_payload->'forms') f;
  END IF;

  PERFORM public.create_audit_log('return_definition', v_id, 'SAVE', _payload);
  RETURN v_id;
END $function$;


CREATE OR REPLACE FUNCTION public.returns_save_obligation_rule(_payload jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_id uuid := NULLIF(_payload->>'id','')::uuid;
BEGIN
  PERFORM public.returns_require('manage_config');
  IF NULLIF(_payload->>'return_definition_id','') IS NULL THEN
    RAISE EXCEPTION 'A rule must belong to a return definition';
  END IF;
  IF COALESCE(btrim(_payload->>'code'),'') = '' OR COALESCE(btrim(_payload->>'name'),'') = '' THEN
    RAISE EXCEPTION 'RULE_CODE_NAME_REQUIRED: a rule needs a code and a name' USING ERRCODE = '22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.return_definitions d
                  WHERE d.id = (_payload->>'return_definition_id')::uuid) THEN
    RAISE EXCEPTION 'DEFINITION_NOT_FOUND: the return for this rule does not exist' USING ERRCODE = '22023';
  END IF;
  IF NULLIF(_payload->>'due_days_override','') IS NOT NULL
     AND (_payload->>'due_days_override') !~ '^[0-9]{1,4}$' THEN
    RAISE EXCEPTION 'DUE_DAYS_INVALID: due days must be a whole number from 0 to 9999' USING ERRCODE = '22023';
  END IF;
  IF NULLIF(_payload->>'effective_to','') IS NOT NULL
     AND NULLIF(_payload->>'effective_to','')::date
         < COALESCE(NULLIF(_payload->>'effective_from','')::date,
                    (SELECT r.effective_from FROM public.reporting_obligation_rules r WHERE r.id = v_id), CURRENT_DATE) THEN
    RAISE EXCEPTION 'EFFECTIVE_DATES_INVALID: the end date cannot be before the start date' USING ERRCODE = '22023';
  END IF;
  IF v_id IS NULL AND EXISTS (SELECT 1 FROM public.reporting_obligation_rules r
                               WHERE r.code = upper(_payload->>'code')) THEN
    RAISE EXCEPTION 'RULE_CODE_TAKEN: another rule already uses the code %', upper(_payload->>'code')
      USING ERRCODE = '23505';
  END IF;

  IF v_id IS NULL THEN
    INSERT INTO public.reporting_obligation_rules(
      return_definition_id, code, name, description, regulator_id, sector_id, sub_sector_id,
      category_id, license_type_id, classification_value_id, lifecycle_stage_id,
      requires_active_license, jurisdiction, priority, frequency_override, due_days_override,
      effective_from, effective_to, created_by)
    VALUES (
      (_payload->>'return_definition_id')::uuid, upper(_payload->>'code'), _payload->>'name',
      _payload->>'description', NULLIF(_payload->>'regulator_id','')::uuid,
      NULLIF(_payload->>'sector_id','')::uuid, NULLIF(_payload->>'sub_sector_id','')::uuid,
      NULLIF(_payload->>'category_id','')::uuid, NULLIF(_payload->>'license_type_id','')::uuid,
      NULLIF(_payload->>'classification_value_id','')::uuid, NULLIF(_payload->>'lifecycle_stage_id','')::uuid,
      COALESCE((_payload->>'requires_active_license')::boolean, true),
      _payload->>'jurisdiction', COALESCE((_payload->>'priority')::int, 100),
      NULLIF(_payload->>'frequency_override',''), NULLIF(_payload->>'due_days_override','')::int,
      COALESCE(NULLIF(_payload->>'effective_from','')::date, CURRENT_DATE),
      NULLIF(_payload->>'effective_to','')::date, auth.uid())
    RETURNING id INTO v_id;
  ELSE
    UPDATE public.reporting_obligation_rules SET
      name = _payload->>'name', description = _payload->>'description',
      regulator_id = NULLIF(_payload->>'regulator_id','')::uuid,
      sector_id = NULLIF(_payload->>'sector_id','')::uuid,
      sub_sector_id = NULLIF(_payload->>'sub_sector_id','')::uuid,
      category_id = NULLIF(_payload->>'category_id','')::uuid,
      license_type_id = NULLIF(_payload->>'license_type_id','')::uuid,
      classification_value_id = NULLIF(_payload->>'classification_value_id','')::uuid,
      lifecycle_stage_id = NULLIF(_payload->>'lifecycle_stage_id','')::uuid,
      requires_active_license = COALESCE((_payload->>'requires_active_license')::boolean, requires_active_license),
      jurisdiction = _payload->>'jurisdiction',
      priority = COALESCE((_payload->>'priority')::int, priority),
      frequency_override = NULLIF(_payload->>'frequency_override',''),
      due_days_override = NULLIF(_payload->>'due_days_override','')::int,
      effective_from = COALESCE(NULLIF(_payload->>'effective_from','')::date, effective_from),
      effective_to = NULLIF(_payload->>'effective_to','')::date,
      is_active = COALESCE((_payload->>'is_active')::boolean, is_active),
      updated_at = now()
    WHERE id = v_id;
  END IF;
  PERFORM public.create_audit_log('reporting_obligation_rule', v_id, 'SAVE', _payload);
  RETURN v_id;
END $function$;


CREATE OR REPLACE FUNCTION public.returns_save_definition_form(_payload jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_id uuid; v_type text;
BEGIN
  PERFORM public.returns_require('manage_config');
  v_id := NULLIF(_payload->>'id','')::uuid;
  IF _payload->>'return_definition_id' IS NULL OR _payload->>'form_template_id' IS NULL THEN
    RAISE EXCEPTION 'Return definition and form template are required';
  END IF;
  IF v_id IS NULL THEN
    SELECT t.form_type INTO v_type FROM public.form_templates t
     WHERE t.id = (_payload->>'form_template_id')::uuid;
    IF v_type IS NULL THEN
      RAISE EXCEPTION 'FORM_NOT_FOUND: the form does not exist' USING ERRCODE = '22023';
    END IF;
    IF v_type NOT IN ('return','returns') THEN
      RAISE EXCEPTION 'FORM_NOT_RETURN: only a return form can be assigned to a return' USING ERRCODE = '22023';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.form_versions v
                    WHERE v.template_id = (_payload->>'form_template_id')::uuid AND v.status = 'published') THEN
      RAISE EXCEPTION 'FORM_NOT_PUBLISHED: publish the form before assigning it to a return' USING ERRCODE = '22023';
    END IF;
    IF EXISTS (SELECT 1 FROM public.return_definition_forms f
                WHERE f.return_definition_id = (_payload->>'return_definition_id')::uuid
                  AND f.form_template_id = (_payload->>'form_template_id')::uuid
                  AND (f.effective_to IS NULL OR f.effective_to >= CURRENT_DATE)) THEN
      RAISE EXCEPTION 'FORM_ALREADY_ASSIGNED: this form is already assigned to the return' USING ERRCODE = '23505';
    END IF;
    INSERT INTO public.return_definition_forms(
      return_definition_id, form_template_id, sequence, is_required, section_label, tab_name, effective_from)
    VALUES (
      (_payload->>'return_definition_id')::uuid,
      (_payload->>'form_template_id')::uuid,
      COALESCE((_payload->>'sequence')::int, 1),
      COALESCE((_payload->>'is_required')::boolean, true),
      NULLIF(_payload->>'section_label',''),
      NULLIF(_payload->>'tab_name',''),
      COALESCE(NULLIF(_payload->>'effective_from','')::date, CURRENT_DATE))
    RETURNING id INTO v_id;
  ELSE
    UPDATE public.return_definition_forms SET
      sequence = COALESCE((_payload->>'sequence')::int, sequence),
      is_required = COALESCE((_payload->>'is_required')::boolean, is_required),
      section_label = NULLIF(_payload->>'section_label',''),
      tab_name = NULLIF(_payload->>'tab_name','')
     WHERE id = v_id;
  END IF;
  PERFORM public.create_audit_log('return_definition', (_payload->>'return_definition_id')::uuid,
    'RETURN_DEFINITION_FORM_SAVED', _payload);
  RETURN v_id;
END $function$;


CREATE OR REPLACE FUNCTION public.returns_set_definition_status(_definition_id uuid, _status text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE d record;
BEGIN
  PERFORM public.returns_require('manage_config');
  IF _status NOT IN ('DRAFT','ACTIVE','SUSPENDED','RETIRED') THEN
    RAISE EXCEPTION 'Unsupported definition status %', _status;
  END IF;
  SELECT * INTO d FROM public.return_definitions WHERE id = _definition_id FOR UPDATE;
  IF d.id IS NULL THEN RAISE EXCEPTION 'Return definition not found'; END IF;
  IF d.status = 'RETIRED' AND _status <> 'RETIRED' THEN
    RAISE EXCEPTION 'A retired return definition cannot be reactivated';
  END IF;
  IF _status = 'ACTIVE' AND d.status <> 'ACTIVE' AND NOT EXISTS (
       SELECT 1 FROM public.return_definition_forms f
        WHERE f.return_definition_id = _definition_id
          AND (f.effective_to IS NULL OR f.effective_to >= CURRENT_DATE)
          AND EXISTS (SELECT 1 FROM public.form_versions v
                       WHERE v.template_id = f.form_template_id AND v.status = 'published')) THEN
    RAISE EXCEPTION 'DEFINITION_NO_FORM: assign at least one published return form before activating this return'
      USING ERRCODE = '22023';
  END IF;
  UPDATE public.return_definitions
     SET status = _status,
         is_active = (_status = 'ACTIVE'),
         effective_to = CASE WHEN _status = 'RETIRED' THEN COALESCE(effective_to, CURRENT_DATE) ELSE effective_to END,
         updated_at = now()
   WHERE id = _definition_id;
  PERFORM public.create_audit_log('return_definition', _definition_id, 'RETURN_DEFINITION_STATUS',
    jsonb_build_object('from', d.status, 'to', _status));
  RETURN jsonb_build_object('id', _definition_id, 'status', _status);
END $function$;


CREATE OR REPLACE FUNCTION public.returns_open_filing(_period_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE p record; o record; d record; v_filing public.return_filings;
        v_version_id uuid; v_ref text; v_seq int;
BEGIN
  SELECT * INTO p FROM public.reporting_periods WHERE id = _period_id;
  IF p.id IS NULL THEN RAISE EXCEPTION 'Reporting period not found'; END IF;
  SELECT * INTO o FROM public.entity_reporting_obligations WHERE id = p.entity_reporting_obligation_id;
  SELECT * INTO d FROM public.return_definitions WHERE id = o.return_definition_id;

  IF NOT public.returns_can_prepare_obligation(o.id) THEN
    RAISE EXCEPTION 'You are not authorised to prepare returns for this entity' USING ERRCODE='42501';
  END IF;
  IF o.status <> 'ACTIVE' THEN RAISE EXCEPTION 'This reporting obligation is not active'; END IF;
  IF p.status = 'WAIVED' THEN RAISE EXCEPTION 'This period has been waived'; END IF;

  SELECT * INTO v_filing FROM public.return_filings WHERE reporting_period_id = _period_id;
  IF v_filing.id IS NULL THEN
    SELECT count(*) + 1 INTO v_seq FROM public.return_filings WHERE entity_id = o.entity_id;
    v_ref := 'FIL-' || to_char(now(),'YYYY') || '-' || lpad(v_seq::text, 6, '0') || '-' ||
             substr(replace(gen_random_uuid()::text,'-',''), 1, 4);
    INSERT INTO public.return_filings(
      filing_reference, entity_id, entity_reporting_obligation_id, reporting_period_id,
      return_definition_id, status, created_by)
    VALUES (v_ref, o.entity_id, o.id, p.id, d.id, 'DRAFT', auth.uid())
    RETURNING * INTO v_filing;
  END IF;

  -- F7-B: snapshot the authoritative filing currency at the canonical open point.
  PERFORM public.returns_snapshot_filing_currency(v_filing.id);

  SELECT id INTO v_version_id FROM public.return_filing_versions
   WHERE return_filing_id = v_filing.id AND status IN ('DRAFT','CORRECTION_REQUESTED')
   ORDER BY version_number DESC LIMIT 1;

  IF v_version_id IS NULL THEN
    INSERT INTO public.return_filing_versions(return_filing_id, version_number, status)
    VALUES (v_filing.id,
      COALESCE((SELECT max(version_number) FROM public.return_filing_versions
                 WHERE return_filing_id = v_filing.id), 0) + 1, 'DRAFT')
    RETURNING id INTO v_version_id;

    UPDATE public.return_filings
       SET current_version_number = (SELECT max(version_number) FROM public.return_filing_versions
                                      WHERE return_filing_id = v_filing.id),
           status = CASE WHEN status = 'ACCEPTED' THEN status ELSE 'DRAFT' END,
           updated_at = now()
     WHERE id = v_filing.id;

    INSERT INTO public.return_filing_form_requirements(
      return_filing_version_id, form_template_id, form_version_id, is_required, sequence, tab_name)
    SELECT v_version_id, df.form_template_id, fv.id, df.is_required, df.sequence,
           COALESCE(df.tab_name, df.section_label)
      FROM public.return_definition_forms df
      JOIN LATERAL (
        SELECT v.id FROM public.form_versions v
         WHERE v.template_id = df.form_template_id AND v.status = 'published'
           AND (v.effective_from IS NULL OR v.effective_from::date <= p.period_end)
         ORDER BY v.version DESC LIMIT 1) fv ON true
     WHERE df.return_definition_id = d.id
       AND df.effective_from <= p.period_end
       AND (df.effective_to IS NULL OR df.effective_to >= p.period_end)
    ON CONFLICT DO NOTHING;

    -- No assignment was in force at the period end (for example the form was assigned
    -- after the period closed): use the assignments in force today and the latest
    -- published version, so a return is never opened without its forms.
    IF NOT EXISTS (SELECT 1 FROM public.return_filing_form_requirements q
                    WHERE q.return_filing_version_id = v_version_id) THEN
      INSERT INTO public.return_filing_form_requirements(
        return_filing_version_id, form_template_id, form_version_id, is_required, sequence, tab_name)
      SELECT v_version_id, df.form_template_id, fv.id, df.is_required, df.sequence,
             COALESCE(df.tab_name, df.section_label)
        FROM public.return_definition_forms df
        JOIN LATERAL (
          SELECT v.id FROM public.form_versions v
           WHERE v.template_id = df.form_template_id AND v.status = 'published'
           ORDER BY (v.effective_from IS NULL OR v.effective_from::date <= p.period_end) DESC,
                    v.version DESC LIMIT 1) fv ON true
       WHERE df.return_definition_id = d.id
         AND df.effective_from <= CURRENT_DATE
         AND (df.effective_to IS NULL OR df.effective_to >= CURRENT_DATE)
      ON CONFLICT DO NOTHING;
    END IF;
  END IF;

  PERFORM public.create_audit_log('return_filing', v_filing.id, 'OPEN',
    jsonb_build_object('version_id', v_version_id, 'period', p.period_label));

  RETURN jsonb_build_object('filing_id', v_filing.id, 'filing_reference', v_filing.filing_reference,
                            'version_id', v_version_id);
END $function$;


CREATE OR REPLACE FUNCTION public.returns_form_template_options(_regulator_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(id uuid, name text, regulator_id uuid, latest_published_version integer)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.returns_require('manage_config');
  RETURN QUERY
  SELECT t.id, t.name, t.regulator_id,
         (SELECT max(v.version)::integer FROM public.form_versions v
           WHERE v.template_id = t.id AND v.status = 'published')
    FROM public.form_templates t
   WHERE t.form_type IN ('return','returns')
     AND (_regulator_id IS NULL OR t.regulator_id = _regulator_id)
     AND (public.is_super_admin(auth.uid())
          OR t.regulator_id IS NULL
          OR public.regulatory_scope_allows(auth.uid(), 'returns_management', 'manage_config',
                                            t.regulator_id, NULL::uuid, NULL::uuid, NULL::uuid, NULL::uuid))
   ORDER BY t.name;
END $function$;
REVOKE EXECUTE ON FUNCTION public.returns_form_template_options(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_form_template_options(uuid) TO authenticated, service_role;
