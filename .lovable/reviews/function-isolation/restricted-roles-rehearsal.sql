-- Trial only: ends in a deliberate error, so nothing is kept.
CREATE TEMP TABLE t_before AS SELECT (SELECT md5(string_agg(to_jsonb(x)::text,'' ORDER BY x.id)) FROM public.sec_role_permissions x WHERE x.role_id::text NOT LIKE 'a7c10e00%') perms,(SELECT md5(string_agg(to_jsonb(x)::text,'' ORDER BY x.id)) FROM public.applications x) apps,(SELECT md5(string_agg(to_jsonb(x)::text,'' ORDER BY x.id)) FROM public.approval_steps x) steps;
DELETE FROM public.user_dynamic_roles WHERE role_id::text LIKE 'a7c10e00%';
DELETE FROM public.sec_user_roles WHERE role_id::text LIKE 'a7c10e00%';
UPDATE public.profiles SET role_id=NULL WHERE role_id::text LIKE 'a7c10e00%';
-- Rollback of 0404: restores the three stage routines, removes the two roles from the Real Estate stages, then removes the roles.
-- Take back any grant of the two roles first; this refuses while anyone holds one.
DO $r$ BEGIN IF EXISTS (SELECT 1 FROM public.sec_user_roles WHERE role_id IN ('a7c10e00-0000-4000-8000-000000000001','a7c10e00-0000-4000-8000-000000000002')) THEN RAISE EXCEPTION 'take back the restricted roles from staff first'; END IF; END $r$;
CREATE OR REPLACE FUNCTION public.user_can_act_on_workflow_step(_user_id uuid, _step_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_step record;
  v_actor_system_roles text[];
  v_actor_dynamic_role_ids uuid[];
  v_required_role_name text;
  v_required_system_role text;
  v_role_match boolean := false;
  v_role_exact boolean := false;
  v_reason text := 'WRONG_APPROVER';
  v_internal_roles text[] := ARRAY['super_admin','admin','supervisor','licensing_officer','analyst','developer'];
  v_is_internal boolean := false;
  v_allow_equiv boolean := false;
  v_allowed text[];
  v_steps_total int := 0;
  v_current_idx int := 0;
  v_is_last boolean := false;
  v_is_first boolean := false;
  v_can_add_remark boolean := false;
  v_can_reject boolean := false;
  v_can_forward boolean := false;
  v_can_approve boolean := false;
  v_can_send_back boolean := false;
  v_can_escalate boolean := false;
  v_can_request_resubmission boolean := false;
  v_can_return_for_correction boolean := false;
  v_can_request_more_info boolean := false;
  v_cfg_role_ids uuid[];
  v_cfg_user_ids uuid[];
BEGIN
  IF _user_id IS NULL OR _step_id IS NULL THEN
    RETURN jsonb_build_object('can_act', false, 'reason', 'BAD_INPUT', 'deny_reason', 'BAD_INPUT');
  END IF;

  SELECT id, approver_role, approver_role_id, allowed_actions, name, step_order, workflow_id,
         approver_type, approver_config
    INTO v_step FROM public.approval_steps WHERE id = _step_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('can_act', false, 'reason', 'STEP_NOT_FOUND', 'deny_reason', 'STEP_NOT_FOUND');
  END IF;

  SELECT array_agg(DISTINCT r) INTO v_actor_system_roles FROM (
    SELECT role::text AS r FROM public.user_roles WHERE user_id = _user_id
    UNION
    SELECT ro.system_role FROM public.user_dynamic_roles udr
      JOIN public.roles ro ON ro.id = udr.role_id
     WHERE udr.user_id = _user_id AND ro.system_role IS NOT NULL
  ) sub;
  v_actor_system_roles := COALESCE(v_actor_system_roles, ARRAY[]::text[]);

  SELECT array_agg(DISTINCT role_id) INTO v_actor_dynamic_role_ids
    FROM public.user_dynamic_roles WHERE user_id = _user_id;
  v_actor_dynamic_role_ids := COALESCE(v_actor_dynamic_role_ids, ARRAY[]::uuid[]);

  -- `is_internal` is informational ONLY: it grants no decision right, it only
  -- permits a non-decisional remark (save_comment).
  v_is_internal := EXISTS (
    SELECT 1 FROM unnest(v_actor_system_roles) AS r WHERE r = ANY(v_internal_roles)
  );

  v_allow_equiv := COALESCE((v_step.approver_config->>'allow_system_role_equivalence')::boolean, false);

  IF COALESCE(v_step.approver_type, 'role_based_user') = 'specific_users' THEN
    SELECT ARRAY(
      SELECT (value)::uuid FROM jsonb_array_elements_text(
        COALESCE(v_step.approver_config->'user_ids', '[]'::jsonb)
      )
    ) INTO v_cfg_user_ids;
    IF _user_id = ANY(v_cfg_user_ids) THEN
      v_role_match := true; v_role_exact := true; v_reason := 'SPECIFIC_USER_MATCH';
    END IF;
    v_required_role_name := 'specific users';
    v_required_system_role := NULL;
  ELSE
    SELECT ARRAY(
      SELECT (value)::uuid FROM jsonb_array_elements_text(
        COALESCE(v_step.approver_config->'role_ids', '[]'::jsonb)
      )
    ) INTO v_cfg_role_ids;

    IF v_step.approver_role_id IS NOT NULL THEN
      SELECT name, system_role INTO v_required_role_name, v_required_system_role
        FROM public.roles WHERE id = v_step.approver_role_id;
      IF v_step.approver_role_id = ANY(v_actor_dynamic_role_ids) THEN
        v_role_match := true; v_role_exact := true; v_reason := 'DYNAMIC_ROLE_MATCH';
      ELSIF v_allow_equiv
         AND v_required_system_role IS NOT NULL
         AND v_required_system_role = ANY(v_actor_system_roles) THEN
        v_role_match := true; v_reason := 'SYSTEM_ROLE_EQUIVALENT_MATCH';
      END IF;
    ELSE
      v_required_role_name := v_step.approver_role::text;
      v_required_system_role := v_step.approver_role::text;
      IF v_step.approver_role::text = ANY(v_actor_system_roles) THEN
        v_role_match := true; v_role_exact := true; v_reason := 'LEGACY_SYSTEM_ROLE_MATCH';
      END IF;
    END IF;

    IF NOT v_role_match AND array_length(v_cfg_role_ids, 1) > 0 THEN
      IF EXISTS (
        SELECT 1 FROM unnest(v_cfg_role_ids) AS rid
        WHERE rid = ANY(v_actor_dynamic_role_ids)
      ) THEN
        v_role_match := true; v_role_exact := true; v_reason := 'CFG_ROLE_MATCH';
      ELSIF v_allow_equiv AND EXISTS (
        SELECT 1 FROM public.roles ro
        WHERE ro.id = ANY(v_cfg_role_ids)
          AND ro.system_role IS NOT NULL
          AND ro.system_role = ANY(v_actor_system_roles)
      ) THEN
        v_role_match := true; v_reason := 'CFG_ROLE_SYSTEM_MATCH';
      END IF;
    END IF;
  END IF;

  IF NOT v_role_match AND 'super_admin' = ANY(v_actor_system_roles) THEN
    v_role_match := true; v_reason := 'SUPER_ADMIN_OVERRIDE';
  END IF;

  SELECT count(*),
         (SELECT count(*) FROM public.approval_steps s2
          WHERE s2.workflow_id = v_step.workflow_id AND s2.step_order < v_step.step_order)
    INTO v_steps_total, v_current_idx
    FROM public.approval_steps WHERE workflow_id = v_step.workflow_id;
  v_is_first := (v_current_idx = 0);
  v_is_last  := (v_steps_total > 0 AND v_current_idx = v_steps_total - 1);

  v_allowed := ARRAY(SELECT jsonb_array_elements_text(COALESCE(v_step.allowed_actions, '[]'::jsonb)));

  v_can_add_remark := v_is_internal;
  IF v_role_match THEN
    v_can_reject := ('reject' = ANY(v_allowed));
    IF 'approve' = ANY(v_allowed) THEN
      IF v_is_last THEN v_can_approve := true; ELSE v_can_forward := true; END IF;
    END IF;
    v_can_send_back := ('send_back' = ANY(v_allowed));
    v_can_escalate := (NOT v_is_last) AND ('escalate' = ANY(v_allowed));
    v_can_request_resubmission := ('request_resubmission' = ANY(v_allowed));
    v_can_return_for_correction := ('return_for_correction' = ANY(v_allowed));
    v_can_request_more_info := ('request_more_info' = ANY(v_allowed));
  END IF;

  RETURN jsonb_build_object(
    'can_act', v_role_match,
    'reason', v_reason,
    'deny_reason', CASE WHEN v_role_match THEN NULL ELSE 'WRONG_APPROVER' END,
    'role_exact', v_role_exact,
    'is_internal', v_is_internal,
    'approver_type', COALESCE(v_step.approver_type, 'role_based_user'),
    'required_role_name', v_required_role_name,
    'required_system_role', v_required_system_role,
    'actor_system_roles', to_jsonb(v_actor_system_roles),
    'is_first', v_is_first,
    'is_last', v_is_last,
    'allowed_actions', to_jsonb(v_allowed),
    'can_add_remark', v_can_add_remark,
    'can_reject', v_can_reject,
    'can_forward', v_can_forward,
    'can_approve', v_can_approve,
    'can_send_back', v_can_send_back,
    'can_escalate', v_can_escalate,
    'can_request_resubmission', v_can_request_resubmission,
    'can_return_for_correction', v_can_return_for_correction,
    'can_request_more_info', v_can_request_more_info
  );
END;
$function$

;
CREATE OR REPLACE FUNCTION public.perform_workflow_transition(_application_id uuid, _instance_id uuid, _step_id uuid, _action_type text, _comments text, _actor_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record;
  v_instance record;
  v_step record;
  v_auth jsonb;
  v_allowed_actions text[];
  v_steps_total int;
  v_current_idx int;
  v_is_first boolean;
  v_is_last boolean;
  v_next_step record;
  v_prev_step record;
  v_new_step_id uuid;
  v_new_app_status text;
  v_new_instance_status text;
  v_now timestamptz := now();
  v_role_match boolean;
  v_is_internal boolean;
  v_action_cfg record;
  v_has_cfg boolean := false;
  v_effective_action text;
BEGIN
  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);

  BEGIN
    _actor_id := public.workflow_resolve_actor(_actor_id);
  EXCEPTION WHEN insufficient_privilege THEN
    RETURN jsonb_build_object('error', SQLERRM, 'code', SQLERRM,
                              'http', CASE WHEN SQLERRM = 'UNAUTHORIZED' THEN 401 ELSE 403 END);
  END;
  IF NOT public.application_within_responsibility(_actor_id,_application_id) THEN RETURN jsonb_build_object('error','Application is outside your responsibility.','code','FORBIDDEN','http',403); END IF;
  IF _action_type NOT IN (
    'approve','reject','send_back','escalate',
    'request_resubmission','return_for_correction','request_more_info',
    'save_comment'
  ) THEN
    RETURN jsonb_build_object('error','Invalid action_type','code','BAD_ACTION','http',400);
  END IF;

  -- save_comment progresses like approve internally but is recorded as itself.
  v_effective_action := CASE WHEN _action_type = 'save_comment' THEN 'approve' ELSE _action_type END;

  SELECT id, applicant_id, application_number, status, workflow_id
    INTO v_app FROM public.applications WHERE id = _application_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Application not found','code','NOT_FOUND','http',404);
  END IF;

  IF v_app.status NOT IN ('submitted','in_progress') THEN
    IF v_effective_action = 'approve' AND v_app.status = 'approved' THEN
      RETURN jsonb_build_object('final_approval', true, 'http', 200);
    END IF;
    RETURN jsonb_build_object('error',format('Application is in ''%s'' status', v_app.status),
                              'code','INVALID_STATUS','http',409);
  END IF;

  SELECT id, workflow_id, current_step_id, status INTO v_instance
    FROM public.workflow_instances
   WHERE entity_id = _application_id AND entity_type = 'application' AND status = 'active'
   ORDER BY created_at DESC LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','No active workflow instance','code','NO_ACTIVE_INSTANCE','http',409);
  END IF;
  IF _instance_id IS NOT NULL AND _instance_id <> v_instance.id THEN
    RETURN jsonb_build_object('error','Stale workflow instance','code','STALE_INSTANCE','http',409);
  END IF;
  IF _step_id IS NOT NULL AND _step_id <> v_instance.current_step_id THEN
    RETURN jsonb_build_object('error','Stale step','code','STALE_STEP','http',409);
  END IF;

  SELECT id, step_order, name, approver_role, approver_role_id, allowed_actions
    INTO v_step FROM public.approval_steps WHERE id = v_instance.current_step_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Current step not found','code','STEP_NOT_FOUND','http',409);
  END IF;

  -- Load per-action config using the effective action (save_comment reuses approve config)
  SELECT * INTO v_action_cfg FROM public.approval_step_actions
   WHERE step_id = v_step.id AND action_type = v_effective_action;
  v_has_cfg := FOUND AND COALESCE(v_action_cfg.is_enabled, true);

  -- Mandatory remarks
  IF (_action_type IN (
        'approve','reject','request_resubmission',
        'return_for_correction','request_more_info','save_comment'
      ) OR (v_has_cfg AND v_action_cfg.require_comments))
     AND (_comments IS NULL OR length(trim(_comments)) = 0) THEN
    RETURN jsonb_build_object('error','Remarks are mandatory for this action','code','REMARKS_REQUIRED','http',422);
  END IF;

  SELECT count(*),
         (SELECT count(*) FROM public.approval_steps s2
          WHERE s2.workflow_id = v_instance.workflow_id AND s2.step_order < v_step.step_order)
    INTO v_steps_total, v_current_idx
    FROM public.approval_steps WHERE workflow_id = v_instance.workflow_id;
  v_is_first := (v_current_idx = 0);
  v_is_last  := (v_current_idx = v_steps_total - 1);

  v_auth := public.user_can_act_on_workflow_step(_actor_id, v_step.id);
  v_role_match := COALESCE((v_auth->>'can_act')::boolean, false);
  v_is_internal := COALESCE((v_auth->>'is_internal')::boolean, false);

  IF _action_type = 'save_comment' THEN
    -- Save Comment requires internal user on the step but does not need role match to approve.
    IF NOT v_is_internal THEN
      RETURN jsonb_build_object('error','Only internal staff can save a comment on this step',
                                'code','FORBIDDEN','http',403,'diagnostic',v_auth);
    END IF;
  ELSIF NOT v_role_match THEN
    PERFORM public.log_workflow_authz_denial(_actor_id, v_step.id, _action_type, COALESCE(v_auth->>'reason','WRONG_APPROVER'), v_auth);
    RETURN jsonb_build_object(
      'error', format('Only %s can act on this step',
                      COALESCE(v_auth->>'required_role_name', v_step.approver_role::text)),
      'code','WRONG_APPROVER','http',403,
      'diagnostic', v_auth
    );
  END IF;

  -- Skip allowed_actions gate for save_comment (implicitly available on every step)
  IF _action_type <> 'save_comment' THEN
    v_allowed_actions := ARRAY(SELECT jsonb_array_elements_text(COALESCE(v_step.allowed_actions, '[]'::jsonb)));
    IF NOT (_action_type = ANY(v_allowed_actions)) THEN
      RETURN jsonb_build_object('error',format('Action ''%s'' is not allowed on this step', _action_type),
                                'code','ACTION_NOT_ALLOWED','http',422);
    END IF;
  END IF;

  v_new_step_id := v_step.id;
  v_new_app_status := NULL;
  v_new_instance_status := NULL;

  IF v_has_cfg AND _action_type NOT IN ('save_comment', 'reject') THEN
    IF v_action_cfg.next_step_mode = 'end_workflow' THEN
      IF v_action_cfg.end_state = 'approved' THEN
        RETURN jsonb_build_object('final_approval', true, 'http', 200);
      ELSIF v_action_cfg.end_state = 'rejected' THEN
        v_new_app_status := 'rejected';
        v_new_instance_status := 'completed';
      ELSIF v_action_cfg.end_state = 'cancelled' THEN
        v_new_app_status := 'cancelled';
        v_new_instance_status := 'completed';
      ELSE
        v_new_app_status := CASE WHEN _action_type='reject' THEN 'rejected' ELSE 'approved' END;
        v_new_instance_status := 'completed';
      END IF;
    ELSIF v_action_cfg.next_step_mode = 'specific_step' AND v_action_cfg.next_step_id IS NOT NULL THEN
      v_new_step_id := v_action_cfg.next_step_id;
      v_new_app_status := 'in_progress';
    ELSIF v_action_cfg.next_step_mode = 'previous' THEN
      SELECT id INTO v_prev_step FROM public.approval_steps
       WHERE workflow_id = v_instance.workflow_id AND step_order < v_step.step_order
       ORDER BY step_order DESC LIMIT 1;
      IF FOUND THEN
        v_new_step_id := v_prev_step.id;
        v_new_app_status := 'in_progress';
      END IF;
    ELSIF v_action_cfg.next_step_mode = 'return_to_applicant' THEN
      v_new_app_status := CASE
        WHEN _action_type = 'request_more_info' THEN 'info_requested'
        WHEN _action_type = 'return_for_correction' THEN 'returned_for_correction'
        ELSE 'resubmission_required'
      END;
      v_new_instance_status := 'paused';
    ELSIF v_action_cfg.next_step_mode = 'keep' THEN
      v_new_app_status := 'in_progress';
    ELSE
      SELECT id INTO v_next_step FROM public.approval_steps
       WHERE workflow_id = v_instance.workflow_id AND step_order > v_step.step_order
       ORDER BY step_order ASC LIMIT 1;
      IF FOUND THEN
        v_new_step_id := v_next_step.id;
        v_new_app_status := 'in_progress';
      ELSIF _action_type = 'approve' THEN
        RETURN jsonb_build_object('final_approval', true, 'http', 200);
      END IF;
    END IF;

    IF v_action_cfg.result_status_override IS NOT NULL
       AND length(trim(v_action_cfg.result_status_override)) > 0
       AND v_new_instance_status IS DISTINCT FROM 'completed' THEN
      v_new_app_status := v_action_cfg.result_status_override;
    END IF;
  ELSE
    -- Legacy / save_comment path: use built-in progression by effective action
    IF _action_type = 'send_back' AND v_is_first THEN
      RETURN jsonb_build_object('error','Cannot send back from the first step','code','CANNOT_SEND_BACK','http',422);
    END IF;
    IF _action_type = 'escalate' AND v_is_last THEN
      RETURN jsonb_build_object('error','Cannot escalate from the last step','code','CANNOT_ESCALATE','http',422);
    END IF;

    IF v_effective_action = 'approve' AND v_is_last THEN
      -- For save_comment on the last step: final approval path
      RETURN jsonb_build_object('final_approval', true, 'http', 200);
    END IF;

    IF v_effective_action = 'approve' THEN
      SELECT id INTO v_next_step FROM public.approval_steps
       WHERE workflow_id = v_instance.workflow_id AND step_order > v_step.step_order
       ORDER BY step_order ASC LIMIT 1;
      IF FOUND THEN v_new_step_id := v_next_step.id; v_new_app_status := 'in_progress'; END IF;
    ELSIF _action_type = 'reject' THEN
      v_new_app_status := 'rejected'; v_new_instance_status := 'completed';
    ELSIF _action_type = 'send_back' THEN
      SELECT id INTO v_prev_step FROM public.approval_steps
       WHERE workflow_id = v_instance.workflow_id AND step_order < v_step.step_order
       ORDER BY step_order DESC LIMIT 1;
      IF FOUND THEN v_new_step_id := v_prev_step.id; v_new_app_status := 'in_progress'; END IF;
    ELSIF _action_type = 'escalate' THEN
      SELECT id INTO v_next_step FROM public.approval_steps
       WHERE workflow_id = v_instance.workflow_id AND step_order > v_step.step_order
       ORDER BY step_order ASC LIMIT 1;
      IF FOUND THEN v_new_step_id := v_next_step.id; v_new_app_status := 'in_progress'; END IF;
    ELSIF _action_type = 'request_resubmission' THEN
      v_new_app_status := 'resubmission_required'; v_new_instance_status := 'paused';
    ELSIF _action_type = 'return_for_correction' THEN
      v_new_app_status := 'returned_for_correction'; v_new_instance_status := 'paused';
    ELSIF _action_type = 'request_more_info' THEN
      v_new_app_status := 'info_requested'; v_new_instance_status := 'paused';
    END IF;
  END IF;

  -- Enforce one save_comment per (actor, step) — replace older row
  IF _action_type = 'save_comment' THEN
    DELETE FROM public.approval_actions
     WHERE application_id = _application_id
       AND step_id = v_step.id
       AND actor_id = _actor_id
       AND action_type = 'save_comment';
  END IF;

  INSERT INTO public.approval_actions (
    application_id, workflow_instance_id, step_id, actor_id, action, action_type, comments
  )
  VALUES (
    _application_id, v_instance.id, v_step.id, _actor_id,
    CASE WHEN _action_type = 'save_comment' THEN 'comment_saved' ELSE _action_type END,
    _action_type, _comments
  );

  UPDATE public.workflow_instances
     SET current_step_id = v_new_step_id,
         status = COALESCE(v_new_instance_status, status),
         updated_at = v_now
   WHERE id = v_instance.id;

  IF v_new_app_status IS NOT NULL THEN
    UPDATE public.applications
       SET status = v_new_app_status,
           current_step_id = v_new_step_id,
           updated_at = v_now
     WHERE id = _application_id;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'action_type', _action_type,
    'application_id', _application_id,
    'application_number', v_app.application_number,
    'new_step_id', v_new_step_id,
    'new_status', COALESCE(v_new_app_status, v_app.status),
    'instance_paused', (v_new_instance_status = 'paused'),
    'used_action_config', v_has_cfg,
    'http', 200
  );
