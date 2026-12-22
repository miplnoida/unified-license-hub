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

  UPDATE public.examination_data_requests
     SET status='issued', issued_at=now(), updated_at=now() WHERE id=_request_id;
  INSERT INTO public.examination_events(examination_id, event_type, actor_id, notes, metadata)
  VALUES (_r.examination_id,'data_request_issued',_uid,_r.title,
          jsonb_build_object('request_id',_request_id,'reference',_r.reference));
  RETURN jsonb_build_object('ok',true);
END $function$;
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
                  'aml_supervision.view_confidential','supervisory_spine.view_confidential']))
      );
$function$;

DROP TRIGGER IF EXISTS trg_examination_creation_guard ON public.examinations;
DROP TRIGGER IF EXISTS trg_exam_scoping_guard ON public.examination_scoping;
DROP TRIGGER IF EXISTS trg_exam_exit_guard ON public.examination_exit_meetings;
DROP TRIGGER IF EXISTS trg_exam_dr_delete_guard ON public.examination_data_requests;
DROP POLICY IF EXISTS examination_scoping_scope_insert ON public.examination_scoping;
DROP POLICY IF EXISTS examination_scoping_scope_update ON public.examination_scoping;
DROP POLICY IF EXISTS examination_scoping_scope_delete ON public.examination_scoping;
DROP POLICY IF EXISTS examination_data_requests_scope_insert ON public.examination_data_requests;
DROP POLICY IF EXISTS examination_data_requests_scope_update ON public.examination_data_requests;
DROP POLICY IF EXISTS examination_data_requests_scope_delete ON public.examination_data_requests;
DROP POLICY IF EXISTS examination_exit_meetings_scope_insert ON public.examination_exit_meetings;
DROP POLICY IF EXISTS examination_exit_meetings_scope_update ON public.examination_exit_meetings;
DROP POLICY IF EXISTS examination_exit_meetings_scope_delete ON public.examination_exit_meetings;

DROP FUNCTION IF EXISTS public.examination_create_from_plan(uuid, jsonb);
DROP FUNCTION IF EXISTS public.examination_data_request_respond(uuid, text, uuid[]);
DROP FUNCTION IF EXISTS public.entity_examination_requests();
DROP FUNCTION IF EXISTS public.examination_eligible_leads(uuid);
DROP FUNCTION IF EXISTS public.examination_notify_institution(uuid, text, text, uuid);
DROP FUNCTION IF EXISTS public.examination_creation_guard();
DROP FUNCTION IF EXISTS public.examination_scoping_guard();
DROP FUNCTION IF EXISTS public.examination_exit_meeting_guard();
DROP FUNCTION IF EXISTS public.examination_data_request_delete_guard();
DROP FUNCTION IF EXISTS public.examination_child_write_allowed(uuid, uuid);
DROP FUNCTION IF EXISTS public.examination_lead_eligible(uuid, uuid);
DROP FUNCTION IF EXISTS public.examination_is_prudential(uuid);
-- Added columns (examinations.plan_id, plan_item_id; examination_data_requests.responded_at, responded_by, response_document_ids;
-- examination_scoping.last_edited_by) are left in place: removing them would discard recorded responses.
-- 0215
DROP TRIGGER IF EXISTS trg_exam_team_conflict_guard ON public.examination_team_members;
DROP FUNCTION IF EXISTS public.examination_team_conflict_guard();
-- 0217
DROP FUNCTION IF EXISTS public.examination_institution_user(uuid, uuid);
