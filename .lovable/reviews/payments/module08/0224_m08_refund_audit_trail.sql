-- Module 08: refund decisions and payouts are written to the audit trail, and the financial record
-- of an application lists the audit entries of its waivers, refunds and statement lines.
CREATE OR REPLACE FUNCTION public.payment_refund_decide(_refund_id uuid, _decision text, _reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); r record; _before jsonb; _after jsonb;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501'; END IF;
  IF NOT public.fee_can_administer(_uid) THEN
    RAISE EXCEPTION 'Refund approval permission required' USING ERRCODE='42501';
  END IF;
  IF _decision NOT IN ('approved','rejected') THEN
    RAISE EXCEPTION 'Refund decision must be approved or rejected' USING ERRCODE='22023';
  END IF;
  IF coalesce(length(btrim(_reason)),0) < 10 THEN
    RAISE EXCEPTION 'A refund decision rationale of at least 10 characters is required' USING ERRCODE='22023';
  END IF;

  SELECT * INTO r FROM public.refunds WHERE id = _refund_id FOR UPDATE;
  IF r.id IS NULL OR NOT public.fee_can_administer_regulator(_uid, public.fee_payment_regulator(r.payment_id)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501',
      DETAIL='This record is not available to you, or belongs to a regulator outside your assignment.';
  END IF;
  IF r.status <> 'pending' THEN
    RAISE EXCEPTION 'This refund request has already been decided' USING ERRCODE='22023';
  END IF;
  IF r.requested_by = _uid AND NOT public.is_super_admin(_uid) THEN
    RAISE EXCEPTION 'MAKER_CHECKER' USING ERRCODE='42501',
      DETAIL='The officer who requested the refund cannot approve it.';
  END IF;

  SELECT to_jsonb(x) INTO _before FROM public.refunds x WHERE x.id = _refund_id;
  UPDATE public.refunds SET status = _decision,
         approved_by = CASE WHEN _decision='approved' THEN _uid ELSE approved_by END,
         decision_reason = btrim(_reason), updated_at = now()
   WHERE id = _refund_id RETURNING to_jsonb(refunds) INTO _after;

  PERFORM public.log_compliance_audit(
    (CASE WHEN _decision='approved' THEN 'APPROVE' ELSE 'REJECT' END)::compliance_audit_action,
    'payment_refund', _refund_id::text, _before, _after, btrim(_reason));
  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (_uid, CASE WHEN _decision='approved' THEN 'fee.refund.approved' ELSE 'fee.refund.rejected' END,
          'payment_refund', _refund_id, jsonb_build_object('status', r.status),
          jsonb_build_object('status', _decision, 'amount', r.amount, 'payment_id', r.payment_id, 'reason', btrim(_reason)));
  RETURN _after;
END; $function$;

CREATE OR REPLACE FUNCTION public.fee_refund_execute(_refund_id uuid, _reference text, _method text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid(); r record; p record; v_ledger uuid; v_total numeric; _before jsonb; _after jsonb;
BEGIN
  IF NOT public.fee_can_administer(v_uid) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF COALESCE(length(btrim(_reference)),0) < 3 THEN
    RAISE EXCEPTION 'REFERENCE_REQUIRED' USING ERRCODE='22023',
      DETAIL='A refund execution reference is required.';
  END IF;

  SELECT * INTO r FROM public.refunds WHERE id = _refund_id FOR UPDATE;
  IF r.id IS NULL OR NOT public.fee_can_administer_regulator(v_uid, public.fee_payment_regulator(r.payment_id)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501',
      DETAIL='This record is not available to you, or belongs to a regulator outside your assignment.';
  END IF;
  IF r.status <> 'approved' THEN
    RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023',
      DETAIL='Only an approved refund can be executed.';
  END IF;
  IF r.requested_by = v_uid AND NOT public.is_super_admin(v_uid) THEN
    RAISE EXCEPTION 'MAKER_CHECKER' USING ERRCODE='42501',
      DETAIL='The requester of a refund cannot execute it.';
  END IF;

  SELECT * INTO p FROM public.payments WHERE id = r.payment_id FOR UPDATE;
  _before := to_jsonb(r);

  -- compensating entry: the original receipt is never edited away
  INSERT INTO public.fee_ledger_entries(assessment_id, application_id, payment_id, entry_type, amount,
                                        currency, external_reference, reason, metadata, created_by)
  VALUES (r.assessment_id, p.application_id, p.id, 'REFUND', ROUND(r.amount,2),
          COALESCE(r.currency, p.currency), btrim(_reference), r.reason,
          jsonb_build_object('refund_id', r.id), v_uid)
  RETURNING id INTO v_ledger;

  UPDATE public.refunds SET status='executed', processed_at=now(), executed_by=v_uid, executed_at=now(),
         refund_reference=btrim(_reference), refund_method=COALESCE(_method, refund_method),
         ledger_entry_id=v_ledger, updated_at=now()
   WHERE id = r.id RETURNING to_jsonb(refunds) INTO _after;

  SELECT COALESCE(sum(amount),0) INTO v_total FROM public.refunds
   WHERE payment_id = p.id AND status = 'executed';
  IF v_total >= ROUND(COALESCE(p.amount,0),2) THEN
    UPDATE public.payments SET status='refunded' WHERE id = p.id;
  END IF;

  IF r.assessment_id IS NOT NULL THEN
    UPDATE public.fee_assessments SET status='ASSESSED'
     WHERE id = r.assessment_id AND status = 'SETTLED'
       AND public.fee_assessment_outstanding(r.assessment_id) > 0;
  END IF;

  PERFORM public.log_compliance_audit('UPDATE'::compliance_audit_action, 'payment_refund',
    r.id::text, _before, _after, 'Refund executed: ' || btrim(_reference));

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid, 'fee.refund.executed', 'payment_refund', r.id, jsonb_build_object('status', r.status),
          jsonb_build_object('status','executed','amount', r.amount, 'payment_id', r.payment_id,
                             'reference', btrim(_reference)));
  RETURN _after;
END $function$;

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
  v_state := public.fee_assessment_state(_application_id);
  v_internal := public.is_internal_staff_user(v_uid);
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
         WHERE al.entity_id IN (
                 SELECT p.id FROM public.payments p WHERE p.application_id = _application_id
                 UNION ALL SELECT v_aid WHERE v_aid IS NOT NULL
                 UNION ALL SELECT w.id FROM public.fee_waivers w WHERE w.assessment_id = v_aid
                 UNION ALL SELECT r.id FROM public.refunds r JOIN public.payments p ON p.id = r.payment_id
                            WHERE p.application_id = _application_id
                 UNION ALL SELECT ri.id FROM public.fee_reconciliation_items ri
                            WHERE ri.payment_id IN (SELECT id FROM public.payments WHERE application_id = _application_id))), '[]'::jsonb)
      ELSE '[]'::jsonb END);
END $function$;
