-- Rollback for migration 0089 (PayPal checkout: set-up versions, attempt binding, event states).
-- Run as ONE migration. It removes only what 0089 added and restores the eight routines 0089 replaced,
-- exactly as they were on 2026-12-08 before 0089. It never re-grants client execution on internal routines.
-- Precondition: no payment row uses the new columns (check first):
--   select count(*) from payments where gateway_config_version_id is not null;
-- If that count is not zero, do NOT drop the columns: keep the data and only switch the gateway off
-- (payment_gateway_set_active(<id>, false)).

DROP TRIGGER IF EXISTS payment_receipts_no_test_money ON public.payment_receipts;
DROP TRIGGER IF EXISTS payments_gateway_binding_guard ON public.payments;
DROP FUNCTION IF EXISTS public.tg_payment_receipts_no_test_money();
DROP FUNCTION IF EXISTS public.tg_payments_gateway_binding_guard();
DROP FUNCTION IF EXISTS public.payment_gateway_setup_status();
DROP FUNCTION IF EXISTS public.payment_attempt_start_simulated(uuid);
DROP FUNCTION IF EXISTS public.payment_gateway_test_start(uuid, uuid);
DROP FUNCTION IF EXISTS public.payment_attempt_binding(uuid);
DROP FUNCTION IF EXISTS public.payment_attempt_open_internal(uuid, uuid, text, uuid);
DROP FUNCTION IF EXISTS public.payment_attempt_view_internal(uuid);
DROP FUNCTION IF EXISTS public.payment_gateway_attempt_order_internal(uuid, text);
DROP FUNCTION IF EXISTS public.payment_gateway_attempt_mark_pending_internal(uuid, text);
DROP FUNCTION IF EXISTS public.payment_simulation_state_set_internal(uuid, text);
DROP FUNCTION IF EXISTS public.payment_attempt_cancel_internal(uuid, text, uuid);
DROP FUNCTION IF EXISTS public.payment_gateway_event_record_internal(uuid, text, text, text, text, text, numeric, text, numeric, text, text, boolean);
DROP FUNCTION IF EXISTS public.payment_gateway_event_apply_internal(uuid);
DROP FUNCTION IF EXISTS public.payment_gateway_version_set_internal(uuid, uuid, text, text, jsonb);
DROP FUNCTION IF EXISTS public.payment_gateway_version_check_internal(uuid, uuid, text, boolean, text);
DROP FUNCTION IF EXISTS public.payment_gateway_version_sync_internal(uuid, uuid);

