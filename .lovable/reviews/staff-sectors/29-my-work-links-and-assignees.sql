CREATE OR REPLACE VIEW public.supervisory_work_item WITH (security_invoker=true) AS
 SELECT ((s.work_type || ':'::text) || (s.source_id)::text) AS work_key,
    s.work_type,
    wt.label AS work_type_label,
    wt.decision_point,
    s.source_object,
    s.source_id,
    s.reference,
    s.title,
    s.domain_code,
    s.entity_id,
    l.name AS entity_name,
    s.source_status,
    s.work_state,
    s.opened_at,
    s.due_date,
    ((s.due_date IS NOT NULL) AND (s.due_date < CURRENT_DATE)) AS is_overdue,
    ((s.due_date IS NOT NULL) AND (s.due_date >= CURRENT_DATE) AND (s.due_date <= (CURRENT_DATE + '7 days'::interval))) AS is_due_soon,
        CASE upper(COALESCE(s.raw_priority, ''::text))
            WHEN 'CRITICAL'::text THEN 'CRITICAL'::text
            WHEN 'SEVERE'::text THEN 'CRITICAL'::text
            WHEN 'URGENT'::text THEN 'CRITICAL'::text
            WHEN 'HIGH'::text THEN 'HIGH'::text
            WHEN 'MEDIUM'::text THEN 'MEDIUM'::text
            WHEN 'MODERATE'::text THEN 'MEDIUM'::text
            WHEN 'NORMAL'::text THEN 'MEDIUM'::text
            WHEN 'LOW'::text THEN 'LOW'::text
            WHEN 'ROUTINE'::text THEN 'ROUTINE'::text
            ELSE 'MEDIUM'::text
        END AS priority,
    s.maker_id,
    s.owner_id AS record_owner_id,
    s.team_id AS record_team_id,
    COALESCE(asg.assigned_to, s.owner_id) AS effective_owner_id,
    COALESCE(asg.assigned_team, s.team_id) AS effective_team_id,
    ((COALESCE(asg.assigned_to, s.owner_id) IS NULL) AND (COALESCE(asg.assigned_team, s.team_id) IS NULL)) AS is_unassigned,
    asg.assigned_to AS overlay_assigned_to,
    asg.assigned_team AS overlay_assigned_team,
    asg.note AS assignment_note,
        CASE s.work_type
            WHEN 'ASSESSMENT_DRAFTING'::text THEN
            CASE
                WHEN (s.domain_code = 'AML_CFT'::text) THEN ('/supervision/aml/assessments/'::text || (s.source_id)::text)
                ELSE ('/prudential/assessments/'::text || (s.source_id)::text)
            END
            WHEN 'ASSESSMENT_APPROVAL'::text THEN
            CASE
                WHEN (s.domain_code = 'AML_CFT'::text) THEN ('/supervision/aml/assessments/'::text || (s.source_id)::text)
                ELSE ('/prudential/assessments/'::text || (s.source_id)::text)
            END
            WHEN 'ATTENTION_PRIORITY_CONFIRMATION'::text THEN ('/conduct/attention/'::text || (s.source_id)::text)
            WHEN 'ATTENTION_DISPOSITION'::text THEN ('/conduct/attention/'::text || (s.source_id)::text)
            WHEN 'PLAN_APPROVAL'::text THEN (CASE WHEN s.domain_code = 'PRUDENTIAL'::text THEN '/supervision/plans/'::text ELSE '/conduct/plans/'::text END || (s.source_id)::text)
            WHEN 'PLAN_ITEM_DELIVERY'::text THEN COALESCE((CASE WHEN s.domain_code = 'PRUDENTIAL'::text THEN '/supervision/plans/'::text ELSE '/conduct/plans/'::text END || (SELECT pi.plan_id FROM public.supervisory_plan_item pi WHERE pi.id = s.source_id)::text), '/my-work'::text)
            WHEN 'INTERVENTION_DECISION'::text THEN ('/conduct/interventions/'::text || (s.source_id)::text)
            WHEN 'INTERVENTION_DELIVERY'::text THEN ('/conduct/interventions/'::text || (s.source_id)::text)
            WHEN 'EXAMINATION_STAGE_DECISION'::text THEN ('/supervision/examinations/'::text || (s.source_id)::text)
            WHEN 'EXAMINATION_DATA_REQUEST'::text THEN COALESCE(('/supervision/examinations/'::text || (SELECT dr.examination_id FROM public.examination_data_requests dr WHERE dr.id = s.source_id)::text || '?section=data-requests'::text), '/my-work'::text)
            WHEN 'FINDING_ISSUANCE'::text THEN ('/supervision/findings/'::text || (s.source_id)::text)
            WHEN 'FINDING_RESPONSE_REVIEW'::text THEN ('/supervision/findings/'::text || (s.source_id)::text)
            WHEN 'REMEDIATION_DECISION'::text THEN COALESCE(((('/supervision/findings/'::text || (ra.finding_id)::text) || '?action='::text) || (s.source_id)::text), '/my-work'::text)
            WHEN 'REMEDIATION_DELIVERY'::text THEN COALESCE(((('/supervision/findings/'::text || (ra.finding_id)::text) || '?action='::text) || (s.source_id)::text), '/my-work'::text)
            WHEN 'REASSESSMENT_FULFILMENT'::text THEN
            CASE
                WHEN (s.entity_id IS NOT NULL) THEN ('/entities/'::text || (s.entity_id)::text)
                ELSE '/my-work'::text
            END
            WHEN 'ESCALATION_RESPONSE'::text THEN '/admin/escalations'::text
            WHEN 'ENFORCEMENT_REFERRAL_REVIEW'::text THEN ('/enforcement/'::text || (s.source_id)::text)
            WHEN 'APPLICATION_ASSESSMENT'::text THEN ('/licensing/applications/'::text || (s.source_id)::text)
            WHEN 'COMPLAINT_HANDLING'::text THEN ('/complaints/'::text || (s.source_id)::text)
            WHEN 'COMPLAINT_INVESTIGATION_TASK'::text THEN '/complaints'::text
            WHEN 'PROVIDER_SUBMISSION_ACCEPTANCE'::text THEN ('/admin/people-access?provider_package='::text || (s.source_id)::text)
            ELSE '/my-work'::text
        END AS route,
    wt.sort_order
   FROM ((((supervisory_work_item_source s
     JOIN supervisory_work_type wt ON (((wt.code = s.work_type) AND wt.is_active)))
     LEFT JOIN supervisory_work_assignment asg ON ((asg.work_key = ((s.work_type || ':'::text) || (s.source_id)::text))))
     LEFT JOIN licensees l ON ((l.id = s.entity_id)))
     LEFT JOIN supervisory_remediation_action ra ON (((s.work_type = ANY (ARRAY['REMEDIATION_DECISION'::text, 'REMEDIATION_DELIVERY'::text])) AND (ra.id = s.source_id))));

