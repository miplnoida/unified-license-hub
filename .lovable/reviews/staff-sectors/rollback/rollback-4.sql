-- Rollback of the staff-sector draft (0331-0395) to the app at 0330. Generated from the live definitions, 24 Dec 2026.
-- Added routines, one table and five fields stay in place, unused: nothing recorded is lost.
SET LOCAL check_function_bodies = off;
CREATE OR REPLACE FUNCTION public.perform_return_workflow_transition(_return_id uuid, _instance_id uuid, _step_id uuid, _action_type text, _comments text, _actor_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_ret record;
  v_instance record;
  v_step record;
  v_auth jsonb;
  v_allowed_actions text[];
  v_steps_total int;
  v_current_idx int;
  v_is_last boolean;
  v_next_step record;
  v_prev_step record;
  v_new_step_id uuid;
  v_new_status text;
  v_new_instance_status text;
  v_now timestamptz := now();
  v_prev_status text;
  v_prev_step_id uuid;
  v_action_key text;
  v_event_key text;
  v_actor_role text;
  v_effective_action text;
BEGIN
  IF _actor_id IS NULL THEN
    RETURN jsonb_build_object('error','UNAUTHORIZED','code','UNAUTHORIZED','http',401);
  END IF;

  IF _action_type NOT IN ('approve','reject','send_back','escalate','request_resubmission','save_comment') THEN
    RETURN jsonb_build_object('error','Invalid action_type','code','BAD_ACTION','http',400);
  END IF;

  v_effective_action := CASE WHEN _action_type = 'save_comment' THEN 'approve' ELSE _action_type END;

  IF _action_type IN ('approve','reject','request_resubmission','save_comment')
     AND (_comments IS NULL OR length(trim(_comments)) = 0) THEN
    RETURN jsonb_build_object('error','Remarks are mandatory for this action','code','REMARKS_REQUIRED','http',422);
  END IF;

  SELECT id, unique_id, workflow_status, workflow_id, current_step_id
    INTO v_ret
    FROM public.returns_filed
   WHERE id = _return_id
   FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Return not found','code','NOT_FOUND','http',404);
  END IF;

  v_prev_status := v_ret.workflow_status::text;
  v_prev_step_id := v_ret.current_step_id;

  IF upper(v_prev_status) <> 'SUB' THEN
    RETURN jsonb_build_object('error', format('Return is in ''%s'' status', v_ret.workflow_status), 'code','INVALID_STATUS','http',409);
  END IF;

  SELECT id, workflow_id, current_step_id, status
    INTO v_instance
    FROM public.workflow_instances
   WHERE entity_id = _return_id
     AND entity_type = 'return'
     AND status = 'active'
   ORDER BY created_at DESC
   LIMIT 1
   FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','No active workflow instance','code','NO_ACTIVE_INSTANCE','http',409);
  END IF;

  IF _instance_id IS NOT NULL AND _instance_id <> v_instance.id THEN
    RETURN jsonb_build_object('error','Stale workflow instance','code','STALE_INSTANCE','http',409);
  END IF;

  SELECT s.* INTO v_step FROM public.approval_steps s WHERE s.id = v_instance.current_step_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Current step missing','code','BAD_STEP','http',409);
  END IF;

  IF _step_id IS NOT NULL AND _step_id <> v_step.id THEN
    RETURN jsonb_build_object('error','Stale step','code','STALE_STEP','http',409);
  END IF;

  SELECT public.user_can_act_on_workflow_step(_actor_id, v_step.id) INTO v_auth;
  IF NOT COALESCE((v_auth->>'can_act')::boolean, false) THEN
    -- save_comment: allow if user is internal even without full role match
    IF NOT (_action_type = 'save_comment' AND COALESCE((v_auth->>'is_internal')::boolean, false)) THEN
      PERFORM public.log_workflow_authz_denial(_actor_id, v_step.id, _action_type, COALESCE(v_auth->>'reason','WRONG_APPROVER'), v_auth);
      RETURN jsonb_build_object('error','You are not authorized to act on this step','code','FORBIDDEN','http',403);
    END IF;
  END IF;

  IF _action_type <> 'save_comment' THEN
    v_allowed_actions := COALESCE(ARRAY(SELECT jsonb_array_elements_text(v_auth->'allowed_actions')), ARRAY[]::text[]);
    IF NOT (_action_type = ANY(v_allowed_actions)) THEN
      RETURN jsonb_build_object('error', format('Action ''%s'' not allowed at this step', _action_type), 'code','ACTION_NOT_ALLOWED','http',403);
    END IF;
  END IF;

  v_actor_role := NULLIF(COALESCE(v_auth->>'required_role_name', v_auth->>'required_role_id'), '');

  SELECT count(*) INTO v_steps_total FROM public.approval_steps WHERE workflow_id = v_instance.workflow_id;
  SELECT count(*) INTO v_current_idx
    FROM public.approval_steps
   WHERE workflow_id = v_instance.workflow_id
     AND step_order <= v_step.step_order;
  v_is_last := v_current_idx = v_steps_total;

  SELECT * INTO v_next_step
    FROM public.approval_steps
   WHERE workflow_id = v_instance.workflow_id
     AND step_order > v_step.step_order
   ORDER BY step_order ASC
   LIMIT 1;

  SELECT * INTO v_prev_step
    FROM public.approval_steps
   WHERE workflow_id = v_instance.workflow_id
     AND step_order < v_step.step_order
   ORDER BY step_order DESC
   LIMIT 1;

  IF _action_type = 'send_back' AND v_prev_step.id IS NULL THEN
    RETURN jsonb_build_object('error','Cannot send back from the first step','code','CANNOT_SEND_BACK','http',422);
  END IF;

  IF _action_type = 'escalate' AND v_next_step.id IS NULL THEN
    RETURN jsonb_build_object('error','Cannot escalate from the last step','code','CANNOT_ESCALATE','http',422);
  END IF;

  IF v_effective_action = 'approve' THEN
    IF v_is_last THEN
      v_new_step_id := v_step.id;
      v_new_status := 'VAL';
      v_new_instance_status := 'completed';
      v_action_key := CASE WHEN _action_type = 'save_comment' THEN 'comment_saved' ELSE 'return_approved' END;
      v_event_key  := CASE WHEN _action_type = 'save_comment' THEN 'return.comment_saved' ELSE 'return.approved' END;
    ELSE
      v_new_step_id := v_next_step.id;
      v_new_status := v_prev_status;
      v_action_key := CASE WHEN _action_type = 'save_comment' THEN 'comment_saved' ELSE 'workflow_step_approved' END;
      v_event_key  := CASE WHEN _action_type = 'save_comment' THEN 'return.comment_saved' ELSE 'return.workflow_step_approved' END;
    END IF;
  ELSIF _action_type = 'reject' THEN
    v_new_step_id := v_step.id;
    v_new_status := 'REJ';
    v_new_instance_status := 'completed';
    v_action_key := 'return_rejected';
    v_event_key := 'return.rejected';
  ELSIF _action_type = 'send_back' THEN
    v_new_step_id := v_prev_step.id;
    v_new_status := v_prev_status;
    v_action_key := 'return_sent_back';
    v_event_key := 'return.send_back';
  ELSIF _action_type = 'request_resubmission' THEN
    v_new_step_id := v_step.id;
    v_new_status := 'TBR';
    v_new_instance_status := 'paused';
    v_action_key := 'edit_requested';
    v_event_key := 'return.edit_requested';

    INSERT INTO public.return_requests (return_id, reasons, status, requested_by)
    VALUES (_return_id, _comments, 'active', _actor_id);
  ELSIF _action_type = 'escalate' THEN
    v_new_step_id := v_next_step.id;
    v_new_status := v_prev_status;
    v_action_key := 'workflow_step_escalated';
    v_event_key := 'return.workflow_step_escalated';
  END IF;

  IF _action_type = 'save_comment' THEN
    DELETE FROM public.approval_actions
     WHERE entity_type = 'return'
       AND entity_id = _return_id
       AND step_id = v_step.id
       AND actor_id = _actor_id
       AND action_type = 'save_comment';
  END IF;

  INSERT INTO public.approval_actions
    (entity_type, entity_id, application_id, workflow_instance_id, step_id, actor_id, action, action_type, comments)
  VALUES
    ('return', _return_id, NULL, v_instance.id, v_step.id, _actor_id,
     CASE WHEN _action_type = 'save_comment' THEN 'comment_saved' ELSE _action_type END,
     _action_type, _comments);

  INSERT INTO public.return_audit_log
    (return_id, action, previous_status, new_status, comments, performed_by,
     previous_step_id, new_step_id, actor_role, metadata, event_key, source)
  VALUES
    (_return_id, v_action_key, v_prev_status, COALESCE(v_new_status, v_prev_status),
     _comments, _actor_id,
     v_prev_step_id, v_new_step_id, v_actor_role,
     jsonb_build_object(
       'workflow_id', v_instance.workflow_id,
       'instance_id', v_instance.id,
       'action_type', _action_type,
       'is_final', v_is_last,
       'step_order', v_step.step_order
     ),
     v_event_key, 'rpc:perform_return_workflow_transition');

  IF v_new_step_id IS DISTINCT FROM v_prev_step_id AND _action_type IN ('approve','save_comment','send_back','escalate') THEN
    INSERT INTO public.return_audit_log
      (return_id, action, previous_status, new_status, comments, performed_by,
       previous_step_id, new_step_id, actor_role, metadata, event_key, source)
    VALUES
      (_return_id, 'workflow_step_changed', v_prev_status, COALESCE(v_new_status, v_prev_status),
       CASE
         WHEN _action_type = 'send_back' THEN 'Workflow sent back to previous step'
         WHEN _action_type = 'escalate' THEN 'Workflow escalated to next step'
         ELSE 'Workflow step changed'
       END,
       _actor_id,
       v_prev_step_id, v_new_step_id, v_actor_role,
       jsonb_build_object('workflow_id', v_instance.workflow_id, 'instance_id', v_instance.id, 'action_type', _action_type),
       'return.workflow_step_changed', 'rpc:perform_return_workflow_transition');
  END IF;

  IF v_new_step_id IS DISTINCT FROM v_prev_step_id AND v_effective_action = 'approve' AND NOT v_is_last THEN
    INSERT INTO public.return_audit_log
      (return_id, action, previous_status, new_status, comments, performed_by,
       previous_step_id, new_step_id, actor_role, metadata, event_key, source)
    VALUES
      (_return_id, 'workflow_step_moved', v_prev_status, COALESCE(v_new_status, v_prev_status),
       'Workflow advanced to next step', _actor_id,
       v_prev_step_id, v_new_step_id, v_actor_role,
       jsonb_build_object('workflow_id', v_instance.workflow_id, 'instance_id', v_instance.id),
       'return.workflow_step_moved', 'rpc:perform_return_workflow_transition');
  END IF;

  IF v_new_status IS NOT NULL AND v_new_status <> v_prev_status THEN
    INSERT INTO public.return_audit_log
      (return_id, action, previous_status, new_status, comments, performed_by, actor_role, metadata, event_key, source)
    VALUES
      (_return_id, 'status_changed', v_prev_status, v_new_status,
       'Status changed by workflow action', _actor_id, v_actor_role,
       jsonb_build_object('from', v_prev_status, 'to', v_new_status, 'action_type', _action_type),
       'return.status_changed', 'rpc:perform_return_workflow_transition');

    IF v_new_status = 'TBR' THEN
      INSERT INTO public.return_audit_log
        (return_id, action, previous_status, new_status, comments, performed_by, actor_role, metadata, event_key, source)
      VALUES
        (_return_id, 'status_changed_to_tbr', v_prev_status, 'TBR',
         COALESCE(_comments, 'Return moved to TBR'), _actor_id, v_actor_role,
         jsonb_build_object('action_type', _action_type),
         'return.status_changed_to_tbr', 'rpc:perform_return_workflow_transition');
    END IF;
  END IF;

  UPDATE public.workflow_instances
     SET current_step_id = v_new_step_id,
         status = COALESCE(v_new_instance_status, status),
         completed_at = CASE WHEN COALESCE(v_new_instance_status, '') = 'completed' THEN v_now ELSE completed_at END,
         updated_at = v_now
   WHERE id = v_instance.id;

  IF v_new_status IS NOT NULL THEN
    UPDATE public.returns_filed
       SET workflow_status = v_new_status::public.return_workflow_status,
           current_step_id = CASE WHEN v_new_instance_status = 'completed' THEN NULL ELSE v_new_step_id END,
           updated_by = _actor_id,
           updated_at = v_now
     WHERE id = _return_id;
  ELSE
    UPDATE public.returns_filed
       SET current_step_id = v_new_step_id,
           updated_by = _actor_id,
           updated_at = v_now
     WHERE id = _return_id;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'action_type', _action_type,
    'action_key', v_action_key,
    'event_key', v_event_key,
    'return_id', _return_id,
    'unique_id', v_ret.unique_id,
    'new_step_id', v_new_step_id,
    'previous_step_id', v_prev_step_id,
    'new_status', COALESCE(v_new_status, v_prev_status),
    'previous_status', v_prev_status,
    'instance_id', v_instance.id,
    'http', 200
  );
END;
$function$;
CREATE OR REPLACE FUNCTION public.prudential_sector_risk_distribution()
 RETURNS TABLE(sector_id uuid, sector_name text, entity_count bigint, breach_count bigint)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT s.id, s.name,
         COUNT(DISTINCT l.id) AS entity_count,
         COUNT(b.id) AS breach_count
  FROM public.sectors s
  LEFT JOIN public.licensees l ON l.sector_id = s.id
  LEFT JOIN public.returns_filed rf ON rf.entity_id = l.id
  LEFT JOIN public.return_threshold_breaches b ON b.return_id = rf.id
  GROUP BY s.id, s.name
  ORDER BY s.name;
