-- Module 08 (fees, payments & reconciliation), 2026-12-22.
-- 1. Financial decisions (waiver, refund, reversal, supersede, reconciliation) are limited to the
--    officer's own regulators; unknown and out-of-scope records are refused identically.
-- 2. Statement ingest validates every line, refuses a statement already ingested, matches only
--    payments in the officer's regulators and flags duplicate / already reconciled lines.
-- 3. Reconciliation and refund reads follow the same regulator scope.
-- 4. Totals by currency are no longer readable by any signed-in user.

CREATE OR REPLACE FUNCTION public.fee_can_administer_regulator(_uid uuid, _regulator_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL AND (public.is_super_admin(_uid)
     OR (public.has_permission(_uid,'fee_management','edit')
         AND _regulator_id IS NOT NULL
         AND public.sec_actor_covers_regulators(_uid, ARRAY[_regulator_id])));
$function$;
REVOKE ALL ON FUNCTION public.fee_can_administer_regulator(uuid, uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.fee_payment_regulator(_payment_id uuid)
 RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT COALESCE(a.regulator_id, ea.penalty_regulator_id)
    FROM public.payments p
    LEFT JOIN public.applications a ON a.id = p.application_id
    LEFT JOIN public.enforcement_actions ea
           ON p.application_id IS NULL AND p.subject_type = 'enforcement_penalty' AND ea.id = p.subject_id
   WHERE p.id = _payment_id;
$function$;
REVOKE ALL ON FUNCTION public.fee_payment_regulator(uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.fee_waiver_decide(_waiver_id uuid, _approve boolean, _reason text, _approved_amount numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid(); w record; a record; v_out numeric; v_amt numeric; v_ledger uuid;
BEGIN
  IF NOT public.fee_can_administer(v_uid) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501',
      DETAIL='Fee waiver authority is required.';
  END IF;
  IF COALESCE(length(btrim(_reason)),0) < 10 THEN
    RAISE EXCEPTION 'REASON_REQUIRED' USING ERRCODE='22023';
  END IF;

  SELECT * INTO w FROM public.fee_waivers WHERE id = _waiver_id FOR UPDATE;
  IF w.id IS NULL OR NOT public.fee_can_administer_regulator(v_uid,
       (SELECT public.fee_event_regulator(fa.application_id) FROM public.fee_assessments fa WHERE fa.id = w.assessment_id)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501',
      DETAIL='This record is not available to you, or belongs to a regulator outside your assignment.';
  END IF;
  IF w.status <> 'PENDING' THEN RAISE EXCEPTION 'ALREADY_DECIDED' USING ERRCODE='22023'; END IF;
  IF w.requested_by = v_uid THEN
    RAISE EXCEPTION 'MAKER_CHECKER' USING ERRCODE='42501',
      DETAIL='The requester of a waiver cannot approve it.';
  END IF;

  SELECT * INTO a FROM public.fee_assessments WHERE id = w.assessment_id FOR UPDATE;
  v_out := public.fee_assessment_outstanding(a.id);
  v_amt := LEAST(ROUND(COALESCE(_approved_amount, w.requested_amount),2), v_out);

  IF _approve THEN
    IF v_amt <= 0 THEN RAISE EXCEPTION 'NOTHING_TO_WAIVE' USING ERRCODE='22023'; END IF;
    INSERT INTO public.fee_ledger_entries(assessment_id, application_id, entry_type, amount, currency,
                                          reason, metadata, created_by)
    VALUES (a.id, a.application_id, 'WAIVER', -v_amt, a.currency, btrim(_reason),
            jsonb_build_object('waiver_id', w.id, 'kind', w.waiver_kind), v_uid)
    RETURNING id INTO v_ledger;

    UPDATE public.fee_waivers SET status='APPROVED', approved_amount=v_amt, decided_by=v_uid,
           decided_at=now(), decision_reason=btrim(_reason), ledger_entry_id=v_ledger, updated_at=now()
     WHERE id = w.id;

    IF public.fee_assessment_outstanding(a.id) <= 0 AND a.status = 'ASSESSED' THEN
      UPDATE public.fee_assessments SET status='WAIVED' WHERE id = a.id;
    END IF;
  ELSE
    UPDATE public.fee_waivers SET status='REJECTED', decided_by=v_uid, decided_at=now(),
           decision_reason=btrim(_reason), updated_at=now() WHERE id = w.id;
  END IF;

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid, CASE WHEN _approve THEN 'fee.waiver.approved' ELSE 'fee.waiver.rejected' END,
          'fee_waiver', w.id, jsonb_build_object('status', w.status),
          jsonb_build_object('status', CASE WHEN _approve THEN 'APPROVED' ELSE 'REJECTED' END,
                             'amount', CASE WHEN _approve THEN v_amt ELSE NULL END,
                             'reason', btrim(_reason)));

  RETURN (SELECT to_jsonb(x) FROM public.fee_waivers x WHERE x.id = w.id);
END $function$;

CREATE OR REPLACE FUNCTION public.fee_waiver_request(_application_id uuid, _amount numeric, _reason text, _kind text DEFAULT 'WAIVER'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_state jsonb; v_aid uuid; v_out numeric; v_id uuid;
BEGIN
  IF NOT ((NOT public.is_internal_staff_user(v_uid) AND public.fee_can_view_application_finance(v_uid, _application_id))
          OR public.fee_can_administer_regulator(v_uid, public.fee_event_regulator(_application_id))) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF COALESCE(length(btrim(_reason)),0) < 10 THEN
    RAISE EXCEPTION 'REASON_REQUIRED' USING ERRCODE='22023',
      DETAIL='A written waiver justification of at least 10 characters is required.';
  END IF;
  IF COALESCE(_kind,'WAIVER') NOT IN ('WAIVER','EXEMPTION') THEN
    RAISE EXCEPTION 'INVALID_KIND' USING ERRCODE='22023';
  END IF;

  v_state := public.fee_assessment_ensure(_application_id, 'Waiver request');
  v_aid := NULLIF(v_state->>'assessment_id','')::uuid;
  IF v_aid IS NULL THEN RAISE EXCEPTION 'NO_ASSESSMENT' USING ERRCODE='22023'; END IF;
  v_out := ROUND(COALESCE((v_state->>'outstanding')::numeric,0),2);
  IF _amount IS NULL OR _amount <= 0 OR ROUND(_amount,2) > v_out THEN
    RAISE EXCEPTION 'INVALID_AMOUNT' USING ERRCODE='22023',
      DETAIL='The waiver amount must be positive and cannot exceed the outstanding balance.';
  END IF;

  INSERT INTO public.fee_waivers(assessment_id, waiver_kind, requested_amount, currency,
                                 request_reason, requested_by)
  VALUES (v_aid, COALESCE(_kind,'WAIVER'), ROUND(_amount,2),
          COALESCE(v_state->>'currency',public.monetary_base_currency()), btrim(_reason), v_uid)
  RETURNING id INTO v_id;

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, new_value)
  VALUES (v_uid, 'fee.waiver.requested', 'fee_waiver', v_id,
          jsonb_build_object('assessment_id', v_aid, 'amount', ROUND(_amount,2)));

  RETURN jsonb_build_object('ok', true, 'waiver_id', v_id, 'status','PENDING');
END $function$;

CREATE OR REPLACE FUNCTION public.fee_refund_request(_payment_id uuid, _amount numeric, _reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid(); p record; v_refunded numeric; v_eligible numeric; v_id uuid; v_aid uuid;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'UNAUTHORIZED' USING ERRCODE='42501'; END IF;
  SELECT * INTO p FROM public.payments WHERE id = _payment_id;
  IF p.id IS NULL THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501',
      DETAIL='This record is not available to you, or belongs to a regulator outside your assignment.';
  END IF;
  IF NOT (p.user_id = v_uid OR public.fee_can_administer_regulator(v_uid, public.fee_payment_regulator(p.id))
          OR (p.application_id IS NOT NULL AND NOT public.is_internal_staff_user(v_uid)
              AND public.fee_can_view_application_finance(v_uid, p.application_id))) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF lower(COALESCE(p.status,'')) NOT IN ('completed','success','paid') THEN
    RAISE EXCEPTION 'PAYMENT_NOT_SETTLED' USING ERRCODE='22023',
      DETAIL='Only a settled payment can be refunded.';
  END IF;
  IF COALESCE(length(btrim(_reason)),0) < 10 THEN
    RAISE EXCEPTION 'REASON_REQUIRED' USING ERRCODE='22023';
  END IF;

  SELECT COALESCE(sum(amount),0) INTO v_refunded FROM public.refunds
   WHERE payment_id = _payment_id AND status IN ('pending','approved','executed');
  v_eligible := ROUND(COALESCE(p.amount,0) - v_refunded, 2);
  IF _amount IS NULL OR _amount <= 0 OR ROUND(_amount,2) > v_eligible THEN
    RAISE EXCEPTION 'INVALID_AMOUNT' USING ERRCODE='22023',
      DETAIL='The refund amount must be positive and cannot exceed the refundable balance.';
  END IF;

  SELECT id INTO v_aid FROM public.fee_assessments
   WHERE application_id = p.application_id AND status <> 'VOID' LIMIT 1;

  INSERT INTO public.refunds(payment_id, amount, reason, status, requested_by, currency,
                             assessment_id, eligibility_snapshot)
  VALUES (_payment_id, ROUND(_amount,2), btrim(_reason), 'pending', v_uid, p.currency, v_aid,
          jsonb_build_object('payment_amount', p.amount, 'already_refunded', v_refunded,
                             'eligible', v_eligible, 'checked_at', now()))
  RETURNING id INTO v_id;

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, new_value)
  VALUES (v_uid, 'fee.refund.requested', 'payment_refund', v_id,
          jsonb_build_object('payment_id', _payment_id, 'amount', ROUND(_amount,2)));

  RETURN jsonb_build_object('ok', true, 'refund_id', v_id, 'status','pending', 'eligible', v_eligible);
END $function$;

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

CREATE OR REPLACE FUNCTION public.fee_payment_reverse(_payment_id uuid, _reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid(); p record; al record; v_ledger uuid; v_count int := 0;
  r record; v_receipts int := 0;
BEGIN
  IF NOT public.fee_can_administer(v_uid) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF COALESCE(length(btrim(_reason)),0) < 10 THEN
    RAISE EXCEPTION 'REASON_REQUIRED' USING ERRCODE='22023';
  END IF;

  SELECT * INTO p FROM public.payments WHERE id = _payment_id FOR UPDATE;
  IF p.id IS NULL OR NOT public.fee_can_administer_regulator(v_uid, public.fee_payment_regulator(p.id)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501',
      DETAIL='This record is not available to you, or belongs to a regulator outside your assignment.';
  END IF;
  IF lower(COALESCE(p.status,'')) = 'reversed' THEN
    RAISE EXCEPTION 'ALREADY_REVERSED' USING ERRCODE='22023';
  END IF;

  FOR al IN SELECT * FROM public.fee_payment_allocations
             WHERE payment_id = _payment_id AND reversed_at IS NULL FOR UPDATE LOOP
    INSERT INTO public.fee_ledger_entries(assessment_id, application_id, payment_id, entry_type,
                                          amount, currency, reversal_of, reason, created_by)
    VALUES (al.assessment_id, p.application_id, p.id, 'REVERSAL', al.amount, al.currency,
            al.ledger_entry_id, btrim(_reason), v_uid)
    RETURNING id INTO v_ledger;

    UPDATE public.fee_payment_allocations
       SET reversed_at = now(), reversal_reason = btrim(_reason), reversal_ledger_entry_id = v_ledger
     WHERE id = al.id;

    UPDATE public.fee_assessments SET status='ASSESSED'
     WHERE id = al.assessment_id AND status IN ('SETTLED','WAIVED');
    v_count := v_count + 1;
  END LOOP;

  UPDATE public.payments SET status = 'reversed' WHERE id = _payment_id;

  -- The receipt is historical evidence: never deleted, never rewritten. Its
  -- settlement standing is voided under an audited, reasoned action.
  FOR r IN SELECT id, receipt_number, amount, currency FROM public.payment_receipts
            WHERE payment_id = _payment_id AND voided_at IS NULL FOR UPDATE LOOP
    UPDATE public.payment_receipts
       SET voided_at = now(),
           voided_reason = 'Payment reversed: '||btrim(_reason)
     WHERE id = r.id;
    v_receipts := v_receipts + 1;
    INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, old_value, new_value)
    VALUES (v_uid, 'payment.receipt.voided', 'payment_receipt', r.id,
            jsonb_build_object('receipt_number', r.receipt_number,
                               'amount', r.amount, 'currency', r.currency),
            jsonb_build_object('voided', true, 'reason', btrim(_reason),
                               'payment_id', _payment_id));
  END LOOP;

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid, 'fee.payment.reversed', 'payment', _payment_id,
          jsonb_build_object('status', p.status, 'amount', p.amount),
          jsonb_build_object('status','reversed','allocations_reversed', v_count,
                             'receipts_voided', v_receipts, 'reason', btrim(_reason)));

  RETURN jsonb_build_object('ok', true, 'payment_id', _payment_id,
    'allocations_reversed', v_count, 'receipts_voided', v_receipts);
END $function$;

CREATE OR REPLACE FUNCTION public.fee_assessment_supersede(_application_id uuid, _reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); a record; v_paid numeric;
BEGIN
  IF NOT public.fee_can_administer_regulator(v_uid, public.fee_event_regulator(_application_id)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'This record is not available to you, or belongs to a regulator outside your assignment.';
  END IF;
  IF COALESCE(length(btrim(_reason)),0) < 5 THEN
    RAISE EXCEPTION 'REASON_REQUIRED' USING ERRCODE = '22023';
  END IF;

  SELECT * INTO a FROM public.fee_assessments
   WHERE application_id = _application_id AND status <> 'VOID' FOR UPDATE;
  IF a.id IS NULL THEN RETURN jsonb_build_object('superseded', false, 'reason', 'NO_LIVE_ASSESSMENT'); END IF;

  SELECT COALESCE(sum(amount),0) INTO v_paid FROM public.fee_payment_allocations
   WHERE assessment_id = a.id AND reversed_at IS NULL;
  IF v_paid > 0 THEN
    RAISE EXCEPTION 'ASSESSMENT_SETTLED' USING ERRCODE = '22023',
      DETAIL = 'A settled assessment cannot be superseded; reverse or refund the payment first.';
  END IF;

  UPDATE public.fee_assessments
     SET status = 'VOID', superseded_at = now(), supersede_reason = btrim(_reason)
   WHERE id = a.id;

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid, 'fee.assessment.superseded', 'fee_assessment', a.id,
          jsonb_build_object('status', a.status, 'assessed_total', a.assessed_total),
          jsonb_build_object('status','VOID','reason', btrim(_reason)));

  RETURN jsonb_build_object('superseded', true, 'assessment_id', a.id);
END $function$;

-- Who may see / act on a statement line: a matched line follows the payment's regulator; an
-- unmatched line follows the regulators of the officer who ingested the statement.
CREATE OR REPLACE FUNCTION public.fee_reconciliation_in_scope(_uid uuid, _payment_id uuid, _run_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL AND (public.is_super_admin(_uid) OR (
    (public.has_permission(_uid,'fee_management','view') OR public.has_permission(_uid,'fee_management','edit'))
    AND CASE WHEN _payment_id IS NOT NULL
          THEN public.sec_actor_covers_regulators(_uid, ARRAY[public.fee_payment_regulator(_payment_id)])
          ELSE EXISTS (SELECT 1 FROM public.fee_reconciliation_runs r
                        WHERE r.id = _run_id
                          AND (r.run_by = _uid
                               OR (cardinality(public.sec_user_regulators(r.run_by)) > 0
                                   AND public.sec_user_regulators(r.run_by) <@ public.sec_user_regulators(_uid))))
        END));
$function$;
REVOKE ALL ON FUNCTION public.fee_reconciliation_in_scope(uuid, uuid, uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.fee_reconciliation_can_read(_payment_id uuid, _run_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT public.fee_reconciliation_in_scope(auth.uid(), _payment_id, _run_id);
$function$;
REVOKE ALL ON FUNCTION public.fee_reconciliation_can_read(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fee_reconciliation_can_read(uuid, uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.fee_refund_can_read(_payment_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT auth.uid() IS NOT NULL AND (
    public.is_super_admin(auth.uid())
    OR EXISTS (SELECT 1 FROM public.payments p WHERE p.id = _payment_id AND p.user_id = auth.uid())
    OR ((public.has_permission(auth.uid(),'fee_management','view') OR public.has_permission(auth.uid(),'fee_management','edit'))
        AND public.sec_actor_covers_regulators(auth.uid(), ARRAY[public.fee_payment_regulator(_payment_id)])));
$function$;
REVOKE ALL ON FUNCTION public.fee_refund_can_read(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fee_refund_can_read(uuid) TO authenticated, service_role;

DROP POLICY IF EXISTS fee_reconciliation_items_read ON public.fee_reconciliation_items;
CREATE POLICY fee_reconciliation_items_read ON public.fee_reconciliation_items
  FOR SELECT TO authenticated USING (public.fee_reconciliation_can_read(payment_id, run_id));
DROP POLICY IF EXISTS fee_reconciliation_runs_read ON public.fee_reconciliation_runs;
CREATE POLICY fee_reconciliation_runs_read ON public.fee_reconciliation_runs
  FOR SELECT TO authenticated USING (public.fee_reconciliation_can_read(NULL::uuid, id));
DROP POLICY IF EXISTS "Users read own refunds" ON public.refunds;
CREATE POLICY "Users read own refunds" ON public.refunds
  FOR SELECT TO authenticated
  USING (requested_by = (SELECT auth.uid()) OR public.fee_refund_can_read(payment_id));

CREATE OR REPLACE FUNCTION public.fee_reconciliation_ingest(_source text, _statement_reference text, _items jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid(); v_run uuid; it jsonb; p record;
  v_sa boolean := public.is_super_admin(auth.uid());
  v_regs uuid[] := public.sec_user_regulators(auth.uid());
  v_source text := upper(COALESCE(NULLIF(btrim(_source),''),'MANUAL'));
  v_stmt text := NULLIF(btrim(_statement_reference),'');
  v_matched int := 0; v_unmatched int := 0; v_exception int := 0;
  v_norm text; v_status text; v_code text; v_line int := 0; v_seen text[] := '{}';
  v_amt numeric; v_ccy text; v_date date;
BEGIN
  IF v_uid IS NULL OR NOT (v_sa OR (public.has_permission(v_uid,'fee_management','edit') AND cardinality(v_regs) > 0)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF v_source NOT IN ('BANK_STATEMENT','PAYMENT_PROVIDER','MANUAL') THEN
    RAISE EXCEPTION 'INVALID_SOURCE' USING ERRCODE='22023';
  END IF;
  IF v_stmt IS NULL THEN
    RAISE EXCEPTION 'STATEMENT_REFERENCE_REQUIRED' USING ERRCODE='22023';
  END IF;
  IF _items IS NULL OR jsonb_typeof(_items) <> 'array' OR jsonb_array_length(_items) = 0 THEN
    RAISE EXCEPTION 'NO_ITEMS' USING ERRCODE='22023';
  END IF;
  IF jsonb_array_length(_items) > 500 THEN
    RAISE EXCEPTION 'TOO_MANY_ITEMS' USING ERRCODE='22023';
  END IF;
  IF EXISTS (SELECT 1 FROM public.fee_reconciliation_runs r
              WHERE upper(r.source) = v_source AND lower(btrim(r.statement_reference)) = lower(v_stmt)
                AND (v_sa OR r.run_by = v_uid OR public.sec_user_regulators(r.run_by) && v_regs)) THEN
    RAISE EXCEPTION 'STATEMENT_ALREADY_INGESTED' USING ERRCODE='22023';
  END IF;

  -- Every line is checked before anything is saved: a bad line saves nothing.
  FOR it IN SELECT value FROM jsonb_array_elements(_items) LOOP
    v_line := v_line + 1;
    IF jsonb_typeof(it) <> 'object'
       OR lower(regexp_replace(COALESCE(it->>'reference',''), '[^a-zA-Z0-9]', '', 'g')) = '' THEN
      RAISE EXCEPTION 'INVALID_ITEM_REFERENCE' USING ERRCODE='22023', DETAIL = 'line ' || v_line;
    END IF;
    IF COALESCE(it->>'amount','') !~ '^\s*[0-9]+(\.[0-9]+)?\s*$' OR (it->>'amount')::numeric <= 0 THEN
      RAISE EXCEPTION 'INVALID_ITEM_AMOUNT' USING ERRCODE='22023', DETAIL = 'line ' || v_line;
    END IF;
    IF NULLIF(btrim(COALESCE(it->>'currency','')),'') IS NULL THEN
      RAISE EXCEPTION 'CURRENCY_REQUIRED' USING ERRCODE='22023', DETAIL = 'line ' || v_line;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.currencies c WHERE upper(c.code) = upper(btrim(it->>'currency'))) THEN
      RAISE EXCEPTION 'INVALID_ITEM_CURRENCY' USING ERRCODE='22023', DETAIL = 'line ' || v_line;
    END IF;
    IF NULLIF(btrim(COALESCE(it->>'value_date','')),'') IS NOT NULL THEN
      IF btrim(it->>'value_date') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN
        RAISE EXCEPTION 'INVALID_ITEM_DATE' USING ERRCODE='22023', DETAIL = 'line ' || v_line;
      END IF;
      BEGIN
        v_date := btrim(it->>'value_date')::date;
      EXCEPTION WHEN OTHERS THEN
        RAISE EXCEPTION 'INVALID_ITEM_DATE' USING ERRCODE='22023', DETAIL = 'line ' || v_line;
      END;
      IF v_date > CURRENT_DATE THEN
        RAISE EXCEPTION 'INVALID_ITEM_DATE' USING ERRCODE='22023', DETAIL = 'line ' || v_line;
      END IF;
    END IF;
  END LOOP;

  INSERT INTO public.fee_reconciliation_runs(source, statement_reference, run_by)
  VALUES (v_source, v_stmt, v_uid)
  RETURNING id INTO v_run;

  FOR it IN SELECT value FROM jsonb_array_elements(_items) LOOP
    v_norm := lower(regexp_replace(COALESCE(it->>'reference',''), '[^a-zA-Z0-9]', '', 'g'));
    v_amt := ROUND((it->>'amount')::numeric, 2);
    v_ccy := upper(btrim(it->>'currency'));
    p := NULL;
    -- Only payments of the officer's own regulators can be matched.
    SELECT pm.* INTO p FROM public.payments pm
     WHERE lower(regexp_replace(COALESCE(pm.transaction_ref,''), '[^a-zA-Z0-9]', '', 'g')) = v_norm
       AND (v_sa OR public.fee_payment_regulator(pm.id) = ANY (v_regs))
     ORDER BY pm.created_at DESC LIMIT 1;

    IF v_norm = ANY (v_seen) THEN
      v_status := 'EXCEPTION'; v_code := 'DUPLICATE_STATEMENT_LINE'; v_exception := v_exception + 1;
    ELSIF p.id IS NULL THEN
      v_status := 'UNMATCHED'; v_code := 'NO_MATCHING_PAYMENT'; v_unmatched := v_unmatched + 1;
    ELSIF EXISTS (SELECT 1 FROM public.fee_reconciliation_items x
                   WHERE x.payment_id = p.id AND x.status = 'MATCHED') THEN
      v_status := 'EXCEPTION'; v_code := 'ALREADY_RECONCILED'; v_exception := v_exception + 1;
    ELSIF lower(COALESCE(p.status,'')) IN ('cancelled','failed','initiated') THEN
      v_status := 'EXCEPTION'; v_code := 'PAYMENT_NOT_ACTIVE'; v_exception := v_exception + 1;
    ELSIF v_amt <> ROUND(COALESCE(p.amount,0),2) THEN
      v_status := 'EXCEPTION'; v_code := 'AMOUNT_MISMATCH'; v_exception := v_exception + 1;
    ELSIF v_ccy <> upper(COALESCE(p.currency,'')) THEN
      v_status := 'EXCEPTION'; v_code := 'CURRENCY_MISMATCH'; v_exception := v_exception + 1;
    ELSE
      v_status := 'MATCHED'; v_code := NULL; v_matched := v_matched + 1;
    END IF;
    v_seen := v_seen || v_norm;

    INSERT INTO public.fee_reconciliation_items(run_id, external_reference, external_amount,
      external_currency, external_date, payment_id, assessment_id, status, exception_code, notes)
    VALUES (v_run, btrim(it->>'reference'), v_amt, v_ccy,
            NULLIF(btrim(COALESCE(it->>'value_date','')),'')::date, p.id,
            (SELECT fa.id FROM public.fee_assessments fa
              WHERE fa.application_id = p.application_id AND fa.status <> 'VOID' LIMIT 1),
            v_status, v_code, NULLIF(btrim(COALESCE(it->>'notes','')),''));
  END LOOP;

  UPDATE public.fee_reconciliation_runs
     SET total_items = v_matched + v_unmatched + v_exception, matched_items = v_matched,
         unmatched_items = v_unmatched, exception_items = v_exception
   WHERE id = v_run;

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, new_value)
  VALUES (v_uid, 'fee.reconciliation.ingested', 'fee_reconciliation_run', v_run,
          jsonb_build_object('source', v_source, 'statement_reference', v_stmt,
                             'matched', v_matched, 'unmatched', v_unmatched, 'exceptions', v_exception));

  RETURN jsonb_build_object('run_id', v_run, 'matched', v_matched, 'unmatched', v_unmatched,
                            'exceptions', v_exception);
END $function$;

CREATE OR REPLACE FUNCTION public.fee_totals_by_currency(_regulator_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(currency text, assessed numeric, collected numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT upper(x.currency), ROUND(sum(x.assessed),2), ROUND(sum(x.collected),2)
    FROM (
      SELECT a.currency, COALESCE(a.assessed_total,0) AS assessed, 0::numeric AS collected, ap.regulator_id
        FROM public.fee_assessments a
        JOIN public.applications ap ON ap.id = a.application_id
       WHERE a.status <> 'VOID'
      UNION ALL
      SELECT al.currency, 0::numeric, COALESCE(al.amount,0), al.regulator_id
        FROM public.fee_payment_allocations al WHERE al.reversed_at IS NULL
    ) x
   WHERE (_regulator_id IS NULL OR x.regulator_id = _regulator_id)
     AND (public.is_super_admin(auth.uid())
          OR ((public.has_permission(auth.uid(),'fee_management','view') OR public.has_permission(auth.uid(),'fee_management','edit'))
              AND x.regulator_id = ANY (public.sec_user_regulators(auth.uid()))))
   GROUP BY 1 ORDER BY 1;
$function$;

CREATE OR REPLACE FUNCTION public.fee_age_bucket(_days_overdue integer)
 RETURNS text LANGUAGE sql IMMUTABLE SET search_path TO 'public'
AS $function$
  SELECT CASE WHEN _days_overdue IS NULL OR _days_overdue <= 0 THEN 'CURRENT'
              WHEN _days_overdue <= 30 THEN 'D1_30'
              WHEN _days_overdue <= 60 THEN 'D31_60'
              WHEN _days_overdue <= 90 THEN 'D61_90'
              ELSE 'D90_PLUS' END;
$function$;

-- Read-only unpaid fees by age, balances per payer and collections per currency, limited to the
-- caller's regulators. Balances come from the ledger as at the chosen date; nothing is written.
CREATE OR REPLACE FUNCTION public.fee_arrears_report(_regulator_id uuid DEFAULT NULL::uuid, _as_of date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_sa boolean := public.is_super_admin(auth.uid());
  v_regs uuid[] := public.sec_user_regulators(auth.uid());
  v_as_of date := COALESCE(_as_of, CURRENT_DATE);
  v_out jsonb;
BEGIN
  IF v_uid IS NULL OR NOT (v_sa OR ((public.has_permission(v_uid,'fee_management','view')
                                     OR public.has_permission(v_uid,'fee_management','edit'))
                                    AND cardinality(v_regs) > 0)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF _regulator_id IS NOT NULL AND NOT v_sa AND NOT (_regulator_id = ANY (v_regs)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF v_as_of > CURRENT_DATE THEN
    RAISE EXCEPTION 'INVALID_AS_OF_DATE' USING ERRCODE='22023';
  END IF;

  WITH scoped AS (
    SELECT fa.id, fa.assessment_number, upper(fa.currency) AS currency, fa.assessed_total, fa.assessed_at,
           COALESCE(fa.request_kind, 'INITIAL') AS request_kind, fa.matter_kind,
           a.id AS application_id, a.application_number, a.status AS application_status,
           a.regulator_id, rg.name AS regulator_name, a.entity_id,
           COALESCE(NULLIF(btrim(le.name),''), NULLIF(btrim(pr.full_name),''), NULLIF(btrim(pr.email),''), 'Not recorded') AS party_name,
           ((fa.assessed_at AT TIME ZONE 'UTC')::date
              + COALESCE((SELECT max(b.due_days) FROM public.fee_assessment_lines l
                            JOIN public.license_fee_bindings b ON b.id = l.binding_id
                           WHERE l.assessment_id = fa.id), 0)) AS due_date,
           COALESCE((SELECT ROUND(GREATEST(sum(l.amount),0),2) FROM public.fee_ledger_entries l
                      WHERE l.assessment_id = fa.id
                        AND (l.created_at AT TIME ZONE 'UTC')::date <= v_as_of), 0) AS outstanding,
           COALESCE((SELECT ROUND(sum(p.amount),2) FROM public.payments p
                      WHERE p.application_id = a.id AND p.status = 'pending_verification'), 0) AS awaiting_finance
      FROM public.fee_assessments fa
      JOIN public.applications a ON a.id = fa.application_id
      LEFT JOIN public.regulators rg ON rg.id = a.regulator_id
      LEFT JOIN public.licensees le ON le.id = a.entity_id
      LEFT JOIN public.profiles pr ON pr.id = a.applicant_id
     WHERE fa.status <> 'VOID'
       AND (fa.assessed_at AT TIME ZONE 'UTC')::date <= v_as_of
       AND (_regulator_id IS NULL OR a.regulator_id = _regulator_id)
       AND (v_sa OR a.regulator_id = ANY (v_regs))
  ), unpaid AS (
    SELECT s.*, (v_as_of - s.due_date) AS days_overdue,
           public.fee_age_bucket(v_as_of - s.due_date) AS bucket
      FROM scoped s WHERE s.outstanding > 0
  ), open_items AS (
    SELECT * FROM unpaid WHERE lower(COALESCE(application_status,'')) NOT IN ('cancelled','withdrawn','rejected')
  ), alloc AS (
    SELECT al.regulator_id, upper(al.currency) AS currency, al.amount, al.base_amount, al.base_currency,
           al.reporting_amount, al.reporting_currency
      FROM public.fee_payment_allocations al
     WHERE al.reversed_at IS NULL
       AND (al.allocated_at AT TIME ZONE 'UTC')::date <= v_as_of
       AND (_regulator_id IS NULL OR al.regulator_id = _regulator_id)
       AND (v_sa OR al.regulator_id = ANY (v_regs))
  )
  SELECT jsonb_build_object(
    'as_of', v_as_of,
    'generated_at', now(),
    'row_count', (SELECT count(*) FROM open_items),
    'excluded_closed', (SELECT count(*) FROM unpaid) - (SELECT count(*) FROM open_items),
    'rows', COALESCE((SELECT jsonb_agg(to_jsonb(r) ORDER BY r.days_overdue DESC, r.assessment_number)
                        FROM (SELECT o.id AS assessment_id, o.assessment_number, o.application_id, o.application_number,
                                     o.application_status, o.request_kind, o.matter_kind, o.regulator_name,
                                     o.party_name, o.entity_id, o.currency, o.assessed_total, o.outstanding,
                                     o.awaiting_finance, o.assessed_at, o.due_date, o.days_overdue, o.bucket
                                FROM open_items o ORDER BY o.days_overdue DESC, o.assessment_number LIMIT 500) r), '[]'::jsonb),
    'totals_by_currency', COALESCE((SELECT jsonb_agg(to_jsonb(t) ORDER BY t.currency)
                        FROM (SELECT o.currency, count(*) AS assessments, ROUND(sum(o.outstanding),2) AS outstanding,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'CURRENT'),0),2) AS current,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D1_30'),0),2) AS d1_30,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D31_60'),0),2) AS d31_60,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D61_90'),0),2) AS d61_90,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D90_PLUS'),0),2) AS d90_plus
                                FROM open_items o GROUP BY o.currency) t), '[]'::jsonb),
    'balances_by_party', COALESCE((SELECT jsonb_agg(to_jsonb(b) ORDER BY b.outstanding DESC, b.party_name)
                        FROM (SELECT o.party_name, o.entity_id, o.regulator_name, o.currency, count(*) AS assessments,
                                     ROUND(sum(o.outstanding),2) AS outstanding, max(o.days_overdue) AS oldest_days_overdue
                                FROM open_items o GROUP BY o.party_name, o.entity_id, o.regulator_name, o.currency
                               ORDER BY sum(o.outstanding) DESC LIMIT 200) b), '[]'::jsonb),
    'collections', COALESCE((SELECT jsonb_agg(to_jsonb(c) ORDER BY c.regulator_name, c.currency)
                        FROM (SELECT COALESCE(rg.name,'Not recorded') AS regulator_name, x.currency,
                                     count(*) AS allocations, ROUND(sum(x.amount),2) AS collected,
                                     mc.base_currency, mc.reporting_currency,
                                     ROUND(COALESCE(sum(CASE WHEN x.base_currency = mc.base_currency THEN x.base_amount
                                                             WHEN x.currency = mc.base_currency THEN x.amount END),0),2) AS base_amount,
                                     ROUND(COALESCE(sum(CASE WHEN x.reporting_currency = mc.reporting_currency THEN x.reporting_amount
                                                             WHEN x.currency = mc.reporting_currency THEN x.amount
                                                             WHEN x.base_currency = mc.reporting_currency THEN x.base_amount END),0),2) AS reporting_amount,
                                     count(*) FILTER (WHERE x.reporting_currency IS DISTINCT FROM mc.reporting_currency
                                                        AND x.currency <> mc.reporting_currency
                                                        AND x.base_currency IS DISTINCT FROM mc.reporting_currency) AS unconverted_allocations
                                FROM alloc x
                                LEFT JOIN public.regulators rg ON rg.id = x.regulator_id
                                CROSS JOIN LATERAL public.monetary_config_resolve(x.regulator_id) mc
                               GROUP BY rg.name, x.currency, mc.base_currency, mc.reporting_currency) c), '[]'::jsonb)
  ) INTO v_out;
  RETURN v_out;
END $function$;
REVOKE ALL ON FUNCTION public.fee_arrears_report(uuid, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fee_arrears_report(uuid, date) TO authenticated, service_role;
CREATE OR REPLACE FUNCTION public.fee_reconciliation_resolve(_item_id uuid, _resolution text, _note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); i record;
BEGIN
  IF NOT public.fee_can_administer(v_uid) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF COALESCE(length(btrim(_resolution)),0) < 10 THEN
    RAISE EXCEPTION 'RESOLUTION_REQUIRED' USING ERRCODE='22023';
  END IF;
  SELECT * INTO i FROM public.fee_reconciliation_items WHERE id = _item_id FOR UPDATE;
  IF i.id IS NULL OR NOT public.fee_reconciliation_in_scope(v_uid, i.payment_id, i.run_id) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501',
      DETAIL='This record is not available to you, or belongs to a regulator outside your assignment.';
  END IF;
  IF i.status = 'MATCHED' THEN
    RAISE EXCEPTION 'NOTHING_TO_RESOLVE' USING ERRCODE='22023',
      DETAIL='A matched statement line has nothing to resolve.';
  END IF;
  IF i.status = 'RESOLVED' THEN RAISE EXCEPTION 'ALREADY_RESOLVED' USING ERRCODE='22023'; END IF;

  UPDATE public.fee_reconciliation_items
     SET status='RESOLVED', resolution=btrim(_resolution), resolved_by=v_uid, resolved_at=now(),
         notes = COALESCE(NULLIF(btrim(COALESCE(_note,'')),''), notes)
   WHERE id = _item_id;

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid, 'fee.reconciliation.resolved', 'fee_reconciliation_item', _item_id,
          jsonb_build_object('status', i.status, 'exception_code', i.exception_code),
          jsonb_build_object('status','RESOLVED','resolution', btrim(_resolution)));

  RETURN jsonb_build_object('ok', true, 'item_id', _item_id, 'status','RESOLVED');
END $function$;
CREATE OR REPLACE FUNCTION public.fee_collected_in_reporting_currency(_regulator_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  c public.monetary_configs;
  v_total numeric := 0; v_unconv int := 0; v_rows int := 0;
  v_unconv_by jsonb := '[]'::jsonb;
BEGIN
  IF NOT public.fee_can_administer(auth.uid()) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  IF NOT public.is_super_admin(auth.uid())
     AND (_regulator_id IS NULL OR NOT public.sec_actor_covers_regulators(auth.uid(), ARRAY[_regulator_id])) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'Choose one of your own regulators.';
  END IF;
  c := public.monetary_config_resolve(_regulator_id);

  SELECT COALESCE(sum(
           CASE WHEN al.reporting_currency = c.reporting_currency THEN al.reporting_amount
                WHEN upper(al.currency) = c.reporting_currency THEN al.amount
                WHEN al.base_currency = c.reporting_currency THEN al.base_amount END),0),
         count(*) FILTER (WHERE al.reporting_currency IS DISTINCT FROM c.reporting_currency
                            AND upper(al.currency) <> c.reporting_currency
                            AND al.base_currency IS DISTINCT FROM c.reporting_currency),
         count(*)
    INTO v_total, v_unconv, v_rows
    FROM public.fee_payment_allocations al
   WHERE al.reversed_at IS NULL
     AND (_regulator_id IS NULL OR al.regulator_id IS NOT DISTINCT FROM _regulator_id);

  SELECT COALESCE(jsonb_agg(jsonb_build_object('currency', x.currency, 'amount', x.amount, 'allocations', x.n)), '[]'::jsonb)
    INTO v_unconv_by
    FROM (
      SELECT upper(al.currency) AS currency, ROUND(sum(al.amount),2) AS amount, count(*) AS n
        FROM public.fee_payment_allocations al
       WHERE al.reversed_at IS NULL
         AND (_regulator_id IS NULL OR al.regulator_id IS NOT DISTINCT FROM _regulator_id)
         AND al.reporting_currency IS DISTINCT FROM c.reporting_currency
         AND upper(al.currency) <> c.reporting_currency
         AND al.base_currency IS DISTINCT FROM c.reporting_currency
       GROUP BY 1) x;

  RETURN jsonb_build_object(
    'reporting_currency', c.reporting_currency,
    'base_currency', c.base_currency,
    'booked_total', ROUND(v_total,2),
    'allocations', v_rows,
    'unconverted_allocations', v_unconv,
    'unconverted_by_currency', v_unconv_by,
    'completeness', CASE WHEN v_unconv = 0 THEN 'COMPLETE' ELSE 'INCOMPLETE' END,
    'basis', 'BOOKED_FX_PROVENANCE');
END
$function$;
