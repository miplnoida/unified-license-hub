-- Remaining complaint actions and the complaint list apply the complaint scope test (same logic otherwise).

CREATE OR REPLACE FUNCTION public.assign_complaint(_id uuid, _assignee uuid, _expected_updated_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_prev uuid;
BEGIN
  PERFORM public.complaint_scope_require(_id);
  PERFORM public.convergence_work_gate('complaint_management',
    (SELECT c.regulator_id FROM public.complaints c WHERE c.id = _id),
    NULL::uuid,
    (SELECT c.licensee_id FROM public.complaints c WHERE c.id = _id), _id::text);
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  IF NOT public.has_complaint_perm(v_uid,'triage') THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;
  PERFORM public._assert_complaint_fresh(_id, _expected_updated_at);
  SELECT investigator_id INTO v_prev FROM public.complaints WHERE id = _id;
  UPDATE public.complaints SET investigator_id = _assignee, updated_at = now() WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid,'complaint.assigned','complaint',_id, jsonb_build_object('from',v_prev,'to',_assignee));
END; $function$;

CREATE OR REPLACE FUNCTION public.assign_complaint(_id uuid, _investigator uuid DEFAULT NULL::uuid, _team text DEFAULT NULL::text, _reason text DEFAULT NULL::text)
 RETURNS complaints
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  before_row public.complaints%ROWTYPE;
  after_row public.complaints%ROWTYPE;
BEGIN
  PERFORM public.complaint_scope_require(_id);
  PERFORM public.convergence_work_gate('complaint_management',
    (SELECT c.regulator_id FROM public.complaints c WHERE c.id = _id),
    NULL::uuid,
    (SELECT c.licensee_id FROM public.complaints c WHERE c.id = _id), _id::text);
  IF actor IS NULL THEN RAISE EXCEPTION 'not authenticated' USING ERRCODE='28000'; END IF;
  IF NOT public.has_complaint_perm(actor, 'assign') THEN
    RAISE EXCEPTION 'permission denied: complaint_management.assign' USING ERRCODE='42501';
  END IF;
  SELECT * INTO before_row FROM public.complaints WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'complaint not found' USING ERRCODE='P0002'; END IF;

  UPDATE public.complaints
     SET investigator_id = COALESCE(_investigator, investigator_id),
         assigned_team   = COALESCE(_team, assigned_team),
         updated_at      = now()
   WHERE id = _id
  RETURNING * INTO after_row;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'complaint.assigned', 'complaint', _id,
          jsonb_build_object('investigator_id', before_row.investigator_id, 'assigned_team', before_row.assigned_team),
          jsonb_build_object('investigator_id', after_row.investigator_id, 'assigned_team', after_row.assigned_team, 'reason', _reason));
  RETURN after_row;
END;
$function$;

CREATE OR REPLACE FUNCTION public.close_complaint(_id uuid, _reason text, _category text DEFAULT NULL::text, _expected_updated_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_status text;
BEGIN
  PERFORM public.complaint_scope_require(_id);
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  IF NOT public.has_complaint_perm(v_uid, 'close') THEN
    RAISE EXCEPTION 'Not permitted to close complaints' USING ERRCODE = '42501';
  END IF;
  IF _reason IS NULL OR length(trim(_reason)) < 5 THEN
    RAISE EXCEPTION 'Closure reason (min 5 chars) is required' USING ERRCODE = '22023';
  END IF;
  IF _category IS NULL OR length(trim(_category)) = 0 THEN
    RAISE EXCEPTION 'Closure category is required' USING ERRCODE = '22023';
  END IF;
  PERFORM public._assert_complaint_fresh(_id, _expected_updated_at);
  SELECT status INTO v_status FROM public.complaints WHERE id = _id;
  IF v_status IS NULL THEN RAISE EXCEPTION 'Complaint not found' USING ERRCODE = 'P0002'; END IF;
  IF v_status = 'closed' THEN RETURN; END IF;
  UPDATE public.complaints
     SET status='closed', closed_at=now(), closed_by=v_uid,
         closure_reason=_reason, closure_category=_category, updated_at=now()
   WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid, 'complaint.closed', 'complaint', _id,
          jsonb_build_object('reason',_reason,'category',_category,'from_status',v_status));
END; $function$;

CREATE OR REPLACE FUNCTION public.detect_complaint_duplicates(_complaint_id uuid DEFAULT NULL::uuid, _window_days integer DEFAULT 30)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_inserted int := 0; r record;
BEGIN
  PERFORM public.complaint_scope_require(_complaint_id);
  IF v_uid IS NOT NULL AND NOT (public.has_complaint_perm(v_uid,'triage') OR public.has_complaint_perm(v_uid,'view_all')) THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;
  FOR r IN SELECT id FROM public.complaints
     WHERE created_at >= now() - make_interval(days => _window_days)
       AND (_complaint_id IS NULL OR id = _complaint_id)
     ORDER BY created_at LOOP
    v_inserted := v_inserted + COALESCE(public.generate_complaint_duplicate_candidates(r.id), 0);
  END LOOP;
  RETURN jsonb_build_object('detected', v_inserted, 'ran_at', now());
END; $function$;

CREATE OR REPLACE FUNCTION public.escalate_complaint_to_enforcement(_id uuid, _findings text)
 RETURNS TABLE(complaint_id uuid, enforcement_id uuid, case_number text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  c public.complaints%ROWTYPE;
  new_ea_id uuid;
  new_case_number text;
BEGIN
  PERFORM public.complaint_scope_require(_id);
  IF actor IS NULL THEN RAISE EXCEPTION 'not authenticated' USING ERRCODE='28000'; END IF;
  IF NOT public.has_complaint_perm(actor, 'escalate') THEN
    RAISE EXCEPTION 'permission denied: complaint_management.escalate' USING ERRCODE='42501';
  END IF;
  IF _findings IS NULL OR length(btrim(_findings)) < 10 THEN
    RAISE EXCEPTION 'findings required (min 10 chars)' USING ERRCODE='22023';
  END IF;

  SELECT * INTO c FROM public.complaints WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'complaint not found' USING ERRCODE='P0002'; END IF;
  IF c.licensee_id IS NULL THEN
    RAISE EXCEPTION 'complaint must be linked to a licensee before escalation' USING ERRCODE='22023';
  END IF;

  INSERT INTO public.enforcement_actions AS ea
    (entity_id, enforcement_type, status, description, findings, opened_by, source_type, source_reference_id)
  VALUES
    (c.licensee_id, 'complaint_escalation', 'open',
     format('Escalated from complaint %s: %s'||E'\n\nFindings: %s', c.complaint_number, c.subject, btrim(_findings)),
     btrim(_findings), actor, 'complaint', c.id)
  RETURNING ea.id, ea.case_number INTO new_ea_id, new_case_number;

  UPDATE public.complaints
     SET enforcement_action_id = new_ea_id, updated_at = now()
   WHERE id = _id;

  INSERT INTO public.enforcement_case_events (case_id, event_type, note, detail, actor_id)
  VALUES (new_ea_id, 'opened',
          format('Auto-opened from complaint %s', c.complaint_number),
          jsonb_build_object('complaint_id', c.id), actor);

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'complaint.escalated_to_enforcement', 'complaint', _id,
          jsonb_build_object('enforcement_action_id', c.enforcement_action_id),
          jsonb_build_object('enforcement_action_id', new_ea_id, 'case_number', new_case_number, 'findings', btrim(_findings)));

  complaint_id := _id;
  enforcement_id := new_ea_id;
  case_number := new_case_number;
  RETURN NEXT;
