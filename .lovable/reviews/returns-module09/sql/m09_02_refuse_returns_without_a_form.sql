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

  -- Owner decision 2026-12-22: a return with no form attached is never submitted.
  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope, message, is_blocking)
  SELECT v.return_filing_id, _version_id, 'ERROR', 'NO_FORM_ATTACHED', 'FILING',
         'This return has no form attached, so it cannot be submitted. Please contact the regulator.', true
   WHERE NOT EXISTS (SELECT 1 FROM public.return_filing_form_requirements r
                      WHERE r.return_filing_version_id = _version_id);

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

  -- A draft opened before any form was attached picks up the forms now in force.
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

  PERFORM public.create_audit_log('return_filing', v_filing.id, 'OPEN',
    jsonb_build_object('version_id', v_version_id, 'period', p.period_label));

  RETURN jsonb_build_object('filing_id', v_filing.id, 'filing_reference', v_filing.filing_reference,
                            'version_id', v_version_id);
END $function$;


CREATE OR REPLACE FUNCTION public.legacy_return_submit(_return_id uuid, _ontime text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _before jsonb; _after jsonb; _status text; _ot text;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501'; END IF;
  SELECT to_jsonb(r) INTO _before FROM public.returns_filed r WHERE r.id=_return_id;
  IF _before IS NULL THEN RAISE EXCEPTION 'Return not found' USING ERRCODE='P0002'; END IF;
  IF NOT public.legacy_return_can_file(_uid, nullif(_before->>'entity_id','')::uuid, nullif(_before->>'on_behalf_of_licensee_id','')::uuid) THEN
    RAISE EXCEPTION 'You are not entitled to file this return' USING ERRCODE='42501';
  END IF;
  _status := upper(coalesce(_before->>'workflow_status',''));
  IF _status NOT IN ('TEMP','WIP','TBR','REJ') THEN
    RAISE EXCEPTION 'Return cannot be submitted from status %', _status USING ERRCODE='22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.return_configurations c
                  WHERE c.id = nullif(_before->>'return_configuration_id','')::uuid
                    AND (c.form_id IS NOT NULL
                         OR EXISTS (SELECT 1 FROM public.return_config_forms f
                                     WHERE f.return_configuration_id = c.id))) THEN
    RAISE EXCEPTION 'This return has no form attached, so it cannot be submitted. Please contact the regulator.' USING ERRCODE='22023';
  END IF;
  _ot := CASE WHEN upper(coalesce(_ontime,'')) IN ('ON_TIME','LATE') THEN upper(_ontime)
              WHEN nullif(_before->>'due_date','') IS NOT NULL
                   AND current_date > (_before->>'due_date')::date THEN 'LATE'
              ELSE 'ON_TIME' END;
  UPDATE public.returns_filed SET
    workflow_status='SUB', submit_date=now(), ontime_status=_ot::ontime_status_enum,
    updated_by=_uid, updated_at=now()
  WHERE id=_return_id RETURNING to_jsonb(returns_filed) INTO _after;
  PERFORM public.log_compliance_audit('WORKFLOW_TRANSITION'::compliance_audit_action,'legacy_return',_return_id::text,_before,_after,NULL);
  RETURN _after;
END; $function$;