END;
$function$

;
CREATE OR REPLACE FUNCTION public.perform_final_workflow_approval(_application_id uuid, _instance_id uuid, _step_id uuid, _comments text, _actor_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record; v_instance record; v_step record;
  v_steps_total int; v_current_idx int;
  v_auth jsonb;
  v_allowed_actions text[];
  v_now timestamptz := now();
  v_provision jsonb;
  v_license_id uuid; v_license_number text; v_licensee_id uuid;
  v_readiness jsonb;
  v_plan jsonb;
  v_is_f5 boolean := false;
  v_effect jsonb;
  v_effect_rows int;
BEGIN
  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);

  BEGIN
    _actor_id := public.workflow_resolve_actor(_actor_id);
  EXCEPTION WHEN insufficient_privilege THEN
    RETURN jsonb_build_object('error', SQLERRM, 'code', SQLERRM,
                              'http', CASE WHEN SQLERRM = 'UNAUTHORIZED' THEN 401 ELSE 403 END);
  END;

  IF NOT public.application_within_responsibility(_actor_id,_application_id) THEN RETURN jsonb_build_object('error','Application is outside your responsibility.','code','FORBIDDEN','http',403); END IF;
  IF _actor_id IS NULL THEN
    RETURN jsonb_build_object('error','UNAUTHORIZED','code','UNAUTHORIZED','http',401);
  END IF;
  PERFORM set_config('app.workflow_actor_id', _actor_id::text, true);

  IF _comments IS NULL OR length(trim(_comments)) = 0 THEN
    RETURN jsonb_build_object('error','Remarks are mandatory for approval','code','REMARKS_REQUIRED','http',422);
  END IF;

  SELECT id, applicant_id, application_number, status, license_type,
         regulator_id, workflow_id, data, approved_at
    INTO v_app FROM public.applications WHERE id=_application_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Application not found','code','NOT_FOUND','http',404);
  END IF;

  -- Canonical F4 / F5 classification: licence + service binding only.
  v_plan := public.post_license_effect_plan(_application_id);
  v_is_f5 := COALESCE((v_plan->>'is_post_license')::boolean, false);

  IF v_app.status = 'approved' THEN
    IF v_is_f5 THEN
      v_effect := public.apply_post_license_effect(_application_id);
      RETURN jsonb_build_object('success',true,'http',200,'already_processed',true,
        'post_license', true,
        'application_id',_application_id,
        'applicant_id',v_app.applicant_id,
        'effect', v_effect,
        'effect_plan', v_plan);
    END IF;
    v_provision := public.provision_application_entity(_application_id);
    PERFORM public.assert_license_term_integrity(NULLIF(v_provision->>'license_id','')::uuid, _actor_id);
    RETURN jsonb_build_object('success',true,'http',200,'already_processed',true,
      'application_id',_application_id,
      'applicant_id',v_app.applicant_id,
      'provision', v_provision);
  END IF;

  IF v_app.status NOT IN ('submitted','in_progress') THEN
    RETURN jsonb_build_object('error',format('Cannot approve application in ''%s'' status', v_app.status),
                              'code','INVALID_STATUS','http',409);
  END IF;

  SELECT id, workflow_id, current_step_id, status INTO v_instance
    FROM public.workflow_instances
   WHERE entity_id=_application_id AND entity_type='application' AND status='active'
   ORDER BY created_at DESC LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','No active workflow instance','code','NO_ACTIVE_INSTANCE','http',409);
  END IF;
  IF _instance_id IS NOT NULL AND _instance_id<>v_instance.id THEN
    RETURN jsonb_build_object('error','Stale workflow instance','code','STALE_INSTANCE','http',409);
  END IF;
  IF _step_id IS NOT NULL AND _step_id<>v_instance.current_step_id THEN
    RETURN jsonb_build_object('error','Stale step','code','STALE_STEP','http',409);
  END IF;

  SELECT id, step_order, approver_role, approver_role_id, allowed_actions
    INTO v_step FROM public.approval_steps WHERE id=v_instance.current_step_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Current step not found','code','STEP_NOT_FOUND','http',409);
  END IF;

  SELECT count(*),
         (SELECT count(*) FROM public.approval_steps s2
          WHERE s2.workflow_id=v_instance.workflow_id AND s2.step_order<v_step.step_order)
    INTO v_steps_total, v_current_idx
    FROM public.approval_steps WHERE workflow_id=v_instance.workflow_id;

  IF v_current_idx <> v_steps_total - 1 THEN
    RETURN jsonb_build_object('error','Final approval requires last workflow step','code','NOT_LAST_STEP','http',422);
  END IF;

  v_auth := public.user_can_act_on_workflow_step(_actor_id, v_step.id);
  IF NOT (v_auth->>'can_act')::boolean THEN
    PERFORM public.log_workflow_authz_denial(_actor_id, v_step.id, 'approve', COALESCE(v_auth->>'reason','WRONG_APPROVER'), v_auth);
    RETURN jsonb_build_object('error',
      format('Only %s can act on this step', COALESCE(v_auth->>'required_role_name', v_step.approver_role::text)),
      'code','WRONG_APPROVER','http',403,
      'diagnostic', v_auth);
  END IF;

  v_allowed_actions := ARRAY(SELECT jsonb_array_elements_text(COALESCE(v_step.allowed_actions, '[]'::jsonb)));
  IF NOT ('approve' = ANY(v_allowed_actions)) THEN
    RETURN jsonb_build_object('error','Approve is not allowed on this step','code','ACTION_NOT_ALLOWED','http',422);
  END IF;

  -- ============ F4-B: server-authoritative licensing readiness ============
  -- Readiness itself stays read-only; reconcile filed responses first, in this transaction.
  PERFORM public.application_reconcile_form_requirements(_application_id);
  v_readiness := public.application_licensing_readiness(_application_id);
  IF COALESCE(v_readiness->>'state','') <> 'PASS' THEN
    PERFORM public.create_audit_log(_actor_id, 'application_final_approval_blocked', 'application',
      _application_id::text, NULL, jsonb_build_object('readiness', v_readiness), NULL);
    RETURN jsonb_build_object(
      'error','Licensing prerequisites are not satisfied for this application',
      'code', CASE WHEN v_readiness->>'state' = 'BUSINESS_CONFIGURATION_REQUIRED'
                   THEN 'BUSINESS_CONFIGURATION_REQUIRED' ELSE 'LICENSING_READINESS_BLOCKED' END,
      'http',422,
      'readiness', v_readiness);
  END IF;

  -- ================== F5-B3: governed post-approval effect ==================
  IF v_is_f5 THEN
    -- F5-B3 fail-closed: a NEW post-licensing decision may only be approved when
    -- the canonical effect plan is READY. Every other state is refused with a
    -- governed, machine-readable blocked result (never a generic success).
    IF COALESCE(v_plan->>'state','') <> 'READY' THEN
      PERFORM public.create_audit_log(_actor_id, 'post_license.effect.blocked', 'application',
        _application_id::text, NULL, jsonb_build_object('effect_plan', v_plan), NULL);
      RETURN jsonb_build_object(
        'success', false,
        'blocked', true,
        'error','The governed post-licensing effect cannot be applied for this request',
        'code', COALESCE(v_plan->>'code','POST_LICENSE_EFFECT_BLOCKED'),
        'http',422,
        'application_id', _application_id,
        'plan_state', v_plan->>'state',
        'plan_code', v_plan->>'code',
        'blockers', COALESCE(v_plan->'blockers','[]'::jsonb),
        'effect_plan', v_plan,
        'readiness', v_readiness);
    END IF;

    UPDATE public.applications SET status='approved', approved_at=v_now, updated_at=v_now WHERE id=_application_id;
    UPDATE public.workflow_instances SET status='completed', completed_at=v_now, updated_at=v_now WHERE id=v_instance.id;

    -- Same transaction as the approval. Any failure aborts the whole decision.
    v_effect := public.apply_post_license_effect(_application_id);
    IF NOT COALESCE((v_effect->>'success')::boolean,false) THEN
      RAISE EXCEPTION 'POST_LICENSE_EFFECT_FAILED' USING ERRCODE='22023';
    END IF;

    SELECT count(*) INTO v_effect_rows FROM public.post_license_effects
     WHERE application_id = _application_id AND state = 'APPLIED';
    IF v_effect_rows <> 1 THEN
      RAISE EXCEPTION 'POST_LICENSE_EFFECT_LEDGER_INVALID' USING ERRCODE='22023';
    END IF;

    INSERT INTO public.approval_actions (application_id, step_id, workflow_instance_id, actor_id,
      action, action_type, comments, responded_at)
    VALUES (_application_id, v_step.id, v_instance.id, _actor_id,
      'approve_final', 'approve', NULLIF(trim(_comments),''), v_now)
    ON CONFLICT (application_id) WHERE action='approve_final' DO NOTHING;

    PERFORM public.create_audit_log(_actor_id, 'post_license.application_final_approved', 'application',
      _application_id::text, NULL,
      jsonb_build_object('effect', v_effect, 'effect_plan', v_plan,
                         'auth', v_auth, 'readiness', v_readiness), NULL);

    PERFORM public.create_notification(v_app.applicant_id,
      'Request Approved: ' || v_app.application_number,
      'Your post-licensing request has been approved and the regulatory record has been updated.',
      'success', 'application', _application_id::text);

    RETURN jsonb_build_object('success',true,'http',200,
      'post_license', true,
      'application_id',_application_id,
      'applicant_id',v_app.applicant_id,
      'effect', v_effect,
      'effect_plan', v_plan,
      'readiness', v_readiness);
  END IF;

  -- ===================== F4 initial licensing (frozen path) =================
  UPDATE public.applications SET status='approved', approved_at=v_now, updated_at=v_now WHERE id=_application_id;
  UPDATE public.workflow_instances SET status='completed', completed_at=v_now, updated_at=v_now WHERE id=v_instance.id;

  v_provision := public.provision_application_entity(_application_id);
  v_license_id    := NULLIF(v_provision->>'license_id','')::uuid;
  v_license_number := v_provision->>'license_number';
  v_licensee_id   := NULLIF(v_provision->>'licensee_id','')::uuid;

  -- ===== F4-B5 / DEF-F4-C-04: issuance is invalid without an opening term =====
  PERFORM public.assert_license_term_integrity(v_license_id, _actor_id);

  INSERT INTO public.approval_actions (application_id, step_id, workflow_instance_id, actor_id,
    action, action_type, comments, responded_at)
  VALUES (_application_id, v_step.id, v_instance.id, _actor_id,
    'approve_final', 'approve', NULLIF(trim(_comments),''), v_now)
  ON CONFLICT (application_id) WHERE action='approve_final' DO NOTHING;

  PERFORM public.create_audit_log(_actor_id, 'application_final_approved', 'application',
    _application_id::text, NULL,
    jsonb_build_object('license_id',v_license_id,'license_number',v_license_number,
                       'licensee_id',v_licensee_id, 'auth', v_auth,
                       'provision', v_provision, 'readiness', v_readiness), NULL);

  PERFORM public.create_notification(v_app.applicant_id,
    'Application Approved: ' || v_app.application_number,
    CASE WHEN v_license_number IS NOT NULL
         THEN 'Your application has been approved. License Number: ' || v_license_number
         ELSE 'Your application has been approved. Your license will be issued once payment is verified.' END,
    'success', 'application', _application_id::text);

  RETURN jsonb_build_object('success',true,'http',200,
    'application_id',_application_id,
    'license_id',v_license_id,
    'license_number',v_license_number,
    'licensee_id',v_licensee_id,
    'applicant_id',v_app.applicant_id,
    'readiness', v_readiness,
    'provision', v_provision);
