-- Prudential actions, plans and stress events (PRU-11, PRU-23, PRU-25, PRU-26, PRU-27), 2026-12-08.
-- No business rows are changed. Rollback: .lovable/reviews/returns-prudential-fix/0093-actions-plans.ROLLBACK.sql
--
-- PRU-11  Actions could be closed without evidence, by the person who issued them, re-closed after
--         cancellation, outside the closer's scope, or by a direct table write. One closure rule
--         (prudential_action_close_check) is now used by every closing path; direct client writes are refused.
-- PRU-25  A plan could be completed while its examinations or assessments were still open.
-- PRU-26  The overdue / breach sweeps for actions were not scheduled.
-- PRU-27  Overdue reminders were re-sent every day for every overdue action (782 of 800 undelivered rows);
--         they are now sent on days 1, 7, 14 and 30 after the due date, and not while a response is under review.
-- PRU-23  Acknowledging a stress event needed only view rights and recorded no one; it now needs edit rights
--         and records who acknowledged it and when.

-- ---------------------------------------------------------------------------------------------------
-- PRU-11: one closure rule.
-- ---------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.prudential_action_close_check(_action_id uuid, _kind text, _uid uuid)
RETURNS void LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE a public.prudential_actions; v_last_response timestamptz; v_last_review record;
BEGIN
  SELECT * INTO a FROM public.prudential_actions WHERE id = _action_id;
  IF a.id IS NULL THEN RAISE EXCEPTION 'Supervisory action not found' USING ERRCODE = 'P0002'; END IF;
  IF _kind NOT IN ('completed','waived','cancelled') THEN
    RAISE EXCEPTION 'Invalid closure type' USING ERRCODE = '22023';
  END IF;
  IF a.status IN ('completed','waived','cancelled') THEN
    RAISE EXCEPTION 'This action is already closed (%)', a.status USING ERRCODE = '55000';
  END IF;
  -- Scope: the closer must cover the institution.
  PERFORM public.prudential_enforce(CASE WHEN _kind = 'completed' THEN 'workflow_action' ELSE 'manage_remediation' END,
                                    a.entity_id);
  -- Maker-checker: the officer who issued the action cannot close it.
  IF a.created_by IS NOT NULL AND a.created_by = _uid AND NOT public.is_super_admin(_uid) THEN
    RAISE EXCEPTION 'The officer who issued this action cannot close it' USING ERRCODE = '42501';
  END IF;
  -- Evidence: the latest institution response must have been reviewed and accepted.
  IF _kind = 'completed' AND a.evidence_required THEN
    SELECT max(r.created_at) INTO v_last_response FROM public.prudential_action_responses r
     WHERE r.action_id = _action_id AND r.kind = 'entity_response';
    SELECT r.decision, r.created_at INTO v_last_review FROM public.prudential_action_responses r
     WHERE r.action_id = _action_id AND r.kind = 'supervisor_review'
     ORDER BY r.created_at DESC LIMIT 1;
    IF v_last_response IS NULL OR v_last_review.decision IS DISTINCT FROM 'accepted'
       OR v_last_review.created_at < v_last_response THEN
      RAISE EXCEPTION 'This action needs evidence that has been reviewed and accepted before it can be completed'
        USING ERRCODE = '55000';
    END IF;
  END IF;