$function$;
CREATE OR REPLACE FUNCTION public.prudential_sector_risk(_lookback_days integer DEFAULT 365)
 RETURNS TABLE(sector_id uuid, sector_name text, entity_count integer, ratio_breaches integer, severe_ewi integer, adverse_assessments integer, group_risk_signals integer, open_actions integer, evidence_count integer, score numeric, band text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _since timestamptz := now() - make_interval(days => GREATEST(COALESCE(_lookback_days, 365), 1));
BEGIN
  IF auth.uid() IS NULL
     OR NOT public.user_has_permission(auth.uid(), 'prudential_supervision', 'view') THEN
    RAISE EXCEPTION 'insufficient_privilege: prudential_supervision.view required'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  WITH ent AS (
    SELECT l.id, l.sector_id
    FROM public.licensees l
    WHERE l.sector_id IS NOT NULL
  ),
  breaches AS (
    SELECT e.sector_id, count(*)::int AS n
    FROM public.return_threshold_breaches b
    JOIN public.returns_filed rf ON rf.id = b.return_id
    JOIN ent e ON e.id = rf.entity_id
    WHERE b.detected_at >= _since
      AND b.acknowledged_at IS NULL
      AND (lower(COALESCE(b.level, '')) IN ('breach', 'critical', 'high')
           OR lower(COALESCE(b.risk_level, '')) IN ('high', 'critical'))
    GROUP BY e.sector_id
  ),
  ewi AS (
    SELECT e.sector_id, count(*)::int AS n
    FROM public.prudential_ewi_alerts a
    JOIN ent e ON e.id = a.entity_id
    WHERE a.executed_at >= _since
      AND lower(COALESCE(a.severity, '')) IN ('high', 'critical')
      AND lower(COALESCE(a.status, '')) NOT IN ('closed', 'resolved', 'dismissed', 'cancelled', 'false_positive')
    GROUP BY e.sector_id
  ),
  -- Fix 8: institutions whose current risk-of-record rating is adverse (4 or 5).
  assess AS (
    SELECT e.sector_id, count(*)::int AS n
    FROM public.prudential_risk_of_record pa
    JOIN ent e ON e.id = pa.entity_id
    WHERE pa.is_current
      AND (btrim(COALESCE(pa.overall_rating, '')) ~ '^[45]'
           OR upper(COALESCE(pa.overall_rating, '')) IN ('HIGH', 'CRITICAL', 'ADVERSE', 'UNSATISFACTORY'))
    GROUP BY e.sector_id
  ),
  grp AS (
    SELECT DISTINCT e.sector_id, gm.group_id, gs.band
    FROM public.group_risk_scores gs
    JOIN public.financial_group_members gm ON gm.group_id = gs.group_id
    JOIN ent e ON e.id = gm.licensee_id
    WHERE gs.is_current
      AND lower(COALESCE(gs.band, '')) IN ('high', 'critical')
      AND (gm.end_date IS NULL OR gm.end_date >= current_date)
  ),
  grp_agg AS (
    SELECT g.sector_id, count(*)::int AS n FROM grp g GROUP BY g.sector_id
  ),
  acts AS (
    SELECT e.sector_id, count(*)::int AS n
    FROM public.prudential_actions pact
    JOIN ent e ON e.id = pact.entity_id
    WHERE lower(COALESCE(pact.severity, '')) IN ('high', 'critical')
      AND lower(COALESCE(pact.status, '')) NOT IN ('closed', 'cancelled', 'completed', 'withdrawn')
    GROUP BY e.sector_id
  ),
  base AS (
    SELECT s.id AS sector_id,
           s.name AS sector_name,
           (SELECT count(*) FROM ent e WHERE e.sector_id = s.id)::int AS entity_count,
           COALESCE(breaches.n, 0) AS ratio_breaches,
           COALESCE(ewi.n, 0) AS severe_ewi,
           COALESCE(assess.n, 0) AS adverse_assessments,
           COALESCE(grp_agg.n, 0) AS group_risk_signals,
           COALESCE(acts.n, 0) AS open_actions
    FROM public.sectors s
    LEFT JOIN breaches ON breaches.sector_id = s.id
    LEFT JOIN ewi ON ewi.sector_id = s.id
    LEFT JOIN assess ON assess.sector_id = s.id
    LEFT JOIN grp_agg ON grp_agg.sector_id = s.id
    LEFT JOIN acts ON acts.sector_id = s.id
  ),
  scored AS (
    SELECT b.*,
           (b.ratio_breaches + b.severe_ewi + b.adverse_assessments
            + b.group_risk_signals + b.open_actions) AS evidence_count,
           (b.ratio_breaches * 3 + b.severe_ewi * 4 + b.adverse_assessments * 5
            + b.group_risk_signals * 3 + b.open_actions * 2)::numeric AS weighted
    FROM base b
  )
  SELECT sc.sector_id,
         sc.sector_name,
         sc.entity_count,
         sc.ratio_breaches,
         sc.severe_ewi,
         sc.adverse_assessments,
         sc.group_risk_signals,
         sc.open_actions,
         sc.evidence_count,
         CASE WHEN sc.evidence_count = 0 THEN NULL
              ELSE round(sc.weighted / GREATEST(sc.entity_count, 1), 2) END AS score,
         CASE
           WHEN sc.evidence_count = 0 THEN 'INSUFFICIENT_DATA'
           WHEN sc.weighted / GREATEST(sc.entity_count, 1) >= 8 THEN 'CRITICAL'
           WHEN sc.weighted / GREATEST(sc.entity_count, 1) >= 4 THEN 'HIGH'
           WHEN sc.weighted / GREATEST(sc.entity_count, 1) >= 1.5 THEN 'MEDIUM'
           ELSE 'LOW'
         END AS band
  FROM scored sc
  ORDER BY (sc.evidence_count = 0), sc.weighted / GREATEST(sc.entity_count, 1) DESC, sc.sector_name;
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
CREATE OR REPLACE FUNCTION public.prudential_entity_audit_history(_entity_id uuid)
 RETURNS TABLE(entry_id uuid, "timestamp" timestamp with time zone, user_id uuid, user_role text, action_type compliance_audit_action, object_type text, object_id text, before_value jsonb, after_value jsonb, justification text, metadata jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT cal.entry_id, cal."timestamp", cal.user_id, cal.user_role,
         cal.action_type, cal.object_type, cal.object_id,
         cal.before_value, cal.after_value, cal.justification, cal.metadata
    FROM public.compliance_audit_logs cal
   WHERE (cal.object_type = 'licensee' AND cal.object_id = _entity_id::text)
      OR (cal.object_type = 'prudential_assessment'
          AND cal.object_id IN (SELECT id::text FROM public.prudential_assessments WHERE entity_id = _entity_id))
      OR (cal.object_type = 'prudential_action'
          AND cal.object_id IN (SELECT id::text FROM public.prudential_actions WHERE entity_id = _entity_id))
      OR (cal.object_type = 'prudential_escalation'
          AND cal.object_id IN (SELECT id::text FROM public.prudential_escalations WHERE entity_id = _entity_id))
      OR (cal.object_type = 'prudential_stress_event'
          AND cal.object_id IN (SELECT id::text FROM public.prudential_stress_events WHERE entity_id = _entity_id))
   ORDER BY cal."timestamp" DESC
   LIMIT 500;
$function$;
CREATE OR REPLACE FUNCTION public.people_access_entity_overview(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED');
  END IF;
  IF NOT (public.is_super_admin(v_uid)
          OR public.has_permission(v_uid,'user_management','view')
          OR public.has_permission(v_uid,'licensee_management','view')) THEN
    RETURN jsonb_build_object('error','Not allowed','code','FORBIDDEN');
  END IF;

  RETURN jsonb_build_object(
    'entity', (SELECT jsonb_build_object('id', l.id, 'name', l.name, 'status', l.status,
                        'sector_id', l.sector_id, 'sub_sector_id', l.sub_sector_id)
                 FROM public.licensees l WHERE l.id = _entity_id),
    'memberships', (
      SELECT coalesce(jsonb_agg(jsonb_build_object(
               'id', m.id, 'user_id', m.user_id,
               'user_name', coalesce(p.full_name, p.email), 'email', p.email,
               'membership_role', mr.label, 'membership_role_key', mr.key,
               'is_primary_representative', mr.is_primary_representative,
               'status', m.status,
               'effective_from', m.effective_from, 'effective_to', m.effective_to,
               'expired', m.effective_to IS NOT NULL AND m.effective_to <= now(),
               'capabilities', (SELECT coalesce(jsonb_agg(rp.capability ORDER BY rp.capability),'[]'::jsonb)
                                  FROM public.entity_membership_role_permissions rp
                                 WHERE rp.membership_role_id = m.membership_role_id))
               ORDER BY m.created_at DESC),'[]'::jsonb)
        FROM public.entity_user_memberships m
        LEFT JOIN public.entity_membership_roles mr ON mr.id = m.membership_role_id
        LEFT JOIN public.profiles p ON p.id = m.user_id
       WHERE m.entity_id = _entity_id),
    'portal_access', (
      SELECT coalesce(jsonb_agg(jsonb_build_object(
               'user_id', a.user_id, 'user_name', coalesce(p.full_name, p.email),
               'access_type', a.access_type, 'is_active', a.is_active,
               'start_date', a.start_date, 'end_date', a.end_date) ORDER BY a.created_at DESC),'[]'::jsonb)
        FROM public.entity_user_access a
        LEFT JOIN public.profiles p ON p.id = a.user_id
       WHERE a.entity_id = _entity_id),
    'supervision_ownership', (
      SELECT coalesce(jsonb_agg(jsonb_build_object(
               'assignment_id', e.id, 'regulator_id', e.regulator_id,
               'regulatory_function_id', e.regulatory_function_id,
               'lead_supervisor_user_id', e.lead_supervisor_user_id,
               'alternate_supervisor_user_id', e.alternate_supervisor_user_id,
               'team_id', e.team_id, 'is_primary', e.is_primary, 'status', e.status)
               ORDER BY e.created_at DESC),'[]'::jsonb)
        FROM public.entity_supervision_assignments e
       WHERE e.entity_id = _entity_id AND e.status = 'active'),
    'access_history', (
      SELECT coalesce(jsonb_agg(jsonb_build_object('action', a.action, 'entity_type', a.entity_type,
               'created_at', a.created_at, 'metadata', a.metadata) ORDER BY a.created_at DESC),'[]'::jsonb)
        FROM (SELECT * FROM public.audit_logs
               WHERE entity_id = _entity_id::text
                 AND entity_type IN ('entity_user_memberships','entity_user_access','licensees')
               ORDER BY created_at DESC LIMIT 50) a),
    'read_model', 'people_access_entity_overview',
    'is_authoritative_source', false);
END;
$function$;
CREATE OR REPLACE FUNCTION public.returns_derive_entity_obligations(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v jsonb;
BEGIN
  PERFORM public.returns_require('manage_config');
  v := public.returns_derive_entity_obligations_internal(_entity_id, auth.uid(), NULL);
  RETURN v - 'obligation_ids';
END $function$;
CREATE OR REPLACE FUNCTION public.returns_can_view_filing_scope(_entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(auth.uid())
      OR (public.sec_is_internal_user(auth.uid())
          AND NOT public.has_external_role(auth.uid())
          AND public.has_permission(auth.uid(),'returns_management','view'))
      OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view');
$function$;
CREATE OR REPLACE FUNCTION public.resolve_return_workflow(_return_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_sector uuid;
  v_sub uuid;
  v_regulator uuid;
  v_workflow_id uuid;
BEGIN
  SELECT rf.sector_id,
         COALESCE(rf.subsector_id, rcs.subsector_id, rcn.sub_sector_id),
         COALESCE(s.regulator_id, s2.regulator_id, rcn.regulator_id)
    INTO v_sector, v_sub, v_regulator
    FROM public.returns_filed rf
    LEFT JOIN public.return_configs rcs ON rcs.id = rf.return_configuration_id
    LEFT JOIN public.return_configurations rcn ON rcn.id = rf.return_configuration_id
    LEFT JOIN public.sectors s ON s.id = rf.sector_id
    LEFT JOIN public.sectors s2 ON s2.id = rcs.sector_id
   WHERE rf.id = _return_id;

  IF v_sector IS NULL THEN
    v_sector := (SELECT rcs.sector_id FROM public.returns_filed rf
                   LEFT JOIN public.return_configs rcs ON rcs.id = rf.return_configuration_id
                  WHERE rf.id = _return_id);
  END IF;

  -- A workflow's scoped column matches when it's NULL (covers everything below
  -- it) OR equal to the return's value. When the return itself has no value
  -- for a given scope (v_* IS NULL), we accept any workflow at that scope
  -- level rather than refusing to route — the admin's scoping intent still
  -- wins via the ORDER BY below (most-specific match first).
  SELECT id INTO v_workflow_id
    FROM public.approval_workflows
   WHERE entity_type IN ('return', 'compliance')
     AND is_active = true
     AND (regulator_id IS NULL OR v_regulator IS NULL OR regulator_id = v_regulator)
     AND (sector_id IS NULL OR v_sector IS NULL OR sector_id = v_sector)
     AND (sub_sector_id IS NULL OR v_sub IS NULL OR sub_sector_id = v_sub)
     AND category_id IS NULL
   ORDER BY (sub_sector_id IS NOT NULL AND sub_sector_id = v_sub)::int DESC,
            (sector_id IS NOT NULL AND sector_id = v_sector)::int DESC,
            (regulator_id IS NOT NULL AND regulator_id = v_regulator)::int DESC,
            created_at ASC
   LIMIT 1;

  RETURN v_workflow_id;
END;
$function$;
CREATE OR REPLACE FUNCTION public.returns_entity_calendar(_entity_id uuid)
 RETURNS TABLE(obligation_id uuid, period_id uuid, definition_code text, definition_name text, frequency text, period_label text, period_start date, period_end date, due_date date, period_status text, filing_id uuid, filing_reference text, filing_status text, current_version_id uuid, is_overdue boolean, days_remaining integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT o.id, p.id, d.code, d.name, o.frequency, p.period_label, p.period_start,
         p.period_end, p.due_date, p.status, f.id, f.filing_reference, f.status,
         (SELECT v.id FROM public.return_filing_versions v
           WHERE v.return_filing_id = f.id ORDER BY v.version_number DESC LIMIT 1),
         (p.due_date < CURRENT_DATE AND COALESCE(f.status,'DRAFT') NOT IN ('ACCEPTED','SUBMITTED','UNDER_REVIEW')
          AND f.accepted_version_id IS NULL),
         (p.due_date - CURRENT_DATE)
    FROM public.entity_reporting_obligations o
    JOIN public.reporting_periods p ON p.entity_reporting_obligation_id = o.id
    JOIN public.return_definitions d ON d.id = o.return_definition_id
    LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
   WHERE o.entity_id = _entity_id
     AND o.status = 'ACTIVE'
     AND (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view'))
          OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view'))
   ORDER BY p.due_date DESC
   LIMIT 300;
$function$;
CREATE OR REPLACE FUNCTION public.recompute_return_ratios(_return_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_cfg uuid; v_ratios jsonb; v_data jsonb;
BEGIN
  SELECT rf.return_configuration_id INTO v_cfg FROM public.returns_filed rf WHERE rf.id = _return_id;
  SELECT COALESCE(jsonb_object_agg(g.form_id::text, g.fields), '{}'::jsonb)
  INTO v_data
  FROM (
    SELECT rfd.form_id, jsonb_object_agg(rfd.field_name, to_jsonb(rfd.field_value)) AS fields
    FROM public.return_form_data rfd
    WHERE rfd.return_id = _return_id AND rfd.field_name IS NOT NULL
    GROUP BY rfd.form_id
  ) g;
  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.label), '[]'::jsonb)
  INTO v_ratios FROM public.prudential_ratios r WHERE r.return_config_id = v_cfg AND r.is_active = true;
  RETURN jsonb_build_object('return_id', _return_id, 'return_config_id', v_cfg, 'ratios', v_ratios, 'form_data', v_data);
END; $function$;
CREATE OR REPLACE FUNCTION public.regulatory_validate_portfolio()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE t record;
BEGIN
  IF NEW.team_id IS NOT NULL THEN
    SELECT regulator_id, regulatory_function_id INTO t
    FROM public.regulatory_teams WHERE id = NEW.team_id;
    IF t.regulator_id <> NEW.regulator_id THEN
      RAISE EXCEPTION 'portfolio team belongs to a different regulator';
    END IF;
    IF t.regulatory_function_id IS NOT NULL AND NEW.regulatory_function_id IS NOT NULL
       AND t.regulatory_function_id <> NEW.regulatory_function_id THEN
      RAISE EXCEPTION 'portfolio team regulatory function is incompatible';
    END IF;
  END IF;
  IF NEW.effective_to IS NOT NULL AND NEW.effective_to <= NEW.effective_from THEN
    RAISE EXCEPTION 'portfolio effective_to must be after effective_from';
  END IF;
  RETURN NEW;
END;
$function$;
CREATE OR REPLACE FUNCTION public.returns_entity_summary(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_obl int; v_next jsonb; v_overdue int; v_recent jsonb; v_metrics jsonb; v_corr int;
BEGIN
  IF NOT public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view') THEN
    PERFORM public.returns_require('view');
  END IF;

  SELECT count(*) INTO v_obl FROM public.entity_reporting_obligations
   WHERE entity_id = _entity_id AND status = 'ACTIVE';

  SELECT to_jsonb(x) INTO v_next FROM (
    SELECT d.code AS definition_code, d.name AS definition_name, p.period_label, p.due_date
      FROM public.reporting_periods p
      JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
      JOIN public.return_definitions d ON d.id = o.return_definition_id
     WHERE o.entity_id = _entity_id AND o.status = 'ACTIVE' AND p.due_date >= CURRENT_DATE
       AND NOT EXISTS (SELECT 1 FROM public.return_filings f WHERE f.reporting_period_id = p.id AND f.status = 'ACCEPTED')
     ORDER BY p.due_date ASC LIMIT 1) x;

  SELECT count(*) INTO v_overdue FROM public.reporting_periods p
    JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
   WHERE o.entity_id = _entity_id AND o.status = 'ACTIVE' AND p.due_date < CURRENT_DATE
     AND NOT EXISTS (SELECT 1 FROM public.return_filings f WHERE f.reporting_period_id = p.id
                        AND (f.status IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED')
                             OR f.accepted_version_id IS NOT NULL));

  SELECT COALESCE(jsonb_agg(to_jsonb(y) ORDER BY y.period_end DESC), '[]'::jsonb) INTO v_recent FROM (
    SELECT f.id AS filing_id, f.filing_reference, f.status, f.current_version_number,
           d.code AS definition_code, d.name AS definition_name, p.period_label, p.period_end, p.due_date, f.submitted_at
      FROM public.return_filings f
      JOIN public.return_definitions d ON d.id = f.return_definition_id
      JOIN public.reporting_periods p ON p.id = f.reporting_period_id
     WHERE f.entity_id = _entity_id ORDER BY p.period_end DESC LIMIT 8) y;

  SELECT COALESCE(jsonb_agg(to_jsonb(z) ORDER BY z.code), '[]'::jsonb) INTO v_metrics FROM (
    SELECT DISTINCT ON (m.code) m.code, m.name, m.unit, mv.value_numeric, mv.availability, p.period_label, p.period_end
      FROM public.return_metric_values mv
      JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
      JOIN public.return_filing_versions v ON v.id = mv.return_filing_version_id
      JOIN public.return_filings f ON f.id = v.return_filing_id
      JOIN public.reporting_periods p ON p.id = f.reporting_period_id
     WHERE mv.entity_id = _entity_id AND f.accepted_version_id = v.id
     ORDER BY m.code, p.period_end DESC) z;

  SELECT count(*) INTO v_corr FROM public.return_filings WHERE entity_id = _entity_id AND status = 'CORRECTION_REQUESTED';

  RETURN jsonb_build_object('entity_id', _entity_id, 'active_obligations', v_obl, 'next_due', v_next,
    'overdue_count', v_overdue, 'correction_requested_count', v_corr,
    'recent_filings', v_recent, 'latest_accepted_metrics', v_metrics);
END $function$;
CREATE OR REPLACE FUNCTION public.returns_can_file(_entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT auth.uid() IS NOT NULL AND (
    public.is_super_admin(auth.uid())
    OR (
      public.sec_is_internal_user(auth.uid())
      AND NOT public.has_external_role(auth.uid())
      AND public.has_permission(auth.uid(), 'returns_management', 'create')
    )
    OR (
      public.entity_membership_capability(auth.uid(), _entity_id, 'returns.submit')
      AND public.returns_entitlement_ok(auth.uid(), _entity_id)
    )
  );
$function$;
CREATE OR REPLACE FUNCTION public.reject_return(_return_id uuid, _reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'not authenticated' USING ERRCODE = '42501';
  END IF;

  IF _return_id IS NULL THEN
    RAISE EXCEPTION 'return_id required' USING ERRCODE = '22023';
  END IF;

  IF _reason IS NULL OR btrim(_reason) = '' THEN
    RAISE EXCEPTION 'reason required' USING ERRCODE = '22023';
  END IF;

  PERFORM public.enforce_permission('returns_management', 'reject');

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (
    _uid,
    'reject_return',
    'returns_filed',
    _return_id::text,
    jsonb_build_object('reason', _reason, 'module', 'returns_management', 'permission_action', 'reject')
  );
END;
$function$;
CREATE OR REPLACE FUNCTION public.returns_assign_filing(_filing_id uuid, _owner_user_id uuid, _team text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before jsonb; v_after jsonb;
BEGIN
  IF NOT (public.is_super_admin(auth.uid())
          OR public.has_permission(auth.uid(),'returns_management','review')) THEN
    RAISE EXCEPTION 'Not authorised to assign return filings' USING ERRCODE = '42501';
  END IF;
  SELECT jsonb_build_object('assigned_reviewer_id', assigned_reviewer_id, 'assigned_team', assigned_team)
    INTO v_before FROM public.return_filings WHERE id = _filing_id;
  IF v_before IS NULL THEN RAISE EXCEPTION 'Filing not found'; END IF;

  UPDATE public.return_filings
     SET assigned_reviewer_id = _owner_user_id,
         assigned_team = _team,
         assigned_at = now(),
         assigned_by = auth.uid(),
         updated_at = now()
   WHERE id = _filing_id;

  v_after := jsonb_build_object('assigned_reviewer_id', _owner_user_id, 'assigned_team', _team);
  PERFORM public.log_compliance_audit('UPDATE'::compliance_audit_action, 'return_filing',
    _filing_id::text, v_before, v_after, 'Return filing ownership assignment');
  RETURN v_after;
END $function$;
CREATE OR REPLACE FUNCTION public.returns_compare_filing_versions(_version_a uuid, _version_b uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE va record; vb record; v_forms jsonb := '[]'::jsonb; v_metrics jsonb; v_val jsonb; v_req jsonb;
        fr record;
BEGIN
  PERFORM public.returns_require('view');
  SELECT v.*, f.filing_reference INTO va
    FROM public.return_filing_versions v JOIN public.return_filings f ON f.id = v.return_filing_id
   WHERE v.id = _version_a;
  SELECT v.*, f.filing_reference INTO vb
    FROM public.return_filing_versions v JOIN public.return_filings f ON f.id = v.return_filing_id
   WHERE v.id = _version_b;
  IF va.id IS NULL OR vb.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;
  IF va.return_filing_id <> vb.return_filing_id THEN RAISE EXCEPTION 'Versions belong to different filings'; END IF;

  -- form response field diffs, keyed by template
  FOR fr IN
    SELECT COALESCE(a.form_template_id, b.form_template_id) AS template_id,
           t.name AS template_name,
           a.form_version_id AS a_form_version_id, b.form_version_id AS b_form_version_id,
           a.completion_status AS a_completion, b.completion_status AS b_completion,
           ra.response_data AS a_data, rb.response_data AS b_data
      FROM (SELECT * FROM public.return_filing_form_requirements WHERE return_filing_version_id = _version_a) a
      FULL JOIN (SELECT * FROM public.return_filing_form_requirements WHERE return_filing_version_id = _version_b) b
        ON b.form_template_id = a.form_template_id
      LEFT JOIN public.form_templates t ON t.id = COALESCE(a.form_template_id, b.form_template_id)
      LEFT JOIN public.form_responses ra ON ra.id = a.form_response_id
      LEFT JOIN public.form_responses rb ON rb.id = b.form_response_id
  LOOP
    v_forms := v_forms || jsonb_build_object(
      'template_id', fr.template_id,
      'template_name', fr.template_name,
      'a_form_version_id', fr.a_form_version_id,
      'b_form_version_id', fr.b_form_version_id,
      'form_version_pinning_changed', fr.a_form_version_id IS DISTINCT FROM fr.b_form_version_id,
      'a_completion', fr.a_completion,
      'b_completion', fr.b_completion,
      'field_changes', COALESCE((
        SELECT jsonb_agg(jsonb_build_object(
                 'field', k,
                 'old_value', (fr.a_data -> k),
                 'new_value', (fr.b_data -> k),
                 'change', CASE
                   WHEN NOT (COALESCE(fr.a_data,'{}'::jsonb) ? k) THEN 'ADDED'
                   WHEN NOT (COALESCE(fr.b_data,'{}'::jsonb) ? k) THEN 'REMOVED'
                   ELSE 'CHANGED' END)
                 ORDER BY k)
          FROM (SELECT jsonb_object_keys(COALESCE(fr.a_data,'{}'::jsonb) || COALESCE(fr.b_data,'{}'::jsonb)) AS k) keys
         WHERE (fr.a_data -> k) IS DISTINCT FROM (fr.b_data -> k)
      ), '[]'::jsonb)
    );
  END LOOP;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'code', m.code, 'name', m.name, 'unit', m.unit,
           'a_value', a.value_numeric, 'b_value', b.value_numeric,
           'a_availability', a.availability, 'b_availability', b.availability,
           'delta', CASE WHEN a.value_numeric IS NOT NULL AND b.value_numeric IS NOT NULL
                         THEN b.value_numeric - a.value_numeric END,
           'changed', a.value_numeric IS DISTINCT FROM b.value_numeric
                      OR a.availability IS DISTINCT FROM b.availability) ORDER BY m.code), '[]'::jsonb)
    INTO v_metrics
    FROM public.regulatory_metrics m
    LEFT JOIN public.return_metric_values a ON a.regulatory_metric_id = m.id AND a.return_filing_version_id = _version_a
    LEFT JOIN public.return_metric_values b ON b.regulatory_metric_id = m.id AND b.return_filing_version_id = _version_b
   WHERE a.id IS NOT NULL OR b.id IS NOT NULL;

  SELECT jsonb_build_object(
    'a', COALESCE((SELECT jsonb_agg(jsonb_build_object('rule_code', rule_code, 'severity', severity,
            'message', message, 'is_blocking', is_blocking) ORDER BY rule_code)
          FROM public.return_filing_validation_results WHERE return_filing_version_id = _version_a), '[]'::jsonb),
    'b', COALESCE((SELECT jsonb_agg(jsonb_build_object('rule_code', rule_code, 'severity', severity,
            'message', message, 'is_blocking', is_blocking) ORDER BY rule_code)
          FROM public.return_filing_validation_results WHERE return_filing_version_id = _version_b), '[]'::jsonb)
  ) INTO v_val;

  SELECT COALESCE(jsonb_agg(jsonb_build_object('request_kind', request_kind, 'message', message,
           'status', status, 'response_text', response_text, 'created_at', created_at,
           'responded_at', responded_at) ORDER BY created_at), '[]'::jsonb)
    INTO v_req
    FROM public.return_filing_requests
   WHERE return_filing_version_id IN (_version_a, _version_b);

  RETURN jsonb_build_object(
    'filing_reference', va.filing_reference,
    'a', jsonb_build_object('id', va.id, 'version_number', va.version_number, 'status', va.status,
           'submitted_at', va.submitted_at, 'accepted_at', va.accepted_at, 'rejected_at', va.rejected_at,
           'rejection_reason', va.rejection_reason, 'declaration_accepted_at', va.declaration_accepted_at,
           'is_immutable', va.is_immutable),
    'b', jsonb_build_object('id', vb.id, 'version_number', vb.version_number, 'status', vb.status,
           'submitted_at', vb.submitted_at, 'accepted_at', vb.accepted_at, 'rejected_at', vb.rejected_at,
           'rejection_reason', vb.rejection_reason, 'declaration_accepted_at', vb.declaration_accepted_at,
           'is_immutable', vb.is_immutable),
    'forms', v_forms,
    'metrics', COALESCE(v_metrics, '[]'::jsonb),
    'validation', v_val,
    'requests', v_req
  );
END $function$;
CREATE OR REPLACE FUNCTION public.regulatory_scope_allows(_user_id uuid, _module text, _action text, _regulator_id uuid, _sector_id uuid, _sub_sector_id uuid, _entity_id uuid, _owner_id uuid, _function_override uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  g jsonb; fn uuid; scope jsonb;
  e_sector uuid; e_sub uuid; e_reg uuid;
  role_ok boolean := false;
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;

  -- 1. canonical RBAC permission
  IF NOT public.has_permission(_user_id, _module, _action) THEN RETURN false; END IF;

  -- the narrowing layers are evaluated against the TARGET regulatory function
  fn := COALESCE(_function_override, public.regulatory_function_for_module(_module));

  -- 2. record scope derived server-side; fail closed on conflict
  IF _entity_id IS NOT NULL THEN
    scope := public.entity_regulatory_scope(_entity_id);
    IF scope IS NULL THEN RETURN false; END IF;
    e_sector := NULLIF(scope ->> 'sector_id','')::uuid;
    e_sub := NULLIF(scope ->> 'sub_sector_id','')::uuid;
    e_reg := NULLIF(scope ->> 'regulator_id','')::uuid;

    IF _sector_id IS NOT NULL AND e_sector IS NOT NULL AND _sector_id <> e_sector THEN RETURN false; END IF;
    IF _sub_sector_id IS NOT NULL AND e_sub IS NOT NULL AND _sub_sector_id <> e_sub THEN RETURN false; END IF;
    IF _regulator_id IS NOT NULL AND e_reg IS NOT NULL AND _regulator_id <> e_reg THEN RETURN false; END IF;

    _sector_id := COALESCE(e_sector, _sector_id);
    _sub_sector_id := COALESCE(e_sub, _sub_sector_id);
    _regulator_id := COALESCE(e_reg, _regulator_id);
  END IF;

  IF _sector_id IS NULL AND _sub_sector_id IS NOT NULL THEN
    SELECT ss.sector_id INTO _sector_id FROM public.sub_sectors ss WHERE ss.id = _sub_sector_id;
  END IF;
  IF _regulator_id IS NULL AND _sector_id IS NOT NULL THEN
    SELECT s.regulator_id INTO _regulator_id FROM public.sectors s WHERE s.id = _sector_id;
  END IF;

  -- 3. role grant scope (independent grants)
  g := public.user_scope_grants_for(_user_id, _module, _action);
  IF NOT COALESCE((g ->> 'qualified')::boolean, false) THEN RETURN false; END IF;

  role_ok :=
    COALESCE((g ->> 'all')::boolean, false)
    OR (_regulator_id IS NOT NULL AND (g -> 'regulators') @> to_jsonb(_regulator_id))
    OR (_sector_id IS NOT NULL AND (g -> 'sectors') @> to_jsonb(_sector_id))
    OR (_sub_sector_id IS NOT NULL AND (g -> 'sub_sectors') @> to_jsonb(_sub_sector_id))
    OR (_entity_id IS NOT NULL AND (g -> 'institutions') @> to_jsonb(_entity_id))
    OR (COALESCE((g ->> 'own')::boolean, false) AND _owner_id IS NOT NULL AND _owner_id = _user_id)
    OR (COALESCE((g ->> 'assigned')::boolean, false) AND _entity_id IS NOT NULL
        AND public.user_has_entity_assignment(_user_id, _entity_id, fn))
    OR (COALESCE((g ->> 'team')::boolean, false) AND _entity_id IS NOT NULL
        AND public.user_team_covers_entity(_user_id, _entity_id, fn));

  IF NOT role_ok THEN RETURN false; END IF;

  -- 4. portfolio narrowing (target-function aware)
  IF NOT public.staff_portfolio_allows(_user_id, _regulator_id, fn,
        _sector_id, _sub_sector_id, _entity_id) THEN
    RETURN false;
  END IF;

  -- 5. mandate narrowing for regulator + TARGET function
  IF NOT public.regulator_mandate_supports(_regulator_id, fn, _sector_id, _sub_sector_id) THEN
    RETURN false;
  END IF;

  RETURN true;
END;
$function$;
CREATE OR REPLACE FUNCTION public.sec_user_regulators(_user_id uuid)
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(array_agg(DISTINCT s.x), '{}'::uuid[]) FROM (
    SELECT p.regulator_id AS x FROM public.profiles p WHERE p.id = _user_id AND p.regulator_id IS NOT NULL
    UNION
    SELECT sp.regulator_id FROM public.staff_portfolios sp
     WHERE sp.user_id = _user_id AND sp.regulator_id IS NOT NULL
       AND lower(COALESCE(sp.status, '')) = 'active'
       AND sp.effective_from <= now()
       AND (sp.effective_to IS NULL OR sp.effective_to > now())
  ) s;
$function$;
CREATE OR REPLACE FUNCTION public.returns_snapshot_filing_currency(_filing_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE f record; v_res jsonb; v_at date;
BEGIN
  SELECT fi.id, fi.status, fi.reporting_currency, fi.entity_id, fi.return_definition_id,
         p.period_end, p.period_start
    INTO f
    FROM public.return_filings fi
    JOIN public.reporting_periods p ON p.id = fi.reporting_period_id
   WHERE fi.id = _filing_id;
  IF f.id IS NULL THEN RAISE EXCEPTION 'RETURN_FILING_NOT_FOUND' USING ERRCODE='P0002'; END IF;
  IF f.reporting_currency IS NOT NULL THEN
    RETURN jsonb_build_object('ok', true, 'already_snapshotted', true, 'currency', f.reporting_currency);
  END IF;
  v_at := f.period_end;
  v_res := public.entity_reporting_currency_resolve(f.entity_id, v_at, f.return_definition_id, NULL);
  UPDATE public.return_filings
     SET reporting_currency = v_res->>'currency',
         currency_source = v_res->>'source',
         entity_currency_profile_id = NULLIF(v_res->>'entity_currency_profile_id','')::uuid,
         currency_as_of = v_at,
         monetary_config_id = NULLIF(v_res->>'monetary_config_id','')::uuid,
         regulator_id = NULLIF(v_res->>'regulator_id','')::uuid,
         regulator_source = v_res->>'regulator_source',
         currency_snapshot_at = now()
   WHERE id = _filing_id;
  PERFORM public.create_audit_log('return_filing', _filing_id, 'CURRENCY_SNAPSHOT', v_res);
  RETURN v_res || jsonb_build_object('already_snapshotted', false);
END $function$;
CREATE OR REPLACE FUNCTION public.returns_rebase_filing_currency(_filing_id uuid, _reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); f record; v_res jsonb; v_old text;
BEGIN
  IF _reason IS NULL OR length(btrim(_reason)) < 10 THEN
    RAISE EXCEPTION 'RETURN_CURRENCY_REBASE_REASON_REQUIRED' USING ERRCODE='22023';
  END IF;
  SELECT fi.*, p.period_end INTO f
    FROM public.return_filings fi JOIN public.reporting_periods p ON p.id = fi.reporting_period_id
   WHERE fi.id = _filing_id FOR UPDATE OF fi;
  IF f.id IS NULL THEN RAISE EXCEPTION 'RETURN_FILING_NOT_FOUND' USING ERRCODE='P0002'; END IF;
  IF NOT (public.is_super_admin(v_uid)
          OR public.has_permission(v_uid,'returns_management','edit')
          OR public.has_permission(v_uid,'licensee_management','edit')) THEN
    RAISE EXCEPTION 'RETURN_CURRENCY_REBASE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF f.status <> 'DRAFT' THEN
    RAISE EXCEPTION 'RETURN_CURRENCY_REBASE_ONLY_DRAFT' USING ERRCODE='42501';
  END IF;
  v_old := f.reporting_currency;
  v_res := public.entity_reporting_currency_resolve(f.entity_id, f.period_end, f.return_definition_id, NULL);
  UPDATE public.return_filings
     SET reporting_currency = v_res->>'currency',
         currency_source = v_res->>'source',
         entity_currency_profile_id = NULLIF(v_res->>'entity_currency_profile_id','')::uuid,
         currency_as_of = f.period_end,
         monetary_config_id = NULLIF(v_res->>'monetary_config_id','')::uuid,
         regulator_id = NULLIF(v_res->>'regulator_id','')::uuid,
         regulator_source = v_res->>'regulator_source',
         currency_snapshot_at = now()
   WHERE id = _filing_id;
  PERFORM public.create_audit_log('return_filing', _filing_id, 'CURRENCY_REBASED',
    jsonb_build_object('from', v_old, 'to', v_res->>'currency', 'reason', btrim(_reason)));
  RETURN v_res || jsonb_build_object('previous_currency', v_old);
END $function$;
CREATE OR REPLACE FUNCTION public.returns_generate_periods(_obligation_id uuid, _through date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.returns_require('manage_config');
  RETURN public.returns_generate_periods_internal(_obligation_id, _through, NULL);
END $function$;
CREATE OR REPLACE FUNCTION public.returns_filing_detail(_filing_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE f record; v_result jsonb; v_current uuid;
BEGIN
  SELECT * INTO f FROM public.return_filings WHERE id = _filing_id;
  IF f.id IS NULL THEN RAISE EXCEPTION 'Filing not found'; END IF;
  IF NOT (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view'))
          OR public.entity_membership_capability(auth.uid(), f.entity_id, 'returns.view')) THEN
    RAISE EXCEPTION 'Not authorised to view this filing' USING ERRCODE='42501';
  END IF;

  SELECT ver.id INTO v_current
    FROM public.return_filing_versions ver
   WHERE ver.return_filing_id = f.id
   ORDER BY ver.version_number DESC LIMIT 1;

  SELECT jsonb_build_object(
    'filing', to_jsonb(f),
    'entity_name', (SELECT l.name FROM public.licensees l WHERE l.id = f.entity_id),
    'definition', (SELECT to_jsonb(d) FROM public.return_definitions d WHERE d.id = f.return_definition_id),
    'period', (SELECT to_jsonb(p) FROM public.reporting_periods p WHERE p.id = f.reporting_period_id),
    'versions', (SELECT COALESCE(jsonb_agg(to_jsonb(ver) ORDER BY ver.version_number DESC), '[]'::jsonb)
                   FROM public.return_filing_versions ver WHERE ver.return_filing_id = f.id),
    'forms', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                    'id', r.id, 'form_template_id', r.form_template_id,
                    'form_version_id', r.form_version_id, 'template_name', t.name,
                    'form_version', fv.version, 'is_required', r.is_required,
                    'sequence', r.sequence, 'tab_name', r.tab_name,
                    'form_response_id', r.form_response_id,
                    'completion_status', r.completion_status,
                    'return_filing_version_id', r.return_filing_version_id) ORDER BY r.sequence), '[]'::jsonb)
                 FROM public.return_filing_form_requirements r
                 LEFT JOIN public.form_templates t ON t.id = r.form_template_id
                 LEFT JOIN public.form_versions fv ON fv.id = r.form_version_id
                WHERE r.return_filing_version_id = v_current),
    -- Every version's forms, so earlier submitted answers stay readable after a correction.
    'version_forms', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                    'id', r.id, 'form_template_id', r.form_template_id,
                    'form_version_id', r.form_version_id, 'template_name', t.name,
                    'form_version', fv.version, 'is_required', r.is_required,
                    'sequence', r.sequence, 'tab_name', r.tab_name,
                    'form_response_id', r.form_response_id,
                    'completion_status', r.completion_status,
                    'return_filing_version_id', r.return_filing_version_id) ORDER BY r.sequence), '[]'::jsonb)
                 FROM public.return_filing_form_requirements r
                 LEFT JOIN public.form_templates t ON t.id = r.form_template_id
                 LEFT JOIN public.form_versions fv ON fv.id = r.form_version_id
                WHERE r.return_filing_version_id IN (SELECT ver.id FROM public.return_filing_versions ver
                                                      WHERE ver.return_filing_id = f.id)),
    'metrics', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                    'code', m.code, 'name', m.name, 'unit', m.unit,
                    'value_numeric', mv.value_numeric, 'value_text', mv.value_text,
                    'availability', mv.availability, 'availability_reason', mv.availability_reason,
                    'source_kind', mv.source_kind,
                    'calculation_inputs', mv.calculation_inputs) ORDER BY m.code), '[]'::jsonb)
                  FROM public.return_metric_values mv
                  JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
                 WHERE mv.return_filing_version_id = v_current),
    'findings', (SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.severity, r.detected_at), '[]'::jsonb)
                   FROM public.return_filing_validation_results r WHERE r.return_filing_id = f.id),
    'requests', (SELECT COALESCE(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC), '[]'::jsonb)
                   FROM public.return_filing_requests q WHERE q.return_filing_id = f.id)
  ) INTO v_result;
  RETURN v_result;
