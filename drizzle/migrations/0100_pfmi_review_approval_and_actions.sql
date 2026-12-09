-- PFMI assessments: second-person approval and follow-up actions (PRU-24), 2026-12-08.
-- Completed assessments are not changed. Rollback: .lovable/reviews/returns-prudential-fix/0100-pfmi.ROLLBACK.sql
--
-- PRU-24  One officer could rate every principle, complete the assessment and set the operator's compliance level
--         alone; tables were directly writable, so the rating could be changed after completion; and principles
--         rated partly / not observed produced no follow-up. Now:
--           * "Complete" submits the assessment for approval (status pending_approval);
--           * a different officer with approve authority approves (status completed, operator level updated)
--             or returns it with a reason (back to in_progress);
--           * approval opens one supervisory action per partly / not observed principle when the operator is
--             linked to a licensed entity (otherwise the event records that no action could be opened);
--           * assessments and principle ratings change only through the routines.

ALTER TABLE public.pfmi_assessments
  ADD COLUMN IF NOT EXISTS submitted_by uuid,
  ADD COLUMN IF NOT EXISTS submitted_at timestamptz,
  ADD COLUMN IF NOT EXISTS returned_reason text;

DROP POLICY IF EXISTS pfmi_assess_write ON public.pfmi_assessments;
DROP POLICY IF EXISTS pfmi_ap_write ON public.pfmi_assessment_principles;
REVOKE INSERT, UPDATE, DELETE ON public.pfmi_assessments FROM authenticated, anon;
REVOKE INSERT, UPDATE, DELETE ON public.pfmi_assessment_principles FROM authenticated, anon;

ALTER TABLE public.prudential_actions DROP CONSTRAINT IF EXISTS prudential_actions_source_type_check;
ALTER TABLE public.prudential_actions ADD CONSTRAINT prudential_actions_source_type_check CHECK (source_type = ANY (ARRAY[
  'return_breach','assessment','manual','escalation','stress_indicator','examination_finding','ewi_alert','group_risk',
  'pfmi_principle']::text[]));

-- Submit for approval (keeps the existing name the screen calls).
CREATE OR REPLACE FUNCTION public.pfmi_complete_assessment(_assessment_id uuid, _summary text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_a public.pfmi_assessments; v_missing int; v_overall text;
BEGIN
  IF NOT (public.can_act_on_payment_oversight(auth.uid(), 'edit')
          OR public.can_act_on_payment_oversight(auth.uid(), 'workflow_action')) THEN
    RAISE EXCEPTION 'not_authorised_for_payment_oversight';
  END IF;
  SELECT * INTO v_a FROM public.pfmi_assessments WHERE id = _assessment_id FOR UPDATE;
  IF v_a.id IS NULL THEN RAISE EXCEPTION 'assessment_not_found'; END IF;
  IF v_a.status <> 'in_progress' THEN RAISE EXCEPTION 'assessment_not_editable'; END IF;

  SELECT count(*) INTO v_missing FROM public.pfmi_assessment_principles
   WHERE assessment_id = _assessment_id AND regulatory_score IS NULL;
  IF v_missing > 0 THEN RAISE EXCEPTION 'principles_not_assessed: %', v_missing; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.pfmi_assessment_principles WHERE assessment_id = _assessment_id) THEN
    RAISE EXCEPTION 'principles_not_assessed: all';
  END IF;

  SELECT CASE
      WHEN bool_or(regulatory_score = 'not_observed') THEN 'not_observed'
      WHEN bool_or(regulatory_score = 'partly_observed') THEN 'partly_observed'
      WHEN bool_or(regulatory_score = 'broadly_observed') THEN 'broadly_observed'
      WHEN bool_or(regulatory_score = 'observed') THEN 'observed'
      ELSE 'not_applicable' END
    INTO v_overall
    FROM public.pfmi_assessment_principles
   WHERE assessment_id = _assessment_id AND regulatory_score <> 'not_applicable';

  UPDATE public.pfmi_assessments
     SET status = 'pending_approval', overall_rating = COALESCE(v_overall, 'not_applicable'),
         summary = COALESCE(_summary, summary), submitted_by = auth.uid(), submitted_at = now(),
         returned_reason = NULL, updated_at = now()
   WHERE id = _assessment_id;

  INSERT INTO public.payment_oversight_events (operator_id, assessment_id, event_type, actor_id, metadata)
  VALUES (v_a.operator_id, _assessment_id, 'PFMI_ASSESSMENT_SUBMITTED', auth.uid(),
          jsonb_build_object('proposed_rating', v_overall, 'reference', v_a.reference));

  RETURN jsonb_build_object('ok', true, 'status', 'pending_approval', 'overall_rating', COALESCE(v_overall, 'not_applicable'));
