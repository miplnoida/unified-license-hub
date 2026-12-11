-- Fix 11 of 12 — PFMI assessments (PRU-24).
-- Completed assessments, principle ratings, operators and supervisory actions are not rewritten.

-- 1. New columns (all nullable; no backfill).
ALTER TABLE public.pfmi_assessments
  ADD COLUMN IF NOT EXISTS submitted_by uuid,
  ADD COLUMN IF NOT EXISTS submitted_at timestamptz,
  ADD COLUMN IF NOT EXISTS approved_by uuid,
  ADD COLUMN IF NOT EXISTS approved_at timestamptz,
  ADD COLUMN IF NOT EXISTS returned_by uuid,
  ADD COLUMN IF NOT EXISTS returned_at timestamptz,
  ADD COLUMN IF NOT EXISTS return_reason text,
  ADD COLUMN IF NOT EXISTS followup_summary jsonb;

ALTER TABLE public.pfmi_assessment_principles
  ADD COLUMN IF NOT EXISTS followup_action_id uuid REFERENCES public.prudential_actions(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS followup_note text;

CREATE INDEX IF NOT EXISTS idx_pfmi_ap_followup_action
  ON public.pfmi_assessment_principles (followup_action_id) WHERE followup_action_id IS NOT NULL;

ALTER TABLE public.pfmi_assessments
  ADD CONSTRAINT pfmi_assessments_status_check
  CHECK (status IN ('in_progress', 'pending_approval', 'completed')) NOT VALID;

-- 2. Supervisory actions may originate from a PFMI principle (source_id = principle rating row).
ALTER TABLE public.prudential_actions DROP CONSTRAINT IF EXISTS prudential_actions_source_type_check;
ALTER TABLE public.prudential_actions
  ADD CONSTRAINT prudential_actions_source_type_check
  CHECK (source_type = ANY (ARRAY['return_breach'::text, 'assessment'::text, 'manual'::text, 'escalation'::text,
                                  'stress_indicator'::text, 'examination_finding'::text, 'ewi_alert'::text,
                                  'group_risk'::text, 'pfmi_assessment'::text]));

CREATE UNIQUE INDEX IF NOT EXISTS prudential_actions_pfmi_source_uq
  ON public.prudential_actions (source_type, source_id)
  WHERE source_type = 'pfmi_assessment' AND source_id IS NOT NULL;

-- 3. Assessments and principle ratings change only through the routines.
DROP POLICY IF EXISTS pfmi_assess_write ON public.pfmi_assessments;
DROP POLICY IF EXISTS pfmi_ap_write ON public.pfmi_assessment_principles;

CREATE OR REPLACE FUNCTION public.trg_pfmi_client_write_guard()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $fn$
BEGIN
  IF current_user IN ('authenticated', 'anon') THEN
    RAISE EXCEPTION 'pfmi_assessment_via_routine_only' USING ERRCODE = '42501';
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END $fn$;

DROP TRIGGER IF EXISTS trg_pfmi_assessments_client_write_guard ON public.pfmi_assessments;
CREATE TRIGGER trg_pfmi_assessments_client_write_guard
  BEFORE INSERT OR UPDATE OR DELETE ON public.pfmi_assessments
  FOR EACH ROW EXECUTE FUNCTION public.trg_pfmi_client_write_guard();

DROP TRIGGER IF EXISTS trg_pfmi_ap_client_write_guard ON public.pfmi_assessment_principles;
CREATE TRIGGER trg_pfmi_ap_client_write_guard
  BEFORE INSERT OR UPDATE OR DELETE ON public.pfmi_assessment_principles
  FOR EACH ROW EXECUTE FUNCTION public.trg_pfmi_client_write_guard();

-- 4. The operator's compliance level and last assessment date come only from an approval.
--    Insert: the two fields are emptied (the save is not refused). Update: only a real change is refused.
CREATE OR REPLACE FUNCTION public.trg_pso_pfmi_fields_guard()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $fn$
BEGIN
  IF current_user IN ('authenticated', 'anon') THEN
    IF TG_OP = 'INSERT' THEN
      NEW.pfmi_compliance_level := NULL;
      NEW.last_pfmi_assessment_date := NULL;
    ELSIF NEW.pfmi_compliance_level IS DISTINCT FROM OLD.pfmi_compliance_level
       OR NEW.last_pfmi_assessment_date IS DISTINCT FROM OLD.last_pfmi_assessment_date THEN
      RAISE EXCEPTION 'pfmi_operator_level_via_approval_only' USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END $fn$;

DROP TRIGGER IF EXISTS trg_pso_pfmi_fields_guard ON public.payment_system_operators;
CREATE TRIGGER trg_pso_pfmi_fields_guard
  BEFORE INSERT OR UPDATE ON public.payment_system_operators
  FOR EACH ROW EXECUTE FUNCTION public.trg_pso_pfmi_fields_guard();

-- 5. One set of issue steps. prudential_action_issue keeps its scope check and then calls this;
--    PFMI approval calls it directly (skipping only the caller's institution scope check).
CREATE OR REPLACE FUNCTION public.prudential_action_issue_internal(
  _entity_id uuid, _action_type text, _title text, _description text DEFAULT NULL::text,
  _severity text DEFAULT 'medium'::text, _due_date date DEFAULT NULL::date, _assigned_to uuid DEFAULT NULL::uuid,
  _source_type text DEFAULT 'manual'::text, _source_id uuid DEFAULT NULL::uuid,
  _evidence_required boolean DEFAULT false, _entity_contact text DEFAULT NULL::text,
  _response_due_at timestamp with time zone DEFAULT NULL::timestamp with time zone,
  _breach_after_days integer DEFAULT NULL::integer, _entity_owner_user_id uuid DEFAULT NULL::uuid)
RETURNS public.prudential_actions
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $function$
DECLARE v_row public.prudential_actions; v_ref text;
BEGIN
  IF _entity_id IS NULL OR _action_type IS NULL OR _title IS NULL THEN
    RAISE EXCEPTION 'entity, action type and title are required' USING ERRCODE='22023';
  END IF;
  PERFORM public.prudential_require_rationale(_description, 10, 'action description');

  -- PRU-18: at most one open action per breach and per early-warning alert.
  IF _source_type IN ('return_breach', 'ewi_alert') AND _source_id IS NOT NULL THEN
    PERFORM pg_advisory_xact_lock(hashtextextended('prudential_action_source:' || _source_type || ':' || _source_id::text, 0));
    SELECT a.action_reference INTO v_ref
      FROM public.prudential_actions a
     WHERE a.source_type = _source_type AND a.source_id = _source_id
       AND a.status NOT IN ('completed', 'waived', 'cancelled')
     ORDER BY a.created_at
     LIMIT 1;
    IF v_ref IS NOT NULL THEN
      RAISE EXCEPTION 'An open supervisory action (%) already exists for this record. Complete, waive or cancel it before issuing another.', v_ref
        USING ERRCODE = '23505';
    END IF;
  END IF;
  INSERT INTO public.prudential_actions(
    entity_id, action_type, title, description, severity, due_date, assigned_to,
    source_type, source_id, evidence_required, entity_contact, response_due_at,
    breach_after_days, entity_owner_user_id, status, created_by)
  VALUES (_entity_id, _action_type, _title, _description, COALESCE(_severity,'medium'), _due_date, _assigned_to,
    COALESCE(_source_type,'manual'), _source_id, COALESCE(_evidence_required,false), _entity_contact, _response_due_at,
    COALESCE(_breach_after_days, 7), _entity_owner_user_id, 'open', auth.uid())
  RETURNING * INTO v_row;
  PERFORM public.prudential_audit_event('prudential_action_issued','prudential_action',v_row.id,
    NULL, to_jsonb(v_row), jsonb_build_object('entity_id',_entity_id,'source_type',_source_type,'source_id',_source_id), _description, 'CREATE');
  RETURN v_row;
END; $function$;

REVOKE ALL ON FUNCTION public.prudential_action_issue_internal(uuid, text, text, text, text, date, uuid, text, uuid, boolean, text, timestamptz, integer, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.prudential_action_issue_internal(uuid, text, text, text, text, date, uuid, text, uuid, boolean, text, timestamptz, integer, uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.prudential_action_issue(_entity_id uuid, _action_type text, _title text, _description text DEFAULT NULL::text, _severity text DEFAULT 'medium'::text, _due_date date DEFAULT NULL::date, _assigned_to uuid DEFAULT NULL::uuid, _source_type text DEFAULT 'manual'::text, _source_id uuid DEFAULT NULL::uuid, _evidence_required boolean DEFAULT false, _entity_contact text DEFAULT NULL::text, _response_due_at timestamp with time zone DEFAULT NULL::timestamp with time zone, _breach_after_days integer DEFAULT NULL::integer, _entity_owner_user_id uuid DEFAULT NULL::uuid)
 RETURNS prudential_actions
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.prudential_enforce('initiate_supervisory_action', _entity_id);
  -- PFMI follow-ups are opened only by an approval, never by hand.
  IF _source_type = 'pfmi_assessment' THEN
    RAISE EXCEPTION 'PFMI follow-up actions are opened only when a PFMI assessment is approved' USING ERRCODE = '42501';
  END IF;
  RETURN public.prudential_action_issue_internal(
    _entity_id, _action_type, _title, _description, _severity, _due_date, _assigned_to,
    _source_type, _source_id, _evidence_required, _entity_contact, _response_due_at,
    _breach_after_days, _entity_owner_user_id);
END; $function$;

-- 6. Due-date change rule (only when the patch carries a different due date).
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

  -- PRU-24: a due date is changed only with a reason and never to a past date. A patch that repeats
  -- the stored due date, or carries none, is not affected.
  IF (_patch->>'due_date') IS NOT NULL
     AND (_patch->>'due_date')::date IS DISTINCT FROM v_before.due_date THEN
    PERFORM public.prudential_require_rationale(_reason, 10, 'reason for changing the due date');
    IF (_patch->>'due_date')::date < public.returns_local_today() THEN
      RAISE EXCEPTION 'the new due date cannot be in the past' USING ERRCODE = '22023';
    END IF;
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

-- 7. Everyone involved in an assessment: starter, submitter, and every officer who rated a principle
--    (the stored last rater plus earlier raters from the audit record).
CREATE OR REPLACE FUNCTION public.pfmi_assessment_involved(_assessment_id uuid)
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT COALESCE(array_agg(DISTINCT u), '{}'::uuid[]) FROM (
    SELECT a.started_by AS u FROM public.pfmi_assessments a WHERE a.id = _assessment_id
    UNION SELECT a.submitted_by FROM public.pfmi_assessments a WHERE a.id = _assessment_id
    UNION SELECT p.assessed_by FROM public.pfmi_assessment_principles p WHERE p.assessment_id = _assessment_id
    UNION SELECT l.user_id FROM public.audit_logs l
           JOIN public.pfmi_assessment_principles p ON l.entity_id = p.id::text
          WHERE l.entity_type = 'pfmi_assessment_principle'
            AND l.action = 'pfmi_principle_saved'
            AND p.assessment_id = _assessment_id
  ) x WHERE u IS NOT NULL;
$fn$;

REVOKE ALL ON FUNCTION public.pfmi_assessment_involved(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.pfmi_assessment_involved(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.pfmi_assessment_overall(_assessment_id uuid)
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT CASE
      WHEN bool_or(regulatory_score = 'not_observed') THEN 'not_observed'
      WHEN bool_or(regulatory_score = 'partly_observed') THEN 'partly_observed'
      WHEN bool_or(regulatory_score = 'broadly_observed') THEN 'broadly_observed'
      ELSE 'observed' END
    FROM public.pfmi_assessment_principles
   WHERE assessment_id = _assessment_id AND regulatory_score <> 'not_applicable';
$fn$;

REVOKE ALL ON FUNCTION public.pfmi_assessment_overall(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.pfmi_assessment_overall(uuid) TO service_role;

-- 8. "Complete" now submits for approval. Same name and arguments as the screen already calls.
CREATE OR REPLACE FUNCTION public.pfmi_complete_assessment(_assessment_id uuid, _summary text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_a public.pfmi_assessments;
  v_missing int;
  v_overall text;
BEGIN
  IF NOT (public.can_act_on_payment_oversight(auth.uid(), 'edit')
          OR public.can_act_on_payment_oversight(auth.uid(), 'workflow_action')) THEN
    RAISE EXCEPTION 'not_authorised_for_payment_oversight' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_a FROM public.pfmi_assessments WHERE id = _assessment_id FOR UPDATE;
  IF v_a.id IS NULL THEN RAISE EXCEPTION 'assessment_not_found'; END IF;
  IF v_a.status = 'completed' THEN RAISE EXCEPTION 'assessment_already_completed'; END IF;
  IF v_a.status = 'pending_approval' THEN RAISE EXCEPTION 'assessment_already_submitted'; END IF;
  IF v_a.status <> 'in_progress' THEN RAISE EXCEPTION 'assessment_not_editable'; END IF;

  SELECT count(*) INTO v_missing FROM public.pfmi_assessment_principles
   WHERE assessment_id = _assessment_id AND regulatory_score IS NULL;
  IF v_missing > 0 THEN RAISE EXCEPTION 'principles_not_assessed: %', v_missing; END IF;

  v_overall := public.pfmi_assessment_overall(_assessment_id);

  -- The overall rating is not stored and the operator is not touched until approval.
  UPDATE public.pfmi_assessments
     SET status = 'pending_approval', submitted_by = auth.uid(), submitted_at = now(),
         summary = COALESCE(_summary, summary), updated_at = now()
   WHERE id = _assessment_id;

  INSERT INTO public.payment_oversight_events (operator_id, assessment_id, event_type, actor_id, metadata)
  VALUES (v_a.operator_id, _assessment_id, 'PFMI_ASSESSMENT_SUBMITTED', auth.uid(),
          jsonb_build_object('proposed_overall_rating', v_overall, 'reference', v_a.reference));

  PERFORM public.prudential_audit_event(
    'pfmi_assessment_submitted', 'pfmi_assessment', _assessment_id,
    jsonb_build_object('status', v_a.status),
    jsonb_build_object('status', 'pending_approval', 'proposed_overall_rating', v_overall),
    jsonb_build_object('operator_id', v_a.operator_id, 'reference', v_a.reference, 'module', 'pfmi'),
    NULL, 'WORKFLOW_TRANSITION'::public.compliance_audit_action);

  RETURN jsonb_build_object('ok', true, 'status', 'pending_approval', 'overall_rating', v_overall);
END $function$;

-- 9. Approve (a different officer): completes, updates the operator, opens follow-up actions.
CREATE OR REPLACE FUNCTION public.pfmi_approve_assessment(_assessment_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_a public.pfmi_assessments;
  v_op public.payment_system_operators;
  v_overall text;
  v_today date := public.returns_local_today();
  v_linked boolean;
  v_p record;
  v_action public.prudential_actions;
  v_followups jsonb := '[]'::jsonb;
  v_opened int := 0;
  v_not_opened int := 0;
  v_label text;
  v_note text;
BEGIN
  IF v_uid IS NULL OR NOT public.can_act_on_payment_oversight(v_uid, 'approve') THEN
    RAISE EXCEPTION 'not_authorised_for_payment_oversight' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_a FROM public.pfmi_assessments WHERE id = _assessment_id FOR UPDATE;
  IF v_a.id IS NULL THEN RAISE EXCEPTION 'assessment_not_found'; END IF;
  IF v_a.status <> 'pending_approval' THEN RAISE EXCEPTION 'assessment_not_pending_approval'; END IF;

  IF v_uid = ANY (public.pfmi_assessment_involved(_assessment_id)) THEN
    RAISE EXCEPTION 'SAME_PERSON: an officer who started, rated or submitted this assessment cannot approve it'
      USING ERRCODE = '42501';
  END IF;

  v_overall := public.pfmi_assessment_overall(_assessment_id);

  SELECT * INTO v_op FROM public.payment_system_operators WHERE id = v_a.operator_id FOR UPDATE;
  v_linked := v_op.entity_id IS NOT NULL
              AND EXISTS (SELECT 1 FROM public.licensees l WHERE l.id = v_op.entity_id);

  FOR v_p IN
    SELECT ap.id, ap.principle_number, ap.regulatory_score, ap.narrative,
           COALESCE(pp.title, 'Principle ' || ap.principle_number::text) AS title
      FROM public.pfmi_assessment_principles ap
      LEFT JOIN public.pfmi_principles pp ON pp.principle_number = ap.principle_number
     WHERE ap.assessment_id = _assessment_id
       AND ap.regulatory_score IN ('partly_observed', 'not_observed')
     ORDER BY ap.principle_number
  LOOP
    v_label := CASE v_p.regulatory_score WHEN 'not_observed' THEN 'Not observed' ELSE 'Partly observed' END;
    IF v_linked THEN
      v_action := public.prudential_action_issue_internal(
        v_op.entity_id,
        'remediation_plan',
        'PFMI Principle ' || v_p.principle_number::text || ' — ' || v_p.title || ': ' || v_label,
        'PFMI assessment ' || v_a.reference || ' (' || v_a.assessment_year::text || ') of ' || v_op.operator_name
          || ': Principle ' || v_p.principle_number::text || ' — ' || v_p.title || ' was rated ' || v_label
          || ' at approval.'
          || CASE WHEN NULLIF(btrim(COALESCE(v_p.narrative, '')), '') IS NOT NULL
                  THEN ' Assessor''s narrative: ' || btrim(v_p.narrative) ELSE '' END,
        CASE v_p.regulatory_score WHEN 'not_observed' THEN 'high' ELSE 'medium' END,
        v_today + CASE v_p.regulatory_score WHEN 'not_observed' THEN 30 ELSE 90 END,
        NULL, 'pfmi_assessment', v_p.id, true, NULL, NULL, NULL, NULL);
      v_note := 'Supervisory action ' || v_action.action_reference || ' opened, due ' || to_char(v_action.due_date, 'YYYY-MM-DD');
      UPDATE public.pfmi_assessment_principles
         SET followup_action_id = v_action.id, followup_note = v_note
       WHERE id = v_p.id;
      INSERT INTO public.payment_oversight_events (operator_id, assessment_id, event_type, actor_id, notes, metadata)
      VALUES (v_a.operator_id, _assessment_id, 'PFMI_FOLLOWUP_OPENED', v_uid, v_note,
              jsonb_build_object('principle_number', v_p.principle_number, 'rating', v_p.regulatory_score,
                                 'action_id', v_action.id, 'action_reference', v_action.action_reference,
                                 'due_date', v_action.due_date, 'entity_id', v_op.entity_id));
      v_opened := v_opened + 1;
      v_followups := v_followups || jsonb_build_object(
        'principle_number', v_p.principle_number, 'rating', v_p.regulatory_score, 'opened', true,
        'action_id', v_action.id, 'action_reference', v_action.action_reference, 'due_date', v_action.due_date);
    ELSE
      v_note := 'No action could be opened: operator not linked to a licensed institution';
      UPDATE public.pfmi_assessment_principles SET followup_note = v_note WHERE id = v_p.id;
      INSERT INTO public.payment_oversight_events (operator_id, assessment_id, event_type, actor_id, notes, metadata)
      VALUES (v_a.operator_id, _assessment_id, 'PFMI_FOLLOWUP_NOT_OPENED', v_uid, v_note,
              jsonb_build_object('principle_number', v_p.principle_number, 'rating', v_p.regulatory_score));
      v_not_opened := v_not_opened + 1;
      v_followups := v_followups || jsonb_build_object(
        'principle_number', v_p.principle_number, 'rating', v_p.regulatory_score, 'opened', false, 'note', v_note);
    END IF;
  END LOOP;

  UPDATE public.pfmi_assessments
     SET status = 'completed', completed_at = now(), completed_by = v_uid,
         approved_at = now(), approved_by = v_uid,
         overall_rating = v_overall,
         followup_summary = jsonb_build_object('linked_institution', v_linked, 'opened', v_opened,
                                               'not_opened', v_not_opened, 'items', v_followups),
         updated_at = now()
   WHERE id = _assessment_id;

  UPDATE public.payment_system_operators
     SET last_pfmi_assessment_date = v_today,
         pfmi_compliance_level = v_overall, updated_at = now()
   WHERE id = v_a.operator_id;

  INSERT INTO public.payment_oversight_events (operator_id, assessment_id, event_type, actor_id, metadata)
  VALUES (v_a.operator_id, _assessment_id, 'PFMI_ASSESSMENT_APPROVED', v_uid,
          jsonb_build_object('overall_rating', v_overall, 'reference', v_a.reference,
                             'followups_opened', v_opened, 'followups_not_opened', v_not_opened));
  -- Kept for readers of the existing event name.
  INSERT INTO public.payment_oversight_events (operator_id, assessment_id, event_type, actor_id, metadata)
  VALUES (v_a.operator_id, _assessment_id, 'PFMI_ASSESSMENT_COMPLETED', v_uid,
          jsonb_build_object('overall_rating', v_overall, 'reference', v_a.reference));

  PERFORM public.prudential_audit_event(
    'pfmi_assessment_approved', 'pfmi_assessment', _assessment_id,
    jsonb_build_object('status', 'pending_approval'),
    jsonb_build_object('status', 'completed', 'overall_rating', v_overall,
                       'followups_opened', v_opened, 'followups_not_opened', v_not_opened),
    jsonb_build_object('operator_id', v_a.operator_id, 'reference', v_a.reference, 'module', 'pfmi',
                       'submitted_by', v_a.submitted_by),
    NULL, 'WORKFLOW_TRANSITION'::public.compliance_audit_action);

  IF v_overall IN ('partly_observed', 'not_observed') THEN
    PERFORM public.notification_enqueue_event(
      'prudential.pfmi_non_observance', 'pfmi_assessment', _assessment_id,
      jsonb_build_object(
        'assessment_id', _assessment_id, 'reference', v_a.reference,
        'operator_id', v_a.operator_id, 'operator_name', v_op.operator_name,
        'entity_id', v_op.entity_id, 'overall_rating', v_overall,
        'cta_url', '/prudential/payment-systems/assessments/' || _assessment_id,
        'cta_label', 'Open assessment'),
      v_overall);
  END IF;

  RETURN jsonb_build_object('ok', true, 'status', 'completed', 'overall_rating', v_overall,
                            'linked_institution', v_linked,
                            'followups_opened', v_opened, 'followups_not_opened', v_not_opened);
END $function$;

-- 10. Return with a reason (a different officer): back to in progress.
CREATE OR REPLACE FUNCTION public.pfmi_return_assessment(_assessment_id uuid, _reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_a public.pfmi_assessments;
BEGIN
  IF v_uid IS NULL OR NOT public.can_act_on_payment_oversight(v_uid, 'approve') THEN
    RAISE EXCEPTION 'not_authorised_for_payment_oversight' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_a FROM public.pfmi_assessments WHERE id = _assessment_id FOR UPDATE;
  IF v_a.id IS NULL THEN RAISE EXCEPTION 'assessment_not_found'; END IF;
  IF v_a.status <> 'pending_approval' THEN RAISE EXCEPTION 'assessment_not_pending_approval'; END IF;

  IF v_uid = ANY (public.pfmi_assessment_involved(_assessment_id)) THEN
    RAISE EXCEPTION 'SAME_PERSON: an officer who started, rated or submitted this assessment cannot return it'
      USING ERRCODE = '42501';
  END IF;

  IF _reason IS NULL OR length(btrim(_reason)) < 10 THEN
    RAISE EXCEPTION 'return_reason_required' USING ERRCODE = '22023';
  END IF;

  UPDATE public.pfmi_assessments
     SET status = 'in_progress', returned_by = v_uid, returned_at = now(),
         return_reason = btrim(_reason), updated_at = now()
   WHERE id = _assessment_id;

  INSERT INTO public.payment_oversight_events (operator_id, assessment_id, event_type, actor_id, notes, metadata)
  VALUES (v_a.operator_id, _assessment_id, 'PFMI_ASSESSMENT_RETURNED', v_uid, btrim(_reason),
          jsonb_build_object('reference', v_a.reference, 'submitted_by', v_a.submitted_by));

  PERFORM public.prudential_audit_event(
    'pfmi_assessment_returned', 'pfmi_assessment', _assessment_id,
    jsonb_build_object('status', 'pending_approval'),
    jsonb_build_object('status', 'in_progress'),
    jsonb_build_object('operator_id', v_a.operator_id, 'reference', v_a.reference, 'module', 'pfmi'),
    btrim(_reason), 'WORKFLOW_TRANSITION'::public.compliance_audit_action);

  RETURN jsonb_build_object('ok', true, 'status', 'in_progress');
END $function$;

REVOKE ALL ON FUNCTION public.pfmi_approve_assessment(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.pfmi_return_assessment(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pfmi_approve_assessment(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.pfmi_return_assessment(uuid, text) TO authenticated, service_role;

-- 11. One open assessment per operator: in progress or pending approval.
CREATE OR REPLACE FUNCTION public.pfmi_start_assessment(_operator_id uuid, _year integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_op public.payment_system_operators;
  v_year int := COALESCE(_year, EXTRACT(YEAR FROM now())::int);
  v_id uuid;
  v_ref text;
  v_seq int;
  v_count int;
BEGIN
  IF NOT (public.can_act_on_payment_oversight(auth.uid(), 'create')
          OR public.can_act_on_payment_oversight(auth.uid(), 'edit')) THEN
    RAISE EXCEPTION 'not_authorised_for_payment_oversight';
  END IF;

  SELECT * INTO v_op FROM public.payment_system_operators WHERE id = _operator_id;
  IF v_op.id IS NULL THEN RAISE EXCEPTION 'operator_not_found'; END IF;

  IF EXISTS (SELECT 1 FROM public.pfmi_assessments
              WHERE operator_id = _operator_id AND status IN ('in_progress', 'pending_approval')) THEN
    RAISE EXCEPTION 'assessment_already_in_progress';
  END IF;

  SELECT COALESCE(MAX((regexp_replace(reference, '^PFMI-\d{4}-', ''))::int), 0) + 1
    INTO v_seq FROM public.pfmi_assessments
   WHERE reference LIKE 'PFMI-' || v_year::text || '-%';
  v_ref := 'PFMI-' || v_year::text || '-' || lpad(v_seq::text, 4, '0');

  INSERT INTO public.pfmi_assessments (reference, operator_id, assessment_year, started_by)
  VALUES (v_ref, _operator_id, v_year, auth.uid())
  RETURNING id INTO v_id;

  INSERT INTO public.pfmi_assessment_principles (assessment_id, principle_number)
  SELECT v_id, a.principle_number
    FROM public.pfmi_principle_applicability a
   WHERE a.operator_type = v_op.operator_type;
  GET DIAGNOSTICS v_count = ROW_COUNT;

  IF v_count = 0 THEN
    INSERT INTO public.pfmi_assessment_principles (assessment_id, principle_number)
    SELECT v_id, p.principle_number FROM public.pfmi_principles p;
  END IF;

  INSERT INTO public.payment_oversight_events (operator_id, assessment_id, event_type, actor_id, metadata)
  VALUES (_operator_id, v_id, 'PFMI_ASSESSMENT_INITIATED', auth.uid(),
          jsonb_build_object('reference', v_ref, 'year', v_year));

  RETURN jsonb_build_object('ok', true, 'assessment_id', v_id, 'reference', v_ref);
END $function$;