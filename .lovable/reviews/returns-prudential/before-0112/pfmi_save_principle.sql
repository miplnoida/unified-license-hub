CREATE OR REPLACE FUNCTION public.pfmi_save_principle(_assessment_id uuid, _principle_number integer, _self_score text DEFAULT NULL::text, _regulatory_score text DEFAULT NULL::text, _narrative text DEFAULT NULL::text, _evidence jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_status text;
        v_before public.pfmi_assessment_principles;
        v_after public.pfmi_assessment_principles;
BEGIN
  IF NOT public.can_act_on_payment_oversight(auth.uid(), 'edit') THEN
    RAISE EXCEPTION 'not_authorised_for_payment_oversight';
  END IF;
  SELECT status INTO v_status FROM public.pfmi_assessments WHERE id = _assessment_id;
  IF v_status IS NULL THEN RAISE EXCEPTION 'assessment_not_found'; END IF;
  IF v_status <> 'in_progress' THEN RAISE EXCEPTION 'assessment_not_editable'; END IF;

  IF _regulatory_score IS NOT NULL AND _regulatory_score NOT IN
     ('observed','broadly_observed','partly_observed','not_observed','not_applicable') THEN
    RAISE EXCEPTION 'invalid_regulatory_score';
  END IF;

  SELECT * INTO v_before FROM public.pfmi_assessment_principles
   WHERE assessment_id = _assessment_id AND principle_number = _principle_number;

  UPDATE public.pfmi_assessment_principles
     SET self_score = COALESCE(_self_score, self_score),
         regulatory_score = COALESCE(_regulatory_score, regulatory_score),
         narrative = COALESCE(_narrative, narrative),
         evidence = COALESCE(_evidence, evidence),
         assessed_by = auth.uid(), assessed_at = now(), updated_at = now()
   WHERE assessment_id = _assessment_id AND principle_number = _principle_number
  RETURNING * INTO v_after;

  IF NOT FOUND THEN RAISE EXCEPTION 'principle_not_in_assessment'; END IF;

  PERFORM public.prudential_audit_event(
    'pfmi_principle_saved',
    'pfmi_assessment_principle',
    v_after.id,
    jsonb_build_object(
      'self_score', v_before.self_score,
      'regulatory_score', v_before.regulatory_score,
      'narrative', v_before.narrative),
    jsonb_build_object(
      'self_score', v_after.self_score,
      'regulatory_score', v_after.regulatory_score,
      'narrative', v_after.narrative),
    jsonb_build_object('assessment_id', _assessment_id, 'principle_number', _principle_number, 'module', 'pfmi'),
    NULL,
    'UPDATE'::public.compliance_audit_action);

  RETURN jsonb_build_object('ok', true);
END $function$

