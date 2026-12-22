-- Module 08: an existing fee record is also returned to staff only for their own regulators.
CREATE OR REPLACE FUNCTION public.fee_assessment_ensure(_application_id uuid, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app record;
  v_res jsonb;
  v_line jsonb;
  v_total numeric := 0;
  v_id uuid;
  v_seq bigint;
  v_no text;
  v_i int := 0;
BEGIN
  IF NOT public.fee_can_view_application_finance(v_uid, _application_id) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'You do not have access to the financial record of this application.';
  END IF;
  -- Staff reach a fee record, new or existing, only for a regulator they are assigned to.
  IF public.is_internal_staff_user(v_uid) AND NOT public.is_super_admin(v_uid)
     AND NOT public.sec_actor_covers_regulators(v_uid, ARRAY[public.fee_event_regulator(_application_id)]) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'This record is not available to you, or belongs to a regulator outside your assignment.';
  END IF;

  SELECT id, applicant_id, entity_id, request_kind, data INTO v_app
    FROM public.applications WHERE id = _application_id FOR UPDATE;
  IF v_app.id IS NULL THEN
    RAISE EXCEPTION 'APPLICATION_NOT_FOUND' USING ERRCODE = 'P0002';
  END IF;

  SELECT id INTO v_id FROM public.fee_assessments
   WHERE application_id = _application_id AND status <> 'VOID' LIMIT 1;
  IF v_id IS NOT NULL THEN
    RETURN public.fee_assessment_state(_application_id);
  END IF;

  -- Recording a new fee is a fee-officer action for staff: fee rights over the application's
  -- regulator are required. Applicants and institution users are unaffected.
  IF public.is_internal_staff_user(v_uid)
     AND NOT public.fee_can_administer_regulator(v_uid, public.fee_event_regulator(_application_id)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'Recording a fee needs fee rights for the regulator of this application.';
  END IF;

  v_res := public.fee_assessment_resolve_lines(_application_id);

  SELECT COALESCE(sum((x->>'amount')::numeric), 0) INTO v_total
    FROM jsonb_array_elements(COALESCE(v_res->'lines','[]'::jsonb)) x
   WHERE COALESCE((x->>'blocking')::boolean, true);

  v_seq := nextval('public.fee_assessment_number_seq');
  v_no := 'FA-' || to_char(now(), 'YYYY') || '-' || lpad(v_seq::text, 6, '0');

  INSERT INTO public.fee_assessments(
    assessment_number, subject_type, application_id, license_id, service_id, entity_id,
    request_kind, matter_kind, service_code, basis, resolution_source, config_snapshot,
    lines, assessed_total, currency, status, assessed_by, assessed_source, idempotency_key)
  VALUES (
    v_no, 'APPLICATION', _application_id,
    NULLIF(btrim(COALESCE(v_res->>'license_id','')),'')::uuid,
    NULLIF(btrim(COALESCE(v_res->>'service_id','')),'')::uuid,
    v_app.entity_id, v_app.request_kind, v_res->>'matter_kind', v_res->>'service_code',
    COALESCE(v_res->>'basis','NO_FEE_RESOLVED'), COALESCE(v_res->>'source','NONE'),
    COALESCE(v_res->'config_snapshot','{}'::jsonb),
    COALESCE(v_res->'lines','[]'::jsonb), ROUND(v_total,2),
    COALESCE(v_res->>'currency',public.monetary_base_currency()), 'ASSESSED', v_uid, 'SERVER',
    'APP:' || _application_id::text || ':' || v_seq::text)
  ON CONFLICT DO NOTHING
  RETURNING id INTO v_id;

  IF v_id IS NULL THEN
    -- lost a concurrent race: the winner's assessment is authoritative
    RETURN public.fee_assessment_state(_application_id);
  END IF;

  FOR v_line IN SELECT value FROM jsonb_array_elements(COALESCE(v_res->'lines','[]'::jsonb)) LOOP
    v_i := v_i + 1;
    INSERT INTO public.fee_assessment_lines(
      assessment_id, line_no, fee_type_code, fee_type_id, description, unit_amount, quantity,
      amount, currency, fee_configuration_id, binding_id, blocking, source_snapshot)
    VALUES (v_id, v_i, v_line->>'fee_type_code',
      NULLIF(btrim(COALESCE(v_line->>'fee_type_id','')),'')::uuid,
      v_line->>'description',
      ROUND(COALESCE((v_line->>'unit_amount')::numeric, (v_line->>'amount')::numeric, 0),2),
      COALESCE((v_line->>'quantity')::numeric, 1),
      ROUND(COALESCE((v_line->>'amount')::numeric,0),2),
      COALESCE(v_line->>'currency', v_res->>'currency', public.monetary_base_currency()),
      NULLIF(btrim(COALESCE(v_line->>'fee_configuration_id','')),'')::uuid,
      NULLIF(btrim(COALESCE(v_line->>'binding_id','')),'')::uuid,
      COALESCE((v_line->>'blocking')::boolean, true), v_line);
  END LOOP;

  IF v_total > 0 THEN
    INSERT INTO public.fee_ledger_entries(assessment_id, application_id, entry_type, amount,
                                          currency, reason, metadata, created_by)
    VALUES (v_id, _application_id, 'CHARGE', ROUND(v_total,2),
            COALESCE(v_res->>'currency',public.monetary_base_currency()),
            COALESCE(_reason, 'Assessment of record raised'),
            jsonb_build_object('assessment_number', v_no, 'source', v_res->>'source'), v_uid);
  END IF;

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (v_uid, 'fee.assessment.created', 'fee_assessment', v_id,
          jsonb_build_object('application_id', _application_id, 'assessed_total', ROUND(v_total,2),
                             'currency', COALESCE(v_res->>'currency',public.monetary_base_currency())),
          jsonb_build_object('assessment_number', v_no, 'source', v_res->>'source',
                             'basis', v_res->>'basis'));

  RETURN public.fee_assessment_state(_application_id);
END $function$;