END;
$function$;

CREATE OR REPLACE FUNCTION public.execute_complaint_workflow_action(_complaint_id uuid, _action_key text, _payload jsonb DEFAULT '{}'::jsonb, _expected_updated_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_complaint public.complaints%ROWTYPE;
  v_instance public.workflow_instances%ROWTYPE;
  v_step public.approval_steps%ROWTYPE;
  v_action public.approval_step_actions%ROWTYPE;
  v_next_step public.approval_steps%ROWTYPE;
  v_user_role text; v_kind text;
  v_history_id uuid := gen_random_uuid();
  v_correlation uuid := gen_random_uuid();
  v_enf_id uuid; v_next_assignee uuid; v_next_role text;
  v_before jsonb; v_after jsonb; v_req jsonb;
BEGIN
  PERFORM public.complaint_scope_require(_complaint_id);
  IF v_user IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED'; END IF;
  SELECT * INTO v_complaint FROM public.complaints WHERE id=_complaint_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'COMPLAINT_NOT_FOUND'; END IF;
  IF NOT (public.is_super_admin(v_user) OR public.has_complaint_perm(v_user, 'edit')) THEN RAISE EXCEPTION 'FORBIDDEN'; END IF;

  SELECT * INTO v_instance FROM public.workflow_instances
    WHERE entity_type='complaint' AND entity_id=_complaint_id AND status IN ('active','paused')
    ORDER BY started_at DESC LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'NO_ACTIVE_WORKFLOW'; END IF;

  IF _expected_updated_at IS NOT NULL AND v_instance.updated_at IS DISTINCT FROM _expected_updated_at THEN
    RAISE EXCEPTION 'STALE_STATE';
  END IF;

  SELECT * INTO v_step FROM public.approval_steps WHERE id=v_instance.current_step_id;
  SELECT * INTO v_action FROM public.approval_step_actions
    WHERE step_id=v_step.id AND action_key=_action_key AND is_enabled=true;
  IF NOT FOUND THEN RAISE EXCEPTION 'ACTION_NOT_ALLOWED_AT_STEP'; END IF;

  SELECT role::text INTO v_user_role FROM public.user_roles WHERE user_id=v_user LIMIT 1;
  IF array_length(v_action.allowed_role_slugs,1)>0
     AND NOT (v_action.allowed_role_slugs && public.user_workflow_role_slugs(v_user))
     AND NOT public.has_role(v_user,'super_admin'::app_role) THEN
    RAISE EXCEPTION 'ROLE_NOT_PERMITTED';
  END IF;

  FOR v_req IN SELECT * FROM jsonb_array_elements(v_action.required_fields) LOOP
    IF (v_req->>'required')::boolean IS TRUE AND (_payload -> (v_req->>'key')) IS NULL THEN
      RAISE EXCEPTION 'MISSING_REQUIRED_FIELD:%', v_req->>'key';
    END IF;
  END LOOP;

  v_kind := v_action.mutation_spec->>'kind';
  v_before := to_jsonb(v_complaint);

  IF v_kind='complaint_status' THEN
    UPDATE public.complaints SET status=v_action.mutation_spec->>'status', updated_at=now() WHERE id=_complaint_id;
  ELSIF v_kind='assign_investigator' THEN
    UPDATE public.complaints SET investigator_id=(_payload->>'investigator_id')::uuid, status='under_investigation', updated_at=now() WHERE id=_complaint_id;
  ELSIF v_kind='resolve_complaint' THEN
    UPDATE public.complaints SET status='resolved', resolution=COALESCE(_payload->>'resolution',resolution), resolution_notes=COALESCE(_payload->>'resolution',resolution_notes), resolved_at=now(), updated_at=now() WHERE id=_complaint_id;
  ELSIF v_kind='close_complaint' THEN
    UPDATE public.complaints SET status='closed', closure_reason=_payload->>'closure_reason', closed_at=now(), closed_by=v_user, updated_at=now() WHERE id=_complaint_id;
  ELSIF v_kind='escalate_to_enforcement' THEN
    IF (_payload->>'licensee_id') IS NOT NULL THEN
      UPDATE public.complaints SET licensee_id=(_payload->>'licensee_id')::uuid WHERE id=_complaint_id;
    END IF;
    INSERT INTO public.enforcement_actions (entity_id, case_number, enforcement_type, date_opened, status, description, findings, source_type, source_reference_id, opened_by)
    VALUES (
      (SELECT licensee_id FROM public.complaints WHERE id=_complaint_id),
      'ENF-'||to_char(now(),'YYYY')||'-'||lpad(nextval('public.enforcement_actions_seq')::text,5,'0'),
      'complaint_escalation', current_date,'open',
      'Escalated from complaint '||v_complaint.complaint_number,
      _payload->>'findings','complaint',_complaint_id,v_user
    ) RETURNING id INTO v_enf_id;
    UPDATE public.complaints SET enforcement_action_id=v_enf_id, updated_at=now() WHERE id=_complaint_id;
    INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'case_opened',v_user,_payload->>'findings');
  ELSIF v_kind IN ('enforcement_notice','enforcement_response','enforcement_decision','enforcement_payment','enforcement_appeal','enforcement_close','enforcement_withdraw') THEN
    v_enf_id := v_complaint.enforcement_action_id;
    IF v_enf_id IS NULL THEN RAISE EXCEPTION 'NO_ENFORCEMENT_CASE'; END IF;
    IF v_kind='enforcement_notice' THEN
      UPDATE public.enforcement_actions SET status='notice_issued', notice_issued_at=now(), updated_at=now() WHERE id=v_enf_id;
      INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'notice_issued',v_user,_payload->>'note');
    ELSIF v_kind='enforcement_response' THEN
      UPDATE public.enforcement_actions SET status='response_received', response_received_at=now(), response_summary=_payload->>'response_summary', updated_at=now() WHERE id=v_enf_id;
      INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'response_received',v_user,_payload->>'response_summary');
    ELSIF v_kind='enforcement_decision' THEN
      UPDATE public.enforcement_actions SET status='decided', decision_at=now(), decision_outcome=_payload->>'decision_outcome', decision_rationale=_payload->>'decision_rationale', penalty_amount=NULLIF(_payload->>'penalty_amount','')::numeric, updated_at=now() WHERE id=v_enf_id;
      INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'decision_recorded',v_user,_payload->>'decision_rationale');
    ELSIF v_kind='enforcement_payment' THEN
      UPDATE public.enforcement_actions SET penalty_paid_amount=COALESCE(penalty_paid_amount,0)+COALESCE(NULLIF(_payload->>'penalty_paid_amount','')::numeric,0), updated_at=now() WHERE id=v_enf_id;
      INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'payment_received',v_user,_payload->>'penalty_paid_amount');
    ELSIF v_kind='enforcement_appeal' THEN
      UPDATE public.enforcement_actions SET status='appealed', updated_at=now() WHERE id=v_enf_id;
      INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'appeal_filed',v_user,_payload->>'note');
    ELSIF v_kind='enforcement_close' THEN
      UPDATE public.enforcement_actions SET status='closed', closed_at=now(), closed_by=v_user, resolution_date=current_date, updated_at=now() WHERE id=v_enf_id;
      INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'case_closed',v_user,_payload->>'note');
      UPDATE public.complaints SET status='closed', closed_at=now(), closed_by=v_user, closure_reason=_payload->>'note', updated_at=now() WHERE id=_complaint_id;
    ELSIF v_kind='enforcement_withdraw' THEN
      UPDATE public.enforcement_actions SET status='withdrawn', closed_at=now(), closed_by=v_user, updated_at=now() WHERE id=v_enf_id;
      INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'case_withdrawn',v_user,_payload->>'note');
      UPDATE public.complaints SET status='closed', closed_at=now(), closed_by=v_user, closure_reason=_payload->>'note', updated_at=now() WHERE id=_complaint_id;
    END IF;
  END IF;

  SELECT * INTO v_complaint FROM public.complaints WHERE id=_complaint_id;
  v_after := to_jsonb(v_complaint);

  IF v_action.next_step_id IS NOT NULL THEN
    SELECT * INTO v_next_step FROM public.approval_steps WHERE id=v_action.next_step_id;

    IF v_action.next_assignee_rule->>'kind'='payload_user' THEN
      v_next_assignee := (_payload->>(v_action.next_assignee_rule->>'field'))::uuid;
    ELSIF v_action.next_assignee_rule->>'kind'='role' THEN
      v_next_role := v_action.next_assignee_rule->>'role';
    ELSIF v_action.next_assignee_rule->>'kind'='inherit_step' THEN
      IF v_next_step.assignment_rule->>'kind'='investigator' THEN
        v_next_assignee := v_complaint.investigator_id;
      ELSIF v_next_step.assignment_rule->>'kind'='role' THEN
        v_next_role := v_next_step.assignment_rule->>'role';
      END IF;
    END IF;

    UPDATE public.workflow_instances
      SET current_step_id=v_next_step.id, current_step_key=v_next_step.step_key,
          assigned_user_id=v_next_assignee, assigned_role=COALESCE(v_next_role,assigned_role),
          due_at=CASE WHEN v_next_step.sla_hours>0 THEN now()+(v_next_step.sla_hours||' hours')::interval ELSE NULL END,
          status=CASE WHEN v_next_step.is_terminal THEN 'completed' ELSE 'active' END,
          completed_at=CASE WHEN v_next_step.is_terminal THEN now() ELSE NULL END,
          updated_at=now()
      WHERE id=v_instance.id;
  END IF;

  INSERT INTO public.approval_actions (id, workflow_instance_id, step_id, action, action_type, actor_id, comments, entity_type, entity_id, responded_at)
  VALUES (v_history_id, v_instance.id, v_step.id, v_action.action_key, v_action.action_type, v_user, _payload->>'comments','complaint',_complaint_id, now());

  INSERT INTO public.audit_logs (entity_type, entity_id, action, user_id, metadata)
  VALUES ('complaint',_complaint_id,'complaint.'||_action_key,v_user,
    jsonb_build_object('before',v_before,'after',v_after,'action_key',_action_key,'workflow_instance',v_instance.id,'correlation_id',v_correlation,'payload',_payload));

  IF v_action.notification_event_key IS NOT NULL THEN
    IF v_action.complainant_visible AND v_complaint.complainant_id IS NOT NULL THEN
      INSERT INTO public.notification_outbox(event_key,entity_type,entity_id,recipient_user_id,channel,subject,body,payload,action_history_id,correlation_id)
      VALUES(v_action.notification_event_key,'complaint',_complaint_id,v_complaint.complainant_id,'in_app',
             'Complaint update: '||v_action.label,
             'Your complaint '||v_complaint.complaint_number||' — '||v_action.label,
             _payload,v_history_id,v_correlation)
      ON CONFLICT DO NOTHING;
      IF v_complaint.email IS NOT NULL THEN
        INSERT INTO public.notification_outbox(event_key,entity_type,entity_id,recipient_email,channel,subject,body,payload,action_history_id,correlation_id)
        VALUES(v_action.notification_event_key,'complaint',_complaint_id,v_complaint.email,'email',
               'Update on your complaint '||v_complaint.complaint_number,
               'Status: '||v_action.label,
               _payload,v_history_id,v_correlation)
        ON CONFLICT DO NOTHING;
      END IF;
    END IF;

    IF v_next_assignee IS NOT NULL THEN
      INSERT INTO public.notification_outbox(event_key,entity_type,entity_id,recipient_user_id,channel,subject,body,payload,action_history_id,correlation_id)
      VALUES(v_action.notification_event_key,'complaint',_complaint_id,v_next_assignee,'in_app',
             'Complaint assigned to you: '||v_complaint.complaint_number,v_action.label,
             _payload,v_history_id,v_correlation)
      ON CONFLICT DO NOTHING;
    END IF;

    IF v_action.licensee_visible AND v_complaint.licensee_id IS NOT NULL THEN
      INSERT INTO public.notification_outbox(event_key,entity_type,entity_id,recipient_user_id,channel,subject,body,payload,action_history_id,correlation_id)
      SELECT v_action.notification_event_key,'complaint',_complaint_id,p.id,'in_app',
             'Complaint update: '||v_complaint.complaint_number,v_action.label,
             _payload,v_history_id,v_correlation
      FROM public.profiles p WHERE p.licensee_id=v_complaint.licensee_id
      ON CONFLICT DO NOTHING;
    END IF;
  END IF;

  RETURN jsonb_build_object('ok',true,'complaint_id',_complaint_id,'action_key',_action_key,
    'new_status',v_complaint.status,'enforcement_action_id',v_complaint.enforcement_action_id,
    'workflow_instance_id',v_instance.id,'action_history_id',v_history_id);
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_complaint_available_actions(_complaint_id uuid)
 RETURNS TABLE(action_key text, label text, action_type text, require_comments boolean, required_fields jsonb, target_step_key text, sort_order integer, mutation_kind text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_user uuid := auth.uid(); v_complaint public.complaints%ROWTYPE; v_user_role text; v_step_id uuid;
BEGIN
  PERFORM public.complaint_scope_require(_complaint_id);
  IF v_user IS NULL THEN RETURN; END IF;
  SELECT * INTO v_complaint FROM public.complaints WHERE id=_complaint_id;
  IF NOT FOUND OR NOT public.has_complaint_perm(v_user,'view') THEN RETURN; END IF;

  SELECT current_step_id INTO v_step_id FROM public.workflow_instances
    WHERE entity_type='complaint' AND entity_id=_complaint_id AND status IN ('active','paused')
    ORDER BY started_at DESC LIMIT 1;
  IF v_step_id IS NULL THEN RETURN; END IF;

  SELECT role::text INTO v_user_role FROM public.user_roles WHERE user_id=v_user LIMIT 1;

  RETURN QUERY
  SELECT a.action_key, a.label, a.action_type, a.require_comments, a.required_fields,
         ns.step_key, a.sort_order, a.mutation_spec->>'kind'
  FROM public.approval_step_actions a
  LEFT JOIN public.approval_steps ns ON ns.id=a.next_step_id
  WHERE a.step_id=v_step_id AND a.is_enabled=true AND a.action_key IS NOT NULL
    AND (array_length(a.allowed_role_slugs,1) IS NULL OR array_length(a.allowed_role_slugs,1)=0
         OR a.allowed_role_slugs && public.user_workflow_role_slugs(v_user) OR public.has_role(v_user,'super_admin'::app_role))
  ORDER BY a.sort_order;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_complaint_tracking(_complaint_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_user uuid := auth.uid(); v_complaint public.complaints%ROWTYPE; v_is_internal boolean;
  v_instance public.workflow_instances%ROWTYPE; v_current_step public.approval_steps%ROWTYPE;
  v_steps jsonb; v_events jsonb; v_assignee_name text; v_staff boolean;
BEGIN
  PERFORM public.complaint_scope_require(_complaint_id);
  IF v_user IS NULL THEN RETURN jsonb_build_object('error','AUTH_REQUIRED'); END IF;
  SELECT * INTO v_complaint FROM public.complaints WHERE id=_complaint_id;
  v_staff := public.has_complaint_perm(v_user,'view');
  IF NOT FOUND OR NOT (v_staff OR public.external_can_access_complaint(v_user, _complaint_id, 'view')) THEN
    RETURN jsonb_build_object('error','FORBIDDEN');
  END IF;

  v_is_internal := v_staff AND public.is_internal_staff(v_user);

  SELECT * INTO v_instance FROM public.workflow_instances
    WHERE entity_type='complaint' AND entity_id=_complaint_id ORDER BY started_at DESC LIMIT 1;

  IF v_instance.id IS NOT NULL THEN
    SELECT * INTO v_current_step FROM public.approval_steps WHERE id=v_instance.current_step_id;
    SELECT full_name INTO v_assignee_name FROM public.profiles WHERE id=v_instance.assigned_user_id;
  END IF;

  SELECT jsonb_agg(jsonb_build_object('step_key',s.step_key,'label',COALESCE(s.public_label,s.name),
    'order',s.step_order,'is_current',s.id=v_instance.current_step_id,
    'is_terminal',s.is_terminal,'is_start',s.is_start) ORDER BY s.step_order) INTO v_steps
  FROM public.approval_steps s WHERE s.workflow_id=v_instance.workflow_id
    AND (v_is_internal OR s.complainant_visible OR s.licensee_visible);

  SELECT jsonb_agg(evt ORDER BY (evt->>'when') DESC) INTO v_events FROM (
    SELECT jsonb_build_object('source','workflow','when',aa.responded_at,
      'title',COALESCE(a.label,aa.action),
      'note',CASE WHEN v_is_internal THEN aa.comments ELSE NULL END,
      'actor',CASE WHEN v_is_internal THEN p.full_name ELSE NULL END) AS evt
    FROM public.approval_actions aa
    LEFT JOIN public.approval_step_actions a ON a.step_id=aa.step_id AND a.action_key=aa.action
    LEFT JOIN public.profiles p ON p.id=aa.actor_id
    WHERE aa.entity_type='complaint' AND aa.entity_id=_complaint_id
      AND (v_is_internal OR a.complainant_visible=true OR a.licensee_visible=true)
    UNION ALL
    SELECT jsonb_build_object('source','enforcement','when',e.created_at,
      'title',initcap(replace(e.event_type,'_',' ')),
      'note',CASE WHEN v_is_internal THEN e.note ELSE NULL END,
      'actor',CASE WHEN v_is_internal THEN p.full_name ELSE NULL END)
    FROM public.enforcement_case_events e LEFT JOIN public.profiles p ON p.id=e.actor_id
    WHERE e.case_id=v_complaint.enforcement_action_id
  ) x;

  RETURN jsonb_build_object(
    'complaint_number',v_complaint.complaint_number,'status',v_complaint.status,
    'current_step_key',v_current_step.step_key,
    'current_step_label',COALESCE(v_current_step.public_label,v_current_step.name),
    'assigned_user_name',CASE WHEN v_is_internal THEN v_assignee_name ELSE NULL END,
    'assigned_role',CASE WHEN v_is_internal THEN v_instance.assigned_role ELSE NULL END,
    'due_at',v_instance.due_at,'sla_status',v_instance.sla_status,
    'instance_updated_at',v_instance.updated_at,
    'steps',COALESCE(v_steps,'[]'::jsonb),
    'events',COALESCE(v_events,'[]'::jsonb),
    'is_internal',v_is_internal);
END;
$function$;

CREATE OR REPLACE FUNCTION public.link_complaint_licensee(_complaint_id uuid, _licensee_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  v_old uuid;
  v_name text;
BEGIN
  PERFORM public.complaint_scope_require(_complaint_id);
  IF actor IS NULL THEN RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '42501'; END IF;
  IF NOT (public.has_complaint_perm(actor, 'triage') OR public.has_complaint_perm(actor, 'escalate') OR public.has_complaint_perm(actor, 'assign')) THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;
  IF _licensee_id IS NULL THEN RAISE EXCEPTION 'Licensee is required'; END IF;
  SELECT name INTO v_name FROM public.licensees WHERE id = _licensee_id;
  IF v_name IS NULL THEN RAISE EXCEPTION 'Licensee not found'; END IF;

  SELECT licensee_id INTO v_old FROM public.complaints WHERE id = _complaint_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Complaint not found'; END IF;

  UPDATE public.complaints
     SET licensee_id = _licensee_id,
         updated_at = now()
   WHERE id = _complaint_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'licensee_linked', 'complaint', _complaint_id,
          jsonb_build_object('licensee_id', v_old),
          jsonb_build_object('licensee_id', _licensee_id, 'licensee_name', v_name));
END;
$function$;

CREATE OR REPLACE FUNCTION public.manual_escalate_complaint(_complaint_id uuid, _rule_key text, _target_tier text DEFAULT 'supervisor'::text, _severity text DEFAULT 'medium'::text, _notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_case_id uuid;
BEGIN
  PERFORM public.complaint_scope_require(_complaint_id);
  IF NOT public.has_complaint_perm(auth.uid(), 'triage')
     AND NOT public.has_complaint_perm(auth.uid(), 'escalate') THEN
    RAISE EXCEPTION 'permission_denied' USING ERRCODE = '42501';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.complaints WHERE id = _complaint_id) THEN
    RAISE EXCEPTION 'complaint_not_found' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.complaint_escalation_cases
    (complaint_id, rule_key, rule_label, target_tier, severity, trigger_reason, status)
  VALUES
    (_complaint_id, _rule_key, initcap(replace(_rule_key,'_',' ')), _target_tier, _severity,
     COALESCE(_notes, 'Manual escalation'), 'pending')
  ON CONFLICT (complaint_id, rule_key)
  WHERE status IN ('pending','acknowledged','escalated')
  DO UPDATE SET updated_at = now(), notes = COALESCE(EXCLUDED.trigger_reason, complaint_escalation_cases.notes)
  RETURNING id INTO v_case_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (auth.uid(), 'manual_escalate', 'complaint_escalation_cases', v_case_id::text,
          jsonb_build_object('status', 'pending'),
          jsonb_build_object('complaint_id', _complaint_id, 'rule_key', _rule_key, 'target_tier', _target_tier));

  RETURN v_case_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.resolve_complaint(_id uuid, _resolution text)
 RETURNS complaints
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  before_row public.complaints%ROWTYPE;
  after_row public.complaints%ROWTYPE;
BEGIN
  PERFORM public.complaint_scope_require(_id);
  IF actor IS NULL THEN RAISE EXCEPTION 'not authenticated' USING ERRCODE='28000'; END IF;
  IF NOT public.has_complaint_perm(actor, 'resolve') THEN
    RAISE EXCEPTION 'permission denied: complaint_management.resolve' USING ERRCODE='42501';
  END IF;
  IF _resolution IS NULL OR length(btrim(_resolution)) < 5 THEN
    RAISE EXCEPTION 'resolution notes required (min 5 chars)' USING ERRCODE='22023';
  END IF;
  SELECT * INTO before_row FROM public.complaints WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'complaint not found' USING ERRCODE='P0002'; END IF;
  IF before_row.status NOT IN ('submitted','under_investigation','resolved') THEN
    RAISE EXCEPTION 'invalid transition from % to resolved', before_row.status USING ERRCODE='22023';
  END IF;

  UPDATE public.complaints
     SET status = 'resolved',
         resolution = btrim(_resolution),
         resolved_at = COALESCE(resolved_at, now()),
         updated_at = now()
   WHERE id = _id
  RETURNING * INTO after_row;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'complaint.resolved', 'complaint', _id,
          jsonb_build_object('status', before_row.status),
          jsonb_build_object('status', after_row.status, 'resolution', after_row.resolution));
  RETURN after_row;
END;
$function$;

CREATE OR REPLACE FUNCTION public.resolve_complaint(_id uuid, _resolution text, _expected_updated_at timestamp with time zone)
 RETURNS complaints
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  before_row public.complaints%ROWTYPE;
  after_row  public.complaints%ROWTYPE;
BEGIN
  PERFORM public.complaint_scope_require(_id);
  IF actor IS NULL THEN RAISE EXCEPTION 'not authenticated' USING ERRCODE='28000'; END IF;
  IF NOT public.has_complaint_perm(actor, 'resolve') THEN
    RAISE EXCEPTION 'permission denied: complaint_management.resolve' USING ERRCODE='42501';
  END IF;
  IF _resolution IS NULL OR length(btrim(_resolution)) < 5 THEN
    RAISE EXCEPTION 'resolution notes required (min 5 chars)' USING ERRCODE='22023';
  END IF;
  PERFORM public._assert_complaint_fresh(_id, _expected_updated_at);
  SELECT * INTO before_row FROM public.complaints WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'complaint not found' USING ERRCODE='P0002'; END IF;
  IF before_row.status NOT IN ('submitted','under_investigation','resolved') THEN
    RAISE EXCEPTION 'invalid transition from % to resolved', before_row.status USING ERRCODE='22023';
  END IF;

  UPDATE public.complaints
     SET status = 'resolved',
         resolution = btrim(_resolution),
         resolved_at = COALESCE(resolved_at, now()),
         updated_at = now()
   WHERE id = _id
  RETURNING * INTO after_row;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'complaint.resolved', 'complaint', _id,
          jsonb_build_object('status', before_row.status),
          jsonb_build_object('status', after_row.status, 'resolution', after_row.resolution));
  RETURN after_row;