END $$;
REVOKE ALL ON FUNCTION public.pfmi_complete_assessment(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pfmi_complete_assessment(uuid,text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.pfmi_decide_assessment(_assessment_id uuid, _decision text, _reason text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_a public.pfmi_assessments; v_op public.payment_system_operators; p record; v_actions int := 0; v_unlinked int := 0;
BEGIN
  IF NOT public.can_act_on_payment_oversight(auth.uid(), 'approve') THEN
    RAISE EXCEPTION 'not_authorised_to_approve_pfmi' USING ERRCODE = '42501';
  END IF;
  IF _decision NOT IN ('approve', 'return') THEN RAISE EXCEPTION 'invalid_decision' USING ERRCODE = '22023'; END IF;
  SELECT * INTO v_a FROM public.pfmi_assessments WHERE id = _assessment_id FOR UPDATE;
  IF v_a.id IS NULL THEN RAISE EXCEPTION 'assessment_not_found'; END IF;
  IF v_a.status <> 'pending_approval' THEN RAISE EXCEPTION 'assessment_not_awaiting_approval'; END IF;
  IF v_a.submitted_by = auth.uid() AND NOT public.is_super_admin(auth.uid()) THEN
    RAISE EXCEPTION 'submitter_cannot_decide' USING ERRCODE = '42501';
  END IF;

  IF _decision = 'return' THEN
    IF length(btrim(COALESCE(_reason, ''))) < 10 THEN
      RAISE EXCEPTION 'A reason of at least 10 characters is required to return an assessment' USING ERRCODE = '22023';
    END IF;
    UPDATE public.pfmi_assessments SET status = 'in_progress', returned_reason = _reason, updated_at = now()
     WHERE id = _assessment_id;
    INSERT INTO public.payment_oversight_events (operator_id, assessment_id, event_type, actor_id, metadata)
    VALUES (v_a.operator_id, _assessment_id, 'PFMI_ASSESSMENT_RETURNED', auth.uid(), jsonb_build_object('reason', _reason));
    RETURN jsonb_build_object('ok', true, 'status', 'in_progress');
  END IF;

  UPDATE public.pfmi_assessments
     SET status = 'completed', completed_at = now(), completed_by = auth.uid(), updated_at = now()
   WHERE id = _assessment_id;

  UPDATE public.payment_system_operators
     SET last_pfmi_assessment_date = current_date, pfmi_compliance_level = v_a.overall_rating, updated_at = now()
   WHERE id = v_a.operator_id
  RETURNING * INTO v_op;

  FOR p IN
    SELECT ap.id, ap.principle_number, ap.regulatory_score, pr.title
      FROM public.pfmi_assessment_principles ap
      LEFT JOIN public.pfmi_principles pr ON pr.principle_number = ap.principle_number
     WHERE ap.assessment_id = _assessment_id AND ap.regulatory_score IN ('partly_observed', 'not_observed')
     ORDER BY ap.principle_number
  LOOP
    IF v_op.entity_id IS NULL THEN v_unlinked := v_unlinked + 1; CONTINUE; END IF;
    INSERT INTO public.prudential_actions(entity_id, action_type, title, description, severity, due_date,
      source_type, source_id, evidence_required, breach_after_days, status, created_by)
    VALUES (v_op.entity_id, 'remediation_plan',
      'PFMI principle ' || p.principle_number || ' ' || replace(p.regulatory_score, '_', ' '),
      'Assessment ' || v_a.reference || ' rated principle ' || p.principle_number
        || COALESCE(' (' || p.title || ')', '') || ' as ' || replace(p.regulatory_score, '_', ' ')
        || '. Provide a remediation plan with evidence.',
      CASE WHEN p.regulatory_score = 'not_observed' THEN 'high' ELSE 'medium' END,
      current_date + CASE WHEN p.regulatory_score = 'not_observed' THEN 30 ELSE 60 END,
      'pfmi_principle', p.id, true, 7, 'open', auth.uid());
    v_actions := v_actions + 1;
  END LOOP;

  INSERT INTO public.payment_oversight_events (operator_id, assessment_id, event_type, actor_id, metadata)
  VALUES (v_a.operator_id, _assessment_id, 'PFMI_ASSESSMENT_COMPLETED', auth.uid(),
          jsonb_build_object('overall_rating', v_a.overall_rating, 'reference', v_a.reference,
                             'submitted_by', v_a.submitted_by, 'actions_opened', v_actions,
                             'principles_without_linked_entity', v_unlinked));

  IF v_a.overall_rating IN ('partly_observed', 'not_observed') THEN
    PERFORM public.notification_enqueue_event(
      'prudential.pfmi_non_observance', 'pfmi_assessment', _assessment_id,
      jsonb_build_object(
        'assessment_id', _assessment_id, 'reference', v_a.reference,
        'operator_id', v_a.operator_id, 'operator_name', v_op.operator_name,
        'entity_id', v_op.entity_id, 'overall_rating', v_a.overall_rating,
        'cta_url', '/prudential/payment-systems/assessments/' || _assessment_id,
        'cta_label', 'Open assessment'),
      v_a.overall_rating);
  END IF;

  RETURN jsonb_build_object('ok', true, 'status', 'completed', 'overall_rating', v_a.overall_rating,
                            'actions_opened', v_actions, 'principles_without_linked_entity', v_unlinked);
END $$;
REVOKE ALL ON FUNCTION public.pfmi_decide_assessment(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pfmi_decide_assessment(uuid,text,text) TO authenticated, service_role;

-- PRU-24: an assessment awaiting approval also blocks starting another for the same operator.
-- (based on supabase/migrations/20260806080520_e73af19e-e646-4683-9947-e6ea389d5972.sql)
CREATE OR REPLACE FUNCTION public.pfmi_start_assessment(_operator_id uuid, _year int DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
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
END $$;

