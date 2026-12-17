-- Canonical return filings use a published, pinned Return Workflow.
-- Existing filings without a return_filing workflow instance retain their
-- historical fixed review path; no filing or historical decision is rewritten.

CREATE UNIQUE INDEX IF NOT EXISTS uq_workflow_instances_active_return_filing
  ON public.workflow_instances (entity_id)
  WHERE entity_type = 'return_filing' AND status = 'active';

CREATE OR REPLACE FUNCTION public.returns_resolve_filing_workflow(_filing_id uuid)
RETURNS uuid
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE
  v_regulator uuid;
  v_sector uuid;
  v_sub_sector uuid;
  v_category uuid;
  v_workflow uuid;
BEGIN
  SELECT COALESCE(f.regulator_id, d.regulator_id, o.regulator_id),
         r.sector_id, r.sub_sector_id, r.category_id
    INTO v_regulator, v_sector, v_sub_sector, v_category
    FROM public.return_filings f
    JOIN public.return_definitions d ON d.id = f.return_definition_id
    LEFT JOIN public.entity_reporting_obligations o ON o.id = f.entity_reporting_obligation_id
    LEFT JOIN public.reporting_obligation_rules r ON r.id = o.source_rule_id
   WHERE f.id = _filing_id;

  IF v_regulator IS NULL THEN
    RETURN NULL;
  END IF;

  SELECT w.id INTO v_workflow
    FROM public.approval_workflows w
    JOIN public.approval_workflow_versions ver ON ver.id = w.current_published_version_id
   WHERE w.entity_type = 'return'
     AND w.is_active = true
     AND ver.status = 'published'
     AND jsonb_typeof(ver.snapshot->'steps') = 'array'
     AND jsonb_array_length(ver.snapshot->'steps') > 0
     AND (w.regulator_id IS NULL OR w.regulator_id = v_regulator)
     AND (w.sector_id IS NULL OR w.sector_id = v_sector)
     AND (w.sub_sector_id IS NULL OR w.sub_sector_id = v_sub_sector)
     AND (w.category_id IS NULL OR w.category_id = v_category)
   ORDER BY (w.category_id IS NOT NULL AND w.category_id = v_category)::int DESC,
            (w.sub_sector_id IS NOT NULL AND w.sub_sector_id = v_sub_sector)::int DESC,
            (w.sector_id IS NOT NULL AND w.sector_id = v_sector)::int DESC,
            (w.regulator_id IS NOT NULL AND w.regulator_id = v_regulator)::int DESC,
            w.created_at ASC
   LIMIT 1;

  RETURN v_workflow;
END $$;