END $function$;
CREATE OR REPLACE FUNCTION public.sec_secure_document_readable(_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); top text; owner uuid; fu record; dv record; fs record;
BEGIN
  IF uid IS NULL OR _name IS NULL THEN RETURN false; END IF;
  IF public.dms_storage_path_disposed(_name) THEN RETURN false; END IF;  -- disposed: closed to everyone
  -- File check: a held-back file is closed to everyone; a file still waiting for its check (or whose
  -- check failed) can be read only by the person who uploaded it.
  SELECT f.scan_status, f.is_quarantined, f.uploaded_by INTO fs
    FROM public.file_uploads f WHERE f.file_path = _name ORDER BY f.created_at DESC LIMIT 1;
  IF FOUND THEN
    IF fs.is_quarantined OR fs.scan_status IN ('suspicious','infected','quarantined') THEN RETURN false; END IF;
    IF fs.scan_status NOT IN ('clean','legacy_unverified') AND fs.uploaded_by IS DISTINCT FROM uid THEN RETURN false; END IF;
  END IF;
  -- A registered document: released by its check, visible to the caller, and download right or owner.
  IF split_part(_name, '/', 2) = 'dms-ingest' THEN
    SELECT v.id, v.group_id, g.owner_id INTO dv
      FROM public.document_versions v JOIN public.document_groups g ON g.id = v.group_id
     WHERE v.storage_path = _name LIMIT 1;
    IF FOUND THEN
      RETURN public.dms_version_scan_clean(dv.id) AND public.dms_can_view_document(dv.group_id)
         AND (public.is_super_admin(uid) OR dv.owner_id = uid
              OR public.has_permission(uid, 'document_management', 'download'));
    END IF;
  END IF;
  top := split_part(_name, '/', 1);
  IF public.is_super_admin(uid) THEN RETURN true; END IF;
  IF top = uid::text THEN RETURN true; END IF;                 -- uploader
  IF public.is_internal_staff(uid) THEN                        -- staff by module authority
    IF public.has_permission(uid,'licensee_management','view_all_entities')
        OR public.has_permission(uid,'audit_management','view')
        OR public.has_permission(uid,'application_management','view')
        OR public.has_permission(uid,'complaint_management','view')
        OR public.has_permission(uid,'returns_management','view') THEN
      RETURN true;
    END IF;
    -- Institution's answer to an examination information request: readable by staff who may read that examination.
    IF split_part(_name, '/', 3) = 'examination_data_request'
       AND split_part(_name, '/', 4) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
      RETURN EXISTS (
        SELECT 1 FROM public.examination_data_requests r
        JOIN public.examinations e ON e.id = r.examination_id
        WHERE r.id = split_part(_name, '/', 4)::uuid
          AND public.can_read_examination_in_domain(uid, e.entity_id, e.domain_code));
    END IF;
    RETURN false;
  END IF;
  IF top = 'registrations' THEN RETURN false; END IF;          -- registrants: separate owner policy
  -- External: metadata authority first.
  SELECT entity_type, entity_id INTO fu FROM public.file_uploads WHERE file_path = _name LIMIT 1;
  IF FOUND AND fu.entity_type = 'application' AND fu.entity_id ~ '^[0-9a-f-]{36}$' THEN
    RETURN public.external_can_access_application(uid, fu.entity_id::uuid, 'can_view');
  END IF;
  -- External: same organisation as the uploader (canonical entity membership).
  IF top !~ '^[0-9a-f-]{36}$' THEN RETURN false; END IF;
  owner := top::uuid;
  RETURN EXISTS (SELECT 1 FROM public.external_user_entity_ids(uid) a
                 JOIN public.external_user_entity_ids(owner) b ON a = b);
END $function$;
CREATE OR REPLACE FUNCTION public.second_factor_request_gate()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_path text;
BEGIN
  -- Observable marker that the gate ran for this request.
  PERFORM set_config('response.headers', '[{"X-Second-Factor-Gate": "on"}]', true);
  IF auth.uid() IS NULL THEN
    RETURN;  -- signed-out visitor or trusted backend credential
  END IF;
  IF public.auth_session_locked() THEN
    RAISE EXCEPTION 'ACCOUNT_LOCKED'
      USING ERRCODE = '42501', HINT = 'Sign-in for this account is temporarily locked.';
  END IF;
  IF public.second_factor_satisfied() THEN
    RETURN;
  END IF;
  v_path := COALESCE(current_setting('request.path', true), '');
  IF v_path IN ('/rpc/second_factor_satisfied', '/rpc/second_factor_revoke_current') THEN
    RETURN;
  END IF;
  RAISE EXCEPTION 'SECOND_FACTOR_REQUIRED'
    USING ERRCODE = '42501', HINT = 'Complete the sign-in code check for this session.';
END;
$function$;
CREATE OR REPLACE FUNCTION public.returns_filing_queue(_status text DEFAULT NULL::text, _entity_id uuid DEFAULT NULL::uuid, _limit integer DEFAULT 200)
 RETURNS TABLE(filing_id uuid, filing_reference text, entity_id uuid, entity_name text, definition_code text, definition_name text, frequency text, period_label text, period_end date, due_date date, status text, current_version_number integer, current_version_id uuid, submitted_at timestamp with time zone, is_overdue boolean, days_late integer, blocking_errors bigint, open_requests bigint)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT f.id, f.filing_reference, f.entity_id, l.name, d.code, d.name, o.frequency,
         p.period_label, p.period_end, p.due_date, f.status, f.current_version_number,
         (SELECT v.id FROM public.return_filing_versions v
           WHERE v.return_filing_id = f.id ORDER BY v.version_number DESC LIMIT 1),
         f.submitted_at,
         (f.status NOT IN ('ACCEPTED','WITHDRAWN') AND f.accepted_version_id IS NULL AND p.due_date < CURRENT_DATE),
         GREATEST(0, (COALESCE(f.submitted_at::date, CURRENT_DATE) - p.due_date)),
         (SELECT count(*) FROM public.return_filing_validation_results r
           WHERE r.return_filing_id = f.id AND r.is_blocking),
         (SELECT count(*) FROM public.return_filing_requests rq
           WHERE rq.return_filing_id = f.id AND rq.status = 'OPEN')
    FROM public.return_filings f
    JOIN public.reporting_periods p ON p.id = f.reporting_period_id
    JOIN public.entity_reporting_obligations o ON o.id = f.entity_reporting_obligation_id
    JOIN public.return_definitions d ON d.id = f.return_definition_id
    LEFT JOIN public.licensees l ON l.id = f.entity_id
   WHERE (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view'))
          OR public.entity_membership_capability(auth.uid(), f.entity_id, 'returns.view'))
     AND (_status IS NULL OR f.status = _status)
     AND (_entity_id IS NULL OR f.entity_id = _entity_id)
   ORDER BY p.due_date DESC
   LIMIT LEAST(COALESCE(_limit, 200), 500);
$function$;
CREATE OR REPLACE FUNCTION public.returns_metric_series(_entity_id uuid, _metric_codes text[] DEFAULT NULL::text[], _limit integer DEFAULT 24)
 RETURNS TABLE(metric_code text, metric_name text, unit text, period_label text, period_end date, value_numeric numeric, availability text, source_kind text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  -- One value per metric and period: the filing's accepted version, otherwise its latest
  -- submitted (or under review) version.
  WITH pick AS (
    SELECT COALESCE(f.accepted_version_id,
             (SELECT v.id FROM public.return_filing_versions v
               WHERE v.return_filing_id = f.id AND v.status IN ('SUBMITTED','UNDER_REVIEW')
               ORDER BY v.version_number DESC LIMIT 1)) AS version_id
      FROM public.return_filings f
     WHERE f.entity_id = _entity_id
  )
  SELECT m.code, m.name, m.unit, p.period_label, p.period_end,
         mv.value_numeric, mv.availability, mv.source_kind
    FROM public.return_metric_values mv
    JOIN pick ON pick.version_id = mv.return_filing_version_id
    JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
    JOIN public.reporting_periods p ON p.id = mv.reporting_period_id
   WHERE mv.entity_id = _entity_id
     AND (_metric_codes IS NULL OR m.code = ANY(_metric_codes))
     AND (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view'))
          OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view'))
   ORDER BY m.code, p.period_end DESC
   LIMIT GREATEST(COALESCE(_limit, 24), 1) * 40;
$function$;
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
CREATE OR REPLACE FUNCTION public.sec_get_user_context()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  is_bypass boolean;
  result jsonb;
BEGIN
  IF uid IS NULL THEN
    RETURN jsonb_build_object('authenticated', false);
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.sec_user_roles ur
    JOIN public.sec_roles r ON r.id = ur.role_id
    WHERE ur.user_id = uid AND ur.status = 'active' AND r.is_break_glass
  ) INTO is_bypass;

  SELECT jsonb_build_object(
    'authenticated', true,
    'user_id', uid,
    'is_bypass', is_bypass,
    'roles', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', r.id, 'key', r.key, 'name', r.name,
        'role_type', r.role_type, 'dashboard_tier', r.dashboard_tier)
        ORDER BY r.name)
      FROM public.sec_user_roles ur
      JOIN public.sec_roles r ON r.id = ur.role_id AND r.status = 'active'
      WHERE ur.user_id = uid AND ur.status = 'active'
    ), '[]'::jsonb),
    'permissions', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('module', up.module_key, 'action', up.action_key))
      FROM public.sec_user_permissions(uid) up
    ), '[]'::jsonb),
    'memberships', public.sec_user_memberships(uid),
    'scopes', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'module', m.key,
        'scope', st.key,
        'values', COALESCE((
          SELECT jsonb_agg(jsonb_build_object('kind', v.value_kind, 'id', v.value_id))
          FROM public.sec_role_scope_values v WHERE v.role_scope_id = rs.id
        ), '[]'::jsonb)))
      FROM public.sec_user_roles ur
      JOIN public.sec_role_scopes rs ON rs.role_id = ur.role_id
      JOIN public.sec_modules m ON m.id = rs.module_id
      JOIN public.sec_scope_types st ON st.id = rs.scope_type_id
      WHERE ur.user_id = uid AND ur.status = 'active'
    ), '[]'::jsonb),
    'routes', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'key', rt.key, 'path', rt.path_pattern, 'match_type', rt.match_type,
        'audience', rt.audience, 'is_protected', rt.is_protected,
        'module', m.key, 'action', p.key, 'priority', rt.priority)
        ORDER BY rt.priority)
      FROM public.sec_routes rt
      LEFT JOIN public.sec_permissions p ON p.id = rt.required_permission_id
      LEFT JOIN public.sec_modules m ON m.id = p.module_id
      WHERE rt.is_active
    ), '[]'::jsonb),
    'navigation', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'key', n.key, 'parent_key', pn.key, 'label', n.label,
        'item_type', n.item_type,
        'href', COALESCE(n.href_override, rt.path_pattern),
        'icon', n.icon_key, 'sort_order', n.sort_order,
        'audience', n.audience, 'admin_only', n.admin_only,
        'module', m.key, 'action', p.key,
        'show_in_sidebar', n.show_in_sidebar,
        'show_in_search', n.show_in_search,
        'keywords', COALESCE(to_jsonb(n.keywords), '[]'::jsonb),
        'allowed', (
          n.required_permission_id IS NULL
          OR is_bypass
          OR public.sec_has_permission(uid, m.key, p.key)
        ))
        ORDER BY n.sort_order)
      FROM public.sec_navigation_items n
      LEFT JOIN public.sec_navigation_items pn ON pn.id = n.parent_id
      LEFT JOIN public.sec_routes rt ON rt.id = n.route_id
      LEFT JOIN public.sec_permissions p ON p.id = n.required_permission_id
      LEFT JOIN public.sec_modules m ON m.id = p.module_id
      WHERE n.is_active AND (n.show_in_sidebar OR n.show_in_search)
    ), '[]'::jsonb)
  ) INTO result;

  RETURN result;