END $$;
REVOKE ALL ON FUNCTION public.prudential_action_close_check(uuid, text, uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.close_prudential_action(_action_id uuid, _kind text, _reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE _uid uuid := auth.uid(); _a public.prudential_actions;
BEGIN
  IF _uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHENTICATED');
  END IF;
  IF _reason IS NULL OR length(trim(_reason)) < 10 THEN
    RETURN jsonb_build_object('error','A reason of at least 10 characters is required','code','VALIDATION');
  END IF;
  SELECT * INTO _a FROM public.prudential_actions WHERE id = _action_id FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('error','Action not found','code','NOT_FOUND'); END IF;
  BEGIN
    PERFORM public.prudential_action_close_check(_action_id, _kind, _uid);
  EXCEPTION WHEN others THEN
    RETURN jsonb_build_object('error', SQLERRM, 'code', CASE SQLSTATE WHEN '42501' THEN 'FORBIDDEN' ELSE 'VALIDATION' END);
  END;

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

CREATE OR REPLACE FUNCTION public.review_prudential_action_response(_action_id uuid, _decision text, _notes text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $function$
DECLARE _uid uuid := auth.uid(); _a public.prudential_actions; _last_response timestamptz;
        _last_review timestamptz; _new_status text;
BEGIN
  IF _uid IS NULL THEN RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHENTICATED'); END IF;
  IF _decision NOT IN ('accepted','rejected') THEN
    RETURN jsonb_build_object('error','Decision must be accepted or rejected','code','VALIDATION');
  END IF;
  IF _notes IS NULL OR length(trim(_notes)) < 10 THEN
    RETURN jsonb_build_object('error','Review notes of at least 10 characters are required','code','VALIDATION');
  END IF;
  SELECT * INTO _a FROM public.prudential_actions WHERE id = _action_id FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('error','Action not found','code','NOT_FOUND'); END IF;
  IF _a.status IN ('completed','waived','cancelled') THEN
    RETURN jsonb_build_object('error','This action is already closed','code','VALIDATION');
  END IF;
  BEGIN
    PERFORM public.prudential_enforce('manage_remediation', _a.entity_id);
  EXCEPTION WHEN others THEN
    RETURN jsonb_build_object('error','You are not permitted to review this institution''s actions','code','FORBIDDEN');
  END;
  IF _a.created_by IS NOT NULL AND _a.created_by = _uid AND NOT public.is_super_admin(_uid) THEN
    RETURN jsonb_build_object('error','The officer who issued this action cannot review its response','code','FORBIDDEN');
  END IF;
  SELECT max(created_at) INTO _last_response FROM public.prudential_action_responses
   WHERE action_id = _action_id AND kind = 'entity_response';
  SELECT max(created_at) INTO _last_review FROM public.prudential_action_responses
   WHERE action_id = _action_id AND kind = 'supervisor_review';
  IF _last_response IS NULL THEN
    RETURN jsonb_build_object('error','There is no institution response to review','code','NO_RESPONSE');
  END IF;
  IF _last_review IS NOT NULL AND _last_review >= _last_response THEN
    RETURN jsonb_build_object('error','The latest response has already been reviewed','code','VALIDATION');
  END IF;

  _new_status := CASE WHEN _decision = 'accepted' THEN 'completed' ELSE 'in_progress' END;
  INSERT INTO public.prudential_action_responses(action_id, kind, narrative, decision, submitted_by)
  VALUES (_action_id, 'supervisor_review', trim(_notes), _decision, _uid);
  UPDATE public.prudential_actions
     SET review_status = _decision, review_notes = trim(_notes), reviewed_by = _uid, reviewed_at = now(),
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

CREATE OR REPLACE FUNCTION public.prudential_action_update(
  _action_id uuid, _patch jsonb DEFAULT '{}'::jsonb, _reason text DEFAULT NULL)
RETURNS public.prudential_actions LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_before public.prudential_actions; v_after public.prudential_actions;
        v_to text; v_uid uuid := auth.uid();
BEGIN
  SELECT * INTO v_before FROM public.prudential_actions WHERE id = _action_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'supervisory action % not found', _action_id USING ERRCODE='P0002'; END IF;
  v_to := NULLIF(_patch->>'status','');

  -- Review outcome is recorded only by review_prudential_action_response.
  IF _patch ?| ARRAY['review_status','review_notes'] THEN
    RAISE EXCEPTION 'record a review through the response review step' USING ERRCODE='22023';
  END IF;
  IF v_before.status IN ('completed','waived','cancelled') THEN
    RAISE EXCEPTION 'supervisory action % is already closed (%)', _action_id, v_before.status USING ERRCODE='55000';
  END IF;
  IF v_to IS NOT NULL AND v_to NOT IN ('open','in_progress','awaiting_evidence','awaiting_review','completed','overdue','breached','waived','cancelled') THEN
    RAISE EXCEPTION 'unsupported supervisory action status %', v_to USING ERRCODE='22023';
  END IF;

  IF v_to IN ('completed','waived','cancelled') THEN
    PERFORM public.prudential_require_rationale(_reason, 10, 'closure rationale');
    PERFORM public.prudential_action_close_check(_action_id, v_to, v_uid);
  ELSIF v_to IS NULL THEN
    PERFORM public.prudential_enforce('edit', v_before.entity_id);
  ELSE
    PERFORM public.prudential_enforce('workflow_action', v_before.entity_id);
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

-- Direct client writes to supervisory actions are refused; every change goes through the routines above.
CREATE OR REPLACE FUNCTION public.trg_prudential_actions_direct_write_guard()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $$
BEGIN
  IF current_user IN ('authenticated', 'anon') THEN
    RAISE EXCEPTION 'prudential_action_write_via_routine_only' USING ERRCODE = '42501';
  END IF;
  RETURN COALESCE(NEW, OLD);
END $$;
DROP TRIGGER IF EXISTS trg_prudential_actions_direct_write_guard ON public.prudential_actions;
CREATE TRIGGER trg_prudential_actions_direct_write_guard
  BEFORE INSERT OR UPDATE OR DELETE ON public.prudential_actions
  FOR EACH ROW EXECUTE FUNCTION public.trg_prudential_actions_direct_write_guard();

-- ---------------------------------------------------------------------------------------------------
-- PRU-27: reminder cadence; PRU-26: schedule the sweeps.
-- ---------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.notify_overdue_prudential_actions()
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE r record; n integer := 0; v_days int;
BEGIN
  FOR r IN
    SELECT id, title, entity_id, due_date, assigned_to, severity, status, review_status
      FROM public.prudential_actions
     WHERE due_date IS NOT NULL AND due_date < current_date
       AND lower(coalesce(status, '')) NOT IN ('completed', 'closed', 'waived', 'cancelled', 'awaiting_review')
       AND coalesce(review_status, '') <> 'awaiting_review'
  LOOP
    v_days := current_date - r.due_date;
    CONTINUE WHEN v_days NOT IN (1, 7, 14, 30);
    PERFORM public.notif_enqueue(
      'prudential_action_overdue', 'prudential_action', r.id, r.title, '/prudential/actions',
      jsonb_build_object('action_title', r.title, 'entity_id', r.entity_id,
                         'due_date', r.due_date, 'assigned_to', r.assigned_to,
                         'severity', r.severity, 'days_overdue', v_days),
      'overdue', 'day-' || v_days);
    n := n + 1;
  END LOOP;
  RETURN n;
END $$;

CREATE OR REPLACE FUNCTION public.prudential_actions_daily_maintenance()
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_overdue int; v_breached int; v_notified int;
BEGIN
  IF NOT public.is_trusted_service_request() THEN
    RAISE EXCEPTION 'Not authorised to run action maintenance' USING ERRCODE = '42501';
  END IF;
  v_overdue := public.mark_prudential_actions_overdue();
  v_breached := public.mark_prudential_actions_breached();
  v_notified := public.notify_overdue_prudential_actions();
  RETURN jsonb_build_object('overdue', v_overdue, 'breached', v_breached, 'reminders', v_notified);
END $$;
REVOKE ALL ON FUNCTION public.prudential_actions_daily_maintenance() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.prudential_actions_daily_maintenance() TO service_role;

-- The reminder job, if it is scheduled outside the repository, is replaced by this single daily job.
SELECT cron.unschedule(jobname) FROM cron.job
 WHERE jobname IN ('prudential-actions-daily-maintenance')
    OR command ILIKE '%notify_overdue_prudential_actions%';
SELECT cron.schedule('prudential-actions-daily-maintenance', '40 0 * * *',
  $cron$SELECT public.prudential_actions_daily_maintenance()$cron$);

-- ---------------------------------------------------------------------------------------------------
-- PRU-25: a plan cannot be completed with open work.
-- ---------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.trg_supervisory_plan_completion_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_exams int; v_assess int;
BEGIN
  IF NEW.status = 'COMPLETED' AND OLD.status IS DISTINCT FROM 'COMPLETED' THEN
    SELECT count(*) INTO v_exams FROM public.examinations e
     WHERE e.plan_id = NEW.id AND e.closed_at IS NULL
       AND lower(coalesce(e.stage, '')) NOT IN ('closed','cancelled','completed');
    SELECT count(*) INTO v_assess FROM public.supervisory_plan_assessment pa
      JOIN public.supervisory_assessment sa ON sa.id = pa.assessment_id
     WHERE pa.plan_id = NEW.id
       AND upper(coalesce(sa.status, '')) NOT IN ('APPROVED','PUBLISHED','CANCELLED','WITHDRAWN','SUPERSEDED','CLOSED');
    IF v_exams > 0 OR v_assess > 0 THEN
      RAISE EXCEPTION 'plan_has_open_work: % examination(s) and % assessment(s) linked to this plan are still open',
        v_exams, v_assess USING ERRCODE = '55000';
    END IF;
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_supervisory_plan_completion_guard ON public.supervisory_plan;
CREATE TRIGGER trg_supervisory_plan_completion_guard
  BEFORE UPDATE OF status ON public.supervisory_plan
  FOR EACH ROW EXECUTE FUNCTION public.trg_supervisory_plan_completion_guard();

-- ---------------------------------------------------------------------------------------------------
-- PRU-23: acknowledgement needs edit rights and is recorded.
-- ---------------------------------------------------------------------------------------------------
ALTER TABLE public.prudential_stress_events ADD COLUMN IF NOT EXISTS acknowledged_by uuid;
ALTER TABLE public.prudential_stress_events ADD COLUMN IF NOT EXISTS acknowledged_at timestamptz;

CREATE OR REPLACE FUNCTION public.prudential_stress_event_acknowledge(_event_id uuid)
RETURNS public.prudential_stress_events LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_before public.prudential_stress_events; v_after public.prudential_stress_events;
BEGIN
  SELECT * INTO v_before FROM public.prudential_stress_events WHERE id = _event_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'stress event % not found', _event_id USING ERRCODE='P0002'; END IF;
  PERFORM public.prudential_enforce('edit', v_before.entity_id);
  IF v_before.acknowledged_at IS NOT NULL THEN
    RETURN v_before;
  END IF;
  UPDATE public.prudential_stress_events e
     SET notified = true, acknowledged_by = auth.uid(), acknowledged_at = now()
   WHERE e.id = _event_id RETURNING * INTO v_after;
  PERFORM public.prudential_audit_event('prudential_stress_event_acknowledged','prudential_stress_event',_event_id,
    to_jsonb(v_before), to_jsonb(v_after), jsonb_build_object('entity_id',v_before.entity_id), NULL, 'UPDATE');
  RETURN v_after;
END $fn$;