REVOKE ALL ON FUNCTION public.returns_resolve_filing_workflow(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_resolve_filing_workflow(uuid) TO service_role;

-- Actor authority comes only from the pinned snapshot, never live step edits.
CREATE OR REPLACE FUNCTION public.returns_workflow_step_context(_instance_id uuid, _user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE
  i public.workflow_instances;
  v_steps jsonb;
  v_current jsonb;
  v_next jsonb;
  v_previous jsonb;
  v_order integer;
  v_total integer;
  v_index integer;
  v_actor_system_roles text[];
  v_actor_dynamic_role_ids uuid[];
  v_cfg_role_ids uuid[];
  v_cfg_user_ids uuid[];
  v_primary_role_id uuid;
  v_role_match boolean := false;
  v_allow_equiv boolean := false;
BEGIN
  SELECT * INTO i FROM public.workflow_instances WHERE id = _instance_id;
  IF i.id IS NULL THEN
    RETURN jsonb_build_object('can_act', false, 'reason', 'INSTANCE_NOT_FOUND');
  END IF;

  v_steps := CASE WHEN jsonb_typeof(i.version_snapshot->'steps') = 'array'
                  THEN i.version_snapshot->'steps' ELSE '[]'::jsonb END;
  SELECT s.value INTO v_current
    FROM jsonb_array_elements(v_steps) s
   WHERE COALESCE(s.value->>'local_id', s.value->>'id') = i.current_step_key
   ORDER BY COALESCE((s.value->>'step_order')::int, 0)
   LIMIT 1;

  IF v_current IS NULL THEN
    RETURN jsonb_build_object('can_act', false, 'reason', 'CURRENT_STEP_NOT_IN_PINNED_VERSION',
      'instance_id', i.id, 'instance_status', i.status, 'steps', v_steps);
  END IF;

  v_order := COALESCE((v_current->>'step_order')::int, 0);
  SELECT count(*) INTO v_total FROM jsonb_array_elements(v_steps);
  SELECT count(*) INTO v_index FROM jsonb_array_elements(v_steps) s
   WHERE COALESCE((s.value->>'step_order')::int, 0) < v_order;
  SELECT s.value INTO v_next FROM jsonb_array_elements(v_steps) s
   WHERE COALESCE((s.value->>'step_order')::int, 0) > v_order
   ORDER BY COALESCE((s.value->>'step_order')::int, 0) ASC LIMIT 1;
  SELECT s.value INTO v_previous FROM jsonb_array_elements(v_steps) s
   WHERE COALESCE((s.value->>'step_order')::int, 0) < v_order
   ORDER BY COALESCE((s.value->>'step_order')::int, 0) DESC LIMIT 1;

  SELECT array_agg(DISTINCT r) INTO v_actor_system_roles FROM (
    SELECT ur.role::text AS r FROM public.user_roles ur WHERE ur.user_id = _user_id
    UNION
    SELECT ro.system_role AS r FROM public.user_dynamic_roles udr
      JOIN public.roles ro ON ro.id = udr.role_id
     WHERE udr.user_id = _user_id AND ro.system_role IS NOT NULL
  ) roles;
  v_actor_system_roles := COALESCE(v_actor_system_roles, ARRAY[]::text[]);
  SELECT COALESCE(array_agg(DISTINCT udr.role_id), ARRAY[]::uuid[]) INTO v_actor_dynamic_role_ids
    FROM public.user_dynamic_roles udr WHERE udr.user_id = _user_id;

  v_allow_equiv := COALESCE((v_current->'approver_config'->>'allow_system_role_equivalence')::boolean, false);
  IF COALESCE(v_current->>'approver_type', 'role_based_user') = 'specific_users' THEN
    SELECT ARRAY(SELECT value::uuid FROM jsonb_array_elements_text(
      COALESCE(v_current->'approver_config'->'user_ids', '[]'::jsonb))) INTO v_cfg_user_ids;
    v_role_match := _user_id = ANY(COALESCE(v_cfg_user_ids, ARRAY[]::uuid[]));
  ELSE
    SELECT ARRAY(SELECT value::uuid FROM jsonb_array_elements_text(
      COALESCE(v_current->'approver_config'->'role_ids', '[]'::jsonb))) INTO v_cfg_role_ids;
    v_primary_role_id := NULLIF(v_current->>'approver_role_id', '')::uuid;

    IF v_primary_role_id IS NOT NULL AND v_primary_role_id = ANY(v_actor_dynamic_role_ids) THEN
      v_role_match := true;
    ELSIF array_length(v_cfg_role_ids, 1) > 0 AND EXISTS (
      SELECT 1 FROM unnest(v_cfg_role_ids) rid WHERE rid = ANY(v_actor_dynamic_role_ids)
    ) THEN
      v_role_match := true;
    ELSIF v_primary_role_id IS NULL
      AND NULLIF(v_current->>'approver_role', '') = ANY(v_actor_system_roles) THEN
      v_role_match := true;
    ELSIF v_allow_equiv AND EXISTS (
      SELECT 1 FROM public.roles ro
       WHERE (ro.id = v_primary_role_id OR ro.id = ANY(COALESCE(v_cfg_role_ids, ARRAY[]::uuid[])))
         AND ro.system_role IS NOT NULL AND ro.system_role = ANY(v_actor_system_roles)
    ) THEN
      v_role_match := true;
    END IF;
  END IF;

  IF NOT v_role_match AND public.is_super_admin(_user_id) THEN
    v_role_match := true;
  END IF;

  RETURN jsonb_build_object(
    'can_act', v_role_match,
    'instance_id', i.id,
    'instance_status', i.status,
    'workflow_id', i.workflow_id,
    'workflow_version_id', i.workflow_version_id,
    'current_step_key', i.current_step_key,
    'current_step', v_current,
    'current_step_order', v_order,
    'step_count', v_total,
    'step_index', v_index,
    'is_first', v_index = 0,
    'is_last', v_total > 0 AND v_index = v_total - 1,
    'next_step', v_next,
    'previous_step', v_previous,
    'allowed_actions', COALESCE(v_current->'allowed_actions', '[]'::jsonb)
  );
END $$;

REVOKE ALL ON FUNCTION public.returns_workflow_step_context(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_workflow_step_context(uuid, uuid) TO service_role;

-- Start a new pinned instance, or restart the same pinned instance at Level 1
-- after a correction. A completed amendment run receives a new instance.
CREATE OR REPLACE FUNCTION public.returns_start_filing_workflow(_filing_id uuid, _version_id uuid)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE
  v_filing public.return_filings;
  v_version public.return_filing_versions;
  v_existing public.workflow_instances;
  v_workflow uuid;
  v_version_row public.approval_workflow_versions;
  v_first jsonb;
  v_step_id uuid;
BEGIN
  SELECT * INTO v_filing FROM public.return_filings WHERE id = _filing_id;
  SELECT * INTO v_version FROM public.return_filing_versions
   WHERE id = _version_id AND return_filing_id = _filing_id;
  IF v_filing.id IS NULL OR v_version.id IS NULL THEN
    RAISE EXCEPTION 'Filing version not found for workflow start';
  END IF;

  SELECT * INTO v_existing FROM public.workflow_instances
   WHERE entity_type = 'return_filing' AND entity_id = _filing_id
   ORDER BY created_at DESC LIMIT 1 FOR UPDATE;

  IF v_existing.id IS NOT NULL AND v_existing.status = 'active' THEN
    RAISE EXCEPTION 'This filing already has an active approval workflow';
  END IF;

  IF v_existing.id IS NOT NULL AND v_existing.status = 'paused' THEN
    SELECT s.value INTO v_first FROM jsonb_array_elements(v_existing.version_snapshot->'steps') s
     ORDER BY COALESCE((s.value->>'step_order')::int, 0) ASC LIMIT 1;
    IF v_first IS NULL THEN
      RAISE EXCEPTION 'RETURN_WORKFLOW_INVALID: The pinned workflow has no levels';
    END IF;
    SELECT s.id INTO v_step_id FROM public.approval_steps s
     WHERE s.id = NULLIF(v_first->>'local_id', '')::uuid;
    UPDATE public.workflow_instances
       SET current_step_id = v_step_id,
           current_step_key = COALESCE(v_first->>'local_id', v_first->>'id'),
           status = 'active', completed_at = NULL, paused_at = NULL,
           paused_reason = NULL, resumed_at = now(), updated_at = now()
     WHERE id = v_existing.id;
    RETURN v_existing.id;
  END IF;

  v_workflow := public.returns_resolve_filing_workflow(_filing_id);
  IF v_workflow IS NULL THEN
    RAISE EXCEPTION 'RETURN_WORKFLOW_NOT_CONFIGURED: No active published Return Workflow matches this return. Ask an administrator to configure and publish one for the return regulator and taxonomy before submission.';
  END IF;

  SELECT ver.* INTO v_version_row
    FROM public.approval_workflows w
    JOIN public.approval_workflow_versions ver ON ver.id = w.current_published_version_id
   WHERE w.id = v_workflow AND w.is_active = true AND ver.status = 'published';
  IF v_version_row.id IS NULL OR jsonb_typeof(v_version_row.snapshot->'steps') <> 'array'
     OR jsonb_array_length(v_version_row.snapshot->'steps') = 0 THEN
    RAISE EXCEPTION 'RETURN_WORKFLOW_NOT_CONFIGURED: The selected Return Workflow has no published levels';
  END IF;

  SELECT s.value INTO v_first FROM jsonb_array_elements(v_version_row.snapshot->'steps') s
   ORDER BY COALESCE((s.value->>'step_order')::int, 0) ASC LIMIT 1;
  SELECT s.id INTO v_step_id FROM public.approval_steps s
   WHERE s.id = NULLIF(v_first->>'local_id', '')::uuid;

  INSERT INTO public.workflow_instances(
    workflow_id, workflow_version_id, version_snapshot, entity_type, entity_id,
    current_step_id, current_step_key, status, started_at)
  VALUES (
    v_workflow, v_version_row.id, v_version_row.snapshot, 'return_filing', _filing_id,
    v_step_id, COALESCE(v_first->>'local_id', v_first->>'id'), 'active', now())
  RETURNING id INTO v_existing.id;

  RETURN v_existing.id;
END $$;

REVOKE ALL ON FUNCTION public.returns_start_filing_workflow(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_start_filing_workflow(uuid, uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.returns_submit_filing(_version_id uuid, _declaration_accepted boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE
  v record;
  d record;
  v_check jsonb;
  v_version_number int;
  v_instance_id uuid;
BEGIN
  SELECT v2.id, v2.status, v2.return_filing_id, v2.version_number, f.entity_id, f.return_definition_id,
         f.id AS filing_id, f.entity_reporting_obligation_id AS obligation_id
    INTO v FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id FOR UPDATE;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;
  IF NOT public.returns_can_file_obligation(v.obligation_id) THEN
    RAISE EXCEPTION 'You are not authorised to submit returns for this entity' USING ERRCODE='42501';
  END IF;
  IF v.status NOT IN ('DRAFT','CORRECTION_REQUESTED') THEN
    RAISE EXCEPTION 'This filing version has already been submitted';
  END IF;

  SELECT * INTO d FROM public.return_definitions WHERE id = v.return_definition_id;
  IF d.requires_declaration AND NOT _declaration_accepted THEN
    RAISE EXCEPTION 'The declaration must be accepted before submission';
  END IF;

  PERFORM public.returns_extract_metrics(_version_id);
  PERFORM public.returns_calculate_metrics(_version_id);
  v_check := public.returns_validate_filing(_version_id);
  v_version_number := v.version_number;

  IF NOT (v_check->>'can_submit')::boolean THEN
    PERFORM public.returns_notify('return.validation_failed', v.filing_id,
      jsonb_build_object('version_id', _version_id, 'validation', v_check),
      'v' || v_version_number::text || ':failed:' || (v_check->>'errors'));
    RETURN jsonb_build_object('submitted', false, 'validation', v_check);
  END IF;

  v_instance_id := public.returns_start_filing_workflow(v.filing_id, _version_id);

  UPDATE public.return_filing_versions
     SET status = 'UNDER_REVIEW', is_immutable = true, submitted_at = now(), submitted_by = auth.uid(),
         declaration_accepted_at = CASE WHEN _declaration_accepted THEN now() END,
         declaration_accepted_by = CASE WHEN _declaration_accepted THEN auth.uid() END
   WHERE id = _version_id;

  UPDATE public.return_filings
     SET status = 'UNDER_REVIEW', submitted_at = COALESCE(submitted_at, now()), updated_at = now()
   WHERE id = v.filing_id;

  UPDATE public.return_filing_requests SET status = 'RESOLVED', updated_at = now()
   WHERE return_filing_id = v.filing_id AND status IN ('OPEN','RESPONDED') AND request_kind = 'CORRECTION';

  PERFORM public.create_audit_log('return_filing', v.filing_id, 'SUBMIT',
    jsonb_build_object('version_id', _version_id, 'validation', v_check,
      'workflow_instance_id', v_instance_id, 'workflow_status', 'LEVEL_1'));

  PERFORM public.returns_notify('return.validation_passed', v.filing_id,
    jsonb_build_object('version_id', _version_id, 'validation', v_check),
    'v' || v_version_number::text);
  IF v_version_number > 1 THEN
    PERFORM public.returns_notify('return.resubmitted', v.filing_id,
      jsonb_build_object('version_id', _version_id), 'v' || v_version_number::text);
  END IF;
  PERFORM public.returns_notify('return.submitted', v.filing_id,
    jsonb_build_object('version_id', _version_id, 'workflow_instance_id', v_instance_id),
    'v' || v_version_number::text);
  PERFORM public.returns_notify('return.submitted.confirmation', v.filing_id,
    jsonb_build_object('version_id', _version_id), 'v' || v_version_number::text);

  RETURN jsonb_build_object('submitted', true, 'validation', v_check,
    'workflow_instance_id', v_instance_id, 'current_level', 1);
END $$;

REVOKE ALL ON FUNCTION public.returns_submit_filing(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_submit_filing(uuid, boolean) TO authenticated;

CREATE OR REPLACE FUNCTION public.returns_review_filing(_version_id uuid, _action text, _reason text DEFAULT NULL::text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE
  v record;
  v_new_version uuid;
  v_superseded uuid[];
  v_instance public.workflow_instances;
  v_ctx jsonb;
  v_mapped_action text;
  v_requires_comments boolean;
  v_action_id uuid;
  v_target jsonb;
  v_target_step_id uuid;
BEGIN
  IF _action NOT IN ('START_REVIEW','ACCEPT','REJECT','REQUEST_CORRECTION',
                     'APPROVE_STEP','SEND_BACK','ESCALATE') THEN
    RAISE EXCEPTION 'Unsupported review action';
  END IF;

  SELECT v2.id, v2.status, v2.return_filing_id, v2.version_number, v2.submitted_by, f.entity_id,
         f.assigned_reviewer_id
    INTO v FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id FOR UPDATE;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;

  SELECT * INTO v_instance FROM public.workflow_instances
   WHERE entity_type = 'return_filing' AND entity_id = v.return_filing_id
   ORDER BY created_at DESC LIMIT 1 FOR UPDATE;

  IF v_instance.id IS NOT NULL THEN
    IF _action IN ('START_REVIEW','ACCEPT') THEN
      RAISE EXCEPTION 'This filing follows its Return Workflow. Use the current level approval action; only the final level can accept it.';
    END IF;
    IF v.status NOT IN ('SUBMITTED','UNDER_REVIEW') OR v_instance.status <> 'active' THEN
      RAISE EXCEPTION 'Only an active submitted filing workflow can be advanced';
    END IF;

    v_mapped_action := CASE _action
      WHEN 'APPROVE_STEP' THEN 'approve'
      WHEN 'REJECT' THEN 'reject'
      WHEN 'REQUEST_CORRECTION' THEN 'request_resubmission'
      WHEN 'SEND_BACK' THEN 'send_back'
      WHEN 'ESCALATE' THEN 'escalate'
    END;
    v_ctx := public.returns_workflow_step_context(v_instance.id, auth.uid());
    IF v_ctx->>'current_step' IS NULL THEN
      RAISE EXCEPTION 'RETURN_WORKFLOW_INVALID: The current level is missing from the pinned workflow';
    END IF;

    IF v_mapped_action = 'reject'
       OR (v_mapped_action = 'approve' AND COALESCE((v_ctx->>'is_last')::boolean, false)) THEN
      PERFORM public.returns_staff_scope_require('approve', v.entity_id, v.assigned_reviewer_id);
    ELSE
      PERFORM public.returns_staff_scope_require('review', v.entity_id, v.assigned_reviewer_id);
    END IF;

    IF NOT COALESCE((v_ctx->>'can_act')::boolean, false) THEN
      RAISE EXCEPTION 'You are not an authorised approver for %', v_ctx->'current_step'->>'name' USING ERRCODE='42501';
    END IF;
    IF NOT (v_ctx->'allowed_actions' ? v_mapped_action) THEN
      RAISE EXCEPTION 'The % action is not allowed at %', v_mapped_action, v_ctx->'current_step'->>'name';
    END IF;

    SELECT COALESCE(bool_or(COALESCE((a.value->>'require_comments')::boolean, false)), false)
      INTO v_requires_comments
      FROM jsonb_array_elements(COALESCE(v_ctx->'current_step'->'actions', '[]'::jsonb)) a
     WHERE a.value->>'action_type' = v_mapped_action;
    IF (v_mapped_action IN ('reject','request_resubmission') OR v_requires_comments)
       AND COALESCE(length(trim(_reason)),0) < 10 THEN
      RAISE EXCEPTION 'Please record a reason of at least 10 characters';
    END IF;

    IF v.submitted_by IS NOT NULL AND v.submitted_by = auth.uid() THEN
      RAISE EXCEPTION 'The person who submitted this return cannot decide it' USING ERRCODE='42501';
    END IF;

    IF v_mapped_action IN ('approve','escalate') AND (
      EXISTS (SELECT 1 FROM public.return_filing_validation_results r
               WHERE r.return_filing_id = v.return_filing_id AND r.is_blocking)
      OR EXISTS (SELECT 1 FROM public.return_filing_requests q
                  WHERE q.return_filing_id = v.return_filing_id AND q.status = 'OPEN')
    ) THEN
      RAISE EXCEPTION 'Blocking validation findings or an unanswered request must be resolved before approval';
    END IF;

    INSERT INTO public.approval_actions(
      entity_type, entity_id, application_id, workflow_instance_id, workflow_version_id,
      step_id, actor_id, action, action_type, comments)
    VALUES (
      'return_filing', v.return_filing_id, NULL, v_instance.id, v_instance.workflow_version_id,
      v_instance.current_step_id, auth.uid(), v_mapped_action, v_mapped_action, NULLIF(trim(_reason), ''))
    RETURNING id INTO v_action_id;

    IF v_mapped_action = 'approve' THEN
      IF COALESCE((v_ctx->>'is_last')::boolean, false) THEN
        WITH old AS (
          UPDATE public.return_filing_versions SET status = 'SUPERSEDED'
           WHERE return_filing_id = v.return_filing_id AND id <> _version_id AND status = 'ACCEPTED'
          RETURNING id)
        SELECT array_agg(id) INTO v_superseded FROM old;
        UPDATE public.return_filing_versions
           SET status = 'ACCEPTED', accepted_at = now(), accepted_by = auth.uid(), is_immutable = true
         WHERE id = _version_id;
        UPDATE public.return_filings
           SET status = 'ACCEPTED', accepted_at = now(), accepted_version_id = _version_id, updated_at = now()
         WHERE id = v.return_filing_id;
        UPDATE public.workflow_instances
           SET status = 'completed', completed_at = now(), updated_at = now()
         WHERE id = v_instance.id;
      ELSE
        v_target := v_ctx->'next_step';
        IF v_target IS NULL THEN RAISE EXCEPTION 'RETURN_WORKFLOW_INVALID: The next level is missing'; END IF;
        SELECT s.id INTO v_target_step_id FROM public.approval_steps s
         WHERE s.id = NULLIF(v_target->>'local_id', '')::uuid;
        UPDATE public.workflow_instances
           SET current_step_id = v_target_step_id,
               current_step_key = COALESCE(v_target->>'local_id', v_target->>'id'), updated_at = now()
         WHERE id = v_instance.id;
      END IF;
    ELSIF v_mapped_action = 'escalate' THEN
      v_target := v_ctx->'next_step';
      IF v_target IS NULL THEN RAISE EXCEPTION 'Cannot escalate from the final level'; END IF;
      SELECT s.id INTO v_target_step_id FROM public.approval_steps s
       WHERE s.id = NULLIF(v_target->>'local_id', '')::uuid;
      UPDATE public.workflow_instances
         SET current_step_id = v_target_step_id,
             current_step_key = COALESCE(v_target->>'local_id', v_target->>'id'), updated_at = now()
       WHERE id = v_instance.id;
    ELSIF v_mapped_action = 'send_back' THEN
      v_target := v_ctx->'previous_step';
      IF v_target IS NULL THEN RAISE EXCEPTION 'Cannot send back from the first level'; END IF;
      SELECT s.id INTO v_target_step_id FROM public.approval_steps s
       WHERE s.id = NULLIF(v_target->>'local_id', '')::uuid;
      UPDATE public.workflow_instances
         SET current_step_id = v_target_step_id,
             current_step_key = COALESCE(v_target->>'local_id', v_target->>'id'), updated_at = now()
       WHERE id = v_instance.id;
    ELSIF v_mapped_action = 'reject' THEN
      UPDATE public.return_filing_versions
         SET status = 'REJECTED', rejected_at = now(), rejected_by = auth.uid(),
             rejection_reason = _reason, is_immutable = true
       WHERE id = _version_id;
      UPDATE public.return_filings
         SET status = 'REJECTED', rejected_at = now(), updated_at = now()
       WHERE id = v.return_filing_id;
      UPDATE public.workflow_instances
         SET status = 'rejected', completed_at = now(), updated_at = now()
       WHERE id = v_instance.id;
    ELSE
      UPDATE public.return_filing_versions SET status = 'SUPERSEDED', is_immutable = true WHERE id = _version_id;
      INSERT INTO public.return_filing_versions(return_filing_id, version_number, status, supersedes_version_id)
      VALUES (v.return_filing_id, v.version_number + 1, 'DRAFT', _version_id)
      RETURNING id INTO v_new_version;

      INSERT INTO public.return_filing_form_requirements(
        return_filing_version_id, form_template_id, form_version_id, is_required, sequence, tab_name, completion_status)
      SELECT v_new_version, r.form_template_id, r.form_version_id, r.is_required, r.sequence, r.tab_name, 'PENDING'
        FROM public.return_filing_form_requirements r WHERE r.return_filing_version_id = _version_id;

      UPDATE public.return_filings
         SET status = 'CORRECTION_REQUESTED', current_version_number = v.version_number + 1, updated_at = now()
       WHERE id = v.return_filing_id;
      INSERT INTO public.return_filing_requests(
        return_filing_id, return_filing_version_id, request_kind, message, status, created_by)
      VALUES (v.return_filing_id, _version_id, 'CORRECTION', _reason, 'OPEN', auth.uid());
      UPDATE public.workflow_instances
         SET status = 'paused', paused_at = now(), paused_reason = _reason, updated_at = now()
       WHERE id = v_instance.id;
    END IF;

    PERFORM public.create_audit_log('return_filing', v.return_filing_id,
      CASE WHEN v_mapped_action = 'approve' AND COALESCE((v_ctx->>'is_last')::boolean, false)
           THEN 'RETURN_REVIEW_ACCEPT'
           WHEN v_mapped_action = 'approve' THEN 'RETURN_WORKFLOW_STEP_APPROVED'
           WHEN v_mapped_action = 'reject' THEN 'RETURN_REVIEW_REJECT'
           WHEN v_mapped_action = 'request_resubmission' THEN 'RETURN_REVIEW_REQUEST_CORRECTION'
           ELSE 'RETURN_WORKFLOW_' || upper(v_mapped_action) END,
      jsonb_strip_nulls(jsonb_build_object(
        'version_id', _version_id, 'reason', _reason, 'superseded_version_ids', to_jsonb(v_superseded),
        'workflow_instance_id', v_instance.id, 'workflow_version_id', v_instance.workflow_version_id,
        'workflow_action_id', v_action_id, 'step_key', v_instance.current_step_key,
        'step_name', v_ctx->'current_step'->>'name', 'step_order', v_ctx->>'current_step_order',
        'new_step', COALESCE(v_target->>'local_id', v_target->>'id'))));

    IF v_mapped_action = 'approve' AND COALESCE((v_ctx->>'is_last')::boolean, false) THEN
      PERFORM public.returns_notify('return.approved', v.return_filing_id,
        jsonb_build_object('version_id', _version_id, 'workflow_instance_id', v_instance.id),
        'v' || v.version_number::text);
    ELSIF v_mapped_action = 'reject' THEN
      PERFORM public.returns_notify('return.rejected', v.return_filing_id,
        jsonb_build_object('version_id', _version_id, 'reason', _reason), 'v' || v.version_number::text);
    ELSIF v_mapped_action = 'request_resubmission' THEN
      PERFORM public.returns_notify('return.resubmission_requested', v.return_filing_id,
        jsonb_build_object('version_id', _version_id, 'new_version_id', v_new_version, 'reason', _reason),
        'v' || v.version_number::text);
    ELSE
      PERFORM public.returns_notify('return.workflow_action_taken', v.return_filing_id,
        jsonb_build_object('version_id', _version_id, 'action', _action,
          'workflow_instance_id', v_instance.id, 'step', v_ctx->'current_step'->>'name'),
        v_action_id::text);
    END IF;

    RETURN jsonb_build_object('action', _action, 'new_version_id', v_new_version,
      'workflow_instance_id', v_instance.id, 'workflow_action_id', v_action_id,
      'current_step', COALESCE(v_target->>'local_id', v_instance.current_step_key),
      'accepted', v_mapped_action = 'approve' AND COALESCE((v_ctx->>'is_last')::boolean, false));
  END IF;

  -- Historical fixed path for filings with no configurable workflow instance.
  IF _action NOT IN ('START_REVIEW','ACCEPT','REJECT','REQUEST_CORRECTION') THEN
    RAISE EXCEPTION 'This filing has no configurable Return Workflow; use its existing review actions';
  END IF;
  IF _action IN ('ACCEPT','REJECT') THEN
    PERFORM public.returns_require('approve');
  ELSE
    PERFORM public.returns_require('review');
  END IF;
  IF _action IN ('REJECT','REQUEST_CORRECTION') AND COALESCE(length(trim(_reason)),0) < 10 THEN
    RAISE EXCEPTION 'Please record a reason of at least 10 characters';
  END IF;
  PERFORM public.returns_staff_scope_require(
    CASE WHEN _action IN ('ACCEPT','REJECT') THEN 'approve' ELSE 'review' END,
    v.entity_id, v.assigned_reviewer_id);
  IF v.status NOT IN ('SUBMITTED','UNDER_REVIEW') THEN
    RAISE EXCEPTION 'Only a submitted filing version can be reviewed';
  END IF;
  IF _action IN ('ACCEPT','REJECT','REQUEST_CORRECTION')
     AND v.submitted_by IS NOT NULL AND v.submitted_by = auth.uid() THEN
    RAISE EXCEPTION 'The person who submitted this return cannot decide it' USING ERRCODE='42501';
  END IF;

  IF _action = 'START_REVIEW' THEN
    UPDATE public.return_filing_versions SET status = 'UNDER_REVIEW' WHERE id = _version_id;
    UPDATE public.return_filings SET status = 'UNDER_REVIEW', updated_at = now() WHERE id = v.return_filing_id;
  ELSIF _action = 'ACCEPT' THEN
    WITH old AS (
      UPDATE public.return_filing_versions SET status = 'SUPERSEDED'
       WHERE return_filing_id = v.return_filing_id AND id <> _version_id AND status = 'ACCEPTED'
      RETURNING id)
    SELECT array_agg(id) INTO v_superseded FROM old;
    UPDATE public.return_filing_versions
       SET status = 'ACCEPTED', accepted_at = now(), accepted_by = auth.uid(), is_immutable = true
     WHERE id = _version_id;
    UPDATE public.return_filings
       SET status = 'ACCEPTED', accepted_at = now(), accepted_version_id = _version_id, updated_at = now()
     WHERE id = v.return_filing_id;
  ELSIF _action = 'REJECT' THEN
    UPDATE public.return_filing_versions
       SET status = 'REJECTED', rejected_at = now(), rejected_by = auth.uid(),
           rejection_reason = _reason, is_immutable = true
     WHERE id = _version_id;
    UPDATE public.return_filings
       SET status = 'REJECTED', rejected_at = now(), updated_at = now()
     WHERE id = v.return_filing_id;
  ELSE
    UPDATE public.return_filing_versions SET status = 'SUPERSEDED', is_immutable = true WHERE id = _version_id;
    INSERT INTO public.return_filing_versions(return_filing_id, version_number, status, supersedes_version_id)
    VALUES (v.return_filing_id, v.version_number + 1, 'DRAFT', _version_id)
    RETURNING id INTO v_new_version;
    INSERT INTO public.return_filing_form_requirements(
      return_filing_version_id, form_template_id, form_version_id, is_required, sequence, tab_name, completion_status)
    SELECT v_new_version, r.form_template_id, r.form_version_id, r.is_required, r.sequence, r.tab_name, 'PENDING'
      FROM public.return_filing_form_requirements r WHERE r.return_filing_version_id = _version_id;
    UPDATE public.return_filings
       SET status = 'CORRECTION_REQUESTED', current_version_number = v.version_number + 1, updated_at = now()
     WHERE id = v.return_filing_id;
    INSERT INTO public.return_filing_requests(
      return_filing_id, return_filing_version_id, request_kind, message, status, created_by)
    VALUES (v.return_filing_id, _version_id, 'CORRECTION', _reason, 'OPEN', auth.uid());
  END IF;

  PERFORM public.create_audit_log('return_filing', v.return_filing_id, 'RETURN_REVIEW_' || _action,
    jsonb_strip_nulls(jsonb_build_object('version_id', _version_id, 'reason', _reason,
      'superseded_version_ids', to_jsonb(v_superseded), 'review_path', 'LEGACY_NO_WORKFLOW_INSTANCE')));
  IF _action = 'ACCEPT' THEN
    PERFORM public.returns_notify('return.approved', v.return_filing_id,
      jsonb_build_object('version_id', _version_id), 'v' || v.version_number::text);
  ELSIF _action = 'REJECT' THEN
    PERFORM public.returns_notify('return.rejected', v.return_filing_id,
      jsonb_build_object('version_id', _version_id, 'reason', _reason), 'v' || v.version_number::text);
  ELSIF _action = 'REQUEST_CORRECTION' THEN
    PERFORM public.returns_notify('return.resubmission_requested', v.return_filing_id,
      jsonb_build_object('version_id', _version_id, 'new_version_id', v_new_version, 'reason', _reason),
      'v' || v.version_number::text);
  ELSE
    PERFORM public.returns_notify('return.workflow_action_taken', v.return_filing_id,
      jsonb_build_object('version_id', _version_id, 'action', _action), 'v' || v.version_number::text || ':review');
  END IF;

  RETURN jsonb_build_object('action', _action, 'new_version_id', v_new_version,
    'review_path', 'LEGACY_NO_WORKFLOW_INSTANCE');
END $$;

REVOKE ALL ON FUNCTION public.returns_review_filing(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_review_filing(uuid, text, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.returns_filing_workflow_state(_filing_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE
  w record;
  v_blockers jsonb := '[]'::jsonb;
  v_actions jsonb := '[]'::jsonb;
  v_can_review boolean;
  v_can_approve boolean;
  v_instance public.workflow_instances;
  v_ctx jsonb;
  v_workflow jsonb;
  v_steps jsonb;
  v_requires_comments boolean;
  v_next_action text;
  v_next_label text;
  v_next_permission text;
BEGIN
  SELECT * INTO w FROM public.v_return_filing_workflow_state WHERE filing_id = _filing_id;
  IF w.filing_id IS NULL THEN RAISE EXCEPTION 'Filing not found'; END IF;
  IF NOT public.returns_can_view_filing_scope(w.entity_id) THEN
    RAISE EXCEPTION 'Not authorised to view this filing' USING ERRCODE = '42501';
  END IF;

  v_can_review := public.is_super_admin(auth.uid()) OR public.has_permission(auth.uid(),'returns_management','review');
  v_can_approve := public.is_super_admin(auth.uid()) OR public.has_permission(auth.uid(),'returns_management','approve');
  v_next_action := w.next_action;
  v_next_label := w.next_action_label;
  v_next_permission := w.next_action_permission;

  SELECT * INTO v_instance FROM public.workflow_instances
   WHERE entity_type = 'return_filing' AND entity_id = _filing_id
   ORDER BY created_at DESC LIMIT 1;
  IF v_instance.id IS NOT NULL THEN
    v_ctx := public.returns_workflow_step_context(v_instance.id, auth.uid());
    IF v_ctx->>'current_step' IS NOT NULL THEN
      SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'key', COALESCE(s.value->>'local_id', s.value->>'id'),
        'name', s.value->>'name',
        'step_order', COALESCE((s.value->>'step_order')::int, 0),
        'state', CASE
          WHEN v_instance.status = 'completed' THEN 'COMPLETED'
          WHEN COALESCE((s.value->>'step_order')::int, 0) < (v_ctx->>'current_step_order')::int THEN 'COMPLETED'
          WHEN COALESCE((s.value->>'step_order')::int, 0) = (v_ctx->>'current_step_order')::int
               AND v_instance.status = 'rejected' THEN 'REJECTED'
          WHEN COALESCE((s.value->>'step_order')::int, 0) = (v_ctx->>'current_step_order')::int
               AND v_instance.status = 'paused' THEN 'PAUSED'
          WHEN COALESCE((s.value->>'step_order')::int, 0) = (v_ctx->>'current_step_order')::int THEN 'CURRENT'
          ELSE 'PENDING' END
      ) ORDER BY COALESCE((s.value->>'step_order')::int, 0)), '[]'::jsonb)
        INTO v_steps FROM jsonb_array_elements(v_instance.version_snapshot->'steps') s;

      v_workflow := jsonb_build_object(
        'instance_id', v_instance.id,
        'workflow_id', v_instance.workflow_id,
        'workflow_name', (SELECT wf.name FROM public.approval_workflows wf WHERE wf.id = v_instance.workflow_id),
        'workflow_version_id', v_instance.workflow_version_id,
        'version_number', (SELECT ver.version_number FROM public.approval_workflow_versions ver WHERE ver.id = v_instance.workflow_version_id),
        'instance_status', v_instance.status,
        'current_step_key', v_instance.current_step_key,
        'current_step_name', v_ctx->'current_step'->>'name',
        'current_step_order', v_ctx->>'current_step_order',
        'step_count', v_ctx->>'step_count',
        'steps', COALESCE(v_steps, '[]'::jsonb));

      IF v_instance.status = 'active' AND w.status IN ('SUBMITTED','UNDER_REVIEW') THEN
        v_next_action := 'WORKFLOW_APPROVAL';
        v_next_label := (v_ctx->'current_step'->>'name') || ' — awaiting an authorised approver';
        v_next_permission := CASE WHEN COALESCE((v_ctx->>'is_last')::boolean, false)
                                  THEN 'returns_management.approve' ELSE 'returns_management.review' END;
      END IF;
    END IF;
  END IF;

  IF w.blocking_validation_count > 0 THEN
    v_blockers := v_blockers || jsonb_build_object('code','BLOCKING_VALIDATION',
      'label', w.blocking_validation_count || ' blocking validation finding(s)',
      'detail','The filing cannot be accepted until these findings are cleared or the entity resubmits.',
      'severity','critical');
  END IF;
  IF w.open_request_count > 0 THEN
    v_blockers := v_blockers || jsonb_build_object('code','OPEN_REQUEST',
      'label', w.open_request_count || ' open information request(s)',
      'detail','Awaiting a response from the regulated entity.','severity','warning');
  END IF;
  IF w.status IN ('DRAFT','CORRECTION_REQUESTED') AND w.incomplete_required_forms > 0 THEN
    v_blockers := v_blockers || jsonb_build_object('code','INCOMPLETE_FORMS',
      'label', w.incomplete_required_forms || ' required form(s) incomplete',
      'detail','The entity must complete every required form before submission.','severity','warning');
  END IF;
  IF w.status IN ('DRAFT','CORRECTION_REQUESTED') AND w.requires_declaration
     AND w.declaration_accepted_at IS NULL THEN
    v_blockers := v_blockers || jsonb_build_object('code','DECLARATION_OUTSTANDING',
      'label','Filer declaration not accepted',
      'detail','This return requires the filer declaration before submission.','severity','warning');
  END IF;

  IF v_instance.id IS NOT NULL AND v_ctx->>'current_step' IS NOT NULL
     AND v_instance.status = 'active' AND w.status IN ('SUBMITTED','UNDER_REVIEW') THEN
    IF (v_can_review OR v_can_approve) THEN
      v_actions := v_actions || jsonb_build_object('code','VALIDATE','label','Re-run validation','variant','outline');
    END IF;

    IF COALESCE((v_ctx->>'can_act')::boolean, false) THEN
      IF (v_ctx->'allowed_actions' ? 'approve')
         AND ((COALESCE((v_ctx->>'is_last')::boolean, false) AND v_can_approve)
              OR (NOT COALESCE((v_ctx->>'is_last')::boolean, false) AND (v_can_review OR v_can_approve)))
         AND w.blocking_validation_count = 0 AND w.open_request_count = 0 THEN
        SELECT COALESCE(bool_or(COALESCE((a.value->>'require_comments')::boolean, false)), false)
          INTO v_requires_comments
          FROM jsonb_array_elements(COALESCE(v_ctx->'current_step'->'actions', '[]'::jsonb)) a
         WHERE a.value->>'action_type' = 'approve';
        v_actions := v_actions || jsonb_build_object(
          'code','APPROVE_STEP',
          'label', CASE WHEN COALESCE((v_ctx->>'is_last')::boolean, false)
                        THEN 'Approve ' || (v_ctx->'current_step'->>'name') || ' & accept filing'
                        ELSE 'Approve ' || (v_ctx->'current_step'->>'name') END,
          'variant','primary', 'requires_reason', COALESCE(v_requires_comments, false));
      END IF;
      IF (v_ctx->'allowed_actions' ? 'reject') AND v_can_approve THEN
        v_actions := v_actions || jsonb_build_object('code','REJECT','label','Reject filing','variant','destructive','requires_reason',true);
      END IF;
      IF (v_ctx->'allowed_actions' ? 'request_resubmission') AND v_can_review THEN
        v_actions := v_actions || jsonb_build_object('code','REQUEST_CORRECTION','label','Request correction','variant','outline','requires_reason',true);
      END IF;
      IF (v_ctx->'allowed_actions' ? 'send_back') AND v_ctx->'previous_step' IS NOT NULL AND v_can_review THEN
        SELECT COALESCE(bool_or(COALESCE((a.value->>'require_comments')::boolean, false)), false)
          INTO v_requires_comments
          FROM jsonb_array_elements(COALESCE(v_ctx->'current_step'->'actions', '[]'::jsonb)) a
         WHERE a.value->>'action_type' = 'send_back';
        v_actions := v_actions || jsonb_build_object('code','SEND_BACK',
          'label','Send back to ' || (v_ctx->'previous_step'->>'name'), 'variant','outline',
          'requires_reason', COALESCE(v_requires_comments, false));
      END IF;
      IF (v_ctx->'allowed_actions' ? 'escalate') AND v_ctx->'next_step' IS NOT NULL
         AND (v_can_review OR v_can_approve) AND w.blocking_validation_count = 0 AND w.open_request_count = 0 THEN
        v_actions := v_actions || jsonb_build_object('code','ESCALATE',
          'label','Escalate to ' || (v_ctx->'next_step'->>'name'), 'variant','outline');
      END IF;
    END IF;
  ELSE
    IF w.status = 'SUBMITTED' AND v_can_review THEN
      v_actions := v_actions || jsonb_build_object('code','START_REVIEW','label','Start regulatory review','variant','primary');
    END IF;
    IF w.status IN ('SUBMITTED','UNDER_REVIEW') AND (v_can_review OR v_can_approve) THEN
      v_actions := v_actions || jsonb_build_object('code','VALIDATE','label','Re-run validation','variant','outline');
    END IF;
    IF w.status IN ('SUBMITTED','UNDER_REVIEW') AND v_can_review THEN
      v_actions := v_actions || jsonb_build_object('code','REQUEST_CORRECTION','label','Request correction','variant','outline','requires_reason',true);
    END IF;
    IF w.status IN ('SUBMITTED','UNDER_REVIEW') AND v_can_approve THEN
      IF w.blocking_validation_count = 0 THEN
        v_actions := v_actions || jsonb_build_object('code','ACCEPT','label','Accept filing','variant','primary');
      END IF;
      v_actions := v_actions || jsonb_build_object('code','REJECT','label','Reject filing','variant','destructive','requires_reason',true);
    END IF;
  END IF;

  IF v_can_review THEN
    v_actions := v_actions || jsonb_build_object('code','ASSIGN','label','Assign owner','variant','outline');
  END IF;

  RETURN jsonb_build_object(
    'filing_id', w.filing_id,
    'stage', w.stage, 'stage_label', w.stage_label,
    'status', w.status, 'status_label', w.status_label,
    'waiting_on', w.waiting_on,
    'owner_user_id', w.owner_user_id, 'owner_name', w.owner_name, 'team', w.team,
    'priority', w.priority, 'priority_reason', w.priority_reason,
    'sla_due_at', w.sla_due_at, 'sla_state', w.sla_state,
    'due_date', w.due_date, 'is_overdue', w.is_overdue, 'days_late', w.days_late,
    'last_activity_at', w.last_activity_at,
    'current_version_id', w.current_version_id,
    'current_version_number', w.current_version_number,
    'accepted_version_id', w.accepted_version_id,
    'blocker_count', w.blocker_count,
    'blockers', v_blockers,
    'available_actions', v_actions,
    'next_action', v_next_action,
    'next_action_label', v_next_label,
    'next_action_href', w.next_action_href,
    'next_action_permission', v_next_permission,
    'workflow', v_workflow,
    'completed', jsonb_build_object(
      'submitted_at', w.submitted_at, 'accepted_at', w.accepted_at, 'rejected_at', w.rejected_at,
      'required_forms_complete', (w.incomplete_required_forms = 0),
      'declaration_accepted_at', w.declaration_accepted_at)
  );
END $$;

REVOKE ALL ON FUNCTION public.returns_filing_workflow_state(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_filing_workflow_state(uuid) TO authenticated;