END;
$function$;
CREATE OR REPLACE FUNCTION public.returns_new_return_options(_entity_id uuid)
 RETURNS TABLE(sector_id uuid, sector_name text, reporting_year integer, definition_id uuid, definition_code text, definition_name text, frequency text, obligation_id uuid, period_id uuid, period_label text, period_start date, period_end date, due_date date, period_status text, filing_id uuid, filing_reference text, filing_status text, current_version_id uuid, is_overdue boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH allowed AS (
    SELECT (public.is_super_admin(auth.uid())
            OR (public.sec_is_internal_user(auth.uid())
                AND NOT public.has_external_role(auth.uid())
                AND public.has_permission(auth.uid(),'returns_management','view'))
            OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view')) AS ok
  ),
  eligible AS (
    -- Canonical licence entitlement resolver: only sectors of licences that
    -- currently permit new regulated activity, resolved through the alias map.
    SELECT DISTINCT
      e.sector_id,
      public.sector_effective_id(e.sector_id) AS effective_sector_id,
      e.sub_sector_id
    FROM public.entity_license_entitlements(_entity_id) e
    WHERE e.is_eligible_for_new_activity
      AND e.sector_id IS NOT NULL
  ),
  obligations AS (
    SELECT o.id AS obligation_id,
           o.return_definition_id,
           o.frequency,
           r.sector_id AS rule_sector_id,
           r.sub_sector_id AS rule_sub_sector_id
      FROM public.entity_reporting_obligations o
      LEFT JOIN public.reporting_obligation_rules r ON r.id = o.source_rule_id
     WHERE o.entity_id = _entity_id
       AND o.status = 'ACTIVE'
  ),
  scoped AS (
    -- Obligations carrying a sector rule must match an eligible licensed sector.
    SELECT ob.obligation_id, ob.return_definition_id, ob.frequency,
           el.sector_id, ob.rule_sub_sector_id AS sub_sector_id
      FROM obligations ob
      JOIN eligible el
        ON public.sector_effective_id(ob.rule_sector_id) = el.effective_sector_id
     WHERE ob.rule_sector_id IS NOT NULL
    UNION ALL
    -- Legacy obligations without a sector rule are attributed to the entity's
    -- eligible licensed sector(s) so nothing currently filable disappears.
    SELECT ob.obligation_id, ob.return_definition_id, ob.frequency,
           el.sector_id, NULL::uuid
      FROM obligations ob
      CROSS JOIN eligible el
     WHERE ob.rule_sector_id IS NULL
  )
  SELECT s.sector_id,
         sec.name,
         EXTRACT(YEAR FROM p.period_end)::int,
         d.id, d.code, d.name,
         COALESCE(s.frequency, d.frequency),
         s.obligation_id,
         p.id, p.period_label, p.period_start, p.period_end, p.due_date, p.status,
         f.id, f.filing_reference, f.status,
         (SELECT v.id FROM public.return_filing_versions v
           WHERE v.return_filing_id = f.id ORDER BY v.version_number DESC LIMIT 1),
         (p.due_date < CURRENT_DATE
          AND COALESCE(f.status,'DRAFT') NOT IN ('ACCEPTED','SUBMITTED','UNDER_REVIEW')
          AND f.accepted_version_id IS NULL)
    FROM scoped s
    JOIN public.return_definitions d ON d.id = s.return_definition_id
    JOIN public.reporting_periods p ON p.entity_reporting_obligation_id = s.obligation_id
    LEFT JOIN public.sectors sec ON sec.id = s.sector_id
    LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
   WHERE (SELECT ok FROM allowed)
     AND COALESCE(p.status,'OPEN') <> 'WAIVED'
     AND public.returns_entitlement_ok(auth.uid(), _entity_id, s.sector_id, s.sub_sector_id)
   ORDER BY 3 DESC, d.name, p.period_start;
$function$;
CREATE OR REPLACE FUNCTION public.start_return_workflow(_return_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_workflow_id uuid;
  v_first_step uuid;
  v_instance_id uuid;
  v_existing_instance uuid;
  v_existing_step uuid;
  v_existing_status text;
  v_ret record;
BEGIN
  SELECT id, workflow_id, current_step_id, workflow_status
    INTO v_ret
    FROM public.returns_filed
   WHERE id = _return_id
   FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Return not found','code','NOT_FOUND','http',404);
  END IF;

  SELECT id, current_step_id, status
    INTO v_existing_instance, v_existing_step, v_existing_status
    FROM public.workflow_instances
   WHERE entity_id = _return_id
     AND entity_type = 'return'
     AND status IN ('active','paused')
   ORDER BY created_at DESC
   LIMIT 1;

  IF v_existing_instance IS NOT NULL THEN
    SELECT workflow_id INTO v_workflow_id FROM public.workflow_instances WHERE id = v_existing_instance;
    UPDATE public.returns_filed
       SET current_step_id = COALESCE(v_existing_step, current_step_id),
           workflow_id = COALESCE(v_workflow_id, workflow_id),
           updated_at = now()
     WHERE id = _return_id;

    RETURN jsonb_build_object(
      'success', true,
      'reused', true,
      'instance_id', v_existing_instance,
      'workflow_id', v_workflow_id,
      'step_id', v_existing_step,
      'http', 200
    );
  END IF;

  -- Prefer the cached workflow_id on the row, but fall back to the dynamic
  -- routing resolver so returns whose workflow_id was never persisted still
  -- start correctly.
  v_workflow_id := v_ret.workflow_id;
  IF v_workflow_id IS NULL THEN
    v_workflow_id := public.resolve_return_workflow(_return_id);
  END IF;

  IF v_workflow_id IS NULL THEN
    RETURN jsonb_build_object('success', true, 'no_workflow', true, 'http', 200);
  END IF;

  SELECT id INTO v_first_step
    FROM public.approval_steps
   WHERE workflow_id = v_workflow_id
   ORDER BY step_order ASC
   LIMIT 1;

  IF v_first_step IS NULL THEN
    RETURN jsonb_build_object('error','Workflow has no steps','code','NO_STEPS','http',422);
  END IF;

  INSERT INTO public.workflow_instances (workflow_id, entity_type, entity_id, current_step_id, status, started_at)
  VALUES (v_workflow_id, 'return', _return_id, v_first_step, 'active', now())
  RETURNING id INTO v_instance_id;

  UPDATE public.returns_filed
     SET current_step_id = v_first_step,
         workflow_id = v_workflow_id,
         updated_at = now()
   WHERE id = _return_id;

  INSERT INTO public.return_audit_log
    (return_id, action, previous_status, new_status, comments, performed_by,
     previous_step_id, new_step_id, actor_role, metadata, event_key, source)
  VALUES
    (_return_id, 'workflow_started', v_ret.workflow_status::text, v_ret.workflow_status::text,
     'Workflow started', NULL, v_ret.current_step_id, v_first_step, NULL,
     jsonb_build_object('workflow_id', v_workflow_id, 'instance_id', v_instance_id),
     'return.workflow_started', 'rpc:start_return_workflow'),
    (_return_id, 'workflow_step_assigned', v_ret.workflow_status::text, v_ret.workflow_status::text,
     'Initial workflow step assigned', NULL, v_ret.current_step_id, v_first_step, NULL,
     jsonb_build_object('workflow_id', v_workflow_id, 'instance_id', v_instance_id, 'step_id', v_first_step),
     'return.workflow_step_assigned', 'rpc:start_return_workflow');

  RETURN jsonb_build_object(
    'success', true,
    'reused', false,
    'instance_id', v_instance_id,
    'workflow_id', v_workflow_id,
    'step_id', v_first_step,
    'http', 200
  );
END;
$function$;
CREATE OR REPLACE FUNCTION public.supervisory_intervention_execution_capabilities(_intervention_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid();
        _iv public.supervisory_intervention;
        _c jsonb; _kind text; _allowed text[];
        _activity_id uuid; _activity_kind text; _activity_route text;
        _can boolean := false; _block text;
        _status text;
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO _iv FROM public.supervisory_intervention WHERE id = _intervention_id;
  IF _iv.id IS NULL THEN
    RAISE EXCEPTION 'not_found: intervention' USING ERRCODE = '22023';
  END IF;
  IF _iv.licensee_id IS NOT NULL THEN
    PERFORM public.supervisory_entity_scope_check(_uid, _iv.licensee_id);
  END IF;

  _c := public.supervisory_intervention_execution_contract(_iv.intervention_type);
  _kind := _c->>'execution_kind';
  SELECT array_agg(x) INTO _allowed
    FROM jsonb_array_elements_text(_c->'allowed_engagement_types') AS t(x);
  _allowed := coalesce(_allowed, ARRAY[]::text[]);
  _status := upper(coalesce(_iv.status, ''));

  IF _iv.examination_id IS NOT NULL THEN
    _activity_id := _iv.examination_id; _activity_kind := 'EXAMINATION';
    _activity_route := '/supervision/examinations/' || _iv.examination_id::text;
  ELSIF _iv.investigation_id IS NOT NULL THEN
    _activity_id := _iv.investigation_id; _activity_kind := 'INVESTIGATION';
  ELSIF _iv.thematic_review_id IS NOT NULL THEN
    _activity_id := _iv.thematic_review_id; _activity_kind := 'THEMATIC_REVIEW';
  END IF;

  IF _kind <> 'EXAMINATION' THEN
    _block := CASE _kind
      WHEN 'LIGHTWEIGHT' THEN 'This intervention is a lightweight supervisory action, not a formal examination. Complete or decide it, request information, or escalate it to a formal offsite review or examination.'
      WHEN 'INVESTIGATION' THEN 'This intervention is executed as an investigation, not an examination.'
      WHEN 'REFERRAL' THEN 'This intervention is a referral and has no examination execution.'
      ELSE 'This intervention type has no recognised execution object.'
    END;
  ELSIF _activity_id IS NOT NULL THEN
    _block := 'A supervisory activity has already been opened for this intervention.';
  ELSIF _status NOT IN ('ENDORSED','ACTIVE') THEN
    _block := 'The intervention must be endorsed before an examination is opened (current ' || _status || ').';
  ELSE
    _can := true;
  END IF;

  RETURN jsonb_build_object(
    'intervention_id', _iv.id,
    'intervention_type', _iv.intervention_type,
    'status', _iv.status,
    'domain_code', _iv.domain_code,
    'execution_kind', _kind,
    'can_open_examination', _can,
    'allowed_engagement_types', to_jsonb(_allowed),
    'default_engagement_type', _c->>'default_engagement_type',
    'requires_explicit_engagement', (_c->>'requires_explicit_engagement')::boolean,
    'block_reason', _block,
    'existing_activity_id', _activity_id,
    'existing_activity_kind', _activity_kind,
    'existing_activity_route', _activity_route,
    'engagement_vocabulary', public.supervisory_engagement_types()
  );
END;
$function$;
CREATE OR REPLACE FUNCTION public.supervisory_finding_owner_eligible(_officer uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _officer IS NOT NULL
     AND public.is_internal_staff(_officer)
     AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _officer AND p.status = 'active')
     AND public.has_any_permission(_officer, ARRAY['supervisory_spine.approve','prudential_supervision.initiate_supervisory_action'])
     AND public.supervisory_entity_scope_permits(_officer, _entity_id);
$function$;
CREATE OR REPLACE FUNCTION public.supervisory_finding_entity_scope_allows(_uid uuid, _entity_id uuid, _domain_code text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT upper(coalesce(_domain_code, 'PRUDENTIAL')) IN ('AML_CFT','AML','MARKET_CONDUCT','CONDUCT')
      OR public.is_super_admin(_uid)
      OR NOT public.is_internal_staff(_uid)
      OR public.can_read_examination(_uid, _entity_id);
$function$;
CREATE OR REPLACE FUNCTION public.staff_portfolio_end(_portfolio_id uuid, _effective_to timestamp with time zone DEFAULT now())
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_actor uuid := auth.uid(); v_old jsonb;
BEGIN
  PERFORM public.regulatory_structure_assert_admin(v_actor);
  SELECT to_jsonb(s) INTO v_old FROM public.staff_portfolios s WHERE s.id = _portfolio_id;
  IF v_old IS NULL THEN RAISE EXCEPTION 'NOT_FOUND: responsibility does not exist'; END IF;
  UPDATE public.staff_portfolios
     SET status = 'inactive', effective_to = coalesce(_effective_to, now()), updated_at = now()
   WHERE id = _portfolio_id;
  PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio',_portfolio_id,v_old,
    to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = _portfolio_id)));
  RETURN jsonb_build_object('id', _portfolio_id);
END; $function$;
CREATE OR REPLACE FUNCTION public.staff_portfolio_scope_remove(_scope_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_actor uuid := auth.uid(); v_old jsonb;
BEGIN
  PERFORM public.regulatory_structure_assert_admin(v_actor);
  SELECT to_jsonb(s) INTO v_old FROM public.staff_portfolio_scopes s WHERE s.id = _scope_id;
  IF v_old IS NULL THEN RAISE EXCEPTION 'NOT_FOUND: coverage does not exist'; END IF;
  DELETE FROM public.staff_portfolio_scopes WHERE id = _scope_id;
  PERFORM public.regulatory_structure_audit('DELETE','staff_portfolio_scope',_scope_id,v_old,NULL);
  RETURN jsonb_build_object('id', _scope_id);
END; $function$;
CREATE OR REPLACE FUNCTION public.staff_portfolio_scope_add(_portfolio_id uuid, _scope_kind text, _sector_id uuid DEFAULT NULL::uuid, _sub_sector_id uuid DEFAULT NULL::uuid, _entity_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_actor uuid := auth.uid(); v_id uuid;
BEGIN
  PERFORM public.regulatory_structure_assert_admin(v_actor);
  IF NOT EXISTS (SELECT 1 FROM public.staff_portfolios WHERE id = _portfolio_id AND status = 'active') THEN
    RAISE EXCEPTION 'BAD_INPUT: the responsibility does not exist or is no longer active';
  END IF;
  IF _scope_kind = 'sector' THEN
    IF _sector_id IS NULL THEN RAISE EXCEPTION 'BAD_INPUT: a sector must be selected'; END IF;
    _sub_sector_id := NULL; _entity_id := NULL;
    IF NOT EXISTS (SELECT 1 FROM public.sectors WHERE id = _sector_id) THEN
      RAISE EXCEPTION 'BAD_INPUT: unknown sector';
    END IF;
  ELSIF _scope_kind = 'sub_sector' THEN
    IF _sub_sector_id IS NULL THEN RAISE EXCEPTION 'BAD_INPUT: a sub-sector must be selected'; END IF;
    _entity_id := NULL;
    SELECT ss.sector_id INTO _sector_id FROM public.sub_sectors ss WHERE ss.id = _sub_sector_id;
    IF _sector_id IS NULL THEN RAISE EXCEPTION 'BAD_INPUT: unknown sub-sector'; END IF;
  ELSIF _scope_kind = 'entity' THEN
    IF _entity_id IS NULL THEN RAISE EXCEPTION 'BAD_INPUT: an entity must be selected'; END IF;
    IF NOT EXISTS (SELECT 1 FROM public.licensees WHERE id = _entity_id) THEN
      RAISE EXCEPTION 'BAD_INPUT: unknown entity';
    END IF;
    -- An entity scope names only the entity (the scope validator forbids sector/sub-sector).
    _sector_id := NULL; _sub_sector_id := NULL;
  ELSE
    RAISE EXCEPTION 'BAD_INPUT: unknown scope kind %', _scope_kind;
  END IF;

  IF EXISTS (SELECT 1 FROM public.staff_portfolio_scopes
              WHERE portfolio_id = _portfolio_id AND scope_kind = _scope_kind
                AND coalesce(sector_id,'00000000-0000-0000-0000-000000000000'::uuid)
                    = coalesce(_sector_id,'00000000-0000-0000-0000-000000000000'::uuid)
                AND coalesce(sub_sector_id,'00000000-0000-0000-0000-000000000000'::uuid)
                    = coalesce(_sub_sector_id,'00000000-0000-0000-0000-000000000000'::uuid)
                AND coalesce(entity_id,'00000000-0000-0000-0000-000000000000'::uuid)
                    = coalesce(_entity_id,'00000000-0000-0000-0000-000000000000'::uuid)) THEN
    RAISE EXCEPTION 'BAD_INPUT: this coverage is already recorded';
  END IF;

  INSERT INTO public.staff_portfolio_scopes (portfolio_id, scope_kind, sector_id, sub_sector_id,
                                             entity_id, created_by)
  VALUES (_portfolio_id, _scope_kind, _sector_id, _sub_sector_id, _entity_id, v_actor)
  RETURNING id INTO v_id;
  PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio_scope',v_id,NULL,
    to_jsonb((SELECT s FROM public.staff_portfolio_scopes s WHERE s.id = v_id)));
  RETURN jsonb_build_object('id', v_id);
END; $function$;
CREATE OR REPLACE FUNCTION public.snapshot_return_revision(_return_id uuid, _reason text, _previous_status text DEFAULT NULL::text, _new_status text DEFAULT NULL::text, _actor_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_snapshot JSONB;
  v_versions JSONB;
  v_next INT;
  v_id UUID;
  v_actor UUID;
BEGIN
  IF _reason NOT IN ('submitted','edit_requested','resubmitted','admin_edit') THEN
    RAISE EXCEPTION 'invalid snapshot_reason: %', _reason;
  END IF;

  v_actor := COALESCE(_actor_id, auth.uid());

  -- Aggregate current form data grouped by form_id
  SELECT
    COALESCE(jsonb_object_agg(form_id, data), '{}'::jsonb),
    COALESCE(jsonb_object_agg(form_id, ver), '{}'::jsonb)
  INTO v_snapshot, v_versions
  FROM (
    SELECT
      form_id::text AS form_id,
      jsonb_object_agg(field_name, to_jsonb(field_value)) AS data,
      COALESCE(MAX(form_version_id::text), NULL) AS ver
    FROM public.return_form_data
    WHERE return_id = _return_id
    GROUP BY form_id
  ) grouped;

  SELECT COALESCE(MAX(revision_number), 0) + 1
  INTO v_next
  FROM public.return_data_revisions
  WHERE return_id = _return_id;

  INSERT INTO public.return_data_revisions
    (return_id, revision_number, snapshot_reason, previous_status, new_status, snapshot, form_version_ids, created_by)
  VALUES
    (_return_id, v_next, _reason, _previous_status, _new_status, COALESCE(v_snapshot,'{}'::jsonb), COALESCE(v_versions,'{}'::jsonb), v_actor)
  RETURNING id INTO v_id;

  -- Best-effort audit entry
  BEGIN
    INSERT INTO public.return_audit_log (return_id, action, previous_status, new_status, performed_by, event_key, source, metadata)
    VALUES (
      _return_id,
      'revision_snapshot_created',
      _previous_status,
      _new_status,
      v_actor,
      'return.revision.snapshot',
      'rpc:snapshot_return_revision',
      jsonb_build_object('revision_id', v_id, 'revision_number', v_next, 'reason', _reason)
    );
  EXCEPTION WHEN OTHERS THEN NULL;
  END;

  RETURN v_id;
END;
$function$;
CREATE OR REPLACE FUNCTION public.staff_portfolio_upsert(_user_id uuid, _regulator_id uuid, _regulatory_function_id uuid, _team_id uuid DEFAULT NULL::uuid, _effective_from timestamp with time zone DEFAULT now(), _effective_to timestamp with time zone DEFAULT NULL::timestamp with time zone, _status text DEFAULT 'active'::text, _notes text DEFAULT NULL::text, _id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_actor uuid := auth.uid(); v_id uuid; v_old jsonb;
BEGIN
  PERFORM public.regulatory_structure_assert_admin(v_actor);
  PERFORM public.regulatory_structure_assert_staff(_user_id);
  IF _status NOT IN ('active','inactive','requires_admin_review') THEN
    RAISE EXCEPTION 'BAD_INPUT: unknown status %', _status;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.regulators WHERE id = _regulator_id) THEN
    RAISE EXCEPTION 'BAD_INPUT: unknown regulator';
  END IF;
  IF _regulatory_function_id IS NULL OR NOT EXISTS (
       SELECT 1 FROM public.regulatory_functions
        WHERE id = _regulatory_function_id AND status = 'active') THEN
    RAISE EXCEPTION 'BAD_INPUT: an active regulatory function must be selected';
  END IF;
  IF _team_id IS NOT NULL THEN
    IF NOT EXISTS (SELECT 1 FROM public.regulatory_teams
                    WHERE id = _team_id AND regulator_id = _regulator_id AND status = 'active') THEN
      RAISE EXCEPTION 'BAD_INPUT: the team does not belong to this regulator or is inactive';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.regulatory_team_members
                    WHERE team_id = _team_id AND user_id = _user_id AND status = 'active') THEN
      RAISE EXCEPTION 'BAD_INPUT: the person must be an active member of the selected team';
    END IF;
  END IF;
  IF _effective_to IS NOT NULL AND _effective_to < _effective_from THEN
    RAISE EXCEPTION 'BAD_INPUT: the end date cannot precede the start date';
  END IF;

  IF _id IS NULL THEN
    IF EXISTS (SELECT 1 FROM public.staff_portfolios
                WHERE user_id = _user_id AND regulator_id = _regulator_id
                  AND regulatory_function_id = _regulatory_function_id AND status = 'active') THEN
      RAISE EXCEPTION 'BAD_INPUT: this person already holds an active responsibility for that function';
    END IF;
    INSERT INTO public.staff_portfolios (user_id, regulator_id, regulatory_function_id, team_id,
                                         effective_from, effective_to, status, notes, created_by)
    VALUES (_user_id, _regulator_id, _regulatory_function_id, _team_id,
            _effective_from, _effective_to, _status, _notes, v_actor)
    RETURNING id INTO v_id;
    PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio',v_id,NULL,
      to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = v_id)));
  ELSE
    SELECT to_jsonb(s) INTO v_old FROM public.staff_portfolios s WHERE s.id = _id;
    IF v_old IS NULL THEN RAISE EXCEPTION 'NOT_FOUND: responsibility does not exist'; END IF;
    UPDATE public.staff_portfolios
       SET user_id = _user_id, regulator_id = _regulator_id,
           regulatory_function_id = _regulatory_function_id, team_id = _team_id,
           effective_from = _effective_from, effective_to = _effective_to,
           status = _status, notes = _notes, updated_at = now()
     WHERE id = _id;
    v_id := _id;
    PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio',v_id,v_old,
      to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = v_id)));
  END IF;

  RETURN jsonb_build_object('id', v_id);
