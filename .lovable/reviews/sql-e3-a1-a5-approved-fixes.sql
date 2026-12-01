-- A1 DEF-E3-29
CREATE OR REPLACE FUNCTION public.complaint_workflow_state(_complaint_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_wf uuid := public.mc_complaint_workflow_definition();
        i public.workflow_instances; s public.approval_steps; nx public.approval_steps;
        r jsonb; g jsonb; v_block text[] := '{}'; v_action text;
BEGIN
  PERFORM public.mc03_guard(_complaint_id,'view');
  SELECT * INTO i FROM public.workflow_instances
   WHERE workflow_id=v_wf AND entity_type='complaint' AND entity_id=_complaint_id
   ORDER BY started_at LIMIT 1;
  IF i.id IS NULL THEN RETURN jsonb_build_object('has_instance',false); END IF;
  SELECT * INTO s FROM public.approval_steps WHERE id=i.current_step_id;
  SELECT * INTO nx FROM public.approval_steps
   WHERE workflow_id=v_wf AND step_order > s.step_order AND step_key <> 'mc_referred_pending_outcome'
   ORDER BY step_order LIMIT 1;

  IF s.step_key='mc_jurisdiction_assessment' THEN
    v_action := 'Open jurisdiction assessment';
    IF EXISTS (SELECT 1 FROM public.complaint_jurisdiction_info_requests
                WHERE complaint_id=_complaint_id AND response_received_at IS NULL) THEN
      v_block := v_block || ARRAY['Waiting for jurisdiction information from the complainant'];
    END IF;
  ELSIF s.step_key='mc_triage_review' THEN
    v_action := 'Review triage recommendation';
  ELSIF s.step_key='mc_investigation_setup' THEN
    v_action := 'Prepare / review investigation plan';
    g := public.complaint_investigation_gate(_complaint_id);
    IF NOT (g->>'ok')::boolean THEN
      v_block := v_block || ARRAY(SELECT jsonb_array_elements_text(g->'blockers'));
    END IF;
  ELSIF s.step_key='mc_investigation_casework' THEN
    v_action := 'Continue investigation';
    r := public.complaint_investigation_readiness(_complaint_id);
    IF r->>'readiness' <> 'READY_FOR_OUTCOME_REVIEW' THEN
      v_block := v_block || ARRAY(SELECT jsonb_array_elements_text(r->'blockers'));
    END IF;
  ELSIF s.step_key='mc_outcome_review' THEN
    v_action := 'Record complaint outcome (MC-04)';
  ELSIF s.step_key='mc_referred_pending_outcome' THEN
    v_action := 'Record referral outcome (MC-04)';
  ELSE
    v_action := 'No action required';
  END IF;

  RETURN jsonb_build_object(
    'has_instance', true,
    'workflow_id', v_wf,
    'instance_id', i.id,
    'workflow_version_id', i.workflow_version_id,
    'status', i.status,
    'phase_key', s.step_key,
    'phase', s.name,
    'phase_description', s.description,
    'public_label', s.public_label,
    'with_whom', i.assigned_role,
    'assigned_user_id', i.assigned_user_id,
    'started_at', i.started_at,
    'phase_updated_at', i.updated_at,
    'operational_target', i.due_at,
    'sla_status', i.sla_status,
    'blockers', to_jsonb(v_block),
    'next_action', v_action,
    'what_happens_next', nx.name,
    'is_terminal', coalesce(s.is_terminal,false));
END $function$
;


-- A2 DEF-E3-30
CREATE OR REPLACE FUNCTION public.examination_create(_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _id uuid; _after jsonb; _eng text;
BEGIN
  _uid := public.conduct_require('prudential_supervision','manage_examination');
  IF nullif(_payload->>'entity_id','') IS NULL THEN
    RAISE EXCEPTION 'entity_id is required' USING ERRCODE='22023';
  END IF;

  _eng := upper(btrim(coalesce(nullif(_payload->>'engagement_type',''), nullif(_payload->>'examination_type',''), '')));
  IF _eng = '' THEN
    RAISE EXCEPTION 'an engagement type is required' USING ERRCODE='22023';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM jsonb_array_elements(public.supervisory_engagement_types()) AS t(v)
    WHERE t.v->>'value' = _eng
  ) THEN
    RAISE EXCEPTION 'engagement_type_not_canonical: % is not an official examination engagement type', _eng
      USING ERRCODE='22023';
  END IF;

  INSERT INTO public.examinations (entity_id, regulator_id, sector_id, title, examination_type, engagement_type,
        stage, risk_rating, period_under_review_start, period_under_review_end, fieldwork_start, fieldwork_end,
        lead_examiner_id, created_by, origin_provenance)
  VALUES ((_payload->>'entity_id')::uuid, nullif(_payload->>'regulator_id','')::uuid, nullif(_payload->>'sector_id','')::uuid,
          nullif(_payload->>'title',''), _eng, _eng,
          coalesce(nullif(_payload->>'stage',''),'planned'), nullif(_payload->>'risk_rating',''),
          nullif(_payload->>'period_under_review_start','')::date, nullif(_payload->>'period_under_review_end','')::date,
          nullif(_payload->>'fieldwork_start','')::date, nullif(_payload->>'fieldwork_end','')::date,
          coalesce(nullif(_payload->>'lead_examiner_id','')::uuid, _uid), _uid, 'GOVERNED')
  RETURNING id INTO _id;
  SELECT to_jsonb(e) INTO _after FROM public.examinations e WHERE e.id=_id;
  PERFORM public.prudential_audit_event('examination_created','examination',_id,
    NULL, _after, jsonb_build_object('examination_id',_id,'entity_id',(_payload->>'entity_id')::uuid),
    NULL, 'CREATE'::public.compliance_audit_action);
  RETURN _after;
END; $function$
;


-- A3 DEF-E3-32/33
CREATE OR REPLACE FUNCTION public.license_appealable_decisions(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'id', d.id, 'reference', d.decision_reference, 'decision_type', d.decision_type,
           'decision', d.decision, 'decided_at', d.decided_at, 'appeal_deadline', d.appeal_deadline)
         ORDER BY d.decided_at DESC), '[]'::jsonb)
    FROM public.license_decisions d
   WHERE d.license_id = _license_id
     AND COALESCE(d.appealable,false)
     AND (d.appeal_deadline IS NULL OR d.appeal_deadline >= current_date)
     AND NOT EXISTS (SELECT 1 FROM public.license_decision_appeals a
                      WHERE a.decision_id = d.id AND a.status NOT IN ('withdrawn','determined'))
     AND (NOT public.has_external_role(auth.uid())
          AND (public.is_internal_staff_user(auth.uid())
               OR (public.sec_is_internal_user(auth.uid())
                   AND public.has_permission(auth.uid(),'license_management','view')))
          AND public.can_read_license(auth.uid(), _license_id));