CREATE OR REPLACE FUNCTION public.staff_work_item_assignee_ok(_user uuid, _work_type text, _domain text, _source_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE mods text[]; m text; sc jsonb; fn uuid; ents uuid[]:=CASE WHEN _entity_id IS NULL THEN '{}'::uuid[] ELSE ARRAY[_entity_id] END; reg uuid; sec uuid;
BEGIN
 IF upper(COALESCE(_domain,'')) IN ('AML_CFT','AML') OR public.is_super_admin(_user) THEN RETURN true; END IF;
 IF _work_type='APPLICATION_ASSESSMENT' THEN RETURN public.application_within_responsibility(_user,_source_id); END IF;
 -- An item may name no area or institution of its own: use the record behind it.
 IF _work_type LIKE 'EXAMINATION%' AND upper(COALESCE(_domain,'CROSS_DOMAIN'))='CROSS_DOMAIN' THEN _domain:='PRUDENTIAL'; END IF;
 IF _work_type IN ('PLAN_APPROVAL','PLAN_ITEM_DELIVERY') THEN
  SELECT p.entity_ids,p.regulator_id,p.sector_id,COALESCE(p.domain_code,'PRUDENTIAL') INTO ents,reg,sec,_domain FROM public.supervisory_plan p WHERE p.id=COALESCE((SELECT i.plan_id FROM public.supervisory_plan_item i WHERE i.id=_source_id),_source_id);
  IF upper(_domain) IN ('AML_CFT','AML') THEN RETURN true; END IF;
 END IF;
 -- Supervision work stays inside the chosen person's authorised regulators and institutions.
 IF upper(COALESCE(_domain,'')) IN ('PRUDENTIAL','CONDUCT','MARKET_CONDUCT') AND _work_type NOT LIKE 'COMPLAINT%' AND _work_type NOT LIKE 'ENFORCEMENT%'
    AND (cardinality(COALESCE(ents,'{}'))>0 OR reg IS NOT NULL OR sec IS NOT NULL) AND NOT public.supervision_record_in_scope(_user,ents,reg,sec,_domain) THEN RETURN false; END IF;
 IF _work_type='COMPLAINT_HANDLING' AND EXISTS(SELECT 1 FROM public.complaints c WHERE c.id=_source_id AND NOT public.complaint_read_within_portfolio(_user,c.regulator_id,c.licensee_id)) THEN RETURN false; END IF;
 IF _work_type='COMPLAINT_INVESTIGATION_TASK' AND EXISTS(SELECT 1 FROM public.complaint_investigation_tasks t JOIN public.complaints c ON c.id=t.complaint_id WHERE t.id=_source_id AND NOT public.complaint_read_within_portfolio(_user,c.regulator_id,c.licensee_id)) THEN RETURN false; END IF;
 IF _work_type LIKE 'ENFORCEMENT%' AND _entity_id IS NOT NULL AND NOT public.can_read_enforcement(_user,_entity_id) THEN RETURN false; END IF;
 mods:=CASE WHEN _work_type LIKE 'COMPLAINT%' THEN ARRAY['complaint_management'] WHEN _work_type LIKE 'ENFORCEMENT%' THEN ARRAY['enforcement_management']
   WHEN upper(COALESCE(_domain,'')) IN ('CONDUCT','MARKET_CONDUCT') THEN ARRAY['market_conduct']
   WHEN upper(COALESCE(_domain,''))='PRUDENTIAL' AND _work_type LIKE 'EXAMINATION%' THEN ARRAY['inspection_management','prudential_supervision']
   WHEN upper(COALESCE(_domain,''))='PRUDENTIAL' THEN ARRAY['prudential_supervision','inspection_management'] END;
 IF mods IS NULL THEN RETURN true; END IF;
 IF _entity_id IS NOT NULL THEN sc:=public.entity_regulatory_scope(_entity_id); END IF;
 FOREACH m IN ARRAY mods LOOP
  IF NOT EXISTS(SELECT 1 FROM public.sec_user_permissions(_user) up WHERE up.module_key=m) AND cardinality(mods)>1 THEN CONTINUE; END IF;
  fn:=public.staff_module_function(m);
  IF NOT public.staff_function_ended(_user,fn) AND (_entity_id IS NULL OR public.staff_portfolio_allows(_user,NULLIF(sc->>'regulator_id','')::uuid,fn,NULLIF(sc->>'sector_id','')::uuid,NULLIF(sc->>'sub_sector_id','')::uuid,_entity_id)) THEN RETURN true; END IF;
 END LOOP;
 -- nobody's area applies through a permission: only the ended rule matters
 RETURN cardinality(mods)>1 AND NOT EXISTS(SELECT 1 FROM public.sec_user_permissions(_user) up WHERE up.module_key=ANY(mods));
END $function$;

CREATE OR REPLACE FUNCTION public.examination_create_from_plan(_item_id uuid, _payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _i public.supervisory_plan_item; _p public.supervisory_plan; _name text; _r jsonb; _id uuid; _lead uuid;
BEGIN
  _uid := public.conduct_require('prudential_supervision','manage_examination');
  SELECT * INTO _i FROM public.supervisory_plan_item WHERE id = _item_id FOR UPDATE;
  IF _i.id IS NULL THEN RAISE EXCEPTION 'not_found: planned activity' USING ERRCODE='22023'; END IF;
  SELECT * INTO _p FROM public.supervisory_plan WHERE id = _i.plan_id;
  IF NOT public.supervisory_plan_scope_permits(_uid, _p.entity_ids, _p.regulator_id) THEN
    RAISE EXCEPTION 'not_authorized: plan outside your supervisory scope' USING ERRCODE='42501'; END IF;
  IF upper(COALESCE(_p.domain_code,'PRUDENTIAL')) <> 'PRUDENTIAL' THEN
    RAISE EXCEPTION 'unsupported_plan: only prudential plans open examinations here' USING ERRCODE='22023'; END IF;
  IF _p.status NOT IN ('APPROVED','ACTIVE') THEN
    RAISE EXCEPTION 'plan_not_approved: the plan must be approved before an examination is opened from it' USING ERRCODE='22023'; END IF;
  IF _i.entity_id IS NULL OR _i.engagement_type IS NULL THEN
    RAISE EXCEPTION 'activity_not_examinable: this activity names no institution or activity type' USING ERRCODE='22023'; END IF;
  IF _i.examination_id IS NOT NULL THEN
    RAISE EXCEPTION 'examination_already_opened: this activity already has an examination' USING ERRCODE='22023'; END IF;
  IF _i.status IN ('COMPLETED','CANCELLED') THEN
    RAISE EXCEPTION 'activity_closed: this activity is completed or cancelled' USING ERRCODE='22023'; END IF;
  _lead := NULLIF(_payload->>'lead_examiner_id','')::uuid;
  IF _lead IS NULL THEN RAISE EXCEPTION 'lead_examiner_required: choose the lead examiner' USING ERRCODE='22023'; END IF;
  SELECT name INTO _name FROM public.licensees WHERE id = _i.entity_id;
  _r := public.examination_create(jsonb_build_object(
          'entity_id', _i.entity_id, 'engagement_type', _i.engagement_type,
          'title', COALESCE(NULLIF(btrim(_payload->>'title'),''), _name || ' - ' || COALESCE(_p.period_label,'') || ' planned examination'),
          'lead_examiner_id', _lead,
          'period_under_review_start', _payload->>'period_under_review_start', 'period_under_review_end', _payload->>'period_under_review_end',
          'fieldwork_start', _payload->>'fieldwork_start', 'fieldwork_end', _payload->>'fieldwork_end'));
  _id := (_r->>'id')::uuid;
  UPDATE public.examinations SET plan_id = _p.id, plan_item_id = _i.id, domain_code = COALESCE(domain_code, 'PRUDENTIAL') WHERE id = _id;
  UPDATE public.supervisory_plan_item SET examination_id = _id, status = 'IN_PROGRESS', updated_at = now() WHERE id = _i.id;
  INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
  VALUES (_p.id, 'EXAMINATION_OPENED', 'Examination ' || COALESCE(_r->>'reference','') || ' opened for ' || COALESCE(_name,'the institution') || '.',
          jsonb_build_object('item_id', _i.id, 'examination_id', _id, 'reference', _r->>'reference', 'lead_examiner_id', _lead), _uid);
  INSERT INTO public.examination_events(examination_id, event_type, actor_id, notes, metadata)
  VALUES (_id, 'opened_from_plan', _uid, 'Opened from supervisory plan ' || COALESCE(_p.reference,''),
          jsonb_build_object('plan_id', _p.id, 'plan_reference', _p.reference, 'plan_item_id', _i.id));
  PERFORM public.create_notification(_lead, 'Examination assigned',
    'You are lead examiner of ' || COALESCE(_r->>'reference','an examination') || ' (' || COALESCE(_name,'') || '), opened from plan ' || COALESCE(_p.reference,'') || '.',
    'info', 'examination', _id::text);
  RETURN jsonb_build_object('id', _id, 'reference', _r->>'reference', 'plan_id', _p.id);
END $function$;
