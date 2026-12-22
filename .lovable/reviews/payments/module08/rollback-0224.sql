-- Rollback for 0224: restore the 0222 refund definitions (overview: re-apply its earlier definition from migration history).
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

  RETURN _after;
END $function$;