$function$
;


-- A3 DEF-E3-32/33
CREATE OR REPLACE FUNCTION public.license_decision_appeal_view(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'appeal', to_jsonb(ap),
           'decision', jsonb_build_object('id', d.id, 'reference', d.decision_reference,
             'decision_type', d.decision_type, 'decision', d.decision, 'decided_at', d.decided_at,
             'effective_date', d.effective_date, 'appeal_deadline', d.appeal_deadline,
             'appealable', d.appealable, 'rationale', d.rationale)
         ) ORDER BY ap.lodged_at DESC), '[]'::jsonb)
    FROM public.license_decision_appeals ap
    JOIN public.license_decisions d ON d.id = ap.decision_id
   WHERE ap.license_id = _license_id AND (NOT public.has_external_role(auth.uid())
          AND (public.is_internal_staff_user(auth.uid())
               OR (public.sec_is_internal_user(auth.uid())
                   AND public.has_permission(auth.uid(),'license_management','view')))
          AND public.can_read_license(auth.uid(), _license_id));
$function$
;


-- A4 DEF-E3-31
CREATE OR REPLACE FUNCTION public.license_variation_case(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'variation', to_jsonb(v),
           'items', COALESCE((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.created_at)
                                FROM public.license_variation_items i WHERE i.variation_id = v.id), '[]'::jsonb)
         ) ORDER BY v.requested_at DESC), '[]'::jsonb)
    FROM public.license_variations v
   WHERE v.license_id = _license_id
     AND (NOT public.has_external_role(auth.uid())
          AND (public.is_internal_staff_user(auth.uid())
               OR (public.sec_is_internal_user(auth.uid())
                   AND public.has_permission(auth.uid(),'license_management','view')))
          AND public.can_read_license(auth.uid(), _license_id));
