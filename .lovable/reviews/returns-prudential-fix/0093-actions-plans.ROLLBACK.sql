-- Rollback for drizzle migration 0093_prudential_actions_closure_and_plans.
-- Restores the previous closure, review, update, reminder and stress-acknowledge routines and removes the guards
-- and the daily job. The acknowledged_by / acknowledged_at columns are kept (data stays readable).

-- previous definition from supabase/migrations/20260807132733_a9ddab05-eb4a-46cd-93b9-aab61d128f30.sql
CREATE OR REPLACE FUNCTION public.close_prudential_action(
  _action_id uuid,
  _kind text,
  _reason text
) RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE _uid uuid := auth.uid();
        _a public.prudential_actions;
        _accepted boolean;
BEGIN
  IF _uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHENTICATED');
  END IF;
  IF _kind NOT IN ('completed','waived','cancelled') THEN
    RETURN jsonb_build_object('error','Invalid closure type','code','VALIDATION');
  END IF;
  IF _reason IS NULL OR length(trim(_reason)) < 5 THEN
    RETURN jsonb_build_object('error','A reason of at least 5 characters is required','code','VALIDATION');
  END IF;
  SELECT * INTO _a FROM public.prudential_actions WHERE id = _action_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Action not found','code','NOT_FOUND');
  END IF;
  IF NOT (public.is_super_admin(_uid) OR public.can_act_on_prudential(_uid)) THEN
    RETURN jsonb_build_object('error','You are not permitted to close supervisory actions','code','FORBIDDEN');
  END IF;

  IF _kind = 'completed' AND _a.evidence_required THEN
    SELECT EXISTS (SELECT 1 FROM public.prudential_action_responses r
                    WHERE r.action_id = _action_id AND r.kind = 'supervisor_review' AND r.decision = 'accepted')
      INTO _accepted;
    IF NOT _accepted THEN
      RETURN jsonb_build_object(
        'error','This action requires evidence that has been reviewed and accepted before it can be completed',
        'code','EVIDENCE_NOT_ACCEPTED');
    END IF;
  END IF;

  UPDATE public.prudential_actions
     SET status = _kind,
         completion_notes = CASE WHEN _kind = 'completed' THEN trim(_reason) ELSE completion_notes END,
         waiver_reason   = CASE WHEN _kind = 'waived' THEN trim(_reason) ELSE waiver_reason END,
         cancellation_reason = CASE WHEN _kind = 'cancelled' THEN trim(_reason) ELSE cancellation_reason END,
         progress_percent = CASE WHEN _kind = 'completed' THEN 100 ELSE progress_percent END,
         closed_at = now(), closed_by = _uid, updated_at = now()
   WHERE id = _action_id;

  INSERT INTO public.prudential_action_events(action_id, event_type, from_status, to_status, actor_id, reason)
  VALUES (_action_id, 'closed', _a.status, _kind, _uid, trim(_reason));

  RETURN jsonb_build_object('ok', true, 'status', _kind);
END $$;

