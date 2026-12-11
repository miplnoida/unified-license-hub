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
END $function$

