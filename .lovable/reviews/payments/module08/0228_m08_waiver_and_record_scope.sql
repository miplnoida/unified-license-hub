-- Module 08 (independent review): waiver list, financial record and fee recording follow the officer's regulators.
CREATE OR REPLACE FUNCTION public.fee_waiver_can_read(_assessment_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $fn$
  SELECT auth.uid() IS NOT NULL AND (
    public.is_super_admin(auth.uid())
    OR ((public.has_permission(auth.uid(),'fee_management','view') OR public.has_permission(auth.uid(),'fee_management','edit'))
        AND public.sec_actor_covers_regulators(auth.uid(),
              ARRAY[(SELECT a.regulator_id FROM public.fee_assessments fa
                       JOIN public.applications a ON a.id = fa.application_id
                      WHERE fa.id = _assessment_id)])));
$fn$;
REVOKE EXECUTE ON FUNCTION public.fee_waiver_can_read(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fee_waiver_can_read(uuid) TO authenticated, service_role;
DROP POLICY IF EXISTS fee_waivers_read ON public.fee_waivers;
CREATE POLICY fee_waivers_read ON public.fee_waivers FOR SELECT TO authenticated
  USING (requested_by = (select auth.uid()) OR public.fee_waiver_can_read(assessment_id));

CREATE OR REPLACE FUNCTION public.fee_assessment_overview(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_state jsonb;
  v_internal boolean;
  v_aid uuid;
BEGIN
  v_internal := public.is_internal_staff_user(v_uid);
  -- Staff read a financial record only for a regulator they are assigned to.
  IF v_internal AND NOT public.is_super_admin(v_uid)
     AND NOT public.sec_actor_covers_regulators(v_uid, ARRAY[public.fee_event_regulator(_application_id)]) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'This record is not available to you, or belongs to a regulator outside your assignment.';
  END IF;
  v_state := public.fee_assessment_state(_application_id);
  v_aid := NULLIF(v_state->>'assessment_id','')::uuid;

  RETURN v_state || jsonb_build_object(
    'is_internal', v_internal,
    'payments', COALESCE((SELECT jsonb_agg(jsonb_build_object(
        'id', p.id, 'amount', p.amount, 'currency', p.currency, 'status', p.status,
        'payment_method', p.payment_method, 'payment_channel', p.payment_channel,
        'offline_method', p.offline_method, 'verification_status', p.verification_status,
        'transaction_ref', p.transaction_ref, 'receipt_number', p.receipt_number,
        'paid_at', p.paid_at, 'created_at', p.created_at) ORDER BY p.created_at DESC)
      FROM public.payments p WHERE p.application_id = _application_id), '[]'::jsonb),
    'allocations', COALESCE((SELECT jsonb_agg(to_jsonb(al) ORDER BY al.allocated_at DESC)
      FROM public.fee_payment_allocations al WHERE al.assessment_id = v_aid), '[]'::jsonb),
    'waivers', COALESCE((SELECT jsonb_agg(to_jsonb(w) ORDER BY w.requested_at DESC)
      FROM public.fee_waivers w WHERE w.assessment_id = v_aid), '[]'::jsonb),
    'refunds', COALESCE((SELECT jsonb_agg(to_jsonb(r) ORDER BY r.created_at DESC)
      FROM public.refunds r JOIN public.payments p ON p.id = r.payment_id
     WHERE p.application_id = _application_id), '[]'::jsonb),
    'ledger', COALESCE((SELECT jsonb_agg(to_jsonb(l) ORDER BY l.created_at, l.id)
      FROM public.fee_ledger_entries l
     WHERE l.application_id = _application_id OR l.assessment_id = v_aid), '[]'::jsonb),
    'reconciliation_exceptions', CASE WHEN v_internal THEN
        COALESCE((SELECT jsonb_agg(to_jsonb(ri) ORDER BY ri.created_at DESC)
          FROM public.fee_reconciliation_items ri
         WHERE ri.status IN ('UNMATCHED','EXCEPTION')
           AND public.fee_reconciliation_in_scope(v_uid, ri.payment_id, ri.run_id)
           AND (ri.assessment_id = v_aid
                OR ri.payment_id IN (SELECT id FROM public.payments WHERE application_id = _application_id))), '[]'::jsonb)
      ELSE '[]'::jsonb END,
    -- Audit trail of the whole financial record: payments, the assessment, and the waivers,
    -- refunds and statement lines that belong to them.
    'audit', CASE WHEN v_internal THEN
        COALESCE((SELECT jsonb_agg(jsonb_build_object('action', al.action, 'at', al.created_at,
                                                      'user_id', al.user_id, 'metadata', al.metadata)
                                   ORDER BY al.created_at DESC)
          FROM public.audit_logs al
         WHERE al.entity_id::text IN (
                 SELECT p.id::text FROM public.payments p WHERE p.application_id = _application_id
                 UNION ALL SELECT v_aid::text WHERE v_aid IS NOT NULL
                 UNION ALL SELECT w.id::text FROM public.fee_waivers w WHERE w.assessment_id = v_aid
                 UNION ALL SELECT r.id::text FROM public.refunds r JOIN public.payments p ON p.id = r.payment_id
                            WHERE p.application_id = _application_id
                 UNION ALL SELECT ri.id::text FROM public.fee_reconciliation_items ri
                            WHERE ri.payment_id IN (SELECT id FROM public.payments WHERE application_id = _application_id))), '[]'::jsonb)
      ELSE '[]'::jsonb END);
END $function$;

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