END;
$function$;

CREATE OR REPLACE FUNCTION public.resolve_complaint_entity_context(_complaint_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_c record;
  v_lic record;
  v_plu record;
  v_app record;
BEGIN
  PERFORM public.complaint_scope_require(_complaint_id);
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501';
  END IF;

  SELECT id, licensee_id, complainant_id INTO v_c
  FROM public.complaints WHERE id = _complaint_id;
  IF v_c.id IS NULL THEN
    RETURN jsonb_build_object('kind','none','source','not_found');
  END IF;

  IF NOT (
    public.has_complaint_perm(v_uid, 'view')
    OR public.external_can_access_complaint(v_uid, _complaint_id, 'view')
  ) THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;

  IF v_c.licensee_id IS NOT NULL THEN
    SELECT l.id, l.name, li.license_number
      INTO v_lic
      FROM public.licensees l
      LEFT JOIN public.licenses li ON li.id = l.license_id
     WHERE l.id = v_c.licensee_id;
    RETURN jsonb_build_object(
      'kind','licensed',
      'source','complaint.licensee_id',
      'licensee_id', v_c.licensee_id,
      'entity_name', v_lic.name,
      'license_number', v_lic.license_number
    );
  END IF;

  IF v_c.complainant_id IS NOT NULL THEN
    -- Licensed entity linked to the submitter's own profile
    SELECT l.id, l.name, li.license_number
      INTO v_lic
      FROM public.profiles p
      JOIN public.licensees l ON l.id = p.licensee_id
      LEFT JOIN public.licenses li ON li.id = l.license_id
     WHERE p.id = v_c.complainant_id
     LIMIT 1;

    IF v_lic.id IS NOT NULL THEN
      RETURN jsonb_build_object(
        'kind','licensed',
        'source','profile.licensee_id',
        'licensee_id', v_lic.id,
        'entity_name', v_lic.name,
        'license_number', v_lic.license_number
      );
    END IF;

    -- Licensed entity created from this applicant's approved application
    SELECT l.id, l.name, li.license_number
      INTO v_lic
      FROM public.licensees l
      LEFT JOIN public.licenses li ON li.id = l.license_id
     WHERE l.applicant_id = v_c.complainant_id
     ORDER BY (l.status = 'active') DESC, l.created_at DESC
     LIMIT 1;

    IF v_lic.id IS NOT NULL THEN
      RETURN jsonb_build_object(
        'kind','licensed',
        'source','licensee.applicant_id',
        'licensee_id', v_lic.id,
        'entity_name', v_lic.name,
        'license_number', v_lic.license_number
      );
    END IF;

    SELECT u.full_name, u.entity_name, u.status
      INTO v_plu
      FROM public.pre_license_users u
     WHERE u.id = v_c.complainant_id;

    IF v_plu.entity_name IS NOT NULL OR v_plu.full_name IS NOT NULL THEN
      SELECT a.application_number, a.status
        INTO v_app
        FROM public.applications a
       WHERE a.applicant_id = v_c.complainant_id
       ORDER BY (a.status = 'approved') DESC, a.created_at DESC
       LIMIT 1;

      RETURN jsonb_build_object(
        'kind','applicant',
        'source','pre_license_user',
        'entity_name', COALESCE(v_plu.entity_name, v_plu.full_name),
        'application_number', v_app.application_number,
        'application_status', v_app.status
      );
    END IF;
  END IF;

  RETURN jsonb_build_object('kind','none','source','unresolved');
END;
$function$;

CREATE OR REPLACE FUNCTION public.retry_complaint_triage(_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid();
BEGIN
  PERFORM public.complaint_scope_require(_id);
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  IF NOT public.has_complaint_perm(v_uid,'triage') THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;
  -- Mark for reprocessing; the edge function scheduler picks these up.
  UPDATE public.complaints
     SET triage_source = 'manual_retry', updated_at = now()
   WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid,'complaint.triage_retry_requested','complaint',_id, '{}'::jsonb);
END; $function$;

CREATE OR REPLACE FUNCTION public.start_complaint_investigation(_id uuid)
 RETURNS complaints
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  before_row public.complaints%ROWTYPE;
  after_row public.complaints%ROWTYPE;
BEGIN
  PERFORM public.complaint_scope_require(_id);
  IF actor IS NULL THEN RAISE EXCEPTION 'not authenticated' USING ERRCODE='28000'; END IF;
  IF NOT public.has_complaint_perm(actor, 'investigate') THEN
    RAISE EXCEPTION 'permission denied: complaint_management.investigate' USING ERRCODE='42501';
  END IF;
  SELECT * INTO before_row FROM public.complaints WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'complaint not found' USING ERRCODE='P0002'; END IF;
  IF before_row.status NOT IN ('submitted','under_investigation') THEN
    RAISE EXCEPTION 'invalid transition from % to under_investigation', before_row.status USING ERRCODE='22023';
  END IF;

  UPDATE public.complaints
     SET status = 'under_investigation',
         investigator_id = COALESCE(investigator_id, actor),
         acknowledged_at = COALESCE(acknowledged_at, now()),
         updated_at = now()
   WHERE id = _id
  RETURNING * INTO after_row;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'complaint.investigation_started', 'complaint', _id,
          jsonb_build_object('status', before_row.status),
          jsonb_build_object('status', after_row.status, 'investigator_id', after_row.investigator_id));
  RETURN after_row;
