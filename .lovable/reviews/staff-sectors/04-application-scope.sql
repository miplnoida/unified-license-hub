CREATE OR REPLACE FUNCTION public.application_within_responsibility(_user uuid,_application_id uuid) RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
DECLARE a public.applications; sec uuid; sub uuid; reg uuid; fn uuid; ent uuid;
BEGIN
 IF _user IS NULL THEN RETURN false; END IF;
 IF public.is_super_admin(_user) THEN RETURN true; END IF;
 IF NOT public.is_internal_staff(_user) OR public.has_external_role(_user) THEN RETURN true; END IF;
 SELECT * INTO a FROM public.applications WHERE id=_application_id;
 IF a.id IS NULL THEN RETURN false; END IF;
 IF a.applicant_id=_user THEN RETURN true; END IF;
 fn:=(SELECT id FROM public.regulatory_functions WHERE module_key='license_management' AND status='active');
 IF fn IS NULL THEN RETURN false; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=fn)) THEN RETURN true; END IF;
 SELECT COALESCE(public.safe_uuid(a.data->>'sector_id'),lic.sector_id,l.sector_id),COALESCE(public.safe_uuid(a.data->>'sub_sector_id'),lic.sub_sector_id,l.sub_sector_id),COALESCE(a.regulator_id,lic.regulator_id),COALESCE(a.entity_id,l.id) INTO sec,sub,reg,ent FROM public.applications x LEFT JOIN public.licenses lic ON lic.application_id=x.id LEFT JOIN public.licensees l ON l.id=public.entity_for_license(lic.id) WHERE x.id=a.id ORDER BY lic.created_at DESC NULLS LAST,lic.id LIMIT 1;
 IF reg IS NULL AND sec IS NOT NULL THEN SELECT regulator_id INTO reg FROM public.sectors WHERE id=sec; END IF;
 IF reg IS NULL THEN RETURN false; END IF;
 IF sec IS NULL AND NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND p.status='active' AND p.coverage_mode='all' AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now()) AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=fn) AND p.regulator_id=reg) THEN RETURN false; END IF;
 RETURN public.staff_portfolio_allows(_user,reg,fn,sec,sub,ent);
END $$;
REVOKE ALL ON FUNCTION public.application_within_responsibility(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.application_within_responsibility(uuid,uuid) TO authenticated,service_role;

CREATE OR REPLACE FUNCTION public.can_read_application(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.application_within_responsibility(_user,_application_id) AND CASE
    WHEN _user IS NULL OR _application_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'application_management','view_all_entities') THEN true
    ELSE EXISTS (
      SELECT 1 FROM public.applications a
       WHERE a.id = _application_id
         AND (
           a.applicant_id = _user
           OR (public.has_permission(_user, 'application_management','view')
               AND NOT public.has_external_role(_user))
           OR (public.user_licensee_id(_user) IS NOT NULL
               AND a.id IN (SELECT public.application_ids_for_licensee(public.user_licensee_id(_user))))
           OR a.applicant_id IN (
             SELECT p.id FROM public.profiles p
              WHERE p.licensee_id IN (SELECT public.ppoc_mapped_licensee_ids(_user))
           )
           OR public.external_can_access_application(_user, a.id, 'can_view'::text)
         )
    )
  END
$function$;

CREATE OR REPLACE FUNCTION public.can_mutate_application(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.application_within_responsibility(_user,_application_id) AND CASE
    WHEN _user IS NULL OR _application_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'application_management','edit') THEN true
    WHEN public.has_permission(_user, 'application_management','workflow_action') THEN true
    ELSE EXISTS (
      SELECT 1 FROM public.applications a
       WHERE a.id = _application_id
         -- Applicant side: only while unsubmitted or a correction is outstanding.
         AND public.application_applicant_can_edit(a.id)
         AND (
           a.applicant_id = _user
           OR public.external_can_access_application(_user, a.id, 'can_submit'::text)
           OR public.external_can_access_application(_user, a.id, 'can_respond_rfi'::text)
         )
    )
  END
$function$;

CREATE OR REPLACE FUNCTION public.application_read_all(_user uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
 IF EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=(SELECT id FROM public.regulatory_functions WHERE module_key='license_management'))) THEN RETURN false; END IF;
  IF public.has_permission(_user, 'application_management', 'view_all_entities') THEN RETURN true; END IF;
  RETURN public.has_permission(_user, 'application_management', 'view') AND NOT public.has_external_role(_user);
END;
$function$;

