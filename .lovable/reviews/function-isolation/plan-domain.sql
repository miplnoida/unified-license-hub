CREATE OR REPLACE FUNCTION public.supervisory_plan_scope_permits(_uid uuid,_entity_ids uuid[],_regulator_id uuid,_domain text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT CASE WHEN upper(COALESCE(_domain,'PRUDENTIAL')) IN ('AML_CFT','AML') THEN public.supervisory_plan_scope_permits(_uid,_entity_ids,_regulator_id)
 ELSE public.supervision_record_in_scope(_uid,_entity_ids,_regulator_id,NULL::uuid,_domain) END;
$$;
REVOKE ALL ON FUNCTION public.supervisory_plan_scope_permits(uuid,uuid[],uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.supervisory_plan_scope_permits(uuid,uuid[],uuid,text) TO authenticated,service_role;
CREATE OR REPLACE FUNCTION public.supervisory_plan_activity_set_status(_item_id uuid, _status text, _note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _i public.supervisory_plan_item; _p public.supervisory_plan; _s text := upper(btrim(COALESCE(_status,''))); _stage text;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE='42501'; END IF;
  SELECT * INTO _i FROM public.supervisory_plan_item WHERE id = _item_id FOR UPDATE;
  IF _i.id IS NULL THEN RAISE EXCEPTION 'not_found: planned activity' USING ERRCODE='22023'; END IF;
  SELECT * INTO _p FROM public.supervisory_plan WHERE id = _i.plan_id;
  IF NOT (public.is_super_admin(_uid) OR _i.owner_id = _uid
          OR (public.has_any_permission(_uid, ARRAY['supervisory_spine.edit','prudential_supervision.record_camels_assessment'])
              AND public.supervisory_plan_scope_permits(_uid, _p.entity_ids, _p.regulator_id, _p.domain_code))) THEN
    RAISE EXCEPTION 'not_authorized: only the assigned officer or a supervisor of this plan can update the activity' USING ERRCODE='42501'; END IF;
  IF _p.status NOT IN ('APPROVED','ACTIVE') THEN
    RAISE EXCEPTION 'plan_not_approved: activities start after the plan is approved' USING ERRCODE='22023'; END IF;
  IF _i.status IN ('COMPLETED','CANCELLED') THEN
    RAISE EXCEPTION 'activity_closed: this activity is already finished' USING ERRCODE='22023'; END IF;
  IF _s NOT IN ('IN_PROGRESS','COMPLETED') THEN RAISE EXCEPTION 'unsupported_status: %', _status USING ERRCODE='22023'; END IF;
  IF _s = 'COMPLETED' THEN
    IF length(btrim(COALESCE(_note,''))) < 10 THEN
      RAISE EXCEPTION 'outcome_required: record the outcome in at least 10 characters' USING ERRCODE='22023'; END IF;
    IF _i.examination_id IS NOT NULL THEN
      SELECT stage INTO _stage FROM public.examinations WHERE id = _i.examination_id;
      IF COALESCE(_stage,'') NOT IN ('closed','cancelled') THEN
        RAISE EXCEPTION 'examination_open: the linked examination is still open (%)', COALESCE(_stage,'no stage') USING ERRCODE='22023'; END IF;
    END IF;
  END IF;
  UPDATE public.supervisory_plan_item SET status = _s, completion_note = CASE WHEN _s='COMPLETED' THEN btrim(_note) ELSE completion_note END,
         completed_at = CASE WHEN _s='COMPLETED' THEN now() ELSE completed_at END,
         completed_by = CASE WHEN _s='COMPLETED' THEN _uid ELSE completed_by END, updated_at = now() WHERE id = _item_id;
  INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
  VALUES (_i.plan_id, CASE WHEN _s='COMPLETED' THEN 'ACTIVITY_COMPLETED' ELSE 'ACTIVITY_STARTED' END,
          COALESCE(NULLIF(btrim(COALESCE(_note,'')),''), _i.title), jsonb_build_object('item_id', _i.id, 'from', _i.status, 'to', _s), _uid);
  RETURN jsonb_build_object('id', _item_id, 'status', _s);
END $function$;
CREATE OR REPLACE FUNCTION public.supervisory_plan_change_decide(_change_id uuid, _decision text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _c public.supervisory_plan_change; _p public.supervisory_plan; _d text := lower(btrim(COALESCE(_decision,'')));
BEGIN
  _uid := public.supervisory_spine_require(ARRAY['supervisory_spine.approve','prudential_supervision.workflow_action']);
  SELECT * INTO _c FROM public.supervisory_plan_change WHERE id = _change_id FOR UPDATE;
  IF _c.id IS NULL THEN RAISE EXCEPTION 'not_found: plan change' USING ERRCODE='22023'; END IF;
  SELECT * INTO _p FROM public.supervisory_plan WHERE id = _c.plan_id;
  IF NOT public.supervisory_plan_scope_permits(_uid, _p.entity_ids, _p.regulator_id, _p.domain_code) THEN
    RAISE EXCEPTION 'not_authorized: plan outside your supervisory scope' USING ERRCODE='42501'; END IF;
  IF _c.status <> 'PENDING' THEN RAISE EXCEPTION 'change_decided: this change was already decided' USING ERRCODE='22023'; END IF;
  IF _d NOT IN ('approve','reject') THEN RAISE EXCEPTION 'unsupported_decision: %', _decision USING ERRCODE='22023'; END IF;
  IF _c.requested_by = _uid THEN
    RAISE EXCEPTION 'not_authorized: the officer who requested the change cannot decide it' USING ERRCODE='42501'; END IF;
  IF _d = 'reject' AND length(btrim(COALESCE(_reason,''))) < 10 THEN
    RAISE EXCEPTION 'reason_required: give a reason of at least 10 characters' USING ERRCODE='22023'; END IF;
  IF _p.status IN ('COMPLETED','CANCELLED') THEN
    RAISE EXCEPTION 'plan_closed: a % plan cannot be changed', lower(_p.status) USING ERRCODE='22023'; END IF;
  UPDATE public.supervisory_plan_change SET status = CASE WHEN _d='approve' THEN 'APPROVED' ELSE 'REJECTED' END,
         decided_by = _uid, decided_at = now(), decision_reason = NULLIF(btrim(COALESCE(_reason,'')),'') WHERE id = _change_id;
  IF _d = 'approve' THEN PERFORM public.supervisory_plan_change_apply(_change_id, _uid);
  ELSE
    INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
    VALUES (_c.plan_id, 'PLAN_CHANGE_REJECTED', btrim(_reason), jsonb_build_object('change_id', _c.id, 'change_type', _c.change_type, 'item_id', _c.item_id), _uid);
  END IF;
  PERFORM public.log_compliance_audit(CASE WHEN _d='approve' THEN 'APPROVE' ELSE 'REJECT' END,'supervisory_plan',_c.plan_id, _c.from_value, _c.to_value,
    'Supervisory plan ' || _p.reference || ': ' || lower(_c.change_type) || ' change ' || CASE WHEN _d='approve' THEN 'approved' ELSE 'rejected' END);
  RETURN jsonb_build_object('id', _change_id, 'status', CASE WHEN _d='approve' THEN 'APPROVED' ELSE 'REJECTED' END);
END $function$;
CREATE OR REPLACE FUNCTION public.supervisory_plan_change_request(_plan_id uuid, _item_id uuid, _change_type text, _new_owner_id uuid DEFAULT NULL::uuid, _new_due_date date DEFAULT NULL::date, _new_scope text DEFAULT NULL::text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _p public.supervisory_plan; _i public.supervisory_plan_item; _type text := upper(btrim(COALESCE(_change_type,'')));
        _from jsonb; _to jsonb; _id uuid; _direct boolean;
BEGIN
  _uid := public.supervisory_spine_require(ARRAY['supervisory_spine.edit','prudential_supervision.record_camels_assessment']);
  SELECT * INTO _p FROM public.supervisory_plan WHERE id = _plan_id;
  IF _p.id IS NULL THEN RAISE EXCEPTION 'not_found: plan' USING ERRCODE='22023'; END IF;
  IF NOT public.supervisory_plan_scope_permits(_uid, _p.entity_ids, _p.regulator_id, _p.domain_code) THEN
    RAISE EXCEPTION 'not_authorized: plan outside your supervisory scope' USING ERRCODE='42501'; END IF;
  IF _p.status IN ('COMPLETED','CANCELLED') THEN
    RAISE EXCEPTION 'plan_closed: a % plan cannot be changed', lower(_p.status) USING ERRCODE='22023'; END IF;
  IF _type NOT IN ('REASSIGN','DEFER','SCOPE') THEN
    RAISE EXCEPTION 'unsupported_change: %', _change_type USING ERRCODE='22023'; END IF;
  IF length(btrim(COALESCE(_reason,''))) < 10 THEN
    RAISE EXCEPTION 'reason_required: give a reason of at least 10 characters' USING ERRCODE='22023'; END IF;

  IF _type IN ('REASSIGN','DEFER') THEN
    SELECT * INTO _i FROM public.supervisory_plan_item WHERE id = _item_id AND plan_id = _plan_id;
    IF _i.id IS NULL THEN RAISE EXCEPTION 'not_found: planned activity' USING ERRCODE='22023'; END IF;
    IF _i.status IN ('COMPLETED','CANCELLED') THEN
      RAISE EXCEPTION 'activity_closed: a finished activity cannot be changed' USING ERRCODE='22023'; END IF;
  END IF;
  IF _type = 'REASSIGN' THEN
    IF _new_owner_id IS NULL OR _new_owner_id = _i.owner_id THEN
      RAISE EXCEPTION 'officer_required: choose a different officer' USING ERRCODE='22023'; END IF;
    IF NOT public.supervisory_plan_officer_eligible(_new_owner_id, _i.entity_id) THEN
      RAISE EXCEPTION 'officer_not_eligible: the officer must be a staff member responsible for that institution who can open supervisory plans' USING ERRCODE='22023'; END IF;
    _from := jsonb_build_object('owner_id', _i.owner_id); _to := jsonb_build_object('owner_id', _new_owner_id);
  ELSIF _type = 'DEFER' THEN
    IF _new_due_date IS NULL OR _i.due_date IS NULL OR _new_due_date <= _i.due_date THEN
      RAISE EXCEPTION 'due_date_invalid: the new date must be later than the current due date' USING ERRCODE='22023'; END IF;
    IF _p.target_completion IS NOT NULL AND _new_due_date > _p.target_completion THEN
      RAISE EXCEPTION 'due_date_invalid: the new date must fall inside the plan period' USING ERRCODE='22023'; END IF;
    _from := jsonb_build_object('due_date', _i.due_date); _to := jsonb_build_object('due_date', _new_due_date);
  ELSE
    IF length(btrim(COALESCE(_new_scope,''))) < 10 OR btrim(_new_scope) = btrim(COALESCE(_p.scope,'')) THEN
      RAISE EXCEPTION 'scope_required: describe the amended scope (at least 10 characters, different from the current scope)' USING ERRCODE='22023'; END IF;
    _item_id := NULL;
    _from := jsonb_build_object('scope', _p.scope); _to := jsonb_build_object('scope', btrim(_new_scope));
  END IF;
  IF EXISTS (SELECT 1 FROM public.supervisory_plan_change c WHERE c.plan_id = _plan_id AND c.status = 'PENDING'
              AND c.change_type = _type AND c.item_id IS NOT DISTINCT FROM _item_id) THEN
    RAISE EXCEPTION 'change_pending: the same change is already waiting for approval' USING ERRCODE='22023'; END IF;

  _direct := _p.status = 'DRAFT';
  INSERT INTO public.supervisory_plan_change(plan_id, item_id, change_type, from_value, to_value, reason, status, requested_by,
                                             decided_by, decided_at, decision_reason)
  VALUES (_plan_id, _item_id, _type, _from, _to, btrim(_reason), CASE WHEN _direct THEN 'APPROVED' ELSE 'PENDING' END, _uid,
          CASE WHEN _direct THEN _uid END, CASE WHEN _direct THEN now() END,
          CASE WHEN _direct THEN 'Draft plan: change applied by the preparer before submission.' END)
  RETURNING id INTO _id;
  INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
  VALUES (_plan_id, 'PLAN_CHANGE_REQUESTED', btrim(_reason),
          jsonb_build_object('change_id', _id, 'change_type', _type, 'item_id', _item_id, 'from', _from, 'to', _to), _uid);
  IF _direct THEN PERFORM public.supervisory_plan_change_apply(_id, _uid); END IF;
  PERFORM public.log_compliance_audit('UPDATE','supervisory_plan',_plan_id, _from, _to,
    'Supervisory plan ' || _p.reference || ': ' || lower(_type) || ' change ' || CASE WHEN _direct THEN 'applied' ELSE 'requested' END);
  RETURN jsonb_build_object('id', _id, 'status', CASE WHEN _direct THEN 'APPROVED' ELSE 'PENDING' END);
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
  IF NOT public.supervisory_plan_scope_permits(_uid, _p.entity_ids, _p.regulator_id, _p.domain_code) THEN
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
ALTER POLICY supervisory_plan_read ON public.supervisory_plan USING (is_super_admin(auth.uid()) OR ((NOT has_external_role(auth.uid())) AND ((has_any_permission(auth.uid(), ARRAY['supervisory_spine.view'::text, 'prudential_supervision.view'::text, 'aml_supervision.view'::text]) AND ((domain_code = 'AML_CFT'::text) OR supervisory_plan_scope_permits(auth.uid(), entity_ids, regulator_id, domain_code))) OR (has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AND regulatory_scope_allows(auth.uid(), 'market_conduct'::text, 'view'::text, regulator_id, sector_id, NULL::uuid, NULL::uuid, auth.uid())))));