-- previous definition from supabase/migrations/20260823144243_e4cea2de-cba4-4bf7-a25a-e7caa1127a46.sql
CREATE OR REPLACE FUNCTION public.review_prudential_action_response(_action_id uuid, _decision text, _notes text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid();
        _a public.prudential_actions;
        _has_resp boolean;
        _new_status text;
BEGIN
  IF _uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHENTICATED');
  END IF;
  IF _decision NOT IN ('accepted','rejected') THEN
    RETURN jsonb_build_object('error','Decision must be accepted or rejected','code','VALIDATION');
  END IF;
  IF _notes IS NULL OR length(trim(_notes)) < 5 THEN
    RETURN jsonb_build_object('error','Review notes of at least 5 characters are required','code','VALIDATION');
  END IF;
  SELECT * INTO _a FROM public.prudential_actions WHERE id = _action_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Action not found','code','NOT_FOUND');
  END IF;
  IF NOT (public.is_super_admin(_uid)
          OR public.has_permission(_uid,'prudential_supervision','workflow_action')
          OR public.has_permission(_uid,'prudential_supervision','edit')
          OR public.has_permission(_uid,'prudential_supervision','manage_remediation')) THEN
    RETURN jsonb_build_object('error','You are not permitted to review supervisory actions','code','FORBIDDEN');
  END IF;
  SELECT EXISTS (SELECT 1 FROM public.prudential_action_responses r
                  WHERE r.action_id = _action_id AND r.kind = 'entity_response') INTO _has_resp;
  IF NOT _has_resp THEN
    RETURN jsonb_build_object('error','There is no entity response to review','code','NO_RESPONSE');
  END IF;

  _new_status := CASE WHEN _decision = 'accepted' THEN 'completed' ELSE 'in_progress' END;

  INSERT INTO public.prudential_action_responses(action_id, kind, narrative, decision, submitted_by)
  VALUES (_action_id, 'supervisor_review', trim(_notes), _decision, _uid);

  UPDATE public.prudential_actions
     SET review_status = _decision,
         review_notes = trim(_notes),
         reviewed_by = _uid,
         reviewed_at = now(),
         status = _new_status,
         completion_notes = CASE WHEN _decision = 'accepted' THEN trim(_notes) ELSE completion_notes END,
         closed_at = CASE WHEN _decision = 'accepted' THEN now() ELSE closed_at END,
         closed_by = CASE WHEN _decision = 'accepted' THEN _uid ELSE closed_by END,
         progress_percent = CASE WHEN _decision = 'accepted' THEN 100 ELSE progress_percent END,
         updated_at = now()
   WHERE id = _action_id;

  INSERT INTO public.prudential_action_events(action_id, event_type, from_status, to_status, actor_id, reason)
  VALUES (_action_id, 'supervisor_review_' || _decision, _a.status, _new_status, _uid, trim(_notes));

  RETURN jsonb_build_object('ok', true, 'status', _new_status, 'review_status', _decision);
END $function$;

-- previous definition from supabase/migrations/20260820154835_cbb56456-b46c-446b-ba48-cab9c971ba7b.sql
CREATE OR REPLACE FUNCTION public.prudential_action_update(
  _action_id uuid, _patch jsonb DEFAULT '{}'::jsonb, _reason text DEFAULT NULL)
RETURNS public.prudential_actions LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_before public.prudential_actions; v_after public.prudential_actions;
        v_to text; v_uid uuid := auth.uid();
BEGIN
  SELECT * INTO v_before FROM public.prudential_actions WHERE id = _action_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'supervisory action % not found', _action_id USING ERRCODE='P0002'; END IF;
  v_to := NULLIF(_patch->>'status','');

  IF v_to IS NULL THEN
    PERFORM public.prudential_enforce('edit', v_before.entity_id);
  ELSIF v_to IN ('completed','waived','cancelled') THEN
    PERFORM public.prudential_enforce('manage_remediation', v_before.entity_id);
  ELSE
    PERFORM public.prudential_enforce('workflow_action', v_before.entity_id);
  END IF;

  IF v_before.status IN ('completed','waived','cancelled') THEN
    RAISE EXCEPTION 'supervisory action % is already closed (%)', _action_id, v_before.status USING ERRCODE='55000';
  END IF;
  IF v_to IS NOT NULL AND v_to NOT IN ('open','in_progress','awaiting_evidence','awaiting_review','completed','overdue','breached','waived','cancelled') THEN
    RAISE EXCEPTION 'unsupported supervisory action status %', v_to USING ERRCODE='22023';
  END IF;
  IF v_to IN ('completed','waived','cancelled') THEN
    PERFORM public.prudential_require_rationale(_reason, 10, 'closure rationale');
  END IF;

  UPDATE public.prudential_actions a
  SET status = COALESCE(v_to, a.status),
      title = COALESCE(_patch->>'title', a.title),
      description = COALESCE(_patch->>'description', a.description),
      severity = COALESCE(_patch->>'severity', a.severity),
      due_date = COALESCE((_patch->>'due_date')::date, a.due_date),
      assigned_to = COALESCE((_patch->>'assigned_to')::uuid, a.assigned_to),
      entity_contact = COALESCE(_patch->>'entity_contact', a.entity_contact),
      response_due_at = COALESCE((_patch->>'response_due_at')::timestamptz, a.response_due_at),
      progress_percent = COALESCE((_patch->>'progress_percent')::int, a.progress_percent),
      review_status = COALESCE(_patch->>'review_status', a.review_status),
      review_notes = COALESCE(_patch->>'review_notes', a.review_notes),
      reviewed_by = CASE WHEN _patch ? 'review_status' THEN v_uid ELSE a.reviewed_by END,
      reviewed_at = CASE WHEN _patch ? 'review_status' THEN now() ELSE a.reviewed_at END,
      completion_notes = CASE WHEN v_to='completed' THEN _reason ELSE a.completion_notes END,
      waiver_reason = CASE WHEN v_to='waived' THEN _reason ELSE a.waiver_reason END,
      cancellation_reason = CASE WHEN v_to='cancelled' THEN _reason ELSE a.cancellation_reason END,
      closed_at = CASE WHEN v_to IN ('completed','waived','cancelled') THEN now() ELSE a.closed_at END,
      closed_by = CASE WHEN v_to IN ('completed','waived','cancelled') THEN v_uid ELSE a.closed_by END,
      updated_at = now()
  WHERE a.id = _action_id
  RETURNING * INTO v_after;

  PERFORM public.prudential_audit_event(
    COALESCE('prudential_action_'||v_to,'prudential_action_updated'),'prudential_action',_action_id,
    to_jsonb(v_before), to_jsonb(v_after),
    jsonb_build_object('entity_id',v_before.entity_id,'from_status',v_before.status,'to_status',v_after.status),
    _reason, 'UPDATE');
  RETURN v_after;
END; $fn$;

-- previous definition from supabase/migrations/20260803094453_66aa68fa-bb0e-4ebc-bc74-3def3daba916.sql
CREATE OR REPLACE FUNCTION public.notify_overdue_prudential_actions()
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE r record; n integer := 0;
BEGIN
  FOR r IN
    SELECT id, title, entity_id, due_date, assigned_to, severity
    FROM public.prudential_actions
    WHERE due_date IS NOT NULL AND due_date < current_date
      AND lower(coalesce(status, '')) NOT IN ('completed', 'closed', 'waived', 'cancelled')
  LOOP
    PERFORM public.notif_enqueue(
      'prudential_action_overdue', 'prudential_action', r.id, r.title, '/prudential/actions',
      jsonb_build_object('action_title', r.title, 'entity_id', r.entity_id,
                         'due_date', r.due_date, 'assigned_to', r.assigned_to,
                         'severity', r.severity,
                         'days_overdue', (current_date - r.due_date)),
      'overdue', to_char(current_date, 'YYYY-MM-DD')
    );
    n := n + 1;
  END LOOP;
  RETURN n;
END;
$$;

-- previous definition from supabase/migrations/20260820154835_cbb56456-b46c-446b-ba48-cab9c971ba7b.sql
CREATE OR REPLACE FUNCTION public.prudential_stress_event_acknowledge(_event_id uuid)
RETURNS public.prudential_stress_events LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_before public.prudential_stress_events; v_after public.prudential_stress_events;
BEGIN
  SELECT * INTO v_before FROM public.prudential_stress_events WHERE id = _event_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'stress event % not found', _event_id USING ERRCODE='P0002'; END IF;
  PERFORM public.prudential_enforce('view', v_before.entity_id);
  UPDATE public.prudential_stress_events e SET notified = true WHERE e.id = _event_id RETURNING * INTO v_after;
  PERFORM public.prudential_audit_event('prudential_stress_event_acknowledged','prudential_stress_event',_event_id,
    to_jsonb(v_before), to_jsonb(v_after), jsonb_build_object('entity_id',v_before.entity_id), NULL, 'UPDATE');
  RETURN v_after;
END; $fn$;

SELECT cron.unschedule(jobname) FROM cron.job WHERE jobname = 'prudential-actions-daily-maintenance';
DROP TRIGGER IF EXISTS trg_prudential_actions_direct_write_guard ON public.prudential_actions;
DROP FUNCTION IF EXISTS public.trg_prudential_actions_direct_write_guard();
DROP TRIGGER IF EXISTS trg_supervisory_plan_completion_guard ON public.supervisory_plan;
DROP FUNCTION IF EXISTS public.trg_supervisory_plan_completion_guard();
DROP FUNCTION IF EXISTS public.prudential_actions_daily_maintenance();
DROP FUNCTION IF EXISTS public.prudential_action_close_check(uuid, text, uuid);
