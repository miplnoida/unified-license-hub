CREATE TEMP TABLE reh ON COMMIT DROP AS SELECT (SELECT md5(string_agg(prosrc,'' ORDER BY proname)) FROM pg_proc WHERE proname IN('user_can_act_on_workflow_step','perform_workflow_transition')) f,(SELECT md5(string_agg(to_jsonb(s)::text,'' ORDER BY s.id)) FROM public.approval_steps s) st,(SELECT md5(string_agg(to_jsonb(a)::text,'' ORDER BY a.id)) FROM public.applications a) ap,(SELECT md5(string_agg(role_id||':'||permission_id,'' ORDER BY role_id,permission_id)) FROM public.sec_role_permissions) pe;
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

DO $u$ BEGIN
  UPDATE public.approval_steps s SET approver_config=jsonb_set(approver_config,'{role_ids}',(approver_config->'role_ids')-public.licensing_restricted_officer_role()::text) WHERE s.id IN ('ad773485-e06d-430e-b9da-f3647b0c44ef','bca5c04f-ce77-4355-865e-89d53690a06d','59e3644c-896b-44e7-8fc1-e1406a72990c','9f87e145-09b9-40f2-b158-8861d26c8f50','7f4c750f-ed35-4aa2-9079-73911b7bb556','b550a948-08cb-4696-8ce3-618aa0fd9047');
END $u$;
DO $c$ BEGIN
 IF EXISTS(SELECT 1 FROM public.approval_steps s WHERE s.approver_config->'role_ids' ? 'a7c10e00-0000-4000-8000-000000000001' AND s.workflow_id<>'ca9bbe0a-6d29-40b4-891b-861a214070c2') THEN RAISE EXCEPTION 'undo left the role listed'; END IF;
 IF (SELECT prosrc FROM pg_proc WHERE proname='perform_workflow_transition') LIKE '%OFFICER_CANNOT_REJECT%' THEN RAISE EXCEPTION 'undo left the routine'; END IF; END $c$;
-- Licensing Officer — Licensing Operations joins the officer stage of two Apex and four Saint Lucia workflows.
-- Existing roles, stages, order, actions, fees and forms stay as they are; the role is granted to nobody here.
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
  v_officer_role_only boolean := false;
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

  -- The licensing-operations role carries no right to reject: someone eligible here through that role alone
  -- may recommend, send back or ask for changes, but not end the application.
  v_officer_role_only := v_role_match AND v_reason IN ('DYNAMIC_ROLE_MATCH','CFG_ROLE_MATCH')
     AND NOT ('super_admin' = ANY(v_actor_system_roles))
     AND public.licensing_restricted_officer_role() = ANY(v_actor_dynamic_role_ids)
     AND NOT EXISTS (SELECT 1 FROM unnest(array_append(COALESCE(v_cfg_role_ids, ARRAY[]::uuid[]), v_step.approver_role_id)) rid
                      WHERE rid <> public.licensing_restricted_officer_role() AND rid = ANY(v_actor_dynamic_role_ids));

  v_allowed := ARRAY(SELECT jsonb_array_elements_text(COALESCE(v_step.allowed_actions, '[]'::jsonb)));

  v_can_add_remark := v_is_internal;
  IF v_role_match THEN
    v_can_reject := ('reject' = ANY(v_allowed)) AND NOT v_officer_role_only;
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
    IF _action_type = 'reject' AND NOT COALESCE((v_auth->>'can_reject')::boolean, false) THEN
      PERFORM public.log_workflow_authz_denial(_actor_id, v_step.id, _action_type, 'OFFICER_CANNOT_REJECT', v_auth);
      RETURN jsonb_build_object('error','Your role reviews applications at this stage but cannot reject them. Record your recommendation and pass it on; the deciding officer can reject it.',
                                'code','OFFICER_CANNOT_REJECT','http',403,'diagnostic',v_auth);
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