-- Restore the routines 0089 replaced (definitions captured from the database before 0089).
CREATE OR REPLACE FUNCTION public.complete_or_get_application_payment(_application_id uuid, _amount numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app record; v_payment record; v_state jsonb; v_amount numeric; v_currency text; v_txn text;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('action','block','code','UNAUTHORIZED','message','You must be signed in.');
  END IF;

  SELECT id, applicant_id INTO v_app FROM public.applications WHERE id = _application_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('action','block','code','NOT_FOUND','message','Application not found.');
  END IF;
  IF NOT public.fee_can_view_application_finance(v_uid, _application_id) THEN
    RETURN jsonb_build_object('action','block','code','FORBIDDEN','message','You do not have access to this application.');
  END IF;

  IF public.is_production_environment() THEN
    RETURN jsonb_build_object('action','block','code','SIMULATED_PAYMENT_UNAVAILABLE',
      'message','Online payment is not available. Please use an offline payment method.');
  END IF;

  SELECT p.id, p.status, p.amount, p.transaction_ref, p.receipt_number, p.currency, p.paid_at
    INTO v_payment FROM public.payments p
   WHERE p.application_id = _application_id AND lower(p.status) IN ('completed','success','paid')
   ORDER BY p.paid_at DESC NULLS LAST, p.created_at DESC LIMIT 1 FOR UPDATE;
  IF v_payment.id IS NOT NULL AND public.fee_assessment_outstanding(
       (SELECT id FROM public.fee_assessments WHERE application_id = _application_id AND status <> 'VOID' LIMIT 1)) <= 0 THEN
    RETURN jsonb_build_object('action','paid','payment_id', v_payment.id, 'status', v_payment.status,
      'amount', v_payment.amount, 'transaction_ref', v_payment.transaction_ref,
      'receipt_number', v_payment.receipt_number, 'currency', v_payment.currency, 'paid_at', v_payment.paid_at);
  END IF;

  v_state := public.fee_assessment_ensure(_application_id, 'Online payment');
  v_amount := ROUND(COALESCE((v_state->>'outstanding')::numeric, 0), 2);
  v_currency := COALESCE(v_state->>'currency',public.monetary_base_currency());

  IF v_amount <= 0 THEN
    RETURN jsonb_build_object('action','not_required','code','NO_OUTSTANDING_BALANCE',
      'amount', 0, 'currency', v_currency,
      'message','No outstanding assessed amount exists for this application.');
  END IF;

  SELECT p.id, p.status, p.amount, p.transaction_ref, p.currency
    INTO v_payment FROM public.payments p
   WHERE p.application_id = _application_id AND lower(p.status) IN ('pending','processing','initiated')
   ORDER BY p.created_at DESC LIMIT 1 FOR UPDATE;

  IF v_payment.id IS NULL THEN
    v_txn := 'TXN-' || EXTRACT(EPOCH FROM clock_timestamp())::bigint || '-' || upper(substr(md5(random()::text),1,6));
    INSERT INTO public.payments(user_id, application_id, amount, currency, status, payment_method, transaction_ref)
    VALUES (v_uid, _application_id, v_amount, v_currency, 'initiated', 'simulated', v_txn)
    RETURNING id, status, amount, transaction_ref, currency INTO v_payment;
  END IF;

  UPDATE public.payments p
     SET status = 'completed', paid_at = COALESCE(p.paid_at, now()), payment_method = 'simulated',
         amount = v_amount, currency = v_currency
   WHERE p.id = v_payment.id
  RETURNING p.id, p.status, p.amount, p.transaction_ref, p.receipt_number, p.currency, p.paid_at
    INTO v_payment;

  RETURN jsonb_build_object('action','completed','payment_id', v_payment.id, 'status', v_payment.status,
    'amount', v_payment.amount, 'transaction_ref', v_payment.transaction_ref,
    'receipt_number', v_payment.receipt_number, 'currency', v_payment.currency, 'paid_at', v_payment.paid_at,
    'client_declared_amount', _amount, 'authoritative', true);
END $function$
;

-- ----------
CREATE OR REPLACE FUNCTION public.payment_attempt_start_online(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_app record; v_av jsonb; g public.payment_gateway_configs; v_existing record;
        v_state jsonb; v_out numeric; v_ccy text; p public.payments; v_ref text;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('ok', false, 'code','UNAUTHORIZED','message','You must be signed in.'); END IF;
  SELECT id, status INTO v_app FROM public.applications WHERE id = _application_id FOR UPDATE;
  IF NOT FOUND OR NOT public.fee_can_view_application_finance(v_uid, _application_id)
     OR public.is_internal_staff_user(v_uid) THEN
    RETURN jsonb_build_object('ok', false, 'code','FORBIDDEN','message','You do not have access to this application.');
  END IF;
  IF lower(COALESCE(v_app.status,'')) IN ('approved','rejected','cancelled','withdrawn') THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE','message','This application is closed and cannot accept a new payment.');
  END IF;

  SELECT id, finance_status INTO v_existing FROM public.payments
   WHERE application_id = _application_id AND lower(status) IN ('completed','success','paid','verified','held_duplicate')
   ORDER BY created_at DESC LIMIT 1;
  IF v_existing.id IS NOT NULL THEN
    RETURN jsonb_build_object('ok', false, 'code',
      CASE WHEN v_existing.finance_status = 'under_reconciliation' THEN 'UNDER_RECONCILIATION' ELSE 'ALREADY_PAID' END,
      'payment_id', v_existing.id,
      'message', CASE WHEN v_existing.finance_status = 'under_reconciliation'
        THEN 'A payment for this application is being reconciled by Finance. No further payment can be made until that is resolved.'
        ELSE 'A payment has already been received for this application.' END);
  END IF;
  SELECT id INTO v_existing FROM public.payments
   WHERE application_id = _application_id AND mode = 'offline' AND status IN ('awaiting_proof','pending_verification')
   ORDER BY created_at DESC LIMIT 1;
  IF v_existing.id IS NOT NULL THEN
    RETURN jsonb_build_object('ok', false, 'code','OFFLINE_IN_PROGRESS','payment_id', v_existing.id,
      'message','An offline payment is already in progress for this application.');
  END IF;
  -- An attempt already started keeps its own gateway, whatever is switched on now.
  SELECT * INTO p FROM public.payments
   WHERE application_id = _application_id AND mode = 'online' AND gateway_status IN ('initiated','pending')
   ORDER BY created_at DESC LIMIT 1 FOR UPDATE;
  IF p.id IS NOT NULL THEN
    RETURN jsonb_build_object('ok', true, 'resumed', true, 'payment_id', p.id, 'gateway_config_id', p.gateway_config_id,
      'gateway_status', p.gateway_status, 'amount', p.amount, 'currency', p.currency, 'reference', p.transaction_ref);
  END IF;

  v_av := public.payment_gateway_availability();
  IF NOT COALESCE((v_av->>'available')::boolean, false) THEN
    RETURN jsonb_build_object('ok', false, 'code','ONLINE_UNAVAILABLE', 'reason', v_av->>'reason',
      'message','Online payment is not available. Please use an offline payment method.');
  END IF;
  SELECT * INTO g FROM public.payment_gateway_configs WHERE id = (v_av->>'gateway_config_id')::uuid;

  v_state := public.fee_assessment_ensure(_application_id, 'Online payment');
  v_out := ROUND(COALESCE((v_state->>'outstanding')::numeric, 0), 2);
  v_ccy := upper(COALESCE(v_state->>'currency', public.monetary_base_currency()));
  IF v_out <= 0 THEN
    RETURN jsonb_build_object('ok', false, 'code','NO_OUTSTANDING_BALANCE','message','No outstanding assessed amount exists for this application.');
  END IF;
  IF cardinality(g.supported_currencies) > 0 AND NOT (v_ccy = ANY (g.supported_currencies)) THEN
    RETURN jsonb_build_object('ok', false, 'code','CURRENCY_NOT_SUPPORTED',
      'message','Online payment is not available in the currency of this fee. Please use an offline payment method.');
  END IF;

  v_ref := 'PAY-' || to_char(clock_timestamp(), 'YYYYMMDDHH24MISS') || '-' || upper(substr(md5(gen_random_uuid()::text),1,8));
  INSERT INTO public.payments (user_id, application_id, amount, currency, status, payment_method, payment_channel,
                               transaction_ref, mode, subject_type, subject_id,
                               gateway_config_id, gateway_provider, gateway_environment, gateway_label, gateway_status)
  VALUES (v_uid, _application_id, v_out, v_ccy, 'initiated', 'gateway', 'online',
          v_ref, 'online', 'application', _application_id,
          g.id, g.provider_code, g.environment, g.label, 'initiated')
  RETURNING * INTO p;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (v_uid, 'online_payment_started', 'payment', p.id::text,
          jsonb_build_object('application_id', _application_id, 'amount', v_out, 'currency', v_ccy,
                             'gateway', g.label, 'provider', g.provider_code, 'environment', g.environment, 'reference', v_ref));
  RETURN jsonb_build_object('ok', true, 'payment_id', p.id, 'gateway_config_id', g.id, 'gateway_status', 'initiated',
                            'amount', v_out, 'currency', v_ccy, 'reference', v_ref);
END $function$
;

-- ----------
CREATE OR REPLACE FUNCTION public.payment_gateway_attempt_reference_internal(_payment_id uuid, _gateway_reference text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  UPDATE public.payments SET gateway_reference = _gateway_reference, gateway_status = 'pending'
   WHERE id = _payment_id AND mode = 'online' AND gateway_status = 'initiated';
  RETURN jsonb_build_object('ok', FOUND);
END $function$
;

-- ----------
CREATE OR REPLACE FUNCTION public.payment_gateway_availability()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE g public.payment_gateway_configs; v_prod boolean := public.is_production_environment();
BEGIN
  IF auth.uid() IS NULL AND COALESCE(auth.role(),'') <> 'service_role' THEN
    RETURN jsonb_build_object('available', false, 'reason', 'UNAUTHORIZED');
  END IF;
  SELECT * INTO g FROM public.payment_gateway_configs WHERE is_active LIMIT 1;
  IF g.id IS NULL THEN RETURN jsonb_build_object('available', false, 'reason', 'NO_ACTIVE_GATEWAY'); END IF;
  IF NOT g.has_credentials THEN RETURN jsonb_build_object('available', false, 'reason', 'GATEWAY_NOT_CONFIGURED'); END IF;
  IF g.tested_at IS NULL OR g.test_outcome IS DISTINCT FROM 'passed' THEN
    RETURN jsonb_build_object('available', false, 'reason', 'GATEWAY_NOT_TESTED');
  END IF;
  IF (v_prod AND g.environment <> 'live') OR (NOT v_prod AND g.environment <> 'sandbox') THEN
    RETURN jsonb_build_object('available', false, 'reason', 'GATEWAY_ENVIRONMENT_MISMATCH');
  END IF;
  RETURN jsonb_build_object('available', true, 'gateway_config_id', g.id, 'environment', g.environment,
                            'currencies', to_jsonb(g.supported_currencies));
END $function$
;

-- ----------
CREATE OR REPLACE FUNCTION public.payment_gateway_confirm_internal(_gateway_config_id uuid, _provider_event_id text, _payment_reference text, _gateway_reference text, _amount numeric, _currency text, _outcome text, _payload_digest text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_event uuid; p public.payments; g public.payment_gateway_configs;
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  IF COALESCE(btrim(_provider_event_id),'') = '' OR _outcome NOT IN ('confirmed','failed') THEN
    RETURN jsonb_build_object('ok', false, 'code', 'INVALID');
  END IF;
  SELECT * INTO g FROM public.payment_gateway_configs WHERE id = _gateway_config_id;
  IF g.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'code', 'UNKNOWN_GATEWAY'); END IF;

  INSERT INTO public.payment_gateway_events (gateway_config_id, provider_event_id, event_type, amount, currency, payload_digest)
  VALUES (_gateway_config_id, _provider_event_id, _outcome, _amount, upper(_currency), _payload_digest)
  ON CONFLICT (gateway_config_id, provider_event_id) DO NOTHING
  RETURNING id INTO v_event;
  IF v_event IS NULL THEN
    RETURN jsonb_build_object('ok', true, 'duplicate', true, 'code', 'DUPLICATE_EVENT');
  END IF;

  SELECT * INTO p FROM public.payments
   WHERE gateway_config_id = _gateway_config_id AND mode = 'online'
     AND ((_gateway_reference IS NOT NULL AND gateway_reference = _gateway_reference)
          OR (_payment_reference IS NOT NULL AND transaction_ref = _payment_reference))
   ORDER BY created_at DESC LIMIT 1 FOR UPDATE;
  IF p.id IS NULL THEN
    UPDATE public.payment_gateway_events SET outcome = 'unmatched', detail = 'No payment attempt matches this reference' WHERE id = v_event;
    RETURN jsonb_build_object('ok', false, 'code', 'UNMATCHED');
  END IF;
  UPDATE public.payment_gateway_events SET payment_id = p.id WHERE id = v_event;

  IF p.gateway_status = 'confirmed' THEN
    UPDATE public.payment_gateway_events SET outcome = 'duplicate_confirmation' WHERE id = v_event;
    RETURN jsonb_build_object('ok', true, 'duplicate', true, 'code', 'ALREADY_CONFIRMED', 'payment_id', p.id);
  END IF;
  IF _outcome = 'failed' THEN
    UPDATE public.payments SET gateway_status = 'failed', status = 'failed' WHERE id = p.id;
    UPDATE public.payment_gateway_events SET outcome = 'failed_recorded' WHERE id = v_event;
    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
    VALUES (p.user_id, 'online_payment_failed', 'payment', p.id::text, jsonb_build_object('gateway', p.gateway_label, 'event', _provider_event_id));
    RETURN jsonb_build_object('ok', true, 'code', 'FAILED_RECORDED', 'payment_id', p.id);
  END IF;
  IF _amount IS NULL OR ROUND(_amount, 2) <> ROUND(p.amount, 2) OR upper(COALESCE(_currency,'')) <> upper(p.currency) THEN
    UPDATE public.payment_gateway_events SET outcome = 'mismatch',
           detail = 'Amount or currency differs from the attempt' WHERE id = v_event;
    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
    VALUES (p.user_id, 'online_payment_confirmation_refused', 'payment', p.id::text,
            jsonb_build_object('reason', 'amount_or_currency_mismatch', 'expected_amount', p.amount, 'expected_currency', p.currency,
                               'reported_amount', _amount, 'reported_currency', upper(_currency), 'event', _provider_event_id));
    RETURN jsonb_build_object('ok', false, 'code', 'MISMATCH', 'payment_id', p.id);
  END IF;
  IF public.is_production_environment() AND p.gateway_environment <> 'live' THEN
    UPDATE public.payment_gateway_events SET outcome = 'environment_refused',
           detail = 'A test gateway cannot settle a production fee' WHERE id = v_event;
    RETURN jsonb_build_object('ok', false, 'code', 'ENVIRONMENT_MISMATCH', 'payment_id', p.id);
  END IF;

  BEGIN
    UPDATE public.payments
       SET status = 'completed', paid_at = COALESCE(paid_at, now()),
           gateway_status = 'confirmed', gateway_confirmed_at = now(),
           gateway_reference = COALESCE(gateway_reference, _gateway_reference),
           finance_status = 'pending'
     WHERE id = p.id;
    UPDATE public.payment_gateway_events SET outcome = 'confirmed' WHERE id = v_event;
  EXCEPTION WHEN unique_violation THEN
    -- Another payment already settled this application: the money is preserved and held for Finance.
    UPDATE public.payments
       SET status = 'held_duplicate', gateway_status = 'confirmed', gateway_confirmed_at = now(),
           gateway_reference = COALESCE(gateway_reference, _gateway_reference),
           finance_status = 'under_reconciliation',
           finance_reason = 'Confirmed by the gateway after another payment had settled this application'
     WHERE id = p.id;
    UPDATE public.payment_gateway_events SET outcome = 'held_duplicate' WHERE id = v_event;
  END;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (p.user_id, 'online_payment_confirmed', 'payment', p.id::text,
          jsonb_build_object('gateway', p.gateway_label, 'provider', p.gateway_provider, 'environment', p.gateway_environment,
                             'amount', p.amount, 'currency', p.currency, 'event', _provider_event_id,
                             'finance_status', 'pending'));
  RETURN jsonb_build_object('ok', true, 'code', 'CONFIRMED', 'payment_id', p.id);
END $function$
;

-- ----------
CREATE OR REPLACE FUNCTION public.payment_gateway_set_active(_id uuid, _active boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_row public.payment_gateway_configs; v_prev uuid;
BEGIN
  IF v_uid IS NULL OR NOT public.is_super_admin(v_uid) THEN
    RETURN jsonb_build_object('ok', false, 'code', 'FORBIDDEN', 'message', 'Only a Super Administrator can change payment gateways.');
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext('payment_gateway_active'));
  SELECT * INTO v_row FROM public.payment_gateway_configs WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'code', 'NOT_FOUND', 'message', 'Gateway not found.'); END IF;
  IF NOT COALESCE(_active, false) THEN
    IF NOT v_row.is_active THEN RETURN jsonb_build_object('ok', true, 'id', _id, 'is_active', false, 'changed', false); END IF;
    UPDATE public.payment_gateway_configs SET is_active = false, updated_by = v_uid, updated_at = now() WHERE id = _id;
    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
    VALUES (v_uid, 'payment_gateway_deactivated', 'payment_gateway', _id::text,
            jsonb_build_object('provider', v_row.provider_code, 'label', v_row.label, 'environment', v_row.environment));
    RETURN jsonb_build_object('ok', true, 'id', _id, 'is_active', false, 'changed', true);
  END IF;
  IF v_row.is_active THEN RETURN jsonb_build_object('ok', true, 'id', _id, 'is_active', true, 'changed', false); END IF;
  SELECT id INTO v_prev FROM public.payment_gateway_configs WHERE is_active FOR UPDATE;
  UPDATE public.payment_gateway_configs SET is_active = false, updated_by = v_uid, updated_at = now() WHERE is_active;
  UPDATE public.payment_gateway_configs SET is_active = true, updated_by = v_uid, updated_at = now() WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid, 'payment_gateway_activated', 'payment_gateway', _id::text,
          jsonb_build_object('previous_active_gateway', v_prev),
          jsonb_build_object('provider', v_row.provider_code, 'label', v_row.label, 'environment', v_row.environment,
                             'has_credentials', v_row.has_credentials, 'tested', v_row.tested_at IS NOT NULL,
                             'note', 'Applies to new payment attempts only'));
  RETURN jsonb_build_object('ok', true, 'id', _id, 'is_active', true, 'changed', true, 'previous', v_prev);
END $function$
;

-- ----------
CREATE OR REPLACE FUNCTION public.payment_is_simulated(_method text, _created_at timestamp with time zone)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  SELECT lower(coalesce(_method,'')) = 'simulated'
      OR (lower(coalesce(_method,'')) = 'online' AND _created_at < timestamptz '2026-12-03 09:35:00+00')
$function$
;

-- ----------
CREATE OR REPLACE FUNCTION public.payment_state(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_app record; p public.payments; v_av jsonb; v_out numeric; v_block text;
        v_reg uuid; v_can_verify boolean; v_verified boolean; v_has_license boolean; v_proofs int := 0;
BEGIN
  IF v_uid IS NULL OR NOT public.fee_can_view_application_finance(v_uid, _application_id) THEN
    RETURN jsonb_build_object('ok', false, 'code', 'FORBIDDEN');
  END IF;
  SELECT a.id, a.status, a.regulator_id, a.request_kind INTO v_app FROM public.applications a WHERE a.id = _application_id;
  IF v_app.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'code', 'FORBIDDEN'); END IF;
  v_reg := v_app.regulator_id;

  -- The attempt that matters now: settled, else awaiting Finance, else in progress, else the latest.
  SELECT * INTO p FROM public.payments pp
   WHERE pp.application_id = _application_id AND pp.status <> 'cancelled'
   ORDER BY (lower(pp.status) IN ('completed','success','paid','verified')) DESC,
            (pp.status = 'pending_verification') DESC,
            (pp.status IN ('awaiting_proof','initiated','held_duplicate')) DESC,
            pp.created_at DESC
   LIMIT 1;
  IF p.id IS NOT NULL THEN SELECT count(*) INTO v_proofs FROM public.payment_attachments WHERE payment_id = p.id; END IF;

  v_av := public.payment_gateway_availability();
  v_out := public.payment_application_outstanding(_application_id);
  v_verified := public.payment_finance_verified_in_full(_application_id);
  v_has_license := EXISTS (SELECT 1 FROM public.licenses l WHERE l.application_id = _application_id);
  v_block := CASE
    WHEN p.id IS NULL THEN NULL
    WHEN p.finance_status = 'under_reconciliation' THEN 'UNDER_RECONCILIATION'
    WHEN lower(p.status) IN ('completed','success','paid','verified') THEN 'ALREADY_PAID'
    WHEN p.status = 'pending_verification' THEN 'AWAITING_FINANCE'
    WHEN p.status = 'awaiting_proof' THEN 'PROOF_REQUIRED'
    WHEN p.mode = 'online' AND p.gateway_status IN ('initiated','pending') THEN 'ONLINE_IN_PROGRESS'
    ELSE NULL END;
  v_can_verify := public.is_internal_staff_user(v_uid) AND (public.is_super_admin(v_uid)
        OR (public.has_permission(v_uid, 'fee_management', 'verify_payment') AND v_reg IS NOT NULL
            AND public.sec_actor_covers_regulators(v_uid, ARRAY[v_reg])));

  RETURN jsonb_build_object(
    'ok', true,
    'application_status', v_app.status,
    'outstanding', v_out,
    'online', jsonb_build_object('available', COALESCE((v_av->>'available')::boolean, false), 'reason', v_av->>'reason'),
    'new_attempt_blocked', v_block,
    'submission_eligible', public.payment_submission_eligible(_application_id),
    'finance_verified_in_full', v_verified,
    'awaiting_payment_verification', (v_app.status = 'approved' AND NOT v_verified AND NOT v_has_license
                                      AND COALESCE(v_app.request_kind,'INITIAL') <> 'POST_LICENSE'),
    'can_verify', v_can_verify AND p.id IS NOT NULL AND p.user_id <> v_uid,
    'attempt', CASE WHEN p.id IS NULL THEN NULL ELSE jsonb_build_object(
      'id', p.id, 'mode', COALESCE(p.mode, p.payment_channel), 'status', p.status, 'amount', p.amount, 'currency', p.currency,
      'payment_method', p.payment_method, 'offline_method', p.offline_method, 'reference', p.transaction_ref,
      'bank_name', p.bank_name, 'payment_date', p.payment_date, 'declared_at', p.declared_at, 'paid_at', p.paid_at,
      'proof_count', v_proofs,
      'gateway_status', p.gateway_status, 'gateway_label', p.gateway_label, 'gateway_environment', p.gateway_environment,
      'gateway_reference', p.gateway_reference, 'gateway_confirmed_at', p.gateway_confirmed_at,
      'finance_status', COALESCE(p.finance_status,
          CASE WHEN p.created_at < public.payment_finance_cutover() AND lower(p.status) IN ('completed','success','paid','verified') THEN 'legacy'
               WHEN lower(p.status) IN ('completed','success','paid','verified') THEN 'pending' END),
      'finance_decided_at', p.finance_decided_at, 'finance_reason', p.finance_reason,
      'created_at', p.created_at) END);
END $function$
;


DROP FUNCTION IF EXISTS public.payment_gateway_version_readiness(uuid);
DROP FUNCTION IF EXISTS public.payment_simulation_allowed(uuid, uuid);
DROP FUNCTION IF EXISTS public.payment_application_is_qa(uuid);
DROP FUNCTION IF EXISTS public.payment_charge_quote(numeric, text);

ALTER TABLE public.payment_gateway_events
  DROP COLUMN IF EXISTS version_id, DROP COLUMN IF EXISTS source, DROP COLUMN IF EXISTS order_id, DROP COLUMN IF EXISTS capture_id,
  DROP COLUMN IF EXISTS gateway_fee_amount, DROP COLUMN IF EXISTS gateway_fee_currency, DROP COLUMN IF EXISTS signature_verified,
  DROP COLUMN IF EXISTS processing_state, DROP COLUMN IF EXISTS applied_at, DROP COLUMN IF EXISTS delivery_count;
ALTER TABLE public.payments
  DROP COLUMN IF EXISTS gateway_config_version_id, DROP COLUMN IF EXISTS gateway_order_id, DROP COLUMN IF EXISTS gateway_capture_id,
  DROP COLUMN IF EXISTS charge_amount, DROP COLUMN IF EXISTS charge_currency, DROP COLUMN IF EXISTS charge_fx_rate,
  DROP COLUMN IF EXISTS gateway_fee_amount, DROP COLUMN IF EXISTS gateway_fee_currency, DROP COLUMN IF EXISTS is_simulation,
  DROP COLUMN IF EXISTS is_gateway_test, DROP COLUMN IF EXISTS simulation_state, DROP COLUMN IF EXISTS gateway_reversal_state,
  DROP COLUMN IF EXISTS gateway_reversed_at;
-- Only valid when no attempt was ever cancelled: select count(*) from payments where gateway_status = 'cancelled';
ALTER TABLE public.payments DROP CONSTRAINT payments_gateway_status_check;
ALTER TABLE public.payments ADD CONSTRAINT payments_gateway_status_check
  CHECK (gateway_status IN ('initiated','pending','confirmed','failed','expired'));
DROP TABLE IF EXISTS public.payment_gateway_version_credentials;
DROP TABLE IF EXISTS public.payment_gateway_config_versions;
DROP FUNCTION IF EXISTS public.tg_payment_gateway_version_immutable();
DROP TABLE IF EXISTS public.payment_charge_pegs;
DELETE FROM public.payment_gateway_configs WHERE provider_code = 'paypal_simulator';

-- Privileges of the restored routines, as before 0089.
REVOKE ALL ON FUNCTION public.payment_gateway_confirm_internal(uuid, text, text, text, numeric, text, text, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_gateway_attempt_reference_internal(uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.payment_gateway_confirm_internal(uuid, text, text, text, numeric, text, text, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_attempt_reference_internal(uuid, text) TO service_role;