CREATE OR REPLACE FUNCTION public.application_triage_update(_application_ids uuid[], _priority integer DEFAULT NULL::integer, _priority_reason text DEFAULT NULL::text, _assigned_to uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := now();
  v_id uuid;
  v_count integer := 0;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '42501';
  END IF;
  IF NOT public.has_permission(v_uid, 'application_management', 'edit') THEN
    RAISE EXCEPTION 'Application management authority required' USING ERRCODE = '42501';
  END IF;
  IF _application_ids IS NULL OR array_length(_application_ids, 1) IS NULL THEN
    RAISE EXCEPTION 'At least one application is required' USING ERRCODE = '22023';
  END IF;
  IF _priority IS NULL AND _assigned_to IS NULL THEN
    RAISE EXCEPTION 'Provide a priority or an assignee' USING ERRCODE = '22023';
  END IF;
  IF _priority IS NOT NULL AND (_priority < 1 OR _priority > 5) THEN
    RAISE EXCEPTION 'Priority must be between 1 and 5' USING ERRCODE = '22023';
  END IF;

  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);

  FOREACH v_id IN ARRAY _application_ids LOOP
 IF NOT public.can_read_application(v_uid,v_id) THEN RAISE EXCEPTION 'Application is outside your responsibility.' USING ERRCODE='42501'; END IF;
 IF _assigned_to IS NOT NULL AND (NOT public.regulatory_staff_identity_ok(_assigned_to) OR NOT public.application_within_responsibility(_assigned_to,v_id) OR NOT (public.has_permission(_assigned_to,'application_management','edit') OR public.has_permission(_assigned_to,'application_management','workflow_action'))) THEN RAISE EXCEPTION 'The selected officer is not eligible for this application.' USING ERRCODE='42501'; END IF;
    UPDATE public.applications
       SET priority        = COALESCE(_priority, priority),
           priority_reason = CASE WHEN _priority IS NOT NULL
                                  THEN NULLIF(trim(_priority_reason), '') ELSE priority_reason END,
           priority_set_by = CASE WHEN _priority IS NOT NULL THEN v_uid ELSE priority_set_by END,
           priority_set_at = CASE WHEN _priority IS NOT NULL THEN v_now ELSE priority_set_at END,
           assigned_to     = COALESCE(_assigned_to, assigned_to),
           assigned_by     = CASE WHEN _assigned_to IS NOT NULL THEN v_uid ELSE assigned_by END,
           assigned_at     = CASE WHEN _assigned_to IS NOT NULL THEN v_now ELSE assigned_at END,
           updated_at      = v_now
     WHERE id = v_id;
    IF FOUND THEN
      v_count := v_count + 1;
      PERFORM public.create_audit_log(
        v_uid, 'application_triage_updated', 'application', v_id::text, NULL,
        jsonb_build_object('priority', _priority, 'assigned_to', _assigned_to,
                           'priority_reason', _priority_reason), NULL);
    END IF;
  END LOOP;

  RETURN jsonb_build_object('success', true, 'updated', v_count);
END; $function$;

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