DO $stages$
DECLARE st record; before jsonb; o constant uuid := public.licensing_restricted_officer_role();
BEGIN
  FOR st IN SELECT * FROM (VALUES
      ('ad773485-e06d-430e-b9da-f3647b0c44ef'::uuid,'d7ab123e-ceff-4b44-93a5-9278437b2183'::uuid,1,2,'Apex licence renewal'),
      ('bca5c04f-ce77-4355-865e-89d53690a06d'::uuid,'01bb85a1-fbfc-49e7-8f1c-260f7e99b897'::uuid,1,2,'Apex licence variation'),
      ('59e3644c-896b-44e7-8fc1-e1406a72990c'::uuid,'10238551-a025-41e2-9ac2-8a39199eddbc'::uuid,2,3,'Saint Lucia pre-licence'),
      ('9f87e145-09b9-40f2-b158-8861d26c8f50'::uuid,'c8980ebd-5829-4cbe-92e1-8efd8939eea8'::uuid,2,3,'Saint Lucia post-licence'),
      ('7f4c750f-ed35-4aa2-9079-73911b7bb556'::uuid,'7e9e0fc2-2961-42c2-a2fd-a0d6601707dc'::uuid,2,3,'Saint Lucia standard post-licence'),
      ('b550a948-08cb-4696-8ce3-618aa0fd9047'::uuid,'24d71346-6214-49ed-8250-1cf09b9a7492'::uuid,3,4,'Saint Lucia Fit & Proper post-licence')) v(id,wf,ord,total,label) LOOP
    CONTINUE WHEN NOT EXISTS (SELECT 1 FROM public.approval_workflows WHERE id = st.wf);
    -- Never the last stage; the existing Licensing Officer role stays first in the list.
    SELECT to_jsonb(s) INTO before FROM public.approval_steps s
     WHERE s.id=st.id AND s.workflow_id=st.wf AND s.step_order=st.ord AND st.ord<st.total AND s.approver_type='role_based_user'
       AND s.approver_role_id='745d7e65-6d87-4014-9b7f-0cc9d07d0054' AND NOT (s.approver_config->'role_ids' ? o::text)
       AND (SELECT count(*) FROM public.approval_steps x WHERE x.workflow_id=st.wf)=st.total;
    IF before IS NULL THEN RAISE EXCEPTION 'the % officer stage has changed; review its eligibility again', st.label; END IF;
    UPDATE public.approval_steps SET approver_config = jsonb_set(approver_config,'{role_ids}',(approver_config->'role_ids')||jsonb_build_array(o::text)) WHERE id=st.id;
    IF (SELECT (to_jsonb(s)-'approver_config') IS DISTINCT FROM (before-'approver_config') FROM public.approval_steps s WHERE s.id=st.id) THEN RAISE EXCEPTION 'the % stage changed beyond its eligibility list', st.label; END IF;
    INSERT INTO public.audit_logs(user_id,action,entity_type,entity_id,old_value,new_value)
      SELECT NULL,'workflow.stage_eligibility_added','approval_steps',st.id::text,before,to_jsonb(s) FROM public.approval_steps s WHERE s.id=st.id;
  END LOOP;
END $stages$;
DO $c$ BEGIN
 IF EXISTS(SELECT 1 FROM reh WHERE f IS DISTINCT FROM (SELECT md5(string_agg(prosrc,'' ORDER BY proname)) FROM pg_proc WHERE proname IN('user_can_act_on_workflow_step','perform_workflow_transition')) OR st IS DISTINCT FROM (SELECT md5(string_agg(to_jsonb(s)::text,'' ORDER BY s.id)) FROM public.approval_steps s) OR ap IS DISTINCT FROM (SELECT md5(string_agg(to_jsonb(a)::text,'' ORDER BY a.id)) FROM public.applications a) OR pe IS DISTINCT FROM (SELECT md5(string_agg(role_id||':'||permission_id,'' ORDER BY role_id,permission_id)) FROM public.sec_role_permissions)) THEN RAISE EXCEPTION 'reapply differs'; END IF;
 RAISE EXCEPTION 'REHEARSAL PASSED - nothing kept'; END $c$;