END;
$function$;

CREATE OR REPLACE FUNCTION public.start_complaint_investigation(_id uuid, _expected_updated_at timestamp with time zone)
 RETURNS complaints
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  before_row public.complaints%ROWTYPE;
  after_row  public.complaints%ROWTYPE;
BEGIN
  PERFORM public.complaint_scope_require(_id);
  IF actor IS NULL THEN RAISE EXCEPTION 'not authenticated' USING ERRCODE='28000'; END IF;
  IF NOT public.has_complaint_perm(actor, 'investigate') THEN
    RAISE EXCEPTION 'permission denied: complaint_management.investigate' USING ERRCODE='42501';
  END IF;
  PERFORM public._assert_complaint_fresh(_id, _expected_updated_at);
  SELECT * INTO before_row FROM public.complaints WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'complaint not found' USING ERRCODE='P0002'; END IF;
  IF before_row.status NOT IN ('submitted','under_investigation') THEN
    RAISE EXCEPTION 'invalid transition from % to under_investigation', before_row.status USING ERRCODE='22023';
  END IF;

  UPDATE public.complaints
     SET status = 'under_investigation',
         investigator_id = COALESCE(investigator_id, actor),
         acknowledged_at = COALESCE(acknowledged_at, now()),
         updated_at = now()
   WHERE id = _id
  RETURNING * INTO after_row;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'complaint.investigation_started', 'complaint', _id,
          jsonb_build_object('status', before_row.status),
          jsonb_build_object('status', after_row.status, 'investigator_id', after_row.investigator_id));
  RETURN after_row;
