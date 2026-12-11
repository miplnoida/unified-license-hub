-- Fix 7 of 12 — Prudential actions, plans and stress events. No business rows change.

-- ───────────────────────── PRU-11: one closure rule ─────────────────────────
CREATE OR REPLACE FUNCTION public.prudential_action_close_check(
  _action_id uuid, _kind text, _actor uuid, _accepting_response boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _a public.prudential_actions;
        _sector uuid;
        _last_response timestamptz;
        _responded boolean;
        _has_evidence_doc boolean;
BEGIN
  IF _actor IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHENTICATED');
  END IF;
  IF _kind IS NULL OR _kind NOT IN ('completed','waived','cancelled') THEN
    RETURN jsonb_build_object('error','Invalid closure type','code','VALIDATION');
  END IF;
  SELECT * INTO _a FROM public.prudential_actions WHERE id = _action_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Action not found','code','NOT_FOUND');
  END IF;
  IF _a.status IN ('completed','waived','cancelled') THEN
    RETURN jsonb_build_object(
      'error','This action is already closed (' || _a.status || ') and cannot be closed again',
      'code','CLOSED');
  END IF;

  IF NOT public.is_super_admin(_actor) THEN
    IF NOT public.has_permission(_actor,'prudential_supervision','manage_remediation') THEN
      RETURN jsonb_build_object('error','You are not permitted to close supervisory actions','code','FORBIDDEN');
    END IF;
    SELECT l.sector_id INTO _sector FROM public.licensees l WHERE l.id = _a.entity_id;
    IF NOT public.has_scoped_permission(_actor,'prudential_supervision','manage_remediation',
                                        _a.entity_id, _sector, NULL::uuid) THEN
      RETURN jsonb_build_object('error','This institution is outside your supervisory scope','code','OUT_OF_SCOPE');
    END IF;

    IF _a.created_by IS NOT NULL AND _a.created_by = _actor THEN
      IF _kind IN ('completed','waived') THEN
        RETURN jsonb_build_object(
          'error','You issued this action; another officer must complete or waive it',
          'code','ISSUER_CANNOT_CLOSE');
      END IF;
      SELECT EXISTS (SELECT 1 FROM public.prudential_action_responses r
                      WHERE r.action_id = _action_id AND r.kind = 'entity_response') INTO _responded;
      SELECT EXISTS (SELECT 1 FROM public.document_groups g
                      WHERE g.entity_type = 'prudential_action'
                        AND g.entity_id = _action_id::text
                        AND g.document_type = 'remediation_evidence'
                        AND COALESCE(g.is_deleted, false) = false) INTO _has_evidence_doc;
      IF _responded OR _has_evidence_doc THEN
        RETURN jsonb_build_object(
          'error','The institution has already responded; another officer must cancel this action',
          'code','ISSUER_CANNOT_CLOSE');
      END IF;
    END IF;
  END IF;

  -- Evidence: applies to everyone, Super Administrator included.
  IF _kind = 'completed' AND _a.evidence_required AND NOT COALESCE(_accepting_response, false) THEN
    SELECT max(r.submitted_at) INTO _last_response
      FROM public.prudential_action_responses r
     WHERE r.action_id = _action_id AND r.kind = 'entity_response';
    IF _last_response IS NULL OR NOT EXISTS (
         SELECT 1 FROM public.prudential_action_responses r
          WHERE r.action_id = _action_id AND r.kind = 'supervisor_review'
            AND r.decision = 'accepted' AND r.submitted_at >= _last_response) THEN
      RETURN jsonb_build_object(
        'error','This action requires evidence that has been reviewed and accepted before it can be completed',
        'code','EVIDENCE_NOT_ACCEPTED');
    END IF;
  END IF;

  RETURN jsonb_build_object('ok', true);
END $function$;

REVOKE ALL ON FUNCTION public.prudential_action_close_check(uuid, text, uuid, boolean) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.prudential_action_close_check(uuid, text, uuid, boolean) TO service_role;

CREATE OR REPLACE FUNCTION public.close_prudential_action(_action_id uuid, _kind text, _reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid();
        _a public.prudential_actions;
        _after public.prudential_actions;
        _check jsonb;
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
  SELECT * INTO _a FROM public.prudential_actions WHERE id = _action_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Action not found','code','NOT_FOUND');
  END IF;

  -- PRU-11: the single closure rule.
  _check := public.prudential_action_close_check(_action_id, _kind, _uid, false);
  IF _check ? 'error' THEN
    RETURN _check;
  END IF;

  UPDATE public.prudential_actions
     SET status = _kind,
         completion_notes = CASE WHEN _kind = 'completed' THEN trim(_reason) ELSE completion_notes END,
         waiver_reason   = CASE WHEN _kind = 'waived' THEN trim(_reason) ELSE waiver_reason END,
         cancellation_reason = CASE WHEN _kind = 'cancelled' THEN trim(_reason) ELSE cancellation_reason END,
         progress_percent = CASE WHEN _kind = 'completed' THEN 100 ELSE progress_percent END,
         closed_at = now(), closed_by = _uid, updated_at = now()
   WHERE id = _action_id
   RETURNING * INTO _after;

  INSERT INTO public.prudential_action_events(action_id, event_type, from_status, to_status, actor_id, reason)
  VALUES (_action_id, 'closed', _a.status, _kind, _uid, trim(_reason));

  PERFORM public.prudential_audit_event(
    'prudential_action_' || _kind, 'prudential_action', _action_id,
    to_jsonb(_a), to_jsonb(_after),
    jsonb_build_object('entity_id', _a.entity_id, 'from_status', _a.status, 'to_status', _kind,
                       'closed_by_issuer', (_a.created_by = _uid)),
    trim(_reason), 'UPDATE');

  RETURN jsonb_build_object('ok', true, 'status', _kind);
END $function$;

CREATE OR REPLACE FUNCTION public.review_prudential_action_response(_action_id uuid, _decision text, _notes text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid();
        _a public.prudential_actions;
        _sector uuid;
        _new_status text;
        _check jsonb;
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
  SELECT * INTO _a FROM public.prudential_actions WHERE id = _action_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Action not found','code','NOT_FOUND');
  END IF;
  IF NOT (public.is_super_admin(_uid)
          OR public.has_permission(_uid,'prudential_supervision','workflow_action')
          OR public.has_permission(_uid,'prudential_supervision','edit')
          OR public.has_permission(_uid,'prudential_supervision','manage_remediation')) THEN
    RETURN jsonb_build_object('error','You are not permitted to review supervisory actions','code','FORBIDDEN');
  END IF;
  -- PRU-11: the reviewer must cover the institution.
  IF NOT public.is_super_admin(_uid) THEN
    SELECT l.sector_id INTO _sector FROM public.licensees l WHERE l.id = _a.entity_id;
    IF NOT (public.has_scoped_permission(_uid,'prudential_supervision','workflow_action', _a.entity_id, _sector, NULL::uuid)
            OR public.has_scoped_permission(_uid,'prudential_supervision','edit', _a.entity_id, _sector, NULL::uuid)
            OR public.has_scoped_permission(_uid,'prudential_supervision','manage_remediation', _a.entity_id, _sector, NULL::uuid)) THEN
      RETURN jsonb_build_object('error','This institution is outside your supervisory scope','code','OUT_OF_SCOPE');
    END IF;
  END IF;
  IF _a.status IN ('completed','waived','cancelled') THEN
    RETURN jsonb_build_object(
      'error','This action is already closed (' || _a.status || ') and cannot be reviewed',
      'code','CLOSED');
  END IF;
  -- Only a response that has not been reviewed yet can be decided.
  IF _a.review_status IS DISTINCT FROM 'awaiting_review'
     OR NOT EXISTS (SELECT 1 FROM public.prudential_action_responses r
                     WHERE r.action_id = _action_id AND r.kind = 'entity_response') THEN
    RETURN jsonb_build_object('error','There is no entity response waiting for review','code','NO_RESPONSE');
  END IF;

  -- Accepting completes the action, so it passes the single closure rule.
  IF _decision = 'accepted' THEN
    _check := public.prudential_action_close_check(_action_id, 'completed', _uid, true);
    IF _check ? 'error' THEN
      RETURN _check;
    END IF;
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

CREATE OR REPLACE FUNCTION public.prudential_action_update(_action_id uuid, _patch jsonb DEFAULT '{}'::jsonb, _reason text DEFAULT NULL::text)
 RETURNS prudential_actions
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before public.prudential_actions; v_after public.prudential_actions;
        v_to text; v_uid uuid := auth.uid(); v_check jsonb;
BEGIN
  SELECT * INTO v_before FROM public.prudential_actions WHERE id = _action_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'supervisory action % not found', _action_id USING ERRCODE='P0002'; END IF;
  v_to := NULLIF(_patch->>'status','');

  IF v_to IS NULL THEN
    PERFORM public.prudential_enforce('edit', v_before.entity_id);
  ELSIF v_to IN ('completed','waived','cancelled') THEN
    IF v_uid IS NULL THEN
      RAISE EXCEPTION 'authentication required for prudential_supervision.manage_remediation' USING ERRCODE = '42501';
    END IF;
    -- PRU-11: the single closure rule.
    v_check := public.prudential_action_close_check(_action_id, v_to, v_uid, false);
    IF v_check ? 'error' THEN
      RAISE EXCEPTION '%', v_check->>'error'
        USING ERRCODE = CASE v_check->>'code'
                          WHEN 'CLOSED' THEN '55000'
                          WHEN 'EVIDENCE_NOT_ACCEPTED' THEN '22023'
                          ELSE '42501' END;
    END IF;
  ELSE
    PERFORM public.prudential_enforce('workflow_action', v_before.entity_id);
  END IF;

  IF v_before.status IN ('completed','waived','cancelled') THEN
    RAISE EXCEPTION 'supervisory action % is already closed (%)', _action_id, v_before.status USING ERRCODE='55000';
  END IF;
  IF v_to IS NOT NULL AND v_to NOT IN ('open','in_progress','awaiting_evidence','awaiting_review','completed','overdue','breached','waived','cancelled') THEN
    RAISE EXCEPTION 'unsupported supervisory action status %', v_to USING ERRCODE = '22023';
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
END; $function$;

-- PRU-11: no direct writes from the app's signed-in role; owner-rights routines, the daily job and the trusted backend pass.
CREATE OR REPLACE FUNCTION public.trg_prudential_actions_client_write_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF current_user IN ('authenticated', 'anon') THEN
    RAISE EXCEPTION 'prudential_action_via_routine_only' USING ERRCODE = '42501';
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END $function$;

DROP TRIGGER IF EXISTS trg_prudential_actions_client_write_guard ON public.prudential_actions;
CREATE TRIGGER trg_prudential_actions_client_write_guard
  BEFORE INSERT OR UPDATE OR DELETE ON public.prudential_actions
  FOR EACH ROW EXECUTE FUNCTION public.trg_prudential_actions_client_write_guard();

-- ───────────────────────── PRU-25: plan completion ─────────────────────────
CREATE OR REPLACE FUNCTION public.supervisory_plan_lifecycle(_plan_id uuid, _to_status text, _rationale text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _row public.supervisory_plan; _allowed boolean;
        _open_exams integer; _exam_stages text; _open_assess integer; _assess_statuses text;
BEGIN
  IF _to_status = 'APPROVED' THEN
    _uid := public.supervisory_spine_require(ARRAY['supervisory_spine.approve',
      'prudential_supervision.workflow_action','market_conduct.approve','aml_supervision.approve']);
  ELSE
    _uid := public.supervisory_spine_require(ARRAY['supervisory_spine.submit','aml_supervision.submit','supervisory_spine.edit',
      'supervisory_spine.create','prudential_supervision.record_camels_assessment',
      'market_conduct.run_conduct_analytics','aml_supervision.approve']);
  END IF;

  SELECT * INTO _row FROM public.supervisory_plan WHERE id = _plan_id;
  IF _row.id IS NULL THEN RAISE EXCEPTION 'not_found: plan' USING ERRCODE = '22023'; END IF;
  IF length(btrim(COALESCE(_rationale,''))) < 10 THEN
    RAISE EXCEPTION 'a rationale of at least 10 characters is required' USING ERRCODE = '22023'; END IF;
  IF _to_status NOT IN ('SUBMITTED','APPROVED','ACTIVE','COMPLETED','CANCELLED','DRAFT') THEN
    RAISE EXCEPTION 'unsupported_status: %', _to_status USING ERRCODE = '22023'; END IF;
  _allowed := CASE _row.status
    WHEN 'DRAFT' THEN _to_status IN ('SUBMITTED','CANCELLED')
    WHEN 'SUBMITTED' THEN _to_status IN ('APPROVED','DRAFT','CANCELLED')
    WHEN 'APPROVED' THEN _to_status IN ('ACTIVE','CANCELLED')
    WHEN 'ACTIVE' THEN _to_status IN ('COMPLETED','CANCELLED')
    ELSE false END;
  IF NOT _allowed THEN
    RAISE EXCEPTION 'transition_not_permitted: % -> %', _row.status, _to_status USING ERRCODE = '22023'; END IF;

  -- PRU-25: a plan is not complete while its examinations or assessments are open.
  -- AML/CFT plans keep their existing behaviour (certification freeze).
  IF _to_status = 'COMPLETED' AND COALESCE(_row.domain_code, '') <> 'AML_CFT' THEN
    SELECT count(*), string_agg(DISTINCT COALESCE(NULLIF(e.stage, ''), 'no stage'), ', ')
      INTO _open_exams, _exam_stages
      FROM public.examinations e
     WHERE e.plan_id = _plan_id
       AND COALESCE(e.stage, '') NOT IN ('closed', 'cancelled');
    SELECT count(*), string_agg(DISTINCT COALESCE(NULLIF(a.status, ''), 'no status'), ', ')
      INTO _open_assess, _assess_statuses
      FROM public.supervisory_plan_assessment l
      JOIN public.supervisory_assessment a ON a.id = l.assessment_id
     WHERE l.plan_id = _plan_id
       AND COALESCE(a.status, '') NOT IN ('approved', 'closed', 'superseded');
    IF COALESCE(_open_exams, 0) > 0 OR COALESCE(_open_assess, 0) > 0 THEN
      RAISE EXCEPTION 'plan_has_open_work: % examination(s) still open%; % assessment(s) not finished%',
        COALESCE(_open_exams, 0),
        CASE WHEN COALESCE(_open_exams, 0) > 0 THEN ' (' || _exam_stages || ')' ELSE '' END,
        COALESCE(_open_assess, 0),
        CASE WHEN COALESCE(_open_assess, 0) > 0 THEN ' (' || _assess_statuses || ')' ELSE '' END
        USING ERRCODE = '22023';
    END IF;
  END IF;

  IF _to_status IN ('SUBMITTED','APPROVED','ACTIVE')
     AND COALESCE(btrim(COALESCE(_row.objective,'')),'') = '' THEN
    RAISE EXCEPTION 'objective_required: the supervisory objective must be recorded' USING ERRCODE = '22023'; END IF;
  IF _to_status = 'APPROVED' AND NOT public.is_super_admin(_uid)
     AND (_row.submitted_by = _uid OR _row.created_by = _uid) THEN
    RAISE EXCEPTION 'not_authorized: the officer who prepared or submitted the plan cannot approve it'
      USING ERRCODE = '42501'; END IF;

  UPDATE public.supervisory_plan
     SET status = _to_status,
         submitted_by = CASE WHEN _to_status='SUBMITTED' THEN _uid ELSE submitted_by END,
         submitted_at = CASE WHEN _to_status='SUBMITTED' THEN now() ELSE submitted_at END,
         approved_by = CASE WHEN _to_status='APPROVED' THEN _uid ELSE approved_by END,
         approved_at = CASE WHEN _to_status='APPROVED' THEN now() ELSE approved_at END,
         approval_rationale = CASE WHEN _to_status='APPROVED' THEN btrim(_rationale) ELSE approval_rationale END,
         activated_at = CASE WHEN _to_status='ACTIVE' THEN now() ELSE activated_at END,
         completed_at = CASE WHEN _to_status IN ('COMPLETED','CANCELLED') THEN now() ELSE completed_at END,
         outcome_summary = CASE WHEN _to_status IN ('COMPLETED','CANCELLED') THEN btrim(_rationale) ELSE outcome_summary END,
         updated_at = now()
   WHERE id = _plan_id;

  INSERT INTO public.supervisory_plan_event(plan_id, event_type, from_status, to_status, rationale, actor_id)
  VALUES (_plan_id, CASE WHEN _to_status='APPROVED' THEN 'APPROVAL' ELSE 'STATUS_CHANGE' END,
    _row.status, _to_status, btrim(_rationale), _uid);

  IF _row.attention_id IS NOT NULL AND _to_status = 'ACTIVE' THEN
    UPDATE public.supervisory_attention
       SET status = CASE WHEN status IN ('OPEN','PRIORITISED','PLANNED') THEN 'IN_PROGRESS' ELSE status END,
           updated_at = now()
     WHERE id = _row.attention_id;
  END IF;

  PERFORM public.log_compliance_audit(
    CASE WHEN _to_status='APPROVED' THEN 'APPROVE' ELSE 'WORKFLOW_TRANSITION' END,
    'supervisory_plan', _plan_id, jsonb_build_object('status',_row.status),
    jsonb_build_object('status',_to_status),
    'Supervisory plan ' || _row.reference || ': ' || _row.status || ' -> ' || _to_status);

  RETURN jsonb_build_object('id',_plan_id,'reference',_row.reference,
    'from_status',_row.status,'to_status',_to_status);
END $function$;

-- ───────────────────────── PRU-27: staged overdue reminders ─────────────────────────
CREATE TABLE IF NOT EXISTS public.prudential_action_reminders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  action_id uuid NOT NULL REFERENCES public.prudential_actions(id) ON DELETE CASCADE,
  due_date date NOT NULL,
  stage integer NOT NULL CHECK (stage IN (1, 7, 14, 30)),
  days_late integer NOT NULL,
  sent_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT prudential_action_reminders_uq UNIQUE (action_id, due_date, stage)
);
REVOKE ALL ON public.prudential_action_reminders FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.prudential_action_reminders TO service_role;
ALTER TABLE public.prudential_action_reminders ENABLE ROW LEVEL SECURITY;
COMMENT ON TABLE public.prudential_action_reminders IS
  'Overdue reminder stages already sent per supervisory action and due date. Written only by notify_overdue_prudential_actions; no client access.';

CREATE OR REPLACE FUNCTION public.notify_overdue_prudential_actions()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r record; n integer := 0; v_today date := public.returns_local_today();
        v_days integer; v_stage integer; v_new uuid;
BEGIN
  FOR r IN
    SELECT a.id, a.title, a.entity_id, a.due_date, a.assigned_to, a.severity
      FROM public.prudential_actions a
     WHERE a.due_date IS NOT NULL AND a.due_date < v_today
       AND lower(coalesce(a.status, '')) NOT IN ('completed', 'closed', 'waived', 'cancelled', 'awaiting_review')
       AND coalesce(a.review_status, '') <> 'awaiting_review'
  LOOP
    v_days := v_today - r.due_date;
    v_stage := CASE WHEN v_days >= 30 THEN 30 WHEN v_days >= 14 THEN 14 WHEN v_days >= 7 THEN 7 ELSE 1 END;

    -- Highest stage reached and not yet sent; never a lower stage after a higher one.
    IF EXISTS (SELECT 1 FROM public.prudential_action_reminders m
                WHERE m.action_id = r.id AND m.due_date = r.due_date AND m.stage >= v_stage) THEN
      CONTINUE;
    END IF;

    v_new := NULL;
    INSERT INTO public.prudential_action_reminders(action_id, due_date, stage, days_late)
    VALUES (r.id, r.due_date, v_stage, v_days)
    ON CONFLICT (action_id, due_date, stage) DO NOTHING
    RETURNING id INTO v_new;
    IF v_new IS NULL THEN
      CONTINUE;
    END IF;

    PERFORM public.notif_enqueue(
      'prudential_action_overdue', 'prudential_action', r.id, r.title, '/prudential/actions',
      jsonb_build_object('action_title', r.title, 'entity_id', r.entity_id,
                         'due_date', r.due_date, 'assigned_to', r.assigned_to,
                         'severity', r.severity,
                         'days_overdue', v_days,
                         'reminder_stage', v_stage),
      'overdue:d' || v_stage::text, r.due_date::text
    );
    n := n + 1;
  END LOOP;
  RETURN n;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_overdue_prudential_actions() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.notify_overdue_prudential_actions() TO service_role;

-- PRU-26: the one daily job (1 run per day) runs the sweeps, then the reminders.
DO $cron$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'prudential-action-status-daily') THEN
      PERFORM cron.unschedule('prudential-action-status-daily');
    END IF;
    PERFORM cron.schedule('prudential-action-status-daily', '10 0 * * *',
      'select public.mark_prudential_actions_overdue(); select public.mark_prudential_actions_breached(); select public.notify_overdue_prudential_actions();');
  END IF;
END
$cron$;

-- ───────────────────────── PRU-23: stress event acknowledgement ─────────────────────────
ALTER TABLE public.prudential_stress_events
  ADD COLUMN IF NOT EXISTS acknowledged_at timestamptz,
  ADD COLUMN IF NOT EXISTS acknowledged_by uuid;
COMMENT ON COLUMN public.prudential_stress_events.acknowledged_at IS
  'Set only by prudential_stress_event_acknowledge. An event is acknowledged only when this is set; the legacy notified flag does not count.';

CREATE OR REPLACE FUNCTION public.prudential_stress_event_acknowledge(_event_id uuid)
 RETURNS prudential_stress_events
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before public.prudential_stress_events; v_after public.prudential_stress_events;
BEGIN
  SELECT * INTO v_before FROM public.prudential_stress_events WHERE id = _event_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'stress event % not found', _event_id USING ERRCODE='P0002'; END IF;
  PERFORM public.prudential_enforce('edit', v_before.entity_id);
  IF v_before.acknowledged_at IS NOT NULL THEN
    RAISE EXCEPTION 'This stress event has already been acknowledged' USING ERRCODE = '55000';
  END IF;
  UPDATE public.prudential_stress_events e
     SET acknowledged_at = now(), acknowledged_by = auth.uid()
   WHERE e.id = _event_id
   RETURNING * INTO v_after;
  PERFORM public.prudential_audit_event('prudential_stress_event_acknowledged','prudential_stress_event',_event_id,
    to_jsonb(v_before), to_jsonb(v_after),
    jsonb_build_object('entity_id',v_before.entity_id,'acknowledged_by',auth.uid(),
                       'legacy_auto_marked', v_before.notified),
    NULL, 'UPDATE');
  RETURN v_after;
END; $function$;

CREATE OR REPLACE FUNCTION public.prudential_stress_event_acknowledgers(_entity_id uuid)
 RETURNS TABLE(event_id uuid, acknowledged_by uuid, acknowledged_by_name text, acknowledged_at timestamptz)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT e.id, e.acknowledged_by,
         COALESCE(NULLIF(btrim(p.full_name), ''), 'Supervisor'),
         e.acknowledged_at
    FROM public.prudential_stress_events e
    LEFT JOIN public.profiles p ON p.id = e.acknowledged_by
   WHERE e.entity_id = _entity_id
     AND e.acknowledged_at IS NOT NULL
     AND public.can_read_prudential_entity(auth.uid(), e.entity_id);
$function$;

REVOKE ALL ON FUNCTION public.prudential_stress_event_acknowledgers(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_stress_event_acknowledgers(uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.trg_prudential_stress_events_client_write_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF current_user IN ('authenticated', 'anon') THEN
    RAISE EXCEPTION 'prudential_stress_event_via_routine_only' USING ERRCODE = '42501';
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END $function$;

DROP TRIGGER IF EXISTS trg_prudential_stress_events_client_write_guard ON public.prudential_stress_events;
CREATE TRIGGER trg_prudential_stress_events_client_write_guard
  BEFORE INSERT OR UPDATE OR DELETE ON public.prudential_stress_events
  FOR EACH ROW EXECUTE FUNCTION public.trg_prudential_stress_events_client_write_guard();