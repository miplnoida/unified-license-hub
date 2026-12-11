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
END $function$