END; $function$;
CREATE OR REPLACE FUNCTION public.supervisory_ai_reports_index(_modules text[] DEFAULT NULL::text[], _analysis_types text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _from timestamp with time zone DEFAULT NULL::timestamp with time zone, _to timestamp with time zone DEFAULT NULL::timestamp with time zone, _search text DEFAULT NULL::text, _include_failed boolean DEFAULT false, _confidence text DEFAULT NULL::text, _freshness text DEFAULT NULL::text, _limit integer DEFAULT 25, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, source text, module text, analysis_type text, title text, summary text, entity_id uuid, entity_name text, record_id uuid, record_reference text, subject_name text, period_key text, generated_at timestamp with time zone, generated_by uuid, confidence text, report_state text, freshness text, limited_evidence boolean, flagged boolean, feedback text, review_status text, version_key text, total_count bigint, recent_7d bigint, outdated_count bigint, limited_count bigint, module_counts jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  with raw as (
    select
      i.id,
      'ai_insights'::text as source,
      i.module,
      i.analysis_type,
      coalesce(nullif(btrim(i.title), ''), i.analysis_type) as title,
      nullif(btrim(coalesce(i.payload->>'summary', coalesce(i.explanation, ''))), '') as summary,
      coalesce(i.entity_id, case when i.scope = 'entity' then i.scope_id end) as entity_id,
      coalesce(i.scope_id, i.object_id, i.entity_id) as record_id,
      i.period_key,
      i.generated_at,
      i.generated_by,
      case lower(coalesce(i.payload->>'confidence', ''))
        when 'high' then 'high' when 'moderate' then 'moderate' when 'medium' then 'moderate'
        when 'limited' then 'limited' when 'low' then 'limited' else null end as confidence,
      case
        when lower(coalesce(i.provider_state, 'live')) in ('live', 'success') then 'available'
        when lower(coalesce(i.provider_state, '')) = 'insufficient_data' then 'limited'
        when lower(coalesce(i.provider_state, '')) in ('pending', 'processing', 'running') then 'processing'
        else 'failed'
      end as report_state,
      coalesce((i.payload->>'insufficient_evidence')::boolean, false)
        or lower(coalesce(i.payload->>'confidence','')) in ('limited','low')
        or lower(coalesce(i.provider_state,'')) = 'insufficient_data' as limited_evidence,
      (i.feedback = 'flagged') as flagged,
      i.feedback,
      i.review_status,
      i.module || '|' || coalesce(i.analysis_type, '') || '|' ||
        coalesce(
          (coalesce(i.scope_id, i.object_id, i.entity_id))::text,
          'scope:' || coalesce(i.scope, '') || ':' || coalesce(i.period_key, '')
        ) as version_key,
      i.input_fingerprint
    from public.ai_insights i
    where (_modules is null or i.module = any(_modules))
      and public.can_view_advisory_ai(i.module, i.source_modules)
      and (i.module is distinct from 'executive' or i.generated_by = auth.uid() or public.is_super_admin(auth.uid()))

    union all

    select
      x.id,
      'application_assessment'::text,
      'licensing'::text,
      'application_assessment'::text,
      'Licensing application AI assessment'::text,
      nullif(btrim(coalesce(x.summary, '')), ''),
      x.entity_id,
      x.application_id,
      null::text,
      coalesce(x.generated_at, x.created_at),
      null::uuid,
      case
        when x.confidence_score is null then null
        when x.confidence_score >= 0.75 then 'high'
        when x.confidence_score >= 0.5 then 'moderate'
        else 'limited' end,
      case
        when lower(coalesce(x.status,'')) in ('completed', 'ready', 'success') then 'available'
        when lower(coalesce(x.status,'')) in ('pending', 'processing', 'running', 'queued') then 'processing'
        else 'failed' end,
      (x.confidence_score is not null and x.confidence_score < 0.5),
      false,
      null::text,
      null::text,
      'licensing|application_assessment|' || x.application_id::text,
      x.source_payload_hash
    from (
      select aa.id, aa.application_id, aa.status, aa.summary, aa.confidence_score,
             aa.generated_at, aa.created_at, aa.source_payload_hash,
             (select l.holder_id from public.licenses l where l.application_id = aa.application_id
               order by l.created_at desc limit 1) as entity_id
      from public.application_ai_assessments aa
      where (_modules is null or 'licensing' = any(_modules))
        and public.can_read_application(auth.uid(), aa.application_id)
    ) x

    union all

    select
      r.id,
      'fpa'::text,
      'fit_proper'::text,
      'fp_ai_media_screening'::text,
      'Fit & Proper adverse-media screening analysis'::text,
      case when r.total_hits is not null and r.total_checks is not null
        then r.total_hits || ' potential adverse-media match(es) from ' || r.total_checks || ' check(s).'
        else null end,
      fa.licensee_id,
      coalesce(r.assessment_id, r.individual_id),
      null::text,
      coalesce(r.completed_at, r.started_at),
      r.triggered_by,
      null::text,
      case
        when lower(coalesce(r.status,'')) in ('completed','success') then 'available'
        when lower(coalesce(r.status,'')) in ('pending', 'running', 'processing') then 'processing'
        else 'failed' end,
      false,
      false,
      null::text,
      null::text,
      'fit_proper|fp_ai_media_screening|' || coalesce(r.assessment_id, r.individual_id)::text,
      null::text
    from public.fp_screening_runs r
    left join public.fp_assessments fa on fa.id = r.assessment_id
    where r.run_type = 'ai_media'
      and (_modules is null or 'fit_proper' = any(_modules))
      and (
        public.can_read_fp_assessment(auth.uid(), r.assessment_id)
        or public.can_read_fp_individual(auth.uid(), r.individual_id)
      )
  ),
  resolved as (
    select
      b.*,
      coalesce(
        (select l.name from public.licensees l where l.id = b.entity_id),
        case when b.source = 'application_assessment' then (
          select coalesce(a.data->>'organization_name', a.data->>'entity_name',
                          a.data->>'company_name', a.data->>'applicant_name')
          from public.applications a where a.id = b.record_id
        ) end
      ) as entity_name,
      case b.module
        when 'examination' then (select e.reference from public.examinations e where e.id = b.record_id)
        when 'complaints' then (select c.complaint_number from public.complaints c where c.id = b.record_id)
        when 'enforcement' then (select nullif(btrim(a.case_number),'') from public.enforcement_actions a where a.id = b.record_id)
        when 'licensing' then (select a.application_number from public.applications a where a.id = b.record_id)
        when 'fit_proper' then (
          select fi.full_name from public.fp_individuals fi
          where fi.id = coalesce(
            (select fa2.individual_id from public.fp_assessments fa2 where fa2.id = b.record_id),
            b.record_id)
        )
        else null
      end as record_reference,
      case b.module
        when 'examination' then (select e.title from public.examinations e where e.id = b.record_id)
        when 'complaints' then (select c.subject from public.complaints c where c.id = b.record_id)
        else null
      end as subject_name,
      case b.module
        when 'examination' then (select e.entity_id from public.examinations e where e.id = b.record_id)
        when 'complaints' then (select c.licensee_id from public.complaints c where c.id = b.record_id)
        when 'enforcement' then (select a.entity_id from public.enforcement_actions a where a.id = b.record_id)
        else null
      end as resolved_entity_id
    from raw b
  ),
  shaped as (
    select
      r.id, r.source, r.module, r.analysis_type, r.title, r.summary,
      coalesce(r.resolved_entity_id, r.entity_id) as entity_id,
      coalesce(
        (select l.name from public.licensees l where l.id = coalesce(r.resolved_entity_id, r.entity_id)),
        r.entity_name
      ) as entity_name,
      r.record_id, r.record_reference, r.subject_name, r.period_key,
      r.generated_at, r.generated_by, r.confidence, r.report_state,
      case
        when r.generated_at is null then 'unknown'
        when r.source = 'fpa' then 'unknown'
        else case
          when public.supervisory_ai_source_updated_at(
                 r.module, r.record_id, coalesce(r.resolved_entity_id, r.entity_id)) is null then 'unknown'
          when public.supervisory_ai_source_updated_at(
                 r.module, r.record_id, coalesce(r.resolved_entity_id, r.entity_id)) > r.generated_at
            then 'outdated'
          else 'current'
        end
      end as freshness,
      r.limited_evidence, r.flagged, r.feedback, r.review_status, r.version_key
    from resolved r
  ),
  filtered as (
    select s.*
    from shaped s
    where (_analysis_types is null or s.analysis_type = any(_analysis_types))
      and (_entity_id is null or s.entity_id = _entity_id)
      and (_from is null or s.generated_at >= _from)
      and (_to is null or s.generated_at < _to)
      and (_include_failed or s.report_state in ('available', 'limited'))
      and (_confidence is null or s.confidence = _confidence)
      and (_freshness is null or s.freshness = _freshness)
      and (
        _search is null or length(btrim(_search)) = 0
        or concat_ws(' ', s.title, s.analysis_type, s.summary, s.entity_name,
                     s.record_reference, s.subject_name)
           ilike '%' || btrim(_search) || '%'
      )
  ),
  totals as (
    select
      count(*) as total_count,
      count(*) filter (where generated_at >= now() - interval '7 days') as recent_7d,
      count(*) filter (where freshness = 'outdated') as outdated_count,
      count(*) filter (where limited_evidence) as limited_count,
      coalesce(jsonb_object_agg(module, n) filter (where module is not null), '{}'::jsonb) as module_counts
    from (
      select generated_at, freshness, limited_evidence, module,
             count(*) over (partition by module) as n
      from filtered
    ) z
  )
  select
    f.id, f.source, f.module, f.analysis_type, f.title, f.summary,
    f.entity_id, f.entity_name, f.record_id, f.record_reference, f.subject_name,
    f.period_key, f.generated_at, f.generated_by, f.confidence, f.report_state,
    f.freshness, f.limited_evidence, f.flagged, f.feedback, f.review_status, f.version_key,
    t.total_count, t.recent_7d, t.outdated_count, t.limited_count, t.module_counts
  from filtered f cross join totals t
  order by f.generated_at desc nulls last, f.id
  limit greatest(coalesce(_limit, 25), 1)
  offset greatest(coalesce(_offset, 0), 0);
$function$;
CREATE OR REPLACE FUNCTION public.staff_responsibilities_batch_save(_user_id uuid, _items jsonb, _dry_run boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_item jsonb;
  v_results jsonb := '[]'::jsonb;
  v_errors jsonb := '[]'::jsonb;
  v_seen uuid[] := '{}';
  v_fn uuid; v_reg uuid; v_team uuid; v_kind text; v_vals uuid[]; v_mode text;
  v_from timestamptz; v_to timestamptz; v_notes text;
  v_existing_id uuid; v_fn_name text; v_val uuid; v_sec uuid; v_sub uuid;
  v_pid uuid; v_old jsonb; v_scope_id uuid; v_created int; v_updated int;
BEGIN
  PERFORM public.regulatory_structure_assert_admin(v_actor);
  PERFORM public.regulatory_structure_assert_staff(_user_id);

  IF _items IS NULL OR jsonb_typeof(_items) <> 'array' OR jsonb_array_length(_items) = 0 THEN
    RAISE EXCEPTION 'BAD_INPUT: at least one area of work must be selected';
  END IF;

  -- ---------- PASS 1: validate everything before any write ----------
  FOR v_item IN SELECT * FROM jsonb_array_elements(_items) LOOP
    v_fn   := nullif(v_item->>'regulatory_function_id','')::uuid;
    v_reg  := nullif(v_item->>'regulator_id','')::uuid;
    v_team := nullif(v_item->>'team_id','')::uuid;
    v_kind := coalesce(nullif(v_item->>'applies_to',''),'all');
    v_mode := lower(coalesce(nullif(v_item->>'mode',''),'create'));
    v_vals := CASE WHEN v_item ? 'values' AND jsonb_typeof(v_item->'values') = 'array'
                   THEN (SELECT coalesce(array_agg((x)::uuid), '{}'::uuid[])
                           FROM jsonb_array_elements_text(v_item->'values') x)
                   ELSE '{}'::uuid[] END;
    v_fn_name := (SELECT name FROM public.regulatory_functions WHERE id = v_fn);

    IF v_fn IS NULL OR NOT EXISTS (SELECT 1 FROM public.regulatory_functions
                                    WHERE id = v_fn AND status = 'active') THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'code','INVALID_FUNCTION','message','An active area of work must be selected.');
      CONTINUE;
    END IF;

    IF v_fn = ANY (v_seen) THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','DUPLICATE_FUNCTION_IN_BATCH',
        'message','The same area of work was submitted twice.');
      CONTINUE;
    END IF;
    v_seen := v_seen || v_fn;

    IF v_mode NOT IN ('create','update','skip') THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','INVALID_MODE','message','Unknown instruction.');
      CONTINUE;
    END IF;

    IF v_kind NOT IN ('all','sector','sub_sector','entity') THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','INVALID_SCOPE_KIND','message','Unknown coverage type.');
      CONTINUE;
    END IF;

    IF v_kind <> 'all' AND coalesce(array_length(v_vals,1),0) = 0 THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','COVERAGE_REQUIRED',
        'message','Select at least one item for the chosen coverage.');
      CONTINUE;
    END IF;

    IF v_reg IS NULL OR NOT EXISTS (SELECT 1 FROM public.regulators WHERE id = v_reg) THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','REGULATOR_COVERAGE_NOT_CONFIGURED',
        'message','REGULATOR COVERAGE NOT CONFIGURED');
      CONTINUE;
    END IF;

    IF v_team IS NOT NULL THEN
      IF NOT EXISTS (SELECT 1 FROM public.regulatory_teams
                      WHERE id = v_team AND regulator_id = v_reg AND status = 'active') THEN
        v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
          'function_name', v_fn_name, 'code','TEAM_NOT_COMPATIBLE',
          'message','The selected team does not belong to this regulator or is inactive.');
        CONTINUE;
      END IF;
      IF NOT public.regulatory_team_membership_active(_user_id, v_team) THEN
        v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
          'function_name', v_fn_name, 'code','NOT_TEAM_MEMBER',
          'message','The person must be an active member of the selected team.');
        CONTINUE;
      END IF;
    END IF;

    -- coverage values must exist
    IF v_kind = 'sector' THEN
      FOREACH v_val IN ARRAY v_vals LOOP
        IF NOT EXISTS (SELECT 1 FROM public.sectors WHERE id = v_val) THEN
          v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
            'function_name', v_fn_name, 'code','UNKNOWN_SECTOR','message','Unknown sector selected.');
        END IF;
      END LOOP;
    ELSIF v_kind = 'sub_sector' THEN
      FOREACH v_val IN ARRAY v_vals LOOP
        IF NOT EXISTS (SELECT 1 FROM public.sub_sectors WHERE id = v_val) THEN
          v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
            'function_name', v_fn_name, 'code','UNKNOWN_SUB_SECTOR','message','Unknown sub-sector selected.');
        END IF;
      END LOOP;
    ELSIF v_kind = 'entity' THEN
      FOREACH v_val IN ARRAY v_vals LOOP
        IF NOT EXISTS (SELECT 1 FROM public.licensees WHERE id = v_val) THEN
          v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
            'function_name', v_fn_name, 'code','UNKNOWN_ENTITY','message','Unknown entity selected.');
        END IF;
      END LOOP;
    END IF;

    SELECT sp.id INTO v_existing_id FROM public.staff_portfolios sp
     WHERE sp.user_id = _user_id AND sp.regulator_id = v_reg
       AND sp.regulatory_function_id = v_fn AND sp.status = 'active' LIMIT 1;

    IF v_existing_id IS NOT NULL AND v_mode = 'create' THEN
      -- Never a duplicate insert: treated as an explicit skip.
      v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'action','skipped_existing', 'portfolio_id', v_existing_id);
    ELSIF v_existing_id IS NULL AND v_mode = 'update' THEN
      v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'action','planned_create');
    ELSE
      v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name,
        'action', CASE WHEN v_mode = 'skip' THEN 'skipped'
                       WHEN v_existing_id IS NULL THEN 'planned_create'
                       ELSE 'planned_update' END,
        'portfolio_id', v_existing_id);
    END IF;
  END LOOP;

  IF jsonb_array_length(v_errors) > 0 THEN
    RETURN jsonb_build_object('ok', false, 'committed', false,
                              'errors', v_errors, 'results', v_results);
  END IF;
  IF _dry_run THEN
    RETURN jsonb_build_object('ok', true, 'committed', false,
                              'errors', v_errors, 'results', v_results);
  END IF;

  -- ---------- PASS 2: apply, all-or-nothing ----------
  v_created := 0; v_updated := 0; v_results := '[]'::jsonb;
  FOR v_item IN SELECT * FROM jsonb_array_elements(_items) LOOP
    v_fn   := nullif(v_item->>'regulatory_function_id','')::uuid;
    v_reg  := nullif(v_item->>'regulator_id','')::uuid;
    v_team := nullif(v_item->>'team_id','')::uuid;
    v_kind := coalesce(nullif(v_item->>'applies_to',''),'all');
    v_mode := lower(coalesce(nullif(v_item->>'mode',''),'create'));
    v_from := coalesce(nullif(v_item->>'effective_from','')::timestamptz, now());
    v_to   := nullif(v_item->>'effective_to','')::timestamptz;
    v_notes := nullif(v_item->>'notes','');
    v_fn_name := (SELECT name FROM public.regulatory_functions WHERE id = v_fn);
    v_vals := CASE WHEN v_item ? 'values' AND jsonb_typeof(v_item->'values') = 'array'
                   THEN (SELECT coalesce(array_agg((x)::uuid), '{}'::uuid[])
                           FROM jsonb_array_elements_text(v_item->'values') x)
                   ELSE '{}'::uuid[] END;

    IF v_to IS NOT NULL AND v_to < v_from THEN
      RAISE EXCEPTION 'BAD_INPUT: the end date cannot precede the start date';
    END IF;

    SELECT sp.id INTO v_existing_id FROM public.staff_portfolios sp
     WHERE sp.user_id = _user_id AND sp.regulator_id = v_reg
       AND sp.regulatory_function_id = v_fn AND sp.status = 'active' LIMIT 1;

    IF v_mode = 'skip' OR (v_existing_id IS NOT NULL AND v_mode = 'create') THEN
      v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'action','skipped_existing', 'portfolio_id', v_existing_id);
      CONTINUE;
    END IF;

    IF v_existing_id IS NULL THEN
      INSERT INTO public.staff_portfolios (user_id, regulator_id, regulatory_function_id, team_id,
                                           effective_from, effective_to, status, notes, created_by)
      VALUES (_user_id, v_reg, v_fn, v_team, v_from, v_to, 'active', v_notes, v_actor)
      RETURNING id INTO v_pid;
      PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio',v_pid,NULL,
        to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = v_pid)));
      v_created := v_created + 1;
    ELSE
      v_pid := v_existing_id;
      SELECT to_jsonb(s) INTO v_old FROM public.staff_portfolios s WHERE s.id = v_pid;
      UPDATE public.staff_portfolios
         SET team_id = v_team, effective_from = v_from, effective_to = v_to,
             notes = v_notes, updated_at = now()
       WHERE id = v_pid;
      PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio',v_pid,v_old,
        to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = v_pid)));
      v_updated := v_updated + 1;
    END IF;

    -- Coverage: remove what is no longer selected, add what is new, never duplicate.
    FOR v_old IN
      SELECT to_jsonb(s) FROM public.staff_portfolio_scopes s WHERE s.portfolio_id = v_pid
    LOOP
      v_scope_id := (v_old->>'id')::uuid;
      v_val := coalesce(
        CASE (v_old->>'scope_kind')
          WHEN 'sector' THEN nullif(v_old->>'sector_id','')::uuid
          WHEN 'sub_sector' THEN nullif(v_old->>'sub_sector_id','')::uuid
          ELSE nullif(v_old->>'entity_id','')::uuid END,
        '00000000-0000-0000-0000-000000000000'::uuid);
      IF v_kind = 'all' OR (v_old->>'scope_kind') <> v_kind OR NOT (v_val = ANY (v_vals)) THEN
        DELETE FROM public.staff_portfolio_scopes WHERE id = v_scope_id;
        PERFORM public.regulatory_structure_audit('DELETE','staff_portfolio_scope',v_scope_id,v_old,NULL);
      END IF;
    END LOOP;

    IF v_kind <> 'all' THEN
      FOREACH v_val IN ARRAY v_vals LOOP
        v_sec := NULL; v_sub := NULL;
        IF v_kind = 'sector' THEN v_sec := v_val;
        ELSIF v_kind = 'sub_sector' THEN
          v_sub := v_val;
          SELECT ss.sector_id INTO v_sec FROM public.sub_sectors ss WHERE ss.id = v_val;
        ELSE
          SELECT l.sector_id, l.sub_sector_id INTO v_sec, v_sub
            FROM public.licensees l WHERE l.id = v_val;
        END IF;

        IF EXISTS (
          SELECT 1 FROM public.staff_portfolio_scopes
           WHERE portfolio_id = v_pid AND scope_kind = v_kind
             AND coalesce(sector_id,'00000000-0000-0000-0000-000000000000'::uuid)
                 = coalesce(v_sec,'00000000-0000-0000-0000-000000000000'::uuid)
             AND coalesce(sub_sector_id,'00000000-0000-0000-0000-000000000000'::uuid)
                 = coalesce(v_sub,'00000000-0000-0000-0000-000000000000'::uuid)
             AND coalesce(entity_id,'00000000-0000-0000-0000-000000000000'::uuid)
                 = coalesce(CASE WHEN v_kind = 'entity' THEN v_val END,
                            '00000000-0000-0000-0000-000000000000'::uuid)
        ) THEN CONTINUE; END IF;

        INSERT INTO public.staff_portfolio_scopes (portfolio_id, scope_kind, sector_id, sub_sector_id,
                                                   entity_id, created_by)
        VALUES (v_pid, v_kind, v_sec, v_sub,
                CASE WHEN v_kind = 'entity' THEN v_val END, v_actor)
        RETURNING id INTO v_scope_id;
        PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio_scope',v_scope_id,NULL,
          to_jsonb((SELECT s FROM public.staff_portfolio_scopes s WHERE s.id = v_scope_id)));
      END LOOP;
    END IF;

    v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
      'function_name', v_fn_name, 'portfolio_id', v_pid,
      'action', CASE WHEN v_existing_id IS NULL THEN 'created' ELSE 'updated' END);
  END LOOP;

  RETURN jsonb_build_object('ok', true, 'committed', true, 'errors', '[]'::jsonb,
                            'created', v_created, 'updated', v_updated, 'results', v_results);
