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

  -- The officer must be responsible for this institution, the same test every record of the examination uses.
  IF public.examination_is_prudential(_examination_id)
     AND NOT public.examination_child_write_allowed(auth.uid(), _examination_id) THEN
    RAISE EXCEPTION 'not_authorised_for_this_examination' USING ERRCODE = '42501';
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
    -- same rule as the screen: every finding that is not closed needs a corrective action (DEF-E3-185)
    SELECT count(*) INTO v_open_findings FROM public.examination_findings
     WHERE examination_id = _examination_id
       AND status <> 'closed' AND remediation_action_id IS NULL;
    IF v_open_findings > 0 THEN RAISE EXCEPTION 'findings_without_remediation: %', v_open_findings; END IF;
    -- counted with definer rights, so confidential or draft findings the caller cannot open are never skipped
    SELECT count(*) INTO v_open_findings FROM public.supervisory_finding f
     WHERE f.examination_id = _examination_id
       AND f.status NOT IN ('CLOSED','WITHDRAWN','SUPERSEDED')
       AND NOT EXISTS (SELECT 1 FROM public.supervisory_remediation_action a WHERE a.finding_id = f.id);
    IF v_open_findings > 0 THEN RAISE EXCEPTION 'findings_without_remediation: %', v_open_findings; END IF;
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