END;
$function$;

CREATE OR REPLACE FUNCTION public.transition_complaint_status(_id uuid, _new_status text, _reason text DEFAULT NULL::text, _expected_updated_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_current text;
BEGIN
  PERFORM public.complaint_scope_require(_id);
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  IF _new_status NOT IN ('submitted','under_investigation','resolved','closed') THEN
    RAISE EXCEPTION 'Invalid status' USING ERRCODE = '22023';
  END IF;
  IF NOT (public.has_complaint_perm(v_uid,'triage') OR public.has_complaint_perm(v_uid,'investigate') OR public.has_complaint_perm(v_uid,'close')) THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;
  PERFORM public._assert_complaint_fresh(_id, _expected_updated_at);
  SELECT status INTO v_current FROM public.complaints WHERE id = _id;
  IF v_current IS NULL THEN RAISE EXCEPTION 'Complaint not found' USING ERRCODE = 'P0002'; END IF;
  IF v_current = _new_status THEN RETURN; END IF;
  UPDATE public.complaints SET status = _new_status, updated_at = now() WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid, 'complaint.status_changed','complaint',_id,
          jsonb_build_object('from',v_current,'to',_new_status,'reason',_reason));
END; $function$;

CREATE OR REPLACE FUNCTION public.update_complaint_severity(_id uuid, _severity text, _reason text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_current text;
BEGIN
  PERFORM public.complaint_scope_require(_id);
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  IF _severity NOT IN ('low','medium','high','critical') THEN
    RAISE EXCEPTION 'Invalid severity: %', _severity USING ERRCODE = '22023';
  END IF;
  IF NOT public.has_complaint_perm(v_uid, 'triage') AND NOT public.has_complaint_perm(v_uid, 'investigate') THEN
    RAISE EXCEPTION 'Not permitted to change severity' USING ERRCODE = '42501';
  END IF;
  SELECT severity INTO v_current FROM public.complaints WHERE id = _id;
  IF v_current IS NULL THEN RAISE EXCEPTION 'Complaint not found' USING ERRCODE = 'P0002'; END IF;
  IF v_current = _severity THEN RETURN; END IF;
  IF _reason IS NULL OR length(trim(_reason)) < 5 THEN
    RAISE EXCEPTION 'Severity override reason (min 5 chars) is required' USING ERRCODE = '22023';
  END IF;
  UPDATE public.complaints
     SET severity = _severity,
         severity_override_reason = _reason,
         severity_overridden_by = v_uid,
         severity_overridden_at = now(),
         updated_at = now()
   WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid, 'complaint.severity_updated', 'complaint', _id,
          jsonb_build_object('from', v_current, 'to', _severity, 'reason', _reason));
