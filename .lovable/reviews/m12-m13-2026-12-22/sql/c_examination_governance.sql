
-- Modules 12-13: examination opened from an approved plan, governed scope approval,
-- institution response to information requests, exit meeting and closure gates.
ALTER TABLE public.examinations ADD COLUMN IF NOT EXISTS plan_id uuid REFERENCES public.supervisory_plan(id);
ALTER TABLE public.examinations ADD COLUMN IF NOT EXISTS plan_item_id uuid REFERENCES public.supervisory_plan_item(id);
ALTER TABLE public.examination_data_requests ADD COLUMN IF NOT EXISTS responded_at timestamptz;
ALTER TABLE public.examination_data_requests ADD COLUMN IF NOT EXISTS responded_by uuid;
ALTER TABLE public.examination_data_requests ADD COLUMN IF NOT EXISTS response_document_ids uuid[] NOT NULL DEFAULT '{}'::uuid[];
ALTER TABLE public.examination_scoping ADD COLUMN IF NOT EXISTS last_edited_by uuid;

CREATE OR REPLACE FUNCTION public.examination_is_prudential(_examination_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT COALESCE((SELECT upper(COALESCE(e.domain_code,'PRUDENTIAL')) = 'PRUDENTIAL' FROM public.examinations e WHERE e.id = _examination_id), false);
$f$;

CREATE OR REPLACE FUNCTION public.examination_lead_eligible(_lead uuid, _entity_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT _lead IS NOT NULL
     AND public.is_internal_staff(_lead)
     AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _lead AND p.status = 'active')
     AND (public.is_super_admin(_lead)
          OR ((public.can_act_on_examination(_lead, 'edit') OR public.can_act_on_examination(_lead, 'workflow_action'))
              AND public.user_has_entity_assignment(_lead, _entity_id)));
$f$;

CREATE OR REPLACE FUNCTION public.examination_eligible_leads(_entity_id uuid)
 RETURNS TABLE(user_id uuid, full_name text) LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT p.id, COALESCE(p.full_name, p.email)
    FROM public.profiles p
   WHERE public.supervisory_entity_scope_permits(auth.uid(), _entity_id)
     AND public.can_act_on_examination(auth.uid(), 'view')
     AND NOT public.is_super_admin(p.id)
     AND public.examination_lead_eligible(p.id, _entity_id)
   ORDER BY 2;
$f$;

-- DEF-E3-76 / DEF-E3-64: no creation path can skip institution scope, initial stage, regulator or lead eligibility.
CREATE OR REPLACE FUNCTION public.examination_creation_guard()
 RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE _uid uuid := auth.uid(); _reg uuid; _sector uuid;
BEGIN
  IF _uid IS NULL THEN RETURN NEW; END IF;
  IF upper(COALESCE(NEW.domain_code,'PRUDENTIAL')) <> 'PRUDENTIAL' THEN RETURN NEW; END IF;
  IF NEW.entity_id IS NULL THEN RAISE EXCEPTION 'entity_id is required' USING ERRCODE='22023'; END IF;
  IF NOT public.is_super_admin(_uid) AND NOT public.supervisory_entity_scope_permits(_uid, NEW.entity_id) THEN
    RAISE EXCEPTION 'not_authorized: institution outside your supervisory scope' USING ERRCODE='42501'; END IF;
  IF COALESCE(NEW.stage,'planned') <> 'planned' THEN
    RAISE EXCEPTION 'invalid_initial_stage: a new examination starts at the planned stage' USING ERRCODE='22023'; END IF;
  NEW.stage := 'planned';
  SELECT l.lead_regulator_id, l.sector_id INTO _reg, _sector FROM public.licensees l WHERE l.id = NEW.entity_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found: institution' USING ERRCODE='22023'; END IF;
  NEW.regulator_id := COALESCE(_reg, NEW.regulator_id);
  NEW.sector_id := COALESCE(_sector, NEW.sector_id);
  IF NOT public.examination_lead_eligible(NEW.lead_examiner_id, NEW.entity_id) THEN
    RAISE EXCEPTION 'lead_examiner_not_eligible: the lead examiner must be an examiner responsible for this institution' USING ERRCODE='22023'; END IF;
  RETURN NEW;
END $f$;
DROP TRIGGER IF EXISTS trg_examination_creation_guard ON public.examinations;
CREATE TRIGGER trg_examination_creation_guard BEFORE INSERT ON public.examinations
  FOR EACH ROW EXECUTE FUNCTION public.examination_creation_guard();

CREATE OR REPLACE FUNCTION public.examination_create_from_plan(_item_id uuid, _payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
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
  UPDATE public.examinations SET plan_id = _p.id, plan_item_id = _i.id WHERE id = _id;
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
END $f$;

-- Writes on examination child records need institution scope, not only the general permission.
CREATE OR REPLACE FUNCTION public.examination_child_write_allowed(_uid uuid, _examination_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT NOT public.examination_is_prudential(_examination_id)
      OR public.examination_action_allowed(_uid, _examination_id, 'edit', false)
      OR public.examination_action_allowed(_uid, _examination_id, 'workflow_action', false);
$f$;

DROP POLICY IF EXISTS examination_scoping_scope_insert ON public.examination_scoping;
CREATE POLICY examination_scoping_scope_insert ON public.examination_scoping AS RESTRICTIVE FOR INSERT TO authenticated WITH CHECK (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_scoping_scope_update ON public.examination_scoping;
CREATE POLICY examination_scoping_scope_update ON public.examination_scoping AS RESTRICTIVE FOR UPDATE TO authenticated USING (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_scoping_scope_delete ON public.examination_scoping;
CREATE POLICY examination_scoping_scope_delete ON public.examination_scoping AS RESTRICTIVE FOR DELETE TO authenticated USING (public.examination_child_write_allowed(auth.uid(), examination_id));

DROP POLICY IF EXISTS examination_data_requests_scope_insert ON public.examination_data_requests;
CREATE POLICY examination_data_requests_scope_insert ON public.examination_data_requests AS RESTRICTIVE FOR INSERT TO authenticated WITH CHECK (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_data_requests_scope_update ON public.examination_data_requests;
CREATE POLICY examination_data_requests_scope_update ON public.examination_data_requests AS RESTRICTIVE FOR UPDATE TO authenticated USING (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_data_requests_scope_delete ON public.examination_data_requests;
CREATE POLICY examination_data_requests_scope_delete ON public.examination_data_requests AS RESTRICTIVE FOR DELETE TO authenticated USING (public.examination_child_write_allowed(auth.uid(), examination_id));

DROP POLICY IF EXISTS examination_exit_meetings_scope_insert ON public.examination_exit_meetings;
CREATE POLICY examination_exit_meetings_scope_insert ON public.examination_exit_meetings AS RESTRICTIVE FOR INSERT TO authenticated WITH CHECK (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_exit_meetings_scope_update ON public.examination_exit_meetings;
CREATE POLICY examination_exit_meetings_scope_update ON public.examination_exit_meetings AS RESTRICTIVE FOR UPDATE TO authenticated USING (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_exit_meetings_scope_delete ON public.examination_exit_meetings;
CREATE POLICY examination_exit_meetings_scope_delete ON public.examination_exit_meetings AS RESTRICTIVE FOR DELETE TO authenticated USING (public.examination_child_write_allowed(auth.uid(), examination_id));

-- DEF-E3-55: the scope is approved by an officer who neither prepared nor last edited it.
CREATE OR REPLACE FUNCTION public.examination_scoping_guard()
 RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE _uid uuid := auth.uid(); _changed boolean; _approving boolean;
BEGIN
  IF _uid IS NULL OR NOT public.examination_is_prudential(NEW.examination_id) THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' THEN
    _changed := (NEW.objectives, NEW.risk_focus_areas, NEW.legal_basis, NEW.scope_exclusions, NEW.budget_days, NEW.methodology)
                IS DISTINCT FROM (OLD.objectives, OLD.risk_focus_areas, OLD.legal_basis, OLD.scope_exclusions, OLD.budget_days, OLD.methodology);
    IF OLD.approved_at IS NOT NULL THEN
      IF _changed OR NEW.approved_at IS DISTINCT FROM OLD.approved_at OR NEW.approved_by IS DISTINCT FROM OLD.approved_by THEN
        RAISE EXCEPTION 'scope_already_approved: the approved scope cannot be changed' USING ERRCODE='22023'; END IF;
      NEW.prepared_by := OLD.prepared_by; NEW.prepared_at := OLD.prepared_at; NEW.last_edited_by := OLD.last_edited_by;
      RETURN NEW;
    END IF;
    NEW.prepared_by := COALESCE(OLD.prepared_by, _uid); NEW.prepared_at := COALESCE(OLD.prepared_at, now());
    NEW.last_edited_by := CASE WHEN _changed THEN _uid ELSE OLD.last_edited_by END;
  ELSE
    _changed := true;
    NEW.prepared_by := _uid; NEW.prepared_at := now(); NEW.last_edited_by := _uid;
  END IF;
  _approving := NEW.approved_at IS NOT NULL OR NEW.approved_by IS NOT NULL;
  IF _approving THEN
    IF _changed THEN
      RAISE EXCEPTION 'scope_changed_on_approval: save the scope first; a different officer then approves it' USING ERRCODE='22023'; END IF;
    IF NOT (public.is_super_admin(_uid) OR (public.can_act_on_examination(_uid, 'workflow_action')
            AND public.examination_action_allowed(_uid, NEW.examination_id, 'workflow_action', false))) THEN
      RAISE EXCEPTION 'not_authorized: examination approval authority for this institution is required' USING ERRCODE='42501'; END IF;
    IF _uid = NEW.prepared_by OR _uid = NEW.last_edited_by THEN
      RAISE EXCEPTION 'not_authorized: the scope must be approved by an officer who did not prepare or edit it' USING ERRCODE='42501'; END IF;
    IF length(btrim(COALESCE(NEW.objectives,''))) < 10 OR COALESCE(cardinality(NEW.risk_focus_areas),0) = 0 THEN
      RAISE EXCEPTION 'scope_incomplete: record the objectives and at least one risk focus area before approval' USING ERRCODE='22023'; END IF;
    NEW.approved_by := _uid; NEW.approved_at := now();
    INSERT INTO public.examination_events(examination_id, event_type, actor_id, notes, metadata)
    VALUES (NEW.examination_id, 'scope_approved', _uid, 'Examination scope approved',
            jsonb_build_object('prepared_by', NEW.prepared_by, 'approved_by', _uid));
  END IF;
  RETURN NEW;
END $f$;
DROP TRIGGER IF EXISTS trg_exam_scoping_guard ON public.examination_scoping;
CREATE TRIGGER trg_exam_scoping_guard BEFORE INSERT OR UPDATE ON public.examination_scoping
  FOR EACH ROW EXECUTE FUNCTION public.examination_scoping_guard();

-- Exit meeting: only while the examination is at fieldwork to management response, and complete.
CREATE OR REPLACE FUNCTION public.examination_exit_meeting_guard()
 RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE _uid uuid := auth.uid(); _stage text;
BEGIN
  IF _uid IS NULL OR NOT public.examination_is_prudential(NEW.examination_id) THEN RETURN NEW; END IF;
  SELECT stage INTO _stage FROM public.examinations WHERE id = NEW.examination_id;
  IF _stage NOT IN ('fieldwork','exit_meeting','draft_report','management_response') THEN
    RAISE EXCEPTION 'exit_meeting_not_open: the exit meeting is recorded from fieldwork until the management response (current stage: %)', _stage USING ERRCODE='22023'; END IF;
  IF NEW.meeting_date IS NULL THEN RAISE EXCEPTION 'meeting_date_required: record when the exit meeting took place' USING ERRCODE='22023'; END IF;
  IF NEW.meeting_date > now() + interval '1 day' THEN RAISE EXCEPTION 'meeting_date_future: the exit meeting date cannot be in the future' USING ERRCODE='22023'; END IF;
  IF COALESCE(cardinality(NEW.regulator_attendees),0) = 0 OR COALESCE(cardinality(NEW.entity_attendees),0) = 0 THEN
    RAISE EXCEPTION 'attendees_required: record at least one regulator attendee and one institution attendee' USING ERRCODE='22023'; END IF;
  IF length(btrim(COALESCE(NEW.matters_discussed,''))) < 10 THEN
    RAISE EXCEPTION 'matters_required: record the matters discussed in at least 10 characters' USING ERRCODE='22023'; END IF;
  IF TG_OP = 'UPDATE' THEN NEW.recorded_by := COALESCE(OLD.recorded_by, _uid); ELSE NEW.recorded_by := _uid; END IF;
  INSERT INTO public.examination_events(examination_id, event_type, actor_id, notes)
  VALUES (NEW.examination_id, CASE WHEN TG_OP='INSERT' THEN 'exit_meeting_recorded' ELSE 'exit_meeting_updated' END, _uid, 'Exit meeting record saved');
  RETURN NEW;
END $f$;
DROP TRIGGER IF EXISTS trg_exam_exit_guard ON public.examination_exit_meetings;
CREATE TRIGGER trg_exam_exit_guard BEFORE INSERT OR UPDATE ON public.examination_exit_meetings
  FOR EACH ROW EXECUTE FUNCTION public.examination_exit_meeting_guard();

-- Information requests: only drafts can be deleted, so the request and response lineage is kept.
CREATE OR REPLACE FUNCTION public.examination_data_request_delete_guard()
 RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
BEGIN
  IF auth.uid() IS NOT NULL AND OLD.status <> 'draft' AND public.examination_is_prudential(OLD.examination_id) THEN
    RAISE EXCEPTION 'request_already_issued: an issued information request cannot be deleted' USING ERRCODE='22023'; END IF;
  RETURN OLD;
END $f$;
DROP TRIGGER IF EXISTS trg_exam_dr_delete_guard ON public.examination_data_requests;
CREATE TRIGGER trg_exam_dr_delete_guard BEFORE DELETE ON public.examination_data_requests
  FOR EACH ROW EXECUTE FUNCTION public.examination_data_request_delete_guard();

CREATE OR REPLACE FUNCTION public.examination_notify_institution(_entity_id uuid, _title text, _message text, _examination_id uuid)
 RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE _u record; _n integer := 0;
BEGIN
  FOR _u IN SELECT p.id FROM public.profiles p
             WHERE p.status = 'active' AND public.has_external_role(p.id) AND public.can_user_access_licensee(p.id, _entity_id, NULL) LOOP
    PERFORM public.create_notification(_u.id, _title, _message, 'info', 'examination_request', _examination_id::text);
    _n := _n + 1;
  END LOOP;
  RETURN _n;
END $f$;
REVOKE ALL ON FUNCTION public.examination_notify_institution(uuid, text, text, uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.examination_data_request_respond(_request_id uuid, _response text, _document_ids uuid[] DEFAULT '{}'::uuid[])
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE _uid uuid := auth.uid(); _r public.examination_data_requests; _e public.examinations; _docs uuid[];
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE='42501'; END IF;
  SELECT * INTO _r FROM public.examination_data_requests WHERE id = _request_id FOR UPDATE;
  IF _r.id IS NOT NULL THEN SELECT * INTO _e FROM public.examinations WHERE id = _r.examination_id; END IF;
  IF _r.id IS NULL OR _r.status = 'draft' OR NOT public.has_external_role(_uid)
     OR NOT public.can_user_access_licensee(_uid, _e.entity_id, NULL) THEN
    RAISE EXCEPTION 'not_authorized: this information request is not addressed to your institution' USING ERRCODE='42501'; END IF;
  IF _r.status NOT IN ('issued','partially_received') THEN
    RAISE EXCEPTION 'request_not_open: this information request has already been answered or closed' USING ERRCODE='22023'; END IF;
  IF _e.stage IN ('closed','cancelled') THEN
    RAISE EXCEPTION 'request_not_open: the examination is closed' USING ERRCODE='22023'; END IF;
  IF length(btrim(COALESCE(_response,''))) < 10 THEN
    RAISE EXCEPTION 'response_required: write a response of at least 10 characters' USING ERRCODE='22023'; END IF;
  SELECT COALESCE(array_agg(DISTINCT d), '{}'::uuid[]) INTO _docs FROM unnest(_r.response_document_ids || COALESCE(_document_ids,'{}'::uuid[])) d WHERE d IS NOT NULL;
  UPDATE public.examination_data_requests
     SET status = 'responded', entity_response = btrim(_response), responded_at = now(), responded_by = _uid,
         response_document_ids = _docs, updated_at = now()
   WHERE id = _request_id;
  INSERT INTO public.examination_events(examination_id, event_type, actor_id, notes, metadata)
  VALUES (_r.examination_id, 'data_request_institution_response', _uid, _r.title,
          jsonb_build_object('request_id', _request_id, 'reference', _r.reference, 'documents', COALESCE(cardinality(_docs),0)));
  IF _r.requested_by IS NOT NULL THEN
    PERFORM public.create_notification(_r.requested_by, 'Information request answered',
      'The institution answered ' || COALESCE(_r.reference,'an information request') || ' (' || _r.title || ').', 'info', 'examination', _r.examination_id::text);
  END IF;
  RETURN jsonb_build_object('ok', true, 'status', 'responded', 'documents', COALESCE(cardinality(_docs),0));
END $f$;

CREATE OR REPLACE FUNCTION public.entity_examination_requests()
 RETURNS TABLE(id uuid, reference text, title text, description text, data_format text, due_date date, priority text, status text,
               issued_at timestamptz, entity_response text, outstanding_items text, responded_at timestamptz, received_at timestamptz,
               response_document_ids uuid[], examination_reference text, entity_id uuid, entity_name text)
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT r.id, r.reference, r.title, r.description, r.data_format, r.due_date, r.priority, r.status, r.issued_at, r.entity_response,
         r.outstanding_items, r.responded_at, r.received_at, r.response_document_ids, e.reference, e.entity_id, l.name
    FROM public.examination_data_requests r
    JOIN public.examinations e ON e.id = r.examination_id
    JOIN public.licensees l ON l.id = e.entity_id
   WHERE r.status <> 'draft' AND auth.uid() IS NOT NULL
     AND public.has_external_role(auth.uid())
     AND public.can_user_access_licensee(auth.uid(), e.entity_id, NULL)
   ORDER BY r.issued_at DESC NULLS LAST, r.id;
$f$;
CREATE OR REPLACE FUNCTION public.examination_data_request_issue(_request_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _r public.examination_data_requests;
BEGIN
  SELECT * INTO _r FROM public.examination_data_requests WHERE id = _request_id;
  IF _r.id IS NULL THEN RAISE EXCEPTION 'not_found: information request' USING ERRCODE='22023'; END IF;
  _uid := public.examination_execution_require(_r.examination_id, 'workflow_action');
  IF _r.status <> 'draft' THEN RAISE EXCEPTION 'request_already_issued' USING ERRCODE='22023'; END IF;
  IF public.examination_is_prudential(_r.examination_id) THEN
    IF length(btrim(COALESCE(_r.title,''))) < 5 OR _r.title = 'Untitled request' OR length(btrim(COALESCE(_r.description,''))) < 10 THEN
      RAISE EXCEPTION 'request_incomplete: give the request a title and say what is needed before sending it' USING ERRCODE='22023'; END IF;
    IF _r.due_date IS NULL OR _r.due_date < current_date THEN
      RAISE EXCEPTION 'due_date_invalid: the due date must be today or later before the request is sent' USING ERRCODE='22023'; END IF;
    IF (SELECT stage FROM public.examinations WHERE id = _r.examination_id) IN ('closed','cancelled') THEN
      RAISE EXCEPTION 'examination_closed: no information request can be sent on a closed examination' USING ERRCODE='22023'; END IF;
  END IF;

  UPDATE public.examination_data_requests
     SET status='issued', issued_at=now(), updated_at=now() WHERE id=_request_id;
  INSERT INTO public.examination_events(examination_id, event_type, actor_id, notes, metadata)
  VALUES (_r.examination_id,'data_request_issued',_uid,_r.title,
          jsonb_build_object('request_id',_request_id,'reference',_r.reference));
  IF public.examination_is_prudential(_r.examination_id) THEN
    PERFORM public.examination_notify_institution((SELECT entity_id FROM public.examinations WHERE id = _r.examination_id),
      'Information request from the regulator',
      COALESCE(_r.reference,'An information request') || ': ' || _r.title || '. Response due ' || to_char(_r.due_date,'YYYY-MM-DD') || '.', _r.examination_id);
  END IF;
  RETURN jsonb_build_object('ok',true);
END $function$;
CREATE OR REPLACE FUNCTION public.examination_transition_stage(_examination_id uuid, _to_stage text, _notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_exam public.examinations;
  v_allowed text[];
  v_unreviewed int;
  v_open_findings int;
  v_open_actions int;
  v_scope_approved boolean;
  v_lead int;
BEGIN
  IF NOT (public.can_act_on_examination(auth.uid(), 'workflow_action')
          OR public.can_act_on_examination(auth.uid(), 'edit')) THEN
    RAISE EXCEPTION 'not_authorised_for_examination_workflow';
  END IF;

  SELECT * INTO v_exam FROM public.examinations WHERE id = _examination_id;
  IF v_exam.id IS NULL THEN RAISE EXCEPTION 'examination_not_found'; END IF;

  v_allowed := CASE v_exam.stage
    WHEN 'planned'             THEN ARRAY['scoping','cancelled']
    WHEN 'scoping'             THEN ARRAY['pre_exam_request','cancelled']
    WHEN 'pre_exam_request'    THEN ARRAY['fieldwork','cancelled']
    WHEN 'fieldwork'           THEN ARRAY['exit_meeting','cancelled']
    WHEN 'exit_meeting'        THEN ARRAY['draft_report','cancelled']
    WHEN 'draft_report'        THEN ARRAY['management_response','cancelled']
    WHEN 'management_response'  THEN ARRAY['final_report','draft_report','cancelled']
    WHEN 'final_report'        THEN ARRAY['remediation','closed']
    WHEN 'remediation'         THEN ARRAY['closed']
    ELSE ARRAY[]::text[]
  END;

  IF NOT (_to_stage = ANY (v_allowed)) THEN
    RAISE EXCEPTION 'invalid_stage_transition: % -> %', v_exam.stage, _to_stage;
  END IF;

  IF _to_stage = 'fieldwork' THEN
    SELECT approved_at IS NOT NULL INTO v_scope_approved
      FROM public.examination_scoping WHERE examination_id = _examination_id;
    IF COALESCE(v_scope_approved, false) = false THEN
      RAISE EXCEPTION 'scoping_memo_not_approved';
    END IF;
    SELECT count(*) INTO v_lead FROM public.examination_team_members
     WHERE examination_id = _examination_id AND team_role = 'lead_examiner';
    IF v_lead = 0 THEN RAISE EXCEPTION 'lead_examiner_not_assigned'; END IF;
  END IF;

  IF _to_stage = 'draft_report' AND public.examination_is_prudential(_examination_id)
     AND NOT EXISTS (SELECT 1 FROM public.examination_exit_meetings WHERE examination_id = _examination_id) THEN
    RAISE EXCEPTION 'exit_meeting_not_recorded';
  END IF;

  IF v_exam.stage = 'final_report' AND _to_stage IN ('remediation','closed') AND public.examination_is_prudential(_examination_id)
     AND NOT EXISTS (SELECT 1 FROM public.examination_reports
                      WHERE examination_id = _examination_id AND report_type = 'final' AND issued_at IS NOT NULL) THEN
    RAISE EXCEPTION 'final_report_not_issued';
  END IF;

  IF _to_stage = 'final_report' THEN
    SELECT count(*) INTO v_unreviewed FROM public.examination_workpapers
     WHERE examination_id = _examination_id AND reviewed_at IS NULL;
    IF v_unreviewed > 0 THEN RAISE EXCEPTION 'workpapers_pending_review'; END IF;
    SELECT count(*) INTO v_open_findings FROM public.examination_findings
     WHERE examination_id = _examination_id
       AND status = 'open' AND remediation_action_id IS NULL;
    IF v_open_findings > 0 THEN RAISE EXCEPTION 'findings_without_remediation'; END IF;
  END IF;

  IF _to_stage = 'closed' THEN
    IF public.examination_is_prudential(_examination_id) THEN
      -- counted with definer rights, so confidential or hidden drafts are never skipped (DEF-E3-60)
      SELECT count(*) INTO v_open_findings FROM public.supervisory_finding
       WHERE examination_id = _examination_id AND status IN ('DRAFT','REVIEW');
      IF v_open_findings > 0 THEN RAISE EXCEPTION 'findings_not_finalised: %', v_open_findings; END IF;
      SELECT count(*) INTO v_open_findings FROM public.supervisory_finding f
       WHERE f.examination_id = _examination_id
         AND f.status IN ('ISSUED','MANAGEMENT_RESPONSE','REMEDIATION_REQUIRED','VALIDATION','REOPENED')
         AND NOT EXISTS (SELECT 1 FROM public.supervisory_remediation_action a WHERE a.finding_id = f.id);
      IF v_open_findings > 0 THEN RAISE EXCEPTION 'findings_without_follow_up: %', v_open_findings; END IF;
      SELECT count(*) INTO v_open_actions FROM public.examination_data_requests
       WHERE examination_id = _examination_id AND status NOT IN ('received','withdrawn','cancelled');
      IF v_open_actions > 0 THEN RAISE EXCEPTION 'open_information_requests: %', v_open_actions; END IF;
    END IF;
    SELECT count(*) INTO v_open_actions
      FROM public.examination_findings f
      JOIN public.prudential_actions a ON a.id = f.remediation_action_id
     WHERE f.examination_id = _examination_id
       AND a.status NOT IN ('completed','closed','waived','cancelled');
    IF v_open_actions > 0 THEN RAISE EXCEPTION 'open_remediation_actions'; END IF;
  END IF;

  UPDATE public.examinations
     SET stage = _to_stage,
         closed_at = CASE WHEN _to_stage = 'closed' THEN now() ELSE closed_at END,
         closed_by = CASE WHEN _to_stage = 'closed' THEN auth.uid() ELSE closed_by END,
         cancellation_reason = CASE WHEN _to_stage = 'cancelled' THEN _notes ELSE cancellation_reason END,
         updated_at = now()
   WHERE id = _examination_id;

  INSERT INTO public.examination_events (examination_id, event_type, from_stage, to_stage, actor_id, notes)
  VALUES (_examination_id, 'stage_change', v_exam.stage, _to_stage, auth.uid(), _notes);

  RETURN jsonb_build_object('ok', true, 'from_stage', v_exam.stage, 'to_stage', _to_stage);
END;
$function$;
CREATE OR REPLACE FUNCTION public.supervisory_finding_can_read(_f supervisory_finding)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(auth.uid())
      OR (
        public.has_any_permission(auth.uid(), ARRAY[
          'supervisory_spine.view','prudential_supervision.view',
          'market_conduct.view','aml_supervision.view','inspection_management.view'])
        AND CASE upper(coalesce(_f.domain_code, 'PRUDENTIAL'))
              WHEN 'AML_CFT' THEN public.has_permission(auth.uid(), 'aml_supervision', 'view')
              WHEN 'MARKET_CONDUCT' THEN public.has_permission(auth.uid(), 'market_conduct', 'view')
              WHEN 'CONDUCT' THEN public.has_permission(auth.uid(), 'market_conduct', 'view')
              ELSE public.has_any_permission(auth.uid(), ARRAY[
                     'prudential_supervision.view','inspection_management.view','supervisory_spine.view'])
            END
        AND (_f.confidentiality <> 'CONFIDENTIAL'
             OR public.has_any_permission(auth.uid(), ARRAY[
                  'aml_supervision.view_confidential','supervisory_spine.view_confidential'])
             OR (upper(coalesce(_f.domain_code, 'PRUDENTIAL')) NOT IN ('AML_CFT','AML')
                 AND auth.uid() IN (_f.created_by, _f.owner_id)))
      );
$function$;

REVOKE ALL ON FUNCTION public.examination_create_from_plan(uuid, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.examination_create_from_plan(uuid, jsonb) TO authenticated;
REVOKE ALL ON FUNCTION public.examination_data_request_respond(uuid, text, uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.examination_data_request_respond(uuid, text, uuid[]) TO authenticated;
REVOKE ALL ON FUNCTION public.entity_examination_requests() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.entity_examination_requests() TO authenticated;
REVOKE ALL ON FUNCTION public.examination_eligible_leads(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.examination_eligible_leads(uuid) TO authenticated;