$function$
;


-- A5 DEF-E3-46
DROP FUNCTION public.create_correspondence_thread(text, text, text, text, text, text, text, text, uuid, text[], text, text, text, uuid, text, boolean, jsonb);
CREATE OR REPLACE FUNCTION public.create_correspondence_thread(_subject text, _summary text, _sender_name text, _sender_org text DEFAULT NULL::text, _sender_email text DEFAULT NULL::text, _channel text DEFAULT 'email'::text, _category text DEFAULT 'General'::text, _priority text DEFAULT NULL::text, _licensee_id uuid DEFAULT NULL::uuid, _tags text[] DEFAULT '{}'::text[], _body text DEFAULT NULL::text, _thread_type text DEFAULT 'general_correspondence'::text, _source_type text DEFAULT NULL::text, _source_id uuid DEFAULT NULL::uuid, _source_reference text DEFAULT NULL::text, _is_entity_facing boolean DEFAULT true, _participants jsonb DEFAULT '[]'::jsonb, _captured_inbound boolean DEFAULT false)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_staff boolean;
  v_licensee uuid := _licensee_id;
  v_rule public.correspondence_routing_rules%ROWTYPE;
  v_priority text := COALESCE(_priority, 'normal');
  v_sla integer := 5;
  v_id uuid;
  v_actor text;
  v_entity_facing boolean := COALESCE(_is_entity_facing, true);
  v_module text;
  v_p jsonb;
  v_route jsonb;
  v_capture boolean := false;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '42501'; END IF;
  v_staff := public.is_internal_staff(v_user);
  IF NOT v_staff THEN
    v_licensee := public.user_licensee_id(v_user);
    IF v_licensee IS NULL THEN RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501'; END IF;
  END IF;
  IF _thread_type = 'internal_discussion' THEN v_entity_facing := false; END IF;
  IF _thread_type NOT IN ('general_correspondence', 'internal_discussion')
     AND _source_id IS NULL AND _source_reference IS NULL THEN
    RAISE EXCEPTION 'linked_case_required';
  END IF;
  IF _source_id IS NOT NULL AND NOT public.correspondence_case_readable(_source_type, _source_id, v_user) THEN
    RAISE EXCEPTION 'case_not_accessible' USING ERRCODE = '42501';
  END IF;
  v_actor := public.correspondence_actor_label(v_user);
  -- staff explicitly capturing correspondence received from an external sender
  v_capture := v_staff AND v_entity_facing AND COALESCE(_captured_inbound, false);
  v_module := public.correspondence_module_for(_source_type, _category, _thread_type);

  -- Routing decision (single source of truth: public.correspondence_route_decide)
  v_route := public.correspondence_route_decide(_category, _channel, _subject, v_priority);
  IF COALESCE((v_route->>'matched')::boolean, false) THEN
    SELECT * INTO v_rule FROM public.correspondence_routing_rules
     WHERE id = (v_route->>'rule_id')::uuid;
    v_sla := COALESCE((v_route->>'sla_days')::int, v_sla);
    IF _priority IS NULL THEN v_priority := COALESCE(v_route->>'priority', v_priority); END IF;
  END IF;

  INSERT INTO public.correspondence_threads (
    subject, summary, sender_name, sender_org, sender_email, channel, category,
    priority, licensee_id, tags, sla_days, sla_hours, due_at, retention_expires_at,
    assigned_unit, assigned_officer, status, created_by,
    thread_type, thread_state, source_type, source_id, source_reference,
    is_entity_facing, last_message_at, module
  ) VALUES (
    _subject, _summary, _sender_name, _sender_org, _sender_email, _channel, _category,
    v_priority, v_licensee, COALESCE(_tags, '{}'), v_sla, v_sla * 24,
    now() + (v_sla || ' days')::interval, now() + interval '7 years',
    v_rule.assign_unit, v_rule.assign_officer,
    CASE WHEN v_rule.id IS NOT NULL THEN 'assigned' ELSE 'received' END,
    v_user,
    COALESCE(_thread_type, 'general_correspondence'), 'open',
    _source_type, _source_id, _source_reference, v_entity_facing, now(), v_module
  ) RETURNING id INTO v_id;

  INSERT INTO public.correspondence_events (thread_id, actor_id, actor_name, actor_role, action, detail, visible_to_licensee)
  VALUES (v_id, v_user, v_actor, CASE WHEN v_staff THEN 'Staff' ELSE 'Licensee' END,
          'THREAD_CREATED',
          'Type: ' || COALESCE(_thread_type, 'general_correspondence') || ' · Module: ' || v_module || ' · Channel: ' || _channel,
          v_entity_facing);

  IF v_rule.id IS NOT NULL THEN
    INSERT INTO public.correspondence_events (thread_id, actor_id, actor_name, actor_role, action, detail, visible_to_licensee)
    VALUES (v_id, v_user, 'Routing Engine', 'System', 'THREAD_STATUS_CHANGED',
            'Routed to ' || v_rule.assign_unit || COALESCE(' -> ' || v_rule.assign_officer, '') || ' (rule: ' || v_rule.name || ')', false);
  END IF;

  INSERT INTO public.correspondence_thread_participants (thread_id, user_id, party_type, display_name, party_role, last_read_at, is_internal)
  VALUES (v_id, v_user, CASE WHEN v_staff THEN 'officer' ELSE 'entity' END, v_actor,
          CASE WHEN v_staff THEN 'Officer' ELSE 'Entity' END, now(), v_staff)
  ON CONFLICT (thread_id, user_id) DO NOTHING;

  IF _participants IS NOT NULL THEN
    FOR v_p IN SELECT * FROM jsonb_array_elements(_participants) LOOP
      INSERT INTO public.correspondence_thread_participants (thread_id, user_id, party_type, display_name, party_role, is_internal)
      VALUES (v_id,
              NULLIF(v_p->>'user_id', '')::uuid,
              COALESCE(v_p->>'party_type', 'officer'),
              COALESCE(v_p->>'display_name', 'Participant'),
              v_p->>'party_role',
              COALESCE((v_p->>'is_internal')::boolean,
                       CASE WHEN NULLIF(v_p->>'user_id','') IS NOT NULL
                            THEN public.is_internal_staff((v_p->>'user_id')::uuid) ELSE false END))
      ON CONFLICT (thread_id, user_id) DO NOTHING;
    END LOOP;
  END IF;

  IF _body IS NOT NULL AND length(TRIM(_body)) > 0 THEN
    INSERT INTO public.correspondence_messages (
      thread_id, direction, channel, subject, body, author_id, author_name, author_role,
      message_kind, delivery_status, is_internal_note
    ) VALUES (
      v_id, CASE WHEN v_staff AND NOT v_capture THEN 'outbound' ELSE 'inbound' END, _channel, _subject, _body, v_user,
      COALESCE(_sender_name, v_actor),
      CASE WHEN v_capture THEN 'External sender' WHEN v_staff THEN 'Staff' ELSE 'Licensee' END,
      CASE WHEN NOT v_entity_facing THEN 'internal'
           WHEN v_staff AND NOT v_capture THEN 'external_outbound' ELSE 'external_inbound' END,
      CASE WHEN v_capture THEN 'received' ELSE 'sent' END,
      NOT v_entity_facing
    );
  END IF;

  RETURN v_id;
END;
$function$
;

REVOKE ALL ON FUNCTION public.create_correspondence_thread(text, text, text, text, text, text, text, text, uuid, text[], text, text, text, uuid, text, boolean, jsonb, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_correspondence_thread(text, text, text, text, text, text, text, text, uuid, text[], text, text, text, uuid, text, boolean, jsonb, boolean) TO authenticated, service_role, app_certification_runner;
