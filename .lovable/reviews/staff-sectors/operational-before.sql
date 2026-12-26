CREATE OR REPLACE FUNCTION public.can_act_on_enforcement(_user_id uuid, _action text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(_user_id)
      OR public.has_permission(_user_id, 'enforcement_management', _action);
$function$

CREATE OR REPLACE FUNCTION public.can_act_on_fp(_user uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.package_module_enabled('fit_and_proper') AND (public.is_super_admin(_user)
      OR public.has_permission(_user,'fit_and_proper','workflow_action')
      OR public.has_permission(_user,'fit_and_proper','edit')
      OR public.has_permission(_user,'fit_and_proper','create'));
$function$

CREATE OR REPLACE FUNCTION public.can_mutate_return_filed(_user_id uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r public.returns_filed%ROWTYPE; editable_statuses text[] := ARRAY['TEMP','WIP','TBR'];
BEGIN
  IF _user_id IS NULL OR _return_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;
  IF public.has_permission(_user_id, 'returns_management', 'edit') THEN RETURN true; END IF;
  SELECT * INTO r FROM public.returns_filed WHERE id = _return_id;
  IF NOT FOUND THEN RETURN false; END IF;
  IF (r.workflow_status::text = ANY (editable_statuses)) THEN
    IF r.created_by = _user_id THEN RETURN true; END IF;
    IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user_id AND p.licensee_id IS NOT NULL
               AND (p.licensee_id = r.entity_id OR p.licensee_id = r.on_behalf_of_licensee_id))
      THEN RETURN true; END IF;
    IF EXISTS (SELECT 1 FROM public.ppoc_mapped_licensee_ids(_user_id) AS m(licensee_id)
               WHERE m.licensee_id = r.entity_id OR m.licensee_id = r.on_behalf_of_licensee_id)
      THEN RETURN true; END IF;
    IF public.external_can_access_return_filed(_user_id, r.id, 'can_submit_returns')
      THEN RETURN true; END IF;
  END IF;
  RETURN false;
END $function$

CREATE OR REPLACE FUNCTION public.can_read_enforcement(_user_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    public.is_super_admin(_user_id)
    OR public.has_permission(_user_id, 'enforcement_management', 'view_all_entities')
    OR (
      public.has_permission(_user_id, 'enforcement_management', 'view')
      AND (
        _entity_id IS NULL
        OR public.user_has_entity_assignment(_user_id, _entity_id,
             public.regulatory_function_for_module('enforcement_management'))
        OR EXISTS (
          SELECT 1 FROM public.enforcement_actions ea
          WHERE ea.entity_id = _entity_id
            AND _user_id IN (ea.referred_by, ea.opened_by, ea.assigned_to)
        )
      )
    );
$function$

CREATE OR REPLACE FUNCTION public.can_read_fp_assessment(_user uuid, _assessment_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(_user)
      OR EXISTS (SELECT 1 FROM public.fp_assessments a WHERE a.id = _assessment_id AND a.submitted_by = _user)
      OR (EXISTS (SELECT 1 FROM public.fp_assessments a
                   WHERE a.id = _assessment_id
                     AND (a.created_by = _user
                          OR public.has_permission(_user,'fit_and_proper','view_all_entities')
                          OR (public.has_permission(_user,'fit_and_proper','view')
                              AND public.user_has_entity_assignment(_user, a.licensee_id,
                                    public.regulatory_function_for_module('fit_and_proper')))))
          AND (NOT public.fp_is_staff(_user) OR public.fp_staff_covers_assessment(_user, _assessment_id)));
$function$

CREATE OR REPLACE FUNCTION public.can_read_fp_individual(_user uuid, _individual_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(_user)
      OR EXISTS (SELECT 1 FROM public.fp_individuals fi WHERE fi.id=_individual_id AND fi.user_id=_user)
      OR ((public.has_permission(_user,'fit_and_proper','view_all_entities')
           OR (public.has_permission(_user,'fit_and_proper','view')
               AND EXISTS (SELECT 1 FROM public.fp_individual_roles r
                            WHERE r.individual_id = _individual_id
                              AND public.user_has_entity_assignment(_user, r.licensee_id,
                                    public.regulatory_function_for_module('fit_and_proper')))))
          AND public.fp_staff_covers_individual(_user, _individual_id));
$function$

CREATE OR REPLACE FUNCTION public.can_read_return_filed(_user_id uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r public.returns_filed%ROWTYPE;
BEGIN
  IF _user_id IS NULL OR _return_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;
  IF public.has_permission(_user_id, 'returns_management', 'view_all_entities') THEN RETURN true; END IF;
  SELECT * INTO r FROM public.returns_filed WHERE id = _return_id;
  IF NOT FOUND THEN RETURN false; END IF;
  RETURN public.can_read_return_filed_row(_user_id, r.entity_id, r.on_behalf_of_licensee_id, r.created_by, r.id);
END $function$

CREATE OR REPLACE FUNCTION public.can_view_entity_returns(_user_id uuid, _licensee_id uuid, _workflow_status text, _status text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user_id IS NULL OR _licensee_id IS NULL THEN false
    WHEN public.is_super_admin(_user_id) THEN true
    WHEN public.has_permission(_user_id, 'returns_management', 'view_all_entities') THEN true
    WHEN public.has_permission(_user_id, 'returns_management', 'view')
      AND public.user_has_entity_assignment(_user_id, _licensee_id,
            public.regulatory_function_for_module('returns_management')) THEN true
    WHEN public.user_has_entity_assignment(_user_id, _licensee_id,
            public.regulatory_function_for_module('returns_management'))
      AND public.is_assignment_only_regulator(_user_id)
      AND public.return_status_is_submitted_lifecycle(
        COALESCE(NULLIF(_workflow_status, ''), _status)
      ) THEN true
    ELSE false
  END;
$function$

CREATE OR REPLACE FUNCTION public.can_view_entity_returns(_user_id uuid, _licensee_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    public.is_super_admin(_user_id)
    OR public.has_permission(_user_id, 'returns_management', 'view_all_entities')
    OR public.user_has_entity_assignment(_user_id, _licensee_id,
         public.regulatory_function_for_module('returns_management'));
$function$

CREATE OR REPLACE FUNCTION public.perform_registration_workflow_transition_internal(_registration_id uuid, _instance_id uuid, _step_id uuid, _action_type text, _comments text, _actor_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_reg record; v_instance record; v_step record; v_auth jsonb; v_allowed text[];
  v_steps_total int; v_current_idx int; v_is_first boolean; v_is_last boolean;
  v_next record; v_prev record; v_new_step_id uuid; v_new_reg_status text;
  v_new_instance_status text; v_now timestamptz := now();
  v_is_internal boolean; v_role_match boolean; v_effective_action text;
BEGIN
  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);
  PERFORM set_config('app.registration_mutation_context', 'governed', true);

  IF _actor_id IS NULL THEN
    RETURN jsonb_build_object('error','UNAUTHORIZED','code','UNAUTHORIZED','http',401);
  END IF;
  IF _action_type NOT IN (
    'approve','reject','send_back','escalate',
    'request_resubmission','return_for_correction','request_more_info',
    'save_comment'
  ) THEN
    RETURN jsonb_build_object('error','Invalid action_type','code','BAD_ACTION','http',400);
  END IF;

  v_effective_action := CASE WHEN _action_type = 'save_comment' THEN 'approve' ELSE _action_type END;

  IF _action_type IN (
    'approve','reject','request_resubmission','return_for_correction','request_more_info','save_comment'
  ) AND (_comments IS NULL OR length(trim(_comments)) = 0) THEN
    RETURN jsonb_build_object('error','Remarks are mandatory for this action','code','REMARKS_REQUIRED','http',422);
  END IF;

  SELECT id, status, registration_reference, sector_id
    INTO v_reg FROM public.registrations WHERE id = _registration_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Registration not found','code','NOT_FOUND','http',404);
  END IF;

  IF v_reg.status NOT IN ('pending_review','in_progress','resubmission_required') THEN
    RETURN jsonb_build_object('error',format('Registration is in ''%s'' status', v_reg.status),
                              'code','INVALID_STATUS','http',409);
  END IF;

  SELECT id, workflow_id, current_step_id, status INTO v_instance
    FROM public.workflow_instances
   WHERE entity_id = _registration_id AND entity_type = 'registration'
     AND status IN ('active','paused')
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
    IF NOT v_is_internal THEN
      RETURN jsonb_build_object('error','Only internal staff can save a comment on this step',
                                'code','FORBIDDEN','http',403,'diagnostic',v_auth);
    END IF;
  ELSIF NOT v_role_match THEN
    PERFORM public.log_workflow_authz_denial(_actor_id, v_step.id, _action_type, COALESCE(v_auth->>'reason','WRONG_APPROVER'), v_auth);
    RETURN jsonb_build_object(
      'error', format('Only %s can act on this step',
                      COALESCE(v_auth->>'required_role_name', v_step.approver_role::text)),
      'code','WRONG_APPROVER','http',403, 'diagnostic', v_auth);
  END IF;

  IF _action_type <> 'save_comment' THEN
    v_allowed := ARRAY(SELECT jsonb_array_elements_text(COALESCE(v_step.allowed_actions, '[]'::jsonb)));
    IF NOT (_action_type = ANY(v_allowed)) THEN
      RETURN jsonb_build_object('error',format('Action ''%s'' is not allowed on this step', _action_type),
                                'code','ACTION_NOT_ALLOWED','http',422);
    END IF;
  END IF;

  IF _action_type = 'send_back' AND v_is_first THEN
    RETURN jsonb_build_object('error','Cannot send back from the first step','code','CANNOT_SEND_BACK','http',422);
  END IF;
  IF _action_type = 'escalate' AND v_is_last THEN
    RETURN jsonb_build_object('error','Cannot escalate from the last step','code','CANNOT_ESCALATE','http',422);
  END IF;

  v_new_step_id := v_step.id;

  IF v_effective_action = 'approve' THEN
    IF v_is_last THEN
      v_new_reg_status := 'approved';
      v_new_instance_status := 'completed';
    ELSE
      SELECT id INTO v_next FROM public.approval_steps
       WHERE workflow_id = v_instance.workflow_id AND step_order > v_step.step_order
       ORDER BY step_order ASC LIMIT 1;
      v_new_step_id := v_next.id;
      v_new_reg_status := 'in_progress';
    END IF;
  ELSIF _action_type = 'reject' THEN
    v_new_reg_status := 'rejected';
    v_new_instance_status := 'completed';
  ELSIF _action_type = 'send_back' THEN
    SELECT id INTO v_prev FROM public.approval_steps
     WHERE workflow_id = v_instance.workflow_id AND step_order < v_step.step_order
     ORDER BY step_order DESC LIMIT 1;
    v_new_step_id := v_prev.id;
    v_new_reg_status := 'in_progress';
  ELSIF _action_type = 'escalate' THEN
    SELECT id INTO v_next FROM public.approval_steps
     WHERE workflow_id = v_instance.workflow_id AND step_order > v_step.step_order
     ORDER BY step_order ASC LIMIT 1;
    v_new_step_id := v_next.id;
    v_new_reg_status := 'in_progress';
  ELSIF _action_type IN ('request_resubmission','return_for_correction','request_more_info') THEN
    v_new_reg_status := 'resubmission_required';
    v_new_instance_status := 'paused';
  END IF;

  IF _action_type = 'save_comment' THEN
    DELETE FROM public.approval_actions
     WHERE entity_type = 'registration'
       AND entity_id = _registration_id
       AND step_id = v_step.id
       AND actor_id = _actor_id
       AND action_type = 'save_comment';
  END IF;

  INSERT INTO public.approval_actions (
    workflow_instance_id, step_id, actor_id, action, action_type, comments,
    entity_type, entity_id
  ) VALUES (
    v_instance.id, v_step.id, _actor_id,
    CASE WHEN _action_type = 'save_comment' THEN 'comment_saved' ELSE _action_type END,
    _action_type, _comments,
    'registration', _registration_id
  );

  UPDATE public.workflow_instances
     SET current_step_id = v_new_step_id,
         status = COALESCE(v_new_instance_status, status),
         completed_at = CASE WHEN COALESCE(v_new_instance_status, status) = 'completed' THEN v_now ELSE completed_at END,
         updated_at = v_now
   WHERE id = v_instance.id;

  IF v_new_reg_status IS NOT NULL THEN
    UPDATE public.registrations SET status = v_new_reg_status, updated_at = v_now
     WHERE id = _registration_id;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'action_type', _action_type,
    'registration_id', _registration_id,
    'registration_reference', v_reg.registration_reference,
    'new_step_id', v_new_step_id,
    'new_status', COALESCE(v_new_reg_status, v_reg.status),
    'instance_id', v_instance.id,
    'http', 200
  );
END;
$function$

CREATE OR REPLACE FUNCTION public.returns_staff_scope_require(_action text, _entity_id uuid, _owner_id uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.returns_require(_action);
  IF NOT public.regulatory_scope_allows(auth.uid(), 'returns_management', _action,
                                        NULL::uuid, NULL::uuid, NULL::uuid, _entity_id, _owner_id) THEN
    RAISE EXCEPTION 'This return is outside your regulatory scope' USING ERRCODE='42501';
  END IF;
END $function$