CREATE OR REPLACE FUNCTION public.application_workflow_view(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record;
  v_global boolean;
  v_kind text;
  v_is_post boolean;
  v_reg uuid;
  v_wf uuid;
  v_first uuid;
  v_active boolean;
  v_name text;
  v_steps int := 0;
  v_reason text;
BEGIN
 IF NOT public.application_within_responsibility(auth.uid(),_application_id) THEN RAISE EXCEPTION 'Application is outside your responsibility.' USING ERRCODE='42501'; END IF;
  SELECT id, license_type, regulator_id, data, request_kind, workflow_id, current_step_id
    INTO v_app
    FROM public.applications
   WHERE id = _application_id;
  IF v_app.id IS NULL THEN
    RETURN jsonb_build_object('found', false, 'enabled', false, 'reason','application_not_found');
  END IF;

  SELECT COALESCE((s.value->>'application_review_enabled')::boolean, true) INTO v_global
    FROM public.site_settings s WHERE s.key = 'review_settings';
  v_global := COALESCE(v_global, true);

  v_kind := v_app.request_kind;
  v_is_post := v_kind = 'POST_LICENSE';

  v_reg := public._resolve_effective_regulator(
    v_app.regulator_id,
    NULLIF(btrim(COALESCE(v_app.data->>'sector_id','')),'')::uuid,
    NULLIF(btrim(COALESCE(v_app.data->>'category_id','')),'')::uuid);

  SELECT r.workflow_id, r.first_step_id INTO v_wf, v_first
    FROM public._resolve_application_workflow(
           v_app.license_type, v_reg,
           NULLIF(btrim(COALESCE(v_app.data->>'sector_id','')),'')::uuid,
           NULLIF(btrim(COALESCE(v_app.data->>'category_id','')),'')::uuid,
           v_is_post,
           NULLIF(btrim(COALESCE(v_app.data->>'service_id','')),'')::uuid,
           NULLIF(btrim(COALESCE(v_app.data->>'sub_sector_id','')),'')::uuid) r;

  IF v_wf IS NOT NULL THEN
    SELECT w.is_active, w.name INTO v_active, v_name
      FROM public.approval_workflows w WHERE w.id = v_wf;
    SELECT count(*) INTO v_steps FROM public.approval_steps st WHERE st.workflow_id = v_wf;
  END IF;

  v_reason := CASE
    WHEN NOT v_global THEN 'global_disabled'
    WHEN v_wf IS NULL THEN 'no_matched_workflow'
    WHEN NOT COALESCE(v_active,false) THEN 'workflow_inactive'
    WHEN v_steps = 0 THEN 'no_steps'
    ELSE 'enabled' END;

  RETURN jsonb_build_object(
    'found', true,
    'application_id', _application_id,
    'request_kind', v_kind,
    'is_post_license', v_is_post,
    'global_review_enabled', v_global,
    'workflow_id', v_wf,
    'workflow_name', v_name,
    'workflow_is_active', COALESCE(v_active,false),
    'step_count', v_steps,
    'first_step_id', v_first,
    'attached_workflow_id', v_app.workflow_id,
    'entity_type', CASE WHEN v_is_post THEN 'post_application' ELSE 'pre_application' END,
    'enabled', v_reason = 'enabled',
    'reason', v_reason,
    'open_statuses', to_jsonb(public.post_license_open_statuses()));
END $function$;

CREATE OR REPLACE FUNCTION public.get_application_actions(_application_id uuid)
 RETURNS TABLE(id uuid, application_id uuid, action text, comments text, actor_id uuid, actor_email text, actor_name text, created_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_is_internal boolean;
  v_owner uuid;
BEGIN
 IF NOT public.application_within_responsibility(auth.uid(),_application_id) THEN RAISE EXCEPTION 'Application is outside your responsibility.' USING ERRCODE='42501'; END IF;
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHORIZED' USING ERRCODE = 'insufficient_privilege';
  END IF;

  v_is_internal := public.has_role(v_uid, 'super_admin'::app_role)
                OR public.has_role(v_uid, 'admin'::app_role)
                OR public.has_role(v_uid, 'supervisor'::app_role)
                OR public.has_role(v_uid, 'licensing_officer'::app_role)
                OR public.has_role(v_uid, 'analyst'::app_role);

  SELECT a.applicant_id INTO v_owner
  FROM public.applications a
  WHERE a.id = _application_id;

  IF v_owner IS NULL THEN
    RETURN;
  END IF;
  IF NOT v_is_internal AND v_owner <> v_uid THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = 'insufficient_privilege';
  END IF;

  RETURN QUERY
  SELECT
    aa.id,
    aa.application_id,
    aa.action,
    aa.comments,
    aa.actor_id,
    COALESCE(p.email, pl.email)         AS actor_email,
    COALESCE(p.full_name, pl.full_name) AS actor_name,
    aa.created_at
  FROM public.approval_actions aa
  LEFT JOIN public.profiles          p  ON p.id  = aa.actor_id
  LEFT JOIN public.pre_license_users pl ON pl.id = aa.actor_id
  WHERE aa.application_id = _application_id
  ORDER BY aa.created_at ASC;
END;
$function$;

CREATE POLICY staff_responsibility_read ON public.application_form_requirements AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.application_fp_links AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.application_legal_referrals AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.application_legal_notes AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.licensing_provisioning_outbox AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.sufficiency_determinations AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.sufficiency_evaluations AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.approval_actions AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.application_ai_assessments AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.application_form_versions AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_read ON public.application_acknowledgements AS RESTRICTIVE FOR SELECT TO authenticated USING(application_id IS NULL OR public.application_within_responsibility(auth.uid(),application_id));

CREATE POLICY staff_responsibility_application_read ON public.form_responses AS RESTRICTIVE FOR SELECT TO authenticated USING(entity_type IS NULL OR entity_type NOT IN ('application','pre_application','post_application') OR public.application_within_responsibility(auth.uid(),public.safe_uuid(entity_id::text)));

CREATE POLICY staff_responsibility_application_read ON public.documents AS RESTRICTIVE FOR SELECT TO authenticated USING(entity_type IS NULL OR entity_type NOT IN ('application','pre_application','post_application') OR public.application_within_responsibility(auth.uid(),public.safe_uuid(entity_id::text)));

CREATE POLICY staff_responsibility_application_read ON public.file_uploads AS RESTRICTIVE FOR SELECT TO authenticated USING(entity_type IS NULL OR entity_type NOT IN ('application','pre_application','post_application') OR public.application_within_responsibility(auth.uid(),public.safe_uuid(entity_id::text)));

CREATE POLICY staff_responsibility_application_read ON public.correspondence_threads AS RESTRICTIVE FOR SELECT TO authenticated USING(source_type IS DISTINCT FROM 'application' OR public.application_within_responsibility(auth.uid(),source_id));