END;
$function$;

CREATE OR REPLACE FUNCTION public.update_complaint_severity(_id uuid, _severity text, _reason text, _expected_updated_at timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_current text;
BEGIN
  PERFORM public.complaint_scope_require(_id);
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  IF _severity NOT IN ('low','medium','high','critical') THEN
    RAISE EXCEPTION 'Invalid severity: %', _severity USING ERRCODE = '22023';
  END IF;
  IF NOT public.has_complaint_perm(v_uid, 'triage') AND NOT public.has_complaint_perm(v_uid, 'investigate') THEN
    RAISE EXCEPTION 'Not permitted to change severity' USING ERRCODE = '42501';
  END IF;
  PERFORM public._assert_complaint_fresh(_id, _expected_updated_at);
  SELECT severity INTO v_current FROM public.complaints WHERE id = _id;
  IF v_current IS NULL THEN RAISE EXCEPTION 'Complaint not found' USING ERRCODE = 'P0002'; END IF;
  IF v_current = _severity THEN RETURN; END IF;
  IF _reason IS NULL OR length(trim(_reason)) < 5 THEN
    RAISE EXCEPTION 'Severity override reason (min 5 chars) is required' USING ERRCODE = '22023';
  END IF;
  UPDATE public.complaints
     SET severity = _severity,
         severity_override_reason = _reason,
         severity_overridden_by = v_uid,
         severity_overridden_at = now(),
         updated_at = now()
   WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid, 'complaint.severity_updated', 'complaint', _id,
          jsonb_build_object('from', v_current, 'to', _severity, 'reason', _reason));