END; $function$;
CREATE OR REPLACE FUNCTION public.staff_portfolio_allows(_user_id uuid, _regulator_id uuid, _function_id uuid, _sector_id uuid, _sub_sector_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE applicable boolean;
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;

  -- "applicable" = active, in-date, and either scoped to this regulatory
  -- function or deliberately function-neutral (regulatory_function_id IS NULL).
  SELECT EXISTS (
    SELECT 1 FROM public.staff_portfolios sp
    WHERE sp.user_id = _user_id AND sp.status = 'active'
      AND sp.effective_from <= now()
      AND (sp.effective_to IS NULL OR sp.effective_to > now())
      AND (sp.regulatory_function_id IS NULL
           OR _function_id IS NULL
           OR sp.regulatory_function_id = _function_id)
  ) INTO applicable;

  -- No applicable portfolio for this function: portfolios do not restrict.
  IF NOT applicable THEN RETURN true; END IF;

  RETURN EXISTS (
    SELECT 1 FROM public.staff_portfolios sp
    WHERE sp.user_id = _user_id AND sp.status = 'active'
      AND sp.effective_from <= now()
      AND (sp.effective_to IS NULL OR sp.effective_to > now())
      AND (sp.regulatory_function_id IS NULL
           OR _function_id IS NULL
           OR sp.regulatory_function_id = _function_id)
      AND (_regulator_id IS NULL OR sp.regulator_id = _regulator_id)
      AND (
        NOT EXISTS (SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id = sp.id)
        OR EXISTS (
          SELECT 1 FROM public.staff_portfolio_scopes s
          WHERE s.portfolio_id = sp.id
            AND (
              (s.scope_kind = 'sector'     AND _sector_id     IS NOT NULL AND s.sector_id     = _sector_id)
              OR (s.scope_kind = 'sub_sector' AND _sub_sector_id IS NOT NULL AND s.sub_sector_id = _sub_sector_id)
              OR (s.scope_kind = 'entity'     AND _entity_id     IS NOT NULL AND s.entity_id     = _entity_id)
            )
        )
      )
  );
END;
$function$;
CREATE OR REPLACE FUNCTION public.supervisory_monitoring_scope_admits(_uid uuid, _domain_code text, _entity_id uuid, _regulator_id uuid, _sector_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _fn uuid;
  _m  text;
BEGIN
  -- _regulator_id / _sector_id are retained for signature stability only;
  -- classification is always derived server-side by the canonical contract.
  IF _uid IS NULL OR _entity_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_uid) THEN RETURN true; END IF;

  _fn := public.supervisory_domain_regulatory_function(_domain_code);

  FOREACH _m IN ARRAY public.supervisory_domain_modules(_domain_code) LOOP
    IF public.regulatory_scope_allows(
         _uid, _m, 'view', NULL, NULL, NULL, _entity_id, NULL,
         COALESCE(_fn, public.regulatory_function_for_module(_m))) THEN
      RETURN true;
    END IF;
  END LOOP;

  RETURN false;
END $function$;
CREATE OR REPLACE FUNCTION public.work_allocation_can_take(_user_id uuid, _regulator_id uuid DEFAULT NULL::uuid, _regulatory_function_id uuid DEFAULT NULL::uuid, _entity_id uuid DEFAULT NULL::uuid, _sector_id uuid DEFAULT NULL::uuid, _sub_sector_id uuid DEFAULT NULL::uuid, _service_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_policy jsonb;
  v_mode text;
  v_named text;
  v_team boolean := false;
  v_portfolio boolean := false;
  v_named_owner boolean := false;
  v_reasons jsonb := '[]'::jsonb;
  v_allowed boolean := false;
BEGIN
  IF _user_id IS NULL OR NOT public.is_internal_staff(_user_id) THEN
    RETURN jsonb_build_object('can_take', false, 'reasons',
      jsonb_build_array('actor_not_internal_staff'));
  END IF;

  v_policy := public.resolve_work_allocation_policy(_regulator_id, _regulatory_function_id,
                                                    _sector_id, _sub_sector_id, _service_id);
  v_mode := v_policy->>'allocation_mode';
  v_named := v_policy->>'named_relationship_policy';

  -- Team coverage via the officer's active team memberships and team mandates.
  SELECT EXISTS (
    SELECT 1
      FROM public.regulatory_team_members m
      JOIN public.regulatory_teams t ON t.id = m.team_id
     WHERE m.user_id = _user_id
       AND m.status = 'active'
       AND (m.effective_to IS NULL OR m.effective_to > now())
       AND t.status = 'active'
       AND (_regulator_id IS NULL OR t.regulator_id = _regulator_id)
       AND (_regulatory_function_id IS NULL
            OR t.regulatory_function_id IS NULL
            OR t.regulatory_function_id = _regulatory_function_id
            OR EXISTS (SELECT 1 FROM public.regulatory_team_mandates tm
                        JOIN public.regulator_mandates rm ON rm.id = tm.regulator_mandate_id
                       WHERE tm.team_id = t.id
                         AND (tm.effective_to IS NULL OR tm.effective_to > now())
                         AND rm.regulatory_function_id = _regulatory_function_id
                         AND rm.status = 'active'))
  ) INTO v_team;

  -- Portfolio coverage: sector / sub-sector / named entity scope.
  SELECT EXISTS (
    SELECT 1
      FROM public.staff_portfolios sp
      LEFT JOIN public.staff_portfolio_scopes ss ON ss.portfolio_id = sp.id
     WHERE sp.user_id = _user_id
       AND sp.status = 'active'
       AND (sp.effective_to IS NULL OR sp.effective_to > now())
       AND (_regulator_id IS NULL OR sp.regulator_id = _regulator_id)
       AND (_regulatory_function_id IS NULL OR sp.regulatory_function_id IS NULL
            OR sp.regulatory_function_id = _regulatory_function_id)
       AND (
         ss.id IS NULL
         OR (ss.entity_id IS NOT NULL AND ss.entity_id = _entity_id)
         OR (ss.sub_sector_id IS NOT NULL AND ss.sub_sector_id = _sub_sector_id)
         OR (ss.sector_id IS NOT NULL AND ss.sector_id = _sector_id)
       )
  ) INTO v_portfolio;

  -- Named entity supervision ownership (canonical register, unchanged).
  IF _entity_id IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1 FROM public.entity_supervision_assignments a
       WHERE a.entity_id = _entity_id
         AND a.status = 'active'
         AND (a.effective_to IS NULL OR a.effective_to > now())
         AND (a.lead_supervisor_user_id = _user_id
              OR a.alternate_supervisor_user_id = _user_id)
    ) INTO v_named_owner;
  END IF;

  v_allowed := CASE v_mode
    WHEN 'TEAM_POOL'   THEN v_team
    WHEN 'PORTFOLIO'   THEN v_portfolio
    WHEN 'NAMED_ENTITY' THEN v_named_owner
    WHEN 'CASE_ONLY'   THEN true          -- case assignment alone governs; module RPC decides
    ELSE (v_team OR v_portfolio OR v_named_owner)   -- HYBRID
  END;

  IF v_named = 'REQUIRED' AND _entity_id IS NOT NULL AND NOT v_named_owner THEN
    v_allowed := false;
    v_reasons := v_reasons || jsonb_build_array('named_relationship_required');
  END IF;

  IF NOT v_allowed AND v_reasons = '[]'::jsonb THEN
    v_reasons := v_reasons || jsonb_build_array('no_coverage_for_allocation_mode:' || v_mode);
  END IF;

  RETURN jsonb_build_object(
    'can_take', v_allowed,
    'allocation_mode', v_mode,
    'named_relationship_policy', v_named,
    'routing_mode', v_policy->>'routing_mode',
    'team_coverage', v_team,
    'portfolio_coverage', v_portfolio,
    'named_owner', v_named_owner,
    'policy_source', v_policy->>'source',
    'reasons', v_reasons,
    'note', 'coverage only — not a permission or decision authority');
END;
$function$;
CREATE OR REPLACE FUNCTION public.workflow_notification_emit(_entity_type text, _entity_id uuid, _title text, _message text, _type text DEFAULT 'workflow'::text, _route text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_recipient uuid;
  v_id uuid;
BEGIN
  IF v_actor IS NULL THEN RAISE EXCEPTION 'not_authenticated'; END IF;
  IF NOT public.has_permission(v_actor, 'workflow_management', 'workflow_action') THEN
    RAISE EXCEPTION 'not_authorised_to_notify_on_workflow';
  END IF;
  IF NULLIF(btrim(COALESCE(_title,'')),'') IS NULL THEN RAISE EXCEPTION 'title_required'; END IF;

  IF _entity_type = 'application' THEN
    SELECT a.applicant_id INTO v_recipient FROM public.applications a WHERE a.id = _entity_id;
  ELSE
    RAISE EXCEPTION 'unsupported_record_type';
  END IF;

  IF v_recipient IS NULL THEN
    RETURN NULL;  -- nothing to notify; never fabricate a recipient
  END IF;

  INSERT INTO public.notifications (
    user_id, title, message, type, channel, entity_type, entity_id, source_route)
  VALUES (v_recipient, _title, _message, COALESCE(_type,'workflow'), 'in_app',
          _entity_type, _entity_id, _route)
  RETURNING id INTO v_id;
  RETURN v_id;
END;
$function$;
CREATE OR REPLACE FUNCTION public.supervisory_plan_scope_permits(_uid uuid, _entity_ids uuid[], _regulator_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(_uid)
      OR public.has_permission(_uid, 'supervisory_spine', 'view_all_entities')
      OR public.has_permission(_uid, 'prudential_supervision', 'view_all_entities')
      OR (COALESCE(cardinality(_entity_ids), 0) = 0
          AND (_regulator_id IS NULL OR _regulator_id = ANY (public.sec_user_regulators(_uid))))
      OR EXISTS (SELECT 1 FROM unnest(COALESCE(_entity_ids, '{}'::uuid[])) e(id)
                  WHERE public.user_has_entity_assignment(_uid, e.id));
$function$;
CREATE OR REPLACE FUNCTION public.supervisory_plan_eligible_officers(_entity_id uuid)
 RETURNS TABLE(user_id uuid, full_name text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT p.id, COALESCE(p.full_name, p.email)
    FROM public.profiles p
   WHERE public.supervisory_entity_scope_permits(auth.uid(), _entity_id)
     AND public.has_any_permission(auth.uid(), ARRAY['supervisory_spine.view','prudential_supervision.view'])
     AND NOT public.is_super_admin(p.id)
     AND public.supervisory_plan_officer_eligible(p.id, _entity_id)
   ORDER BY 2;
$function$;
CREATE OR REPLACE FUNCTION public.supervisory_work_item_assign(_work_key text, _assigned_to uuid DEFAULT NULL::uuid, _assigned_team uuid DEFAULT NULL::uuid, _note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _item record;
  _manager boolean;
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE = '42501';
  END IF;
  IF NOT public.is_internal_staff(_uid) THEN
    RAISE EXCEPTION 'not_authorized: assigning supervisory work is restricted to internal staff' USING ERRCODE = '42501';
  END IF;
  IF _assigned_to IS NULL AND _assigned_team IS NULL THEN
    RAISE EXCEPTION 'invalid_input: an officer or a team must be supplied' USING ERRCODE = '22023';
  END IF;

  SELECT w.work_key, w.domain_code, w.effective_owner_id, w.is_unassigned
    INTO _item
    FROM public.supervisory_work_item w
   WHERE w.work_key = _work_key
   LIMIT 1;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'not_found: this work item is not open or is outside your access' USING ERRCODE = 'PT404';
  END IF;

  _manager := public.has_any_permission(_uid, ARRAY[
      'supervisory_spine.edit','supervisory_spine.assign','aml_supervision.assessment_manage',
      'aml_supervision.remediation_manage','prudential_supervision.manage_remediation',
      'market_conduct.approve','inspection_management.edit']);

  IF NOT _manager THEN
    -- Without a working right: only pass on an item that is already yours. Never AML/CFT, never a team.
    IF COALESCE(_item.domain_code,'') = 'AML_CFT'
       OR _assigned_team IS NOT NULL
       OR _assigned_to IS NULL
       OR _assigned_to = _uid
       OR _item.effective_owner_id IS DISTINCT FROM _uid THEN
      RAISE EXCEPTION 'not_authorized: you can pass on your own work; taking or assigning other work needs a supervisory right'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  IF _assigned_to IS NOT NULL AND NOT public.is_internal_staff(_assigned_to) THEN
    RAISE EXCEPTION 'invalid_input: the chosen person is not an internal staff member' USING ERRCODE = '22023';
  END IF;
  IF _assigned_team IS NOT NULL AND NOT EXISTS (
       SELECT 1 FROM public.regulatory_teams t
        WHERE t.id = _assigned_team AND COALESCE(t.status,'active') = 'active'
          AND (t.effective_to IS NULL OR t.effective_to > now())) THEN
    RAISE EXCEPTION 'invalid_input: the chosen team is not active' USING ERRCODE = '22023';
  END IF;
  IF (_assigned_team IS NOT NULL OR _assigned_to IS DISTINCT FROM _uid)
     AND length(btrim(COALESCE(_note,''))) < 5 THEN
    RAISE EXCEPTION 'invalid_input: a note of at least 5 characters is required' USING ERRCODE = '22023';
  END IF;

  PERFORM set_config('app.work_assign_checked', _work_key, true);
  RETURN public.supervisory_work_item_assign_apply(_work_key, _assigned_to, _assigned_team, _note);
END $function$;
CREATE OR REPLACE FUNCTION public.workflow_diagnostic_for_application(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app record;
  v_inst record;
  v_steps jsonb;
  v_can jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','UNAUTHORIZED');
  END IF;

  SELECT id, application_number, status, workflow_id, current_step_id, license_type, regulator_id
    INTO v_app FROM public.applications WHERE id = _application_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','NOT_FOUND');
  END IF;

  SELECT id, workflow_id, current_step_id, status
    INTO v_inst FROM public.workflow_instances
   WHERE entity_id = _application_id AND entity_type='application'
   ORDER BY created_at DESC LIMIT 1;

  SELECT jsonb_agg(jsonb_build_object(
    'step_id', s.id, 'step_order', s.step_order, 'name', s.name,
    'approver_role_id', s.approver_role_id, 'role_name', r.name,
    'role_system_role', r.system_role,
    'legacy_approver_role', s.approver_role,
    'allowed_actions', s.allowed_actions,
    'is_current', (s.id = v_inst.current_step_id)
  ) ORDER BY s.step_order) INTO v_steps
  FROM public.approval_steps s
  LEFT JOIN public.roles r ON r.id = s.approver_role_id
  WHERE s.workflow_id = COALESCE(v_inst.workflow_id, v_app.workflow_id);

  IF v_inst.current_step_id IS NOT NULL THEN
    v_can := public.user_can_act_on_workflow_step(v_uid, v_inst.current_step_id);
  END IF;

  RETURN jsonb_build_object(
    'application', to_jsonb(v_app),
    'instance', to_jsonb(v_inst),
    'steps', COALESCE(v_steps, '[]'::jsonb),
    'can_act', v_can
  );
END;
$function$;
CREATE OR REPLACE FUNCTION public.user_can_access_document_object(_object_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  rec record;
BEGIN
  IF uid IS NULL THEN
    RETURN false;
  END IF;

  IF public.is_internal_staff(uid) THEN
    RETURN true;
  END IF;

  SELECT uploaded_by, entity_type, entity_id::text AS entity_id
    INTO rec
    FROM public.documents
   WHERE file_path = _object_name
   LIMIT 1;

  IF NOT FOUND THEN
    SELECT uploaded_by, entity_type, entity_id::text AS entity_id
      INTO rec
      FROM public.file_uploads
     WHERE file_path = _object_name
     LIMIT 1;
  END IF;

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  IF rec.uploaded_by = uid THEN
    RETURN true;
  END IF;

  IF rec.entity_type = 'application' AND rec.entity_id IS NOT NULL THEN
    RETURN EXISTS (
      SELECT 1 FROM public.applications
      WHERE id::text = rec.entity_id AND applicant_id = uid
    );
  END IF;

  RETURN false;
END;
$function$;
CREATE OR REPLACE FUNCTION public.user_can_upload_document_object(_object_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  parts text[];
  top text;
  is_internal boolean;
  is_super boolean;
  v_entity_id uuid;
  v_entity_type text;
BEGIN
  IF uid IS NULL OR _object_name IS NULL OR length(_object_name) = 0 THEN
    RETURN false;
  END IF;

  parts := storage.foldername(_object_name);
  IF parts IS NULL OR array_length(parts, 1) IS NULL OR array_length(parts, 1) < 1 THEN
    -- Files at the bucket root are never allowed.
    RETURN false;
  END IF;

  top := parts[1];

  is_super := public.has_role(uid, 'super_admin'::app_role);
  is_internal := is_super
              OR public.has_role(uid, 'admin'::app_role)
              OR public.has_role(uid, 'supervisor'::app_role)
              OR public.has_role(uid, 'licensing_officer'::app_role)
              OR public.has_role(uid, 'analyst'::app_role);

  -- 1) Self folder: any authenticated user may upload under their own UID.
  --    Applicants are restricted to this branch only.
  IF top = uid::text THEN
    RETURN true;
  END IF;

  -- Beyond this point, only internal users can proceed.
  IF NOT is_internal THEN
    RETURN false;
  END IF;

  -- 2) applications/<application_id>/... — application must exist.
  IF top = 'applications' AND array_length(parts, 1) >= 2 THEN
    BEGIN
      v_entity_id := parts[2]::uuid;
    EXCEPTION WHEN OTHERS THEN
      RETURN false;
    END;
    RETURN EXISTS (SELECT 1 FROM public.applications WHERE id = v_entity_id);
  END IF;

  -- 3) entities/<entity_type>/<entity_id>/... — known entity type + valid uuid.
  IF top = 'entities' AND array_length(parts, 1) >= 3 THEN
    v_entity_type := parts[2];
    BEGIN
      v_entity_id := parts[3]::uuid;
    EXCEPTION WHEN OTHERS THEN
      RETURN false;
    END;
    IF v_entity_type NOT IN ('application','license','licensee','complaint','return','inspection','enforcement') THEN
      RETURN false;
    END IF;
    RETURN true;
  END IF;

  -- 4) reviewers/<reviewer_uid>/... — only own folder, super-admin exempt.
  IF top = 'reviewers' AND array_length(parts, 1) >= 2 THEN
    BEGIN
      v_entity_id := parts[2]::uuid;
    EXCEPTION WHEN OTHERS THEN
      RETURN false;
    END;
    RETURN v_entity_id = uid OR is_super;
  END IF;

  -- Anything else is rejected.
  RETURN false;
END;
$function$;
CREATE OR REPLACE FUNCTION public.user_meets_assignment_eligibility(_user_id uuid, _function_id uuid, _role_type text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE fn record; req record;
BEGIN
  IF _user_id IS NULL OR _function_id IS NULL THEN RETURN false; END IF;
  SELECT * INTO fn FROM public.regulatory_functions
   WHERE id = _function_id AND status = 'active';
  IF fn IS NULL THEN RETURN false; END IF;

  SELECT * INTO req FROM public.regulatory_function_assignment_requirements r
   WHERE r.regulatory_function_id = _function_id
     AND r.assignment_role_type = _role_type
     AND r.status = 'active'
     AND r.effective_from <= now()
     AND (r.effective_to IS NULL OR r.effective_to > now())
   ORDER BY r.effective_from DESC LIMIT 1;

  IF req IS NULL THEN
    -- no activated requirement: preserve certified behaviour
    RETURN fn.module_key IS NULL
        OR public.has_permission(_user_id, fn.module_key, 'view');
  END IF;

  RETURN public.has_permission(_user_id,
           COALESCE(req.required_module_key, fn.module_key),
           COALESCE(req.required_permission_key, 'view'));
END;
$function$;
