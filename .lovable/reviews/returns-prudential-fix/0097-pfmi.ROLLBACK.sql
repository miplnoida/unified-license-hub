-- Rollback for 0097 (PRU-24): restores single-step PFMI completion and direct table writes.

-- previous definition from supabase/migrations/20260806080520_e73af19e-e646-4683-9947-e6ea389d5972.sql
CREATE OR REPLACE FUNCTION public.pfmi_complete_assessment(_assessment_id uuid, _summary text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_a public.pfmi_assessments;
  v_missing int;
  v_overall text;
  v_op public.payment_system_operators;
BEGIN
  IF NOT (public.can_act_on_payment_oversight(auth.uid(), 'edit')
          OR public.can_act_on_payment_oversight(auth.uid(), 'workflow_action')) THEN
    RAISE EXCEPTION 'not_authorised_for_payment_oversight';
  END IF;

  SELECT * INTO v_a FROM public.pfmi_assessments WHERE id = _assessment_id;
  IF v_a.id IS NULL THEN RAISE EXCEPTION 'assessment_not_found'; END IF;
  IF v_a.status = 'completed' THEN RAISE EXCEPTION 'assessment_already_completed'; END IF;

  SELECT count(*) INTO v_missing FROM public.pfmi_assessment_principles
   WHERE assessment_id = _assessment_id AND regulatory_score IS NULL;
  IF v_missing > 0 THEN RAISE EXCEPTION 'principles_not_assessed: %', v_missing; END IF;

  SELECT CASE
      WHEN bool_or(regulatory_score = 'not_observed') THEN 'not_observed'
      WHEN bool_or(regulatory_score = 'partly_observed') THEN 'partly_observed'
      WHEN bool_or(regulatory_score = 'broadly_observed') THEN 'broadly_observed'
      ELSE 'observed' END
    INTO v_overall
    FROM public.pfmi_assessment_principles
   WHERE assessment_id = _assessment_id AND regulatory_score <> 'not_applicable';

  UPDATE public.pfmi_assessments
     SET status = 'completed', completed_at = now(), completed_by = auth.uid(),
         overall_rating = v_overall, summary = COALESCE(_summary, summary), updated_at = now()
   WHERE id = _assessment_id;

  UPDATE public.payment_system_operators
     SET last_pfmi_assessment_date = current_date,
         pfmi_compliance_level = v_overall, updated_at = now()
   WHERE id = v_a.operator_id
  RETURNING * INTO v_op;

  INSERT INTO public.payment_oversight_events (operator_id, assessment_id, event_type, actor_id, metadata)
  VALUES (v_a.operator_id, _assessment_id, 'PFMI_ASSESSMENT_COMPLETED', auth.uid(),
          jsonb_build_object('overall_rating', v_overall, 'reference', v_a.reference));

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

  RETURN jsonb_build_object('ok', true, 'overall_rating', v_overall);
END $$;

-- previous definition from supabase/migrations/20260806080520_e73af19e-e646-4683-9947-e6ea389d5972.sql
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
              WHERE operator_id = _operator_id AND status = 'in_progress') THEN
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

DROP FUNCTION IF EXISTS public.pfmi_decide_assessment(uuid, text, text);
-- Assessments awaiting approval go back to in progress so the restored single-step completion can finish them.
UPDATE public.pfmi_assessments SET status = 'in_progress' WHERE status = 'pending_approval';
ALTER TABLE public.prudential_actions DROP CONSTRAINT IF EXISTS prudential_actions_source_type_check;
ALTER TABLE public.prudential_actions ADD CONSTRAINT prudential_actions_source_type_check CHECK (source_type = ANY (ARRAY[
  'return_breach','assessment','manual','escalation','stress_indicator','examination_finding','ewi_alert','group_risk']::text[])) NOT VALID;
CREATE POLICY pfmi_assess_write ON public.pfmi_assessments FOR ALL TO authenticated
USING (public.can_act_on_payment_oversight(auth.uid(), 'edit')) WITH CHECK (public.can_act_on_payment_oversight(auth.uid(), 'edit'));
CREATE POLICY pfmi_ap_write ON public.pfmi_assessment_principles FOR ALL TO authenticated
USING (public.can_act_on_payment_oversight(auth.uid(), 'edit')) WITH CHECK (public.can_act_on_payment_oversight(auth.uid(), 'edit'));
GRANT INSERT, UPDATE, DELETE ON public.pfmi_assessments, public.pfmi_assessment_principles TO authenticated;
-- Added columns (submitted_by, submitted_at, returned_reason) are kept: they hold the approval history.