END;
$function$

;
UPDATE public.approval_steps s SET approver_config=jsonb_set(s.approver_config,'{role_ids}',(SELECT COALESCE(jsonb_agg(x),'[]'::jsonb) FROM jsonb_array_elements(s.approver_config->'role_ids') x WHERE x #>> '{}' NOT LIKE 'a7c10e00-0000-4000-8000-00000000000%'))
 WHERE s.id IN ('0c82cbe9-87c8-42ef-a5b9-f71e1e603745','38e0074e-017d-4fbc-8337-4488bddae885');
DELETE FROM public.role_permissions rp USING public.permissions p WHERE p.id=rp.permission_id AND p.name<>'view' AND rp.role_id IN ('a7c10e00-0000-4000-8000-000000000001','a7c10e00-0000-4000-8000-000000000002');
DELETE FROM public.role_permissions WHERE role_id IN ('a7c10e00-0000-4000-8000-000000000001','a7c10e00-0000-4000-8000-000000000002');
DELETE FROM public.sec_role_permissions WHERE role_id IN ('a7c10e00-0000-4000-8000-000000000001','a7c10e00-0000-4000-8000-000000000002');
DELETE FROM public.sec_roles WHERE id IN ('a7c10e00-0000-4000-8000-000000000001','a7c10e00-0000-4000-8000-000000000002');
DELETE FROM public.roles WHERE id IN ('a7c10e00-0000-4000-8000-000000000001','a7c10e00-0000-4000-8000-000000000002');
DROP FUNCTION public.holds_restricted_licensing_role(uuid,uuid[]);
DROP FUNCTION public.workflow_lists_restricted_licensing_role(uuid);
DROP FUNCTION public.licensing_restricted_role_ids();
DROP FUNCTION public.licensing_restricted_officer_role();
DROP FUNCTION public.licensing_restricted_approver_role();

DO $c$ BEGIN
  IF (SELECT md5(pg_get_functiondef(p.oid)) FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.proname='user_can_act_on_workflow_step')<>'53f49e954e90bed7023035bef454bd73' THEN RAISE EXCEPTION 'routine user_can_act_on_workflow_step not restored'; END IF;
  IF (SELECT md5(pg_get_functiondef(p.oid)) FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.proname='perform_workflow_transition')<>'98b8b0931ba5bac806e1fc7930a5f2e7' THEN RAISE EXCEPTION 'routine perform_workflow_transition not restored'; END IF;
  IF (SELECT md5(pg_get_functiondef(p.oid)) FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.proname='perform_final_workflow_approval')<>'bc2c35adf7ab9448a943540898af4cbb' THEN RAISE EXCEPTION 'routine perform_final_workflow_approval not restored'; END IF;
  IF EXISTS (SELECT 1 FROM public.approval_steps WHERE approver_config::text LIKE '%a7c10e00%') THEN RAISE EXCEPTION 'stages not restored'; END IF;
END $c$;
-- Two restricted licensing roles (no grants to anyone) and their place in the Real Estate Licence Approval Workflow.
-- Standard roles, stage order, actions and readiness checks stay as they are.
CREATE FUNCTION public.licensing_restricted_officer_role() RETURNS uuid LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $$ SELECT 'a7c10e00-0000-4000-8000-000000000001'::uuid $$;
CREATE FUNCTION public.licensing_restricted_approver_role() RETURNS uuid LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $$ SELECT 'a7c10e00-0000-4000-8000-000000000002'::uuid $$;
CREATE FUNCTION public.licensing_restricted_role_ids() RETURNS uuid[] LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $$ SELECT ARRAY[public.licensing_restricted_officer_role(), public.licensing_restricted_approver_role()] $$;
CREATE FUNCTION public.holds_restricted_licensing_role(_user uuid, _roles uuid[]) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT EXISTS (SELECT 1 FROM public.sec_user_roles ur JOIN public.sec_roles r ON r.id = ur.role_id AND r.status = 'active'
                  WHERE ur.user_id = _user AND ur.role_id = ANY (_roles) AND ur.role_id = ANY (public.licensing_restricted_role_ids())
                    AND ur.status = 'active' AND (ur.effective_from IS NULL OR ur.effective_from <= now())
                    AND (ur.effective_until IS NULL OR ur.effective_until > now())) $$;
CREATE FUNCTION public.workflow_lists_restricted_licensing_role(_workflow uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT EXISTS (SELECT 1 FROM public.approval_steps s WHERE s.workflow_id = _workflow
                  AND (s.approver_role_id = ANY (public.licensing_restricted_role_ids())
                       OR COALESCE(s.approver_config->'role_ids','[]'::jsonb) ?| ARRAY(SELECT x::text FROM unnest(public.licensing_restricted_role_ids()) x))) $$;
REVOKE ALL ON FUNCTION public.licensing_restricted_officer_role(), public.licensing_restricted_approver_role(), public.licensing_restricted_role_ids(), public.holds_restricted_licensing_role(uuid,uuid[]), public.workflow_lists_restricted_licensing_role(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.licensing_restricted_officer_role(), public.licensing_restricted_approver_role(), public.licensing_restricted_role_ids(), public.holds_restricted_licensing_role(uuid,uuid[]), public.workflow_lists_restricted_licensing_role(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.user_can_act_on_workflow_step(_user_id uuid, _step_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_step record;
  v_actor_system_roles text[];
  v_actor_dynamic_role_ids uuid[];
  v_required_role_name text;
  v_required_system_role text;
  v_role_match boolean := false;
  v_role_exact boolean := false;
  v_reason text := 'WRONG_APPROVER';
  v_internal_roles text[] := ARRAY['super_admin','admin','supervisor','licensing_officer','analyst','developer'];
  v_is_internal boolean := false;
  v_allow_equiv boolean := false;
  v_allowed text[];
  v_steps_total int := 0;
  v_current_idx int := 0;
  v_is_last boolean := false;
  v_is_first boolean := false;
  v_can_add_remark boolean := false;
  v_can_reject boolean := false;
  v_can_forward boolean := false;
  v_can_approve boolean := false;
  v_can_send_back boolean := false;
  v_can_escalate boolean := false;
  v_can_request_resubmission boolean := false;
  v_can_return_for_correction boolean := false;
  v_can_request_more_info boolean := false;
  v_cfg_role_ids uuid[];
  v_cfg_user_ids uuid[];
BEGIN
  IF _user_id IS NULL OR _step_id IS NULL THEN
    RETURN jsonb_build_object('can_act', false, 'reason', 'BAD_INPUT', 'deny_reason', 'BAD_INPUT');
  END IF;

  SELECT id, approver_role, approver_role_id, allowed_actions, name, step_order, workflow_id,
         approver_type, approver_config
    INTO v_step FROM public.approval_steps WHERE id = _step_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('can_act', false, 'reason', 'STEP_NOT_FOUND', 'deny_reason', 'STEP_NOT_FOUND');
  END IF;

  SELECT array_agg(DISTINCT r) INTO v_actor_system_roles FROM (
    SELECT role::text AS r FROM public.user_roles WHERE user_id = _user_id
    UNION
    SELECT ro.system_role FROM public.user_dynamic_roles udr
      JOIN public.roles ro ON ro.id = udr.role_id
     WHERE udr.user_id = _user_id AND ro.system_role IS NOT NULL
  ) sub;
  v_actor_system_roles := COALESCE(v_actor_system_roles, ARRAY[]::text[]);

  SELECT array_agg(DISTINCT role_id) INTO v_actor_dynamic_role_ids
    FROM public.user_dynamic_roles WHERE user_id = _user_id
     -- A restricted licensing role counts only while its grant is in force.
     AND (NOT (role_id = ANY (public.licensing_restricted_role_ids()))
          OR public.holds_restricted_licensing_role(_user_id, ARRAY[role_id]));
  v_actor_dynamic_role_ids := COALESCE(v_actor_dynamic_role_ids, ARRAY[]::uuid[]);

  -- `is_internal` is informational ONLY: it grants no decision right, it only
  -- permits a non-decisional remark (save_comment).
  v_is_internal := EXISTS (
    SELECT 1 FROM unnest(v_actor_system_roles) AS r WHERE r = ANY(v_internal_roles)
  );

  v_allow_equiv := COALESCE((v_step.approver_config->>'allow_system_role_equivalence')::boolean, false);

  IF COALESCE(v_step.approver_type, 'role_based_user') = 'specific_users' THEN
    SELECT ARRAY(
      SELECT (value)::uuid FROM jsonb_array_elements_text(
        COALESCE(v_step.approver_config->'user_ids', '[]'::jsonb)
      )
    ) INTO v_cfg_user_ids;
    IF _user_id = ANY(v_cfg_user_ids) THEN
      v_role_match := true; v_role_exact := true; v_reason := 'SPECIFIC_USER_MATCH';
    END IF;
    v_required_role_name := 'specific users';
    v_required_system_role := NULL;
  ELSE
    SELECT ARRAY(
      SELECT (value)::uuid FROM jsonb_array_elements_text(
        COALESCE(v_step.approver_config->'role_ids', '[]'::jsonb)
      )
    ) INTO v_cfg_role_ids;

    IF v_step.approver_role_id IS NOT NULL THEN
      SELECT name, system_role INTO v_required_role_name, v_required_system_role
        FROM public.roles WHERE id = v_step.approver_role_id;
      IF v_step.approver_role_id = ANY(v_actor_dynamic_role_ids) THEN
        v_role_match := true; v_role_exact := true; v_reason := 'DYNAMIC_ROLE_MATCH';
      ELSIF v_allow_equiv
         AND v_required_system_role IS NOT NULL
         AND v_required_system_role = ANY(v_actor_system_roles) THEN
        v_role_match := true; v_reason := 'SYSTEM_ROLE_EQUIVALENT_MATCH';
      END IF;
    ELSE
      v_required_role_name := v_step.approver_role::text;
      v_required_system_role := v_step.approver_role::text;
      IF v_step.approver_role::text = ANY(v_actor_system_roles) THEN
        v_role_match := true; v_role_exact := true; v_reason := 'LEGACY_SYSTEM_ROLE_MATCH';
      END IF;
    END IF;

    IF NOT v_role_match AND array_length(v_cfg_role_ids, 1) > 0 THEN
      IF EXISTS (
        SELECT 1 FROM unnest(v_cfg_role_ids) AS rid
        WHERE rid = ANY(v_actor_dynamic_role_ids)
      ) THEN
        v_role_match := true; v_role_exact := true; v_reason := 'CFG_ROLE_MATCH';
      ELSIF v_allow_equiv AND EXISTS (
        SELECT 1 FROM public.roles ro
        WHERE ro.id = ANY(v_cfg_role_ids)
          AND ro.system_role IS NOT NULL
          AND ro.system_role = ANY(v_actor_system_roles)
      ) THEN
        v_role_match := true; v_reason := 'CFG_ROLE_SYSTEM_MATCH';
      END IF;
    END IF;
  END IF;

  IF NOT v_role_match AND 'super_admin' = ANY(v_actor_system_roles) THEN
    v_role_match := true; v_reason := 'SUPER_ADMIN_OVERRIDE';
  END IF;

  SELECT count(*),
         (SELECT count(*) FROM public.approval_steps s2
          WHERE s2.workflow_id = v_step.workflow_id AND s2.step_order < v_step.step_order)
    INTO v_steps_total, v_current_idx
    FROM public.approval_steps WHERE workflow_id = v_step.workflow_id;
  v_is_first := (v_current_idx = 0);
  v_is_last  := (v_steps_total > 0 AND v_current_idx = v_steps_total - 1);

  -- The licensing-operations officer never decides the last stage of a licensing application, whatever else they hold.
  IF v_role_match AND v_is_last
     AND public.holds_restricted_licensing_role(_user_id, ARRAY[public.licensing_restricted_officer_role()])
     AND EXISTS (SELECT 1 FROM public.approval_workflows w
                  WHERE w.id = v_step.workflow_id AND w.entity_type IN ('application','pre_application','post_application')) THEN
    v_role_match := false; v_role_exact := false; v_reason := 'OFFICER_STAGE_ONLY';
  END IF;

  v_allowed := ARRAY(SELECT jsonb_array_elements_text(COALESCE(v_step.allowed_actions, '[]'::jsonb)));

  v_can_add_remark := v_is_internal;
  IF v_role_match THEN
    v_can_reject := ('reject' = ANY(v_allowed));
    IF 'approve' = ANY(v_allowed) THEN
      IF v_is_last THEN v_can_approve := true; ELSE v_can_forward := true; END IF;
    END IF;
    v_can_send_back := ('send_back' = ANY(v_allowed));
    v_can_escalate := (NOT v_is_last) AND ('escalate' = ANY(v_allowed));
    v_can_request_resubmission := ('request_resubmission' = ANY(v_allowed));
    v_can_return_for_correction := ('return_for_correction' = ANY(v_allowed));
    v_can_request_more_info := ('request_more_info' = ANY(v_allowed));
  END IF;

  RETURN jsonb_build_object(
    'can_act', v_role_match,
    'reason', v_reason,
    'deny_reason', CASE WHEN v_role_match THEN NULL ELSE 'WRONG_APPROVER' END,
    'role_exact', v_role_exact,
    'is_internal', v_is_internal,
    'approver_type', COALESCE(v_step.approver_type, 'role_based_user'),
    'required_role_name', v_required_role_name,
    'required_system_role', v_required_system_role,
    'actor_system_roles', to_jsonb(v_actor_system_roles),
    'is_first', v_is_first,
    'is_last', v_is_last,
    'allowed_actions', to_jsonb(v_allowed),
    'can_add_remark', v_can_add_remark,
    'can_reject', v_can_reject,
    'can_forward', v_can_forward,
    'can_approve', v_can_approve,
    'can_send_back', v_can_send_back,
    'can_escalate', v_can_escalate,
    'can_request_resubmission', v_can_request_resubmission,
    'can_return_for_correction', v_can_return_for_correction,
    'can_request_more_info', v_can_request_more_info
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.perform_workflow_transition(_application_id uuid, _instance_id uuid, _step_id uuid, _action_type text, _comments text, _actor_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record;
  v_instance record;
  v_step record;
  v_auth jsonb;
  v_allowed_actions text[];
  v_steps_total int;
  v_current_idx int;
  v_is_first boolean;
  v_is_last boolean;
  v_next_step record;
  v_prev_step record;
  v_new_step_id uuid;
  v_new_app_status text;
  v_new_instance_status text;
  v_now timestamptz := now();
  v_role_match boolean;
  v_is_internal boolean;
  v_action_cfg record;
  v_has_cfg boolean := false;
  v_effective_action text;
BEGIN
  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);

  BEGIN
    _actor_id := public.workflow_resolve_actor(_actor_id);
  EXCEPTION WHEN insufficient_privilege THEN
    RETURN jsonb_build_object('error', SQLERRM, 'code', SQLERRM,
                              'http', CASE WHEN SQLERRM = 'UNAUTHORIZED' THEN 401 ELSE 403 END);
  END;
  IF NOT public.application_within_responsibility(_actor_id,_application_id) THEN RETURN jsonb_build_object('error','Application is outside your responsibility.','code','FORBIDDEN','http',403); END IF;
  IF _action_type NOT IN (
    'approve','reject','send_back','escalate',
    'request_resubmission','return_for_correction','request_more_info',
    'save_comment'
  ) THEN
    RETURN jsonb_build_object('error','Invalid action_type','code','BAD_ACTION','http',400);
  END IF;

  -- save_comment progresses like approve internally but is recorded as itself.
  v_effective_action := CASE WHEN _action_type = 'save_comment' THEN 'approve' ELSE _action_type END;

  SELECT id, applicant_id, application_number, status, workflow_id
    INTO v_app FROM public.applications WHERE id = _application_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Application not found','code','NOT_FOUND','http',404);
  END IF;

  IF v_app.status NOT IN ('submitted','in_progress') THEN
    IF v_effective_action = 'approve' AND v_app.status = 'approved' THEN
      RETURN jsonb_build_object('final_approval', true, 'http', 200);
    END IF;
    RETURN jsonb_build_object('error',format('Application is in ''%s'' status', v_app.status),
                              'code','INVALID_STATUS','http',409);
  END IF;

  SELECT id, workflow_id, current_step_id, status INTO v_instance
    FROM public.workflow_instances
   WHERE entity_id = _application_id AND entity_type = 'application' AND status = 'active'
   ORDER BY created_at DESC LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','No active workflow instance','code','NO_ACTIVE_INSTANCE','http',409);
  END IF;
  IF _instance_id IS NOT NULL AND _instance_id <> v_instance.id THEN
    RETURN jsonb_build_object('error','Stale workflow instance','code','STALE_INSTANCE','http',409);
  END IF;
  IF _step_id IS NOT NULL AND _step_id <> v_instance.current_step_id THEN
    RETURN jsonb_build_object('error','Stale step','code','STALE_STEP','http',409);
  END IF;

  SELECT id, step_order, name, approver_role, approver_role_id, allowed_actions
    INTO v_step FROM public.approval_steps WHERE id = v_instance.current_step_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Current step not found','code','STEP_NOT_FOUND','http',409);
  END IF;

  -- Load per-action config using the effective action (save_comment reuses approve config)
  SELECT * INTO v_action_cfg FROM public.approval_step_actions
   WHERE step_id = v_step.id AND action_type = v_effective_action;
  v_has_cfg := FOUND AND COALESCE(v_action_cfg.is_enabled, true);

  -- Mandatory remarks
  IF (_action_type IN (
        'approve','reject','request_resubmission',
        'return_for_correction','request_more_info','save_comment'
      ) OR (v_has_cfg AND v_action_cfg.require_comments))
     AND (_comments IS NULL OR length(trim(_comments)) = 0) THEN
    RETURN jsonb_build_object('error','Remarks are mandatory for this action','code','REMARKS_REQUIRED','http',422);
  END IF;

  SELECT count(*),
         (SELECT count(*) FROM public.approval_steps s2
          WHERE s2.workflow_id = v_instance.workflow_id AND s2.step_order < v_step.step_order)
    INTO v_steps_total, v_current_idx
    FROM public.approval_steps WHERE workflow_id = v_instance.workflow_id;
  v_is_first := (v_current_idx = 0);
  v_is_last  := (v_current_idx = v_steps_total - 1);

  v_auth := public.user_can_act_on_workflow_step(_actor_id, v_step.id);
  v_role_match := COALESCE((v_auth->>'can_act')::boolean, false);
  v_is_internal := COALESCE((v_auth->>'is_internal')::boolean, false);

  IF _action_type = 'save_comment' THEN
    -- Save Comment requires internal user on the step but does not need role match to approve.
    IF NOT v_is_internal THEN
      RETURN jsonb_build_object('error','Only internal staff can save a comment on this step',
                                'code','FORBIDDEN','http',403,'diagnostic',v_auth);
    END IF;
    -- Where a stage lists a restricted licensing role, a comment by someone who may not act on the stage
    -- is kept as a remark and never moves the application on.
    IF NOT v_role_match AND public.workflow_lists_restricted_licensing_role(v_instance.workflow_id) THEN
      INSERT INTO public.approval_actions (application_id, workflow_instance_id, step_id, actor_id, action, action_type, comments)
      VALUES (_application_id, v_instance.id, v_step.id, _actor_id, 'remark_added', 'add_remark', _comments);
      RETURN jsonb_build_object('success', true, 'action_type', _action_type, 'remark_only', true,
        'application_id', _application_id, 'application_number', v_app.application_number,
        'new_step_id', v_step.id, 'new_status', v_app.status, 'instance_paused', false, 'http', 200);
    END IF;
  ELSIF NOT v_role_match THEN
    PERFORM public.log_workflow_authz_denial(_actor_id, v_step.id, _action_type, COALESCE(v_auth->>'reason','WRONG_APPROVER'), v_auth);
    RETURN jsonb_build_object(
      'error', format('Only %s can act on this step',
                      COALESCE(v_auth->>'required_role_name', v_step.approver_role::text)),
      'code','WRONG_APPROVER','http',403,
      'diagnostic', v_auth
    );
  END IF;

  -- Skip allowed_actions gate for save_comment (implicitly available on every step)
  IF _action_type <> 'save_comment' THEN
    v_allowed_actions := ARRAY(SELECT jsonb_array_elements_text(COALESCE(v_step.allowed_actions, '[]'::jsonb)));
    IF NOT (_action_type = ANY(v_allowed_actions)) THEN
      RETURN jsonb_build_object('error',format('Action ''%s'' is not allowed on this step', _action_type),
                                'code','ACTION_NOT_ALLOWED','http',422);
    END IF;
  END IF;

  v_new_step_id := v_step.id;
  v_new_app_status := NULL;
  v_new_instance_status := NULL;

  IF v_has_cfg AND _action_type NOT IN ('save_comment', 'reject') THEN
    IF v_action_cfg.next_step_mode = 'end_workflow' THEN
      IF v_action_cfg.end_state = 'approved' THEN
        RETURN jsonb_build_object('final_approval', true, 'http', 200);
      ELSIF v_action_cfg.end_state = 'rejected' THEN
        v_new_app_status := 'rejected';
        v_new_instance_status := 'completed';
      ELSIF v_action_cfg.end_state = 'cancelled' THEN
        v_new_app_status := 'cancelled';
        v_new_instance_status := 'completed';
      ELSE
        v_new_app_status := CASE WHEN _action_type='reject' THEN 'rejected' ELSE 'approved' END;
        v_new_instance_status := 'completed';
      END IF;
    ELSIF v_action_cfg.next_step_mode = 'specific_step' AND v_action_cfg.next_step_id IS NOT NULL THEN
      v_new_step_id := v_action_cfg.next_step_id;
      v_new_app_status := 'in_progress';
    ELSIF v_action_cfg.next_step_mode = 'previous' THEN
      SELECT id INTO v_prev_step FROM public.approval_steps
       WHERE workflow_id = v_instance.workflow_id AND step_order < v_step.step_order
       ORDER BY step_order DESC LIMIT 1;
      IF FOUND THEN
        v_new_step_id := v_prev_step.id;
        v_new_app_status := 'in_progress';
      END IF;
    ELSIF v_action_cfg.next_step_mode = 'return_to_applicant' THEN
      v_new_app_status := CASE
        WHEN _action_type = 'request_more_info' THEN 'info_requested'
        WHEN _action_type = 'return_for_correction' THEN 'returned_for_correction'
        ELSE 'resubmission_required'
      END;
      v_new_instance_status := 'paused';
    ELSIF v_action_cfg.next_step_mode = 'keep' THEN
      v_new_app_status := 'in_progress';
    ELSE
      SELECT id INTO v_next_step FROM public.approval_steps
       WHERE workflow_id = v_instance.workflow_id AND step_order > v_step.step_order
       ORDER BY step_order ASC LIMIT 1;
      IF FOUND THEN
        v_new_step_id := v_next_step.id;
        v_new_app_status := 'in_progress';
      ELSIF _action_type = 'approve' THEN
        RETURN jsonb_build_object('final_approval', true, 'http', 200);
      END IF;
    END IF;

    IF v_action_cfg.result_status_override IS NOT NULL
       AND length(trim(v_action_cfg.result_status_override)) > 0
       AND v_new_instance_status IS DISTINCT FROM 'completed' THEN
      v_new_app_status := v_action_cfg.result_status_override;
    END IF;
  ELSE
    -- Legacy / save_comment path: use built-in progression by effective action
    IF _action_type = 'send_back' AND v_is_first THEN
      RETURN jsonb_build_object('error','Cannot send back from the first step','code','CANNOT_SEND_BACK','http',422);
    END IF;
    IF _action_type = 'escalate' AND v_is_last THEN
      RETURN jsonb_build_object('error','Cannot escalate from the last step','code','CANNOT_ESCALATE','http',422);
    END IF;

    IF v_effective_action = 'approve' AND v_is_last THEN
      -- For save_comment on the last step: final approval path
      RETURN jsonb_build_object('final_approval', true, 'http', 200);
    END IF;

    IF v_effective_action = 'approve' THEN
      SELECT id INTO v_next_step FROM public.approval_steps
       WHERE workflow_id = v_instance.workflow_id AND step_order > v_step.step_order
       ORDER BY step_order ASC LIMIT 1;
      IF FOUND THEN v_new_step_id := v_next_step.id; v_new_app_status := 'in_progress'; END IF;
    ELSIF _action_type = 'reject' THEN
      v_new_app_status := 'rejected'; v_new_instance_status := 'completed';
    ELSIF _action_type = 'send_back' THEN
      SELECT id INTO v_prev_step FROM public.approval_steps
       WHERE workflow_id = v_instance.workflow_id AND step_order < v_step.step_order
       ORDER BY step_order DESC LIMIT 1;
      IF FOUND THEN v_new_step_id := v_prev_step.id; v_new_app_status := 'in_progress'; END IF;
    ELSIF _action_type = 'escalate' THEN
      SELECT id INTO v_next_step FROM public.approval_steps
       WHERE workflow_id = v_instance.workflow_id AND step_order > v_step.step_order
       ORDER BY step_order ASC LIMIT 1;
      IF FOUND THEN v_new_step_id := v_next_step.id; v_new_app_status := 'in_progress'; END IF;
    ELSIF _action_type = 'request_resubmission' THEN
      v_new_app_status := 'resubmission_required'; v_new_instance_status := 'paused';
    ELSIF _action_type = 'return_for_correction' THEN
      v_new_app_status := 'returned_for_correction'; v_new_instance_status := 'paused';
    ELSIF _action_type = 'request_more_info' THEN
      v_new_app_status := 'info_requested'; v_new_instance_status := 'paused';
    END IF;
  END IF;

  -- Enforce one save_comment per (actor, step) — replace older row
  IF _action_type = 'save_comment' THEN
    DELETE FROM public.approval_actions
     WHERE application_id = _application_id
       AND step_id = v_step.id
       AND actor_id = _actor_id
       AND action_type = 'save_comment';
  END IF;

  INSERT INTO public.approval_actions (
    application_id, workflow_instance_id, step_id, actor_id, action, action_type, comments
  )
  VALUES (
    _application_id, v_instance.id, v_step.id, _actor_id,
    CASE WHEN _action_type = 'save_comment' THEN 'comment_saved' ELSE _action_type END,
    _action_type, _comments
  );

  UPDATE public.workflow_instances
     SET current_step_id = v_new_step_id,
         status = COALESCE(v_new_instance_status, status),
         updated_at = v_now
   WHERE id = v_instance.id;

  IF v_new_app_status IS NOT NULL THEN
    UPDATE public.applications
       SET status = v_new_app_status,
           current_step_id = v_new_step_id,
           updated_at = v_now
     WHERE id = _application_id;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'action_type', _action_type,
    'application_id', _application_id,
    'application_number', v_app.application_number,
    'new_step_id', v_new_step_id,
    'new_status', COALESCE(v_new_app_status, v_app.status),
    'instance_paused', (v_new_instance_status = 'paused'),
    'used_action_config', v_has_cfg,
    'http', 200
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.perform_final_workflow_approval(_application_id uuid, _instance_id uuid, _step_id uuid, _comments text, _actor_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record; v_instance record; v_step record;
  v_steps_total int; v_current_idx int;
  v_auth jsonb;
  v_allowed_actions text[];
  v_now timestamptz := now();
  v_provision jsonb;
  v_license_id uuid; v_license_number text; v_licensee_id uuid;
  v_readiness jsonb;
  v_plan jsonb;
  v_is_f5 boolean := false;
  v_effect jsonb;
  v_effect_rows int;
BEGIN
  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);

  BEGIN
    _actor_id := public.workflow_resolve_actor(_actor_id);
  EXCEPTION WHEN insufficient_privilege THEN
    RETURN jsonb_build_object('error', SQLERRM, 'code', SQLERRM,
                              'http', CASE WHEN SQLERRM = 'UNAUTHORIZED' THEN 401 ELSE 403 END);
  END;

  IF NOT public.application_within_responsibility(_actor_id,_application_id) THEN RETURN jsonb_build_object('error','Application is outside your responsibility.','code','FORBIDDEN','http',403); END IF;
  IF _actor_id IS NULL THEN
    RETURN jsonb_build_object('error','UNAUTHORIZED','code','UNAUTHORIZED','http',401);
  END IF;
  PERFORM set_config('app.workflow_actor_id', _actor_id::text, true);

  IF _comments IS NULL OR length(trim(_comments)) = 0 THEN
    RETURN jsonb_build_object('error','Remarks are mandatory for approval','code','REMARKS_REQUIRED','http',422);
  END IF;

  SELECT id, applicant_id, application_number, status, license_type,
         regulator_id, workflow_id, data, approved_at
    INTO v_app FROM public.applications WHERE id=_application_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Application not found','code','NOT_FOUND','http',404);
  END IF;

  -- Canonical F4 / F5 classification: licence + service binding only.
  v_plan := public.post_license_effect_plan(_application_id);
  v_is_f5 := COALESCE((v_plan->>'is_post_license')::boolean, false);

  IF v_app.status = 'approved' THEN
    IF v_is_f5 THEN
      v_effect := public.apply_post_license_effect(_application_id);
      RETURN jsonb_build_object('success',true,'http',200,'already_processed',true,
        'post_license', true,
        'application_id',_application_id,
        'applicant_id',v_app.applicant_id,
        'effect', v_effect,
        'effect_plan', v_plan);
    END IF;
    v_provision := public.provision_application_entity(_application_id);
    PERFORM public.assert_license_term_integrity(NULLIF(v_provision->>'license_id','')::uuid, _actor_id);
    RETURN jsonb_build_object('success',true,'http',200,'already_processed',true,
      'application_id',_application_id,
      'applicant_id',v_app.applicant_id,
      'provision', v_provision);
  END IF;

  IF v_app.status NOT IN ('submitted','in_progress') THEN
    RETURN jsonb_build_object('error',format('Cannot approve application in ''%s'' status', v_app.status),
                              'code','INVALID_STATUS','http',409);
  END IF;

  SELECT id, workflow_id, current_step_id, status INTO v_instance
    FROM public.workflow_instances
   WHERE entity_id=_application_id AND entity_type='application' AND status='active'
   ORDER BY created_at DESC LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','No active workflow instance','code','NO_ACTIVE_INSTANCE','http',409);
  END IF;
  IF _instance_id IS NOT NULL AND _instance_id<>v_instance.id THEN
    RETURN jsonb_build_object('error','Stale workflow instance','code','STALE_INSTANCE','http',409);
  END IF;
  IF _step_id IS NOT NULL AND _step_id<>v_instance.current_step_id THEN
    RETURN jsonb_build_object('error','Stale step','code','STALE_STEP','http',409);
  END IF;

  SELECT id, step_order, approver_role, approver_role_id, allowed_actions
    INTO v_step FROM public.approval_steps WHERE id=v_instance.current_step_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Current step not found','code','STEP_NOT_FOUND','http',409);
  END IF;

  SELECT count(*),
         (SELECT count(*) FROM public.approval_steps s2
          WHERE s2.workflow_id=v_instance.workflow_id AND s2.step_order<v_step.step_order)
    INTO v_steps_total, v_current_idx
    FROM public.approval_steps WHERE workflow_id=v_instance.workflow_id;

  IF v_current_idx <> v_steps_total - 1 THEN
    RETURN jsonb_build_object('error','Final approval requires last workflow step','code','NOT_LAST_STEP','http',422);
  END IF;

  v_auth := public.user_can_act_on_workflow_step(_actor_id, v_step.id);
  IF NOT (v_auth->>'can_act')::boolean THEN
    PERFORM public.log_workflow_authz_denial(_actor_id, v_step.id, 'approve', COALESCE(v_auth->>'reason','WRONG_APPROVER'), v_auth);
    RETURN jsonb_build_object('error',
      format('Only %s can act on this step', COALESCE(v_auth->>'required_role_name', v_step.approver_role::text)),
      'code','WRONG_APPROVER','http',403,
      'diagnostic', v_auth);
  END IF;

  -- Independent approval: a restricted licensing officer cannot approve what they moved on at an earlier stage.
  IF public.holds_restricted_licensing_role(_actor_id, public.licensing_restricted_role_ids())
     AND EXISTS (SELECT 1 FROM public.approval_actions aa
                   JOIN public.approval_steps s ON s.id = aa.step_id
                  WHERE aa.application_id = _application_id AND aa.actor_id = _actor_id
                    AND s.workflow_id = v_instance.workflow_id AND s.step_order < v_step.step_order
                    AND aa.action_type IN ('approve','escalate','save_comment')) THEN
    PERFORM public.log_workflow_authz_denial(_actor_id, v_step.id, 'approve', 'OWN_REVIEW', v_auth);
    RETURN jsonb_build_object('error','You reviewed this application at an earlier stage. Another authorised officer must give the final approval.',
      'code','OWN_REVIEW','http',403);
  END IF;

  v_allowed_actions := ARRAY(SELECT jsonb_array_elements_text(COALESCE(v_step.allowed_actions, '[]'::jsonb)));
  IF NOT ('approve' = ANY(v_allowed_actions)) THEN
    RETURN jsonb_build_object('error','Approve is not allowed on this step','code','ACTION_NOT_ALLOWED','http',422);
  END IF;

  -- ============ F4-B: server-authoritative licensing readiness ============
  -- Readiness itself stays read-only; reconcile filed responses first, in this transaction.
  PERFORM public.application_reconcile_form_requirements(_application_id);
  v_readiness := public.application_licensing_readiness(_application_id);
  IF COALESCE(v_readiness->>'state','') <> 'PASS' THEN
    PERFORM public.create_audit_log(_actor_id, 'application_final_approval_blocked', 'application',
      _application_id::text, NULL, jsonb_build_object('readiness', v_readiness), NULL);
    RETURN jsonb_build_object(
      'error','Licensing prerequisites are not satisfied for this application',
      'code', CASE WHEN v_readiness->>'state' = 'BUSINESS_CONFIGURATION_REQUIRED'
                   THEN 'BUSINESS_CONFIGURATION_REQUIRED' ELSE 'LICENSING_READINESS_BLOCKED' END,
      'http',422,
      'readiness', v_readiness);
  END IF;

  -- ================== F5-B3: governed post-approval effect ==================
  IF v_is_f5 THEN
    -- F5-B3 fail-closed: a NEW post-licensing decision may only be approved when
    -- the canonical effect plan is READY. Every other state is refused with a
    -- governed, machine-readable blocked result (never a generic success).
    IF COALESCE(v_plan->>'state','') <> 'READY' THEN
      PERFORM public.create_audit_log(_actor_id, 'post_license.effect.blocked', 'application',
        _application_id::text, NULL, jsonb_build_object('effect_plan', v_plan), NULL);
      RETURN jsonb_build_object(
        'success', false,
        'blocked', true,
        'error','The governed post-licensing effect cannot be applied for this request',
        'code', COALESCE(v_plan->>'code','POST_LICENSE_EFFECT_BLOCKED'),
        'http',422,
        'application_id', _application_id,
        'plan_state', v_plan->>'state',
        'plan_code', v_plan->>'code',
        'blockers', COALESCE(v_plan->'blockers','[]'::jsonb),
        'effect_plan', v_plan,
        'readiness', v_readiness);
    END IF;

    UPDATE public.applications SET status='approved', approved_at=v_now, updated_at=v_now WHERE id=_application_id;
    UPDATE public.workflow_instances SET status='completed', completed_at=v_now, updated_at=v_now WHERE id=v_instance.id;

    -- Same transaction as the approval. Any failure aborts the whole decision.
    v_effect := public.apply_post_license_effect(_application_id);
    IF NOT COALESCE((v_effect->>'success')::boolean,false) THEN
      RAISE EXCEPTION 'POST_LICENSE_EFFECT_FAILED' USING ERRCODE='22023';
    END IF;

    SELECT count(*) INTO v_effect_rows FROM public.post_license_effects
     WHERE application_id = _application_id AND state = 'APPLIED';
    IF v_effect_rows <> 1 THEN
      RAISE EXCEPTION 'POST_LICENSE_EFFECT_LEDGER_INVALID' USING ERRCODE='22023';
    END IF;

    INSERT INTO public.approval_actions (application_id, step_id, workflow_instance_id, actor_id,
      action, action_type, comments, responded_at)
    VALUES (_application_id, v_step.id, v_instance.id, _actor_id,
      'approve_final', 'approve', NULLIF(trim(_comments),''), v_now)
    ON CONFLICT (application_id) WHERE action='approve_final' DO NOTHING;

    PERFORM public.create_audit_log(_actor_id, 'post_license.application_final_approved', 'application',
      _application_id::text, NULL,
      jsonb_build_object('effect', v_effect, 'effect_plan', v_plan,
                         'auth', v_auth, 'readiness', v_readiness), NULL);

    PERFORM public.create_notification(v_app.applicant_id,
      'Request Approved: ' || v_app.application_number,
      'Your post-licensing request has been approved and the regulatory record has been updated.',
      'success', 'application', _application_id::text);

    RETURN jsonb_build_object('success',true,'http',200,
      'post_license', true,
      'application_id',_application_id,
      'applicant_id',v_app.applicant_id,
      'effect', v_effect,
      'effect_plan', v_plan,
      'readiness', v_readiness);
  END IF;

  -- ===================== F4 initial licensing (frozen path) =================
  UPDATE public.applications SET status='approved', approved_at=v_now, updated_at=v_now WHERE id=_application_id;
  UPDATE public.workflow_instances SET status='completed', completed_at=v_now, updated_at=v_now WHERE id=v_instance.id;

  v_provision := public.provision_application_entity(_application_id);
  v_license_id    := NULLIF(v_provision->>'license_id','')::uuid;
  v_license_number := v_provision->>'license_number';
  v_licensee_id   := NULLIF(v_provision->>'licensee_id','')::uuid;

  -- ===== F4-B5 / DEF-F4-C-04: issuance is invalid without an opening term =====
  PERFORM public.assert_license_term_integrity(v_license_id, _actor_id);

  INSERT INTO public.approval_actions (application_id, step_id, workflow_instance_id, actor_id,
    action, action_type, comments, responded_at)
  VALUES (_application_id, v_step.id, v_instance.id, _actor_id,
    'approve_final', 'approve', NULLIF(trim(_comments),''), v_now)
  ON CONFLICT (application_id) WHERE action='approve_final' DO NOTHING;

  PERFORM public.create_audit_log(_actor_id, 'application_final_approved', 'application',
    _application_id::text, NULL,
    jsonb_build_object('license_id',v_license_id,'license_number',v_license_number,
                       'licensee_id',v_licensee_id, 'auth', v_auth,
                       'provision', v_provision, 'readiness', v_readiness), NULL);

  PERFORM public.create_notification(v_app.applicant_id,
    'Application Approved: ' || v_app.application_number,
    CASE WHEN v_license_number IS NOT NULL
         THEN 'Your application has been approved. License Number: ' || v_license_number
         ELSE 'Your application has been approved. Your license will be issued once payment is verified.' END,
    'success', 'application', _application_id::text);

  RETURN jsonb_build_object('success',true,'http',200,
    'application_id',_application_id,
    'license_id',v_license_id,
    'license_number',v_license_number,
    'licensee_id',v_licensee_id,
    'applicant_id',v_app.applicant_id,
    'readiness', v_readiness,
    'provision', v_provision);
END;
$function$;

DO $roles$
DECLARE r record; n int; step record; wf constant uuid := 'ca9bbe0a-6d29-40b4-891b-861a214070c2'; before jsonb;
BEGIN
  FOR r IN SELECT * FROM (VALUES
    (public.licensing_restricted_officer_role(), 'licensing_officer_licensing_operations', 'Licensing Officer — Licensing Operations',
     'Reviews and progresses licensing applications at the officer stage. Cannot give final approval.', 'operational',
     ARRAY['application_management.view','application_management.review','application_management.edit','application_management.workflow_action','application_management.approve','licensing.view','license_management.view','workflow_management.view']),
    (public.licensing_restricted_approver_role(), 'approver_licensing_decisions', 'Approver — Licensing Decisions',
     'Gives the final licensing decision at the approval stage. Cannot approve an application they reviewed or filed.', 'approver',
     ARRAY['application_management.view','application_management.workflow_action','application_management.approve','application_management.reject','license_management.view','license_management.approve','licensing.view','licensing.approve','licensing.reject','licensing.conditional_approve','licensing.issue_digital_license','workflow_management.view'])
  ) v(id,key,name,description,category,perms) LOOP
    INSERT INTO public.roles(id,name,description,system_role,is_system,role_type,dashboard_tier,role_category,status)
      VALUES(r.id,r.name,r.description,'custom',false,'internal','operational',r.category,'active');
    INSERT INTO public.sec_roles(id,key,name,description,role_type,role_category,dashboard_tier,status,system_role,is_system)
      VALUES(r.id,r.key,r.name,r.description,'internal',r.category,'operational','active','custom',false);
    INSERT INTO public.sec_role_permissions(role_id,permission_id)
      SELECT r.id,p.id FROM public.sec_permissions p JOIN public.sec_modules m ON m.id=p.module_id WHERE m.key||'.'||p.key = ANY(r.perms);
    GET DIAGNOSTICS n = ROW_COUNT;
    IF n <> cardinality(r.perms) THEN RAISE EXCEPTION 'restricted role % resolves % of % approved permissions', r.name, n, cardinality(r.perms); END IF;
    -- the older role list carries the same permissions where it knows them; view first, because the others depend on it
    INSERT INTO public.role_permissions(role_id,permission_id) SELECT r.id,p.id FROM public.permissions p WHERE p.module||'.'||p.name = ANY(r.perms) AND p.name='view';
    INSERT INTO public.role_permissions(role_id,permission_id) SELECT r.id,p.id FROM public.permissions p WHERE p.module||'.'||p.name = ANY(r.perms) AND p.name<>'view' AND NOT COALESCE(p.deprecated,false) AND p.enforced;
    INSERT INTO public.audit_logs(user_id,action,entity_type,entity_id,new_value) VALUES(NULL,'security.save_role','sec_role',r.id::text,jsonb_build_object('name',r.name,'permissions',r.perms,'granted_to','nobody'));
  END LOOP;

  -- Eligibility list only: the existing role stays first, the restricted role is added after it.
  IF EXISTS (SELECT 1 FROM public.approval_workflows WHERE id = wf) THEN
    IF (SELECT count(*) FROM public.approval_steps WHERE workflow_id = wf) <> 2 THEN RAISE EXCEPTION 'the Real Estate approval stages have changed; review their eligibility again'; END IF;
    FOR step IN SELECT * FROM (VALUES
      ('0c82cbe9-87c8-42ef-a5b9-f71e1e603745'::uuid,1,'745d7e65-6d87-4014-9b7f-0cc9d07d0054'::uuid,public.licensing_restricted_officer_role()),
      ('38e0074e-017d-4fbc-8337-4488bddae885'::uuid,2,'b5c0d563-3923-4164-88d3-4b93bdb45509'::uuid,public.licensing_restricted_approver_role())) v(id,ord,existing,added) LOOP
      SELECT to_jsonb(s) INTO before FROM public.approval_steps s WHERE s.id=step.id AND s.workflow_id=wf AND s.step_order=step.ord AND s.approver_role_id=step.existing AND s.approver_type='role_based_user';
      IF before IS NULL THEN RAISE EXCEPTION 'Real Estate stage % has changed; review its eligibility again', step.ord; END IF;
      UPDATE public.approval_steps SET approver_config = jsonb_set(approver_config,'{role_ids}',(approver_config->'role_ids')||jsonb_build_array(step.added::text)) WHERE id=step.id;
      INSERT INTO public.audit_logs(user_id,action,entity_type,entity_id,old_value,new_value)
        SELECT NULL,'workflow.stage_eligibility_added','approval_steps',step.id::text,before,to_jsonb(s) FROM public.approval_steps s WHERE s.id=step.id;
    END LOOP;
  END IF;
END $roles$;

DO $c$ BEGIN
  IF (SELECT perms FROM t_before) IS DISTINCT FROM (SELECT md5(string_agg(to_jsonb(x)::text,'' ORDER BY x.id)) FROM public.sec_role_permissions x WHERE x.role_id::text NOT LIKE 'a7c10e00%') THEN RAISE EXCEPTION 'standard permissions changed'; END IF;
  IF (SELECT apps FROM t_before) IS DISTINCT FROM (SELECT md5(string_agg(to_jsonb(x)::text,'' ORDER BY x.id)) FROM public.applications x) THEN RAISE EXCEPTION 'applications changed'; END IF;
  IF (SELECT steps FROM t_before) IS DISTINCT FROM (SELECT md5(string_agg(to_jsonb(x)::text,'' ORDER BY x.id)) FROM public.approval_steps x) THEN RAISE EXCEPTION 'stages differ after replay'; END IF;
  RAISE EXCEPTION 'EXPECTED_REHEARSAL_ROLLBACK';
END $c$;