CREATE OR REPLACE FUNCTION public.resubmit_return(_return_id uuid, _actor_id uuid, _comments text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_ret record;
  v_instance record;
  v_first_step uuid;
  v_closed_count int := 0;
BEGIN
  IF _actor_id IS NULL THEN
    RETURN jsonb_build_object('error','UNAUTHORIZED','code','UNAUTHORIZED','http',401);
  END IF;

  SELECT id, workflow_status, workflow_id, current_step_id
    INTO v_ret
    FROM public.returns_filed
   WHERE id = _return_id
   FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Return not found','code','NOT_FOUND','http',404);
  END IF;

  IF upper(v_ret.workflow_status::text) <> 'TBR' THEN
    RETURN jsonb_build_object('error','Return is not awaiting resubmission','code','INVALID_STATUS','http',409);
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.return_configurations c
                  WHERE c.id = (SELECT rf.return_configuration_id FROM public.returns_filed rf WHERE rf.id = _return_id)
                    AND (c.form_id IS NOT NULL
                         OR EXISTS (SELECT 1 FROM public.return_config_forms f
                                     WHERE f.return_configuration_id = c.id))) THEN
    RETURN jsonb_build_object('error','This return has no form attached, so it cannot be submitted. Please contact the regulator.','code','NO_FORM_ATTACHED','http',409);
  END IF;

  WITH closed AS (
    UPDATE public.return_requests
       SET status = 'resolved', resolved_at = now()
     WHERE return_id = _return_id
       AND status = 'active'
     RETURNING id
  )
  SELECT count(*) INTO v_closed_count FROM closed;

  SELECT id, workflow_id, current_step_id, status
    INTO v_instance
    FROM public.workflow_instances
   WHERE entity_id = _return_id
     AND entity_type = 'return'
   ORDER BY created_at DESC
   LIMIT 1
   FOR UPDATE;

  IF FOUND THEN
    SELECT id INTO v_first_step
      FROM public.approval_steps
     WHERE workflow_id = v_instance.workflow_id
     ORDER BY step_order ASC
     LIMIT 1;

    UPDATE public.workflow_instances
       SET status = 'active',
           current_step_id = v_first_step,
           completed_at = NULL,
           updated_at = now()
     WHERE id = v_instance.id;

    UPDATE public.returns_filed
       SET workflow_status = 'SUB'::public.return_workflow_status,
           workflow_id = v_instance.workflow_id,
           current_step_id = v_first_step,
           submit_date = now(),
           updated_by = _actor_id,
           updated_at = now()
     WHERE id = _return_id;

    INSERT INTO public.return_audit_log
      (return_id, action, previous_status, new_status, comments, performed_by,
       previous_step_id, new_step_id, actor_role, metadata, event_key, source)
    VALUES
      (_return_id, 'workflow_step_assigned', 'TBR', 'SUB',
       'Workflow reopened at first step on resubmission', _actor_id,
       v_ret.current_step_id, v_first_step, 'licensee',
       jsonb_build_object('workflow_id', v_instance.workflow_id, 'instance_id', v_instance.id),
       'return.workflow_step_assigned', 'rpc:resubmit_return');

    IF v_first_step IS DISTINCT FROM v_ret.current_step_id THEN
      INSERT INTO public.return_audit_log
        (return_id, action, previous_status, new_status, comments, performed_by,
         previous_step_id, new_step_id, actor_role, metadata, event_key, source)
      VALUES
        (_return_id, 'workflow_step_changed', 'TBR', 'SUB',
         'Workflow step changed on resubmission', _actor_id,
         v_ret.current_step_id, v_first_step, 'licensee',
         jsonb_build_object('workflow_id', v_instance.workflow_id, 'instance_id', v_instance.id),
         'return.workflow_step_changed', 'rpc:resubmit_return');
    END IF;
  ELSE
    UPDATE public.returns_filed
       SET workflow_status = 'SUB'::public.return_workflow_status,
           submit_date = now(),
           updated_by = _actor_id,
           updated_at = now()
     WHERE id = _return_id;
  END IF;

  INSERT INTO public.return_audit_log
    (return_id, action, previous_status, new_status, comments, performed_by, actor_role, metadata, event_key, source)
  VALUES
    (_return_id, 'return_resubmitted', v_ret.workflow_status::text, 'SUB',
     COALESCE(_comments, 'Return resubmitted by licensee'), _actor_id,
     'licensee', '{}'::jsonb, 'return.resubmitted', 'rpc:resubmit_return'),
    (_return_id, 'status_changed', v_ret.workflow_status::text, 'SUB',
     'Status transition on resubmission', _actor_id,
     'licensee', jsonb_build_object('from', v_ret.workflow_status::text, 'to', 'SUB'),
     'return.status_changed', 'rpc:resubmit_return');

  IF v_closed_count > 0 THEN
    INSERT INTO public.return_audit_log
      (return_id, action, previous_status, new_status, comments, performed_by, actor_role, metadata, event_key, source)
    VALUES
      (_return_id, 'edit_request_closed', v_ret.workflow_status::text, 'SUB',
       'Active edit request resolved on resubmission', _actor_id,
       'licensee', jsonb_build_object('closed_count', v_closed_count),
       'return.edit_request_closed', 'rpc:resubmit_return');
  END IF;

  RETURN jsonb_build_object('success', true, 'http', 200, 'edit_requests_closed', v_closed_count);
END;
$function$;