END;
$function$;

CREATE OR REPLACE FUNCTION public.confirm_complaint_duplicate(_pair_id uuid, _parent_id uuid, _notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_pair record;
  v_child_regulator uuid;
  v_parent_regulator uuid;
BEGIN
  PERFORM public.complaint_scope_require(_parent_id);
  IF NOT public.complaint_duplicate_decision_allowed(auth.uid(), _pair_id) THEN
    RAISE EXCEPTION 'permission_denied' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_pair FROM public.complaint_duplicate_pairs WHERE id = _pair_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'pair_not_found' USING ERRCODE = 'P0002';
  END IF;

  IF _parent_id NOT IN (v_pair.primary_complaint_id, v_pair.candidate_complaint_id) THEN
    RAISE EXCEPTION 'parent_must_be_in_pair' USING ERRCODE = '22023';
  END IF;

  SELECT regulator_id INTO v_child_regulator FROM public.complaints
    WHERE id = CASE WHEN _parent_id = v_pair.primary_complaint_id THEN v_pair.candidate_complaint_id ELSE v_pair.primary_complaint_id END;
  SELECT regulator_id INTO v_parent_regulator FROM public.complaints WHERE id = _parent_id;

  IF v_child_regulator IS DISTINCT FROM v_parent_regulator THEN
    RAISE EXCEPTION 'regulator_mismatch' USING ERRCODE = '42501';
  END IF;

  UPDATE public.complaints
     SET parent_complaint_id = _parent_id,
         status = 'duplicate',
         updated_at = now()
   WHERE id = CASE WHEN _parent_id = v_pair.primary_complaint_id THEN v_pair.candidate_complaint_id ELSE v_pair.primary_complaint_id END;

  UPDATE public.complaint_duplicate_pairs
     SET status = 'confirmed',
         decided_at = now(),
         decided_by = auth.uid(),
         updated_at = now()
   WHERE id = _pair_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (auth.uid(), 'confirm_duplicate', 'complaint_duplicate_pairs', _pair_id::text,
          jsonb_build_object('status', 'confirmed'),
          jsonb_build_object('parent_complaint_id', _parent_id, 'notes', _notes));

  RETURN jsonb_build_object('pair_id', _pair_id, 'parent_complaint_id', _parent_id, 'status', 'confirmed');
END;
$function$;

CREATE OR REPLACE FUNCTION public.list_complaints(_filters jsonb DEFAULT '{}'::jsonb, _sort text DEFAULT 'created_at.desc'::text, _page integer DEFAULT 1, _page_size integer DEFAULT 25, _search text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_offset int; v_limit int; v_sort_col text; v_sort_dir text;
  v_total bigint; v_rows jsonb; v_is_internal boolean;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  v_is_internal := public.has_complaint_perm(v_uid,'view_all') OR public.has_complaint_perm(v_uid,'triage');
  v_limit := LEAST(GREATEST(COALESCE(_page_size,25),1),200);
  v_offset := GREATEST((COALESCE(_page,1)-1)*v_limit, 0);
  v_sort_col := split_part(_sort,'.',1);
  v_sort_dir := LOWER(COALESCE(NULLIF(split_part(_sort,'.',2),''),'desc'));
  IF v_sort_col NOT IN ('created_at','updated_at','severity','status','sla_due_at','complaint_number','priority') THEN
    v_sort_col := 'created_at';
  END IF;
  IF v_sort_dir NOT IN ('asc','desc') THEN v_sort_dir := 'desc'; END IF;

  WITH filtered AS (
    SELECT c.* FROM public.complaints c
     WHERE ((v_is_internal AND (public.is_super_admin(v_uid)
              OR public.complaint_read_within_portfolio(v_uid, c.regulator_id, c.licensee_id)))
            OR c.complainant_id = v_uid)
       AND (NULLIF(_filters->>'status','') IS NULL
            OR (_filters->>'status'='open' AND c.status IN ('submitted','under_investigation'))
            OR c.status = _filters->>'status')
       AND (NULLIF(_filters->>'severity','') IS NULL OR c.severity = _filters->>'severity')
       AND (NULLIF(_filters->>'priority','') IS NULL OR c.priority = _filters->>'priority')
       AND (NULLIF(_filters->>'complaint_type_id','') IS NULL OR c.complaint_type_id = (_filters->>'complaint_type_id')::uuid)
       AND (NULLIF(_filters->>'product_id','') IS NULL OR c.product_id = (_filters->>'product_id')::uuid)
       AND (NULLIF(_filters->>'channel_id','') IS NULL OR c.channel_id = (_filters->>'channel_id')::uuid)
       AND (NULLIF(_filters->>'conduct_risk_category_id','') IS NULL OR c.conduct_risk_category_id = (_filters->>'conduct_risk_category_id')::uuid)
       AND (NULLIF(_filters->>'assigned_team','') IS NULL OR c.assigned_team = _filters->>'assigned_team')
       AND (NULLIF(_filters->>'intake_source','') IS NULL OR c.intake_source = _filters->>'intake_source')
       AND (NULLIF(_filters->>'triage_override_status','') IS NULL OR c.triage_override_status = _filters->>'triage_override_status')
       AND (NULLIF(_filters->>'vulnerability_indicator','') IS NULL OR c.vulnerability_indicator = (_filters->>'vulnerability_indicator')::boolean)
       AND (NULLIF(_filters->>'licensee_id','') IS NULL OR c.licensee_id = (_filters->>'licensee_id')::uuid)
       AND (NULLIF(_filters->>'regulator_id','') IS NULL OR c.regulator_id = (_filters->>'regulator_id')::uuid)
       AND (NULLIF(_filters->>'date_from','') IS NULL OR c.created_at >= (_filters->>'date_from')::timestamptz)
       AND (NULLIF(_filters->>'date_to','')   IS NULL OR c.created_at <= (_filters->>'date_to')::timestamptz)
       AND (NULLIF(_filters->>'sla','') IS NULL
            OR public.complaint_sla_status(c.created_at,c.sla_due_at,c.sla_days,c.resolved_at) = _filters->>'sla')
       AND (NULLIF(_search,'') IS NULL
            OR c.complaint_number ILIKE '%'||_search||'%'
            OR c.subject ILIKE '%'||_search||'%'
            OR c.description ILIKE '%'||_search||'%'
            OR COALESCE(c.email,'') ILIKE '%'||_search||'%')
  ), paged AS (
    SELECT f.*, public.complaint_sla_status(f.created_at,f.sla_due_at,f.sla_days,f.resolved_at) AS sla_status
      FROM filtered f
     ORDER BY
       CASE WHEN v_sort_col='created_at' AND v_sort_dir='asc'  THEN f.created_at END ASC NULLS LAST,
       CASE WHEN v_sort_col='created_at' AND v_sort_dir='desc' THEN f.created_at END DESC NULLS LAST,
       CASE WHEN v_sort_col='updated_at' AND v_sort_dir='asc'  THEN f.updated_at END ASC NULLS LAST,
       CASE WHEN v_sort_col='updated_at' AND v_sort_dir='desc' THEN f.updated_at END DESC NULLS LAST,
       CASE WHEN v_sort_col='severity'   AND v_sort_dir='asc'  THEN f.severity   END ASC NULLS LAST,
       CASE WHEN v_sort_col='severity'   AND v_sort_dir='desc' THEN f.severity   END DESC NULLS LAST,
       CASE WHEN v_sort_col='status'     AND v_sort_dir='asc'  THEN f.status     END ASC NULLS LAST,
       CASE WHEN v_sort_col='status'     AND v_sort_dir='desc' THEN f.status     END DESC NULLS LAST,
       CASE WHEN v_sort_col='sla_due_at' AND v_sort_dir='asc'  THEN f.sla_due_at END ASC NULLS LAST,
       CASE WHEN v_sort_col='sla_due_at' AND v_sort_dir='desc' THEN f.sla_due_at END DESC NULLS LAST,
       CASE WHEN v_sort_col='complaint_number' AND v_sort_dir='asc'  THEN f.complaint_number END ASC NULLS LAST,
       CASE WHEN v_sort_col='complaint_number' AND v_sort_dir='desc' THEN f.complaint_number END DESC NULLS LAST,
       CASE WHEN v_sort_col='priority'   AND v_sort_dir='asc'  THEN f.priority END ASC NULLS LAST,
       CASE WHEN v_sort_col='priority'   AND v_sort_dir='desc' THEN f.priority END DESC NULLS LAST
     LIMIT v_limit OFFSET v_offset
  )
  SELECT (SELECT count(*) FROM filtered), COALESCE(jsonb_agg(to_jsonb(p.*)), '[]'::jsonb)
    INTO v_total, v_rows FROM paged p;

  RETURN jsonb_build_object('total',v_total,'page',GREATEST(_page,1),'page_size',v_limit,'rows',v_rows);
END;
$function$;
