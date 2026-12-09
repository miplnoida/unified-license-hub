-- =====================================================================
-- PayPal Checkout: set-up versions, attempt binding, charge quote, event states.
-- Additive. No existing payments / receipts / applications rows are changed.
-- Rollback: .lovable/reviews/payments/rollback-0089.sql
-- =====================================================================

-- ---------- 1. Set-up versions ----------
CREATE TABLE public.payment_gateway_config_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  config_id uuid NOT NULL REFERENCES public.payment_gateway_configs(id) ON DELETE CASCADE,
  version_no integer NOT NULL,
  environment text NOT NULL CHECK (environment IN ('sandbox','live')),
  client_id text NOT NULL CHECK (length(btrim(client_id)) BETWEEN 1 AND 200),
  webhook_id text NOT NULL CHECK (length(btrim(webhook_id)) BETWEEN 1 AND 200),
  status text NOT NULL DEFAULT 'current' CHECK (status IN ('current','superseded')),
  credentials_checked_at timestamptz,
  credentials_check_outcome text,
  webhook_checked_at timestamptz,
  webhook_check_outcome text,
  test_payment_id uuid,
  test_capture_id text,
  test_capture_at timestamptz,
  test_webhook_event_id text,
  test_webhook_at timestamptz,
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  superseded_at timestamptz,
  UNIQUE (config_id, version_no)
);
CREATE UNIQUE INDEX payment_gateway_one_current_version ON public.payment_gateway_config_versions (config_id) WHERE status = 'current';
GRANT SELECT ON public.payment_gateway_config_versions TO authenticated;
GRANT ALL ON public.payment_gateway_config_versions TO service_role;
ALTER TABLE public.payment_gateway_config_versions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Settings readers may see gateway set-up versions" ON public.payment_gateway_config_versions
  FOR SELECT TO authenticated USING (public.has_permission(auth.uid(), 'settings', 'view'));

CREATE TABLE public.payment_gateway_version_credentials (
  version_id uuid PRIMARY KEY REFERENCES public.payment_gateway_config_versions(id) ON DELETE CASCADE,
  secret_values jsonb NOT NULL,
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);
REVOKE ALL ON public.payment_gateway_version_credentials FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.payment_gateway_version_credentials TO service_role;
ALTER TABLE public.payment_gateway_version_credentials ENABLE ROW LEVEL SECURITY;
CREATE POLICY "No client access to gateway version credentials" ON public.payment_gateway_version_credentials
  FOR ALL TO authenticated, anon USING (false) WITH CHECK (false);

CREATE OR REPLACE FUNCTION public.tg_payment_gateway_version_immutable() RETURNS trigger
LANGUAGE plpgsql SET search_path TO 'public' AS $$
BEGIN
  IF TG_TABLE_NAME = 'payment_gateway_version_credentials' THEN
    RAISE EXCEPTION 'GATEWAY_VERSION_CREDENTIALS_ARE_IMMUTABLE' USING ERRCODE = '23514',
      DETAIL = 'Changed credentials are stored as a new version.';
  END IF;
  IF (NEW.config_id, NEW.version_no, NEW.environment, NEW.client_id, NEW.webhook_id)
     IS DISTINCT FROM (OLD.config_id, OLD.version_no, OLD.environment, OLD.client_id, OLD.webhook_id) THEN
    RAISE EXCEPTION 'GATEWAY_VERSION_IS_IMMUTABLE' USING ERRCODE = '23514',
      DETAIL = 'A set-up version keeps the values it was created with.';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER payment_gateway_version_immutable BEFORE UPDATE ON public.payment_gateway_config_versions
  FOR EACH ROW EXECUTE FUNCTION public.tg_payment_gateway_version_immutable();
CREATE TRIGGER payment_gateway_version_credentials_immutable BEFORE UPDATE ON public.payment_gateway_version_credentials
  FOR EACH ROW EXECUTE FUNCTION public.tg_payment_gateway_version_immutable();

-- ---------- 2. Fixed pegs ----------
CREATE TABLE public.payment_charge_pegs (
  fee_currency text NOT NULL CHECK (fee_currency ~ '^[A-Z]{3}$'),
  charge_currency text NOT NULL CHECK (charge_currency ~ '^[A-Z]{3}$'),
  units_per_charge_unit numeric NOT NULL CHECK (units_per_charge_unit > 0),
  is_active boolean NOT NULL DEFAULT true,
  note text,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (fee_currency, charge_currency)
);
GRANT SELECT ON public.payment_charge_pegs TO authenticated;
GRANT ALL ON public.payment_charge_pegs TO service_role;
ALTER TABLE public.payment_charge_pegs ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Signed-in users may read fixed charge rates" ON public.payment_charge_pegs
  FOR SELECT TO authenticated USING (true);
INSERT INTO public.payment_charge_pegs (fee_currency, charge_currency, units_per_charge_unit, note)
VALUES ('XCD', 'USD', 2.70, 'Official fixed peg: 2.70 XCD per 1 USD');

-- ---------- 3. Attempt binding columns ----------
ALTER TABLE public.payments
  ADD COLUMN gateway_config_version_id uuid REFERENCES public.payment_gateway_config_versions(id),
  ADD COLUMN gateway_order_id text,
  ADD COLUMN gateway_capture_id text,
  ADD COLUMN charge_amount numeric CHECK (charge_amount IS NULL OR charge_amount > 0),
  ADD COLUMN charge_currency text CHECK (charge_currency IS NULL OR charge_currency ~ '^[A-Z]{3}$'),
  ADD COLUMN charge_fx_rate numeric CHECK (charge_fx_rate IS NULL OR charge_fx_rate > 0),
  ADD COLUMN gateway_fee_amount numeric,
  ADD COLUMN gateway_fee_currency text,
  ADD COLUMN is_simulation boolean NOT NULL DEFAULT false,
  ADD COLUMN is_gateway_test boolean NOT NULL DEFAULT false,
  ADD COLUMN simulation_state text,
  ADD COLUMN gateway_reversal_state text CHECK (gateway_reversal_state IS NULL OR gateway_reversal_state IN ('reversed','refunded')),
  ADD COLUMN gateway_reversed_at timestamptz;
ALTER TABLE public.payments DROP CONSTRAINT payments_gateway_status_check;
ALTER TABLE public.payments ADD CONSTRAINT payments_gateway_status_check
  CHECK (gateway_status IN ('initiated','pending','confirmed','failed','expired','cancelled'));
CREATE UNIQUE INDEX payments_gateway_order_uq ON public.payments (gateway_config_version_id, gateway_order_id) WHERE gateway_order_id IS NOT NULL;
CREATE INDEX payments_gateway_version_idx ON public.payments (gateway_config_version_id) WHERE gateway_config_version_id IS NOT NULL;
CREATE INDEX payments_gateway_capture_idx ON public.payments (gateway_capture_id) WHERE gateway_capture_id IS NOT NULL;

CREATE OR REPLACE FUNCTION public.tg_payments_gateway_binding_guard() RETURNS trigger
LANGUAGE plpgsql SET search_path TO 'public' AS $$
BEGIN
  -- Written only by the server commands, never by a browser session.
  IF current_user IN ('authenticated','anon') THEN
    IF TG_OP = 'INSERT' THEN
      IF NEW.gateway_config_version_id IS NOT NULL OR NEW.gateway_order_id IS NOT NULL OR NEW.gateway_capture_id IS NOT NULL
         OR NEW.charge_amount IS NOT NULL OR NEW.charge_currency IS NOT NULL OR NEW.charge_fx_rate IS NOT NULL
         OR NEW.gateway_fee_amount IS NOT NULL OR NEW.gateway_fee_currency IS NOT NULL
         OR NEW.is_simulation OR NEW.is_gateway_test OR NEW.simulation_state IS NOT NULL
         OR NEW.gateway_reversal_state IS NOT NULL OR NEW.gateway_reversed_at IS NOT NULL THEN
        RAISE EXCEPTION 'PAYMENT_WORKFLOW_FIELDS_ARE_SERVER_ONLY' USING ERRCODE = '42501';
      END IF;
    ELSIF (NEW.gateway_config_version_id, NEW.gateway_order_id, NEW.gateway_capture_id, NEW.charge_amount, NEW.charge_currency,
           NEW.charge_fx_rate, NEW.gateway_fee_amount, NEW.gateway_fee_currency, NEW.is_simulation, NEW.is_gateway_test,
           NEW.simulation_state, NEW.gateway_reversal_state, NEW.gateway_reversed_at)
          IS DISTINCT FROM
          (OLD.gateway_config_version_id, OLD.gateway_order_id, OLD.gateway_capture_id, OLD.charge_amount, OLD.charge_currency,
           OLD.charge_fx_rate, OLD.gateway_fee_amount, OLD.gateway_fee_currency, OLD.is_simulation, OLD.is_gateway_test,
           OLD.simulation_state, OLD.gateway_reversal_state, OLD.gateway_reversed_at) THEN
      RAISE EXCEPTION 'PAYMENT_WORKFLOW_FIELDS_ARE_SERVER_ONLY' USING ERRCODE = '42501';
    END IF;
  END IF;
  -- An attempt keeps the set-up version, quoted charge and markers it started with, for everyone.
  IF TG_OP = 'UPDATE' THEN
    IF (OLD.gateway_config_version_id IS NOT NULL AND NEW.gateway_config_version_id IS DISTINCT FROM OLD.gateway_config_version_id)
       OR (OLD.charge_amount IS NOT NULL AND (NEW.charge_amount, NEW.charge_currency, NEW.charge_fx_rate)
            IS DISTINCT FROM (OLD.charge_amount, OLD.charge_currency, OLD.charge_fx_rate))
       OR (OLD.gateway_order_id IS NOT NULL AND NEW.gateway_order_id IS DISTINCT FROM OLD.gateway_order_id)
       OR (OLD.gateway_capture_id IS NOT NULL AND NEW.gateway_capture_id IS DISTINCT FROM OLD.gateway_capture_id)
       OR NEW.is_simulation IS DISTINCT FROM OLD.is_simulation
       OR NEW.is_gateway_test IS DISTINCT FROM OLD.is_gateway_test
       OR (OLD.gateway_reversal_state IS NOT NULL AND NEW.gateway_reversal_state IS DISTINCT FROM OLD.gateway_reversal_state) THEN
      RAISE EXCEPTION 'PAYMENT_ATTEMPT_BINDING_IS_FIXED' USING ERRCODE = '23514',
        DETAIL = 'The set-up version, quoted charge, references and markers of a payment attempt cannot be changed.';
    END IF;
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER payments_gateway_binding_guard BEFORE INSERT OR UPDATE ON public.payments
  FOR EACH ROW EXECUTE FUNCTION public.tg_payments_gateway_binding_guard();

-- Simulated and sandbox-test payments never receive a receipt.
CREATE OR REPLACE FUNCTION public.tg_payment_receipts_no_test_money() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM public.payments p WHERE p.id = NEW.payment_id AND (p.is_simulation OR p.is_gateway_test)) THEN
    RAISE EXCEPTION 'TEST_PAYMENT_HAS_NO_RECEIPT' USING ERRCODE = '23514',
      DETAIL = 'A simulated or sandbox-test payment is not money received and never gets a receipt.';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER payment_receipts_no_test_money BEFORE INSERT ON public.payment_receipts
  FOR EACH ROW EXECUTE FUNCTION public.tg_payment_receipts_no_test_money();

-- ---------- 4. Event states ----------
ALTER TABLE public.payment_gateway_events
  ADD COLUMN version_id uuid REFERENCES public.payment_gateway_config_versions(id),
  ADD COLUMN source text CHECK (source IS NULL OR source IN ('webhook','capture','reconcile','simulation','legacy')),
  ADD COLUMN order_id text,
  ADD COLUMN capture_id text,
  ADD COLUMN gateway_fee_amount numeric,
  ADD COLUMN gateway_fee_currency text,
  ADD COLUMN signature_verified boolean NOT NULL DEFAULT false,
  ADD COLUMN processing_state text NOT NULL DEFAULT 'received'
    CHECK (processing_state IN ('received','applied','refused','held_for_finance')),
  ADD COLUMN applied_at timestamptz,
  ADD COLUMN delivery_count integer NOT NULL DEFAULT 1;
CREATE INDEX payment_gateway_events_version_idx ON public.payment_gateway_events (version_id);
CREATE INDEX payment_gateway_events_unapplied_idx ON public.payment_gateway_events (received_at) WHERE processing_state = 'received';

-- ---------- 5. Simulator set-up (never available to payers) ----------
INSERT INTO public.payment_gateway_configs (provider_code, label, environment, supported_currencies)
VALUES ('paypal_simulator', 'PayPal simulator (QA only)', 'sandbox', '{}'::text[]);
INSERT INTO public.payment_gateway_config_versions (config_id, version_no, environment, client_id, webhook_id)
SELECT id, 1, 'sandbox', 'simulator', 'simulator' FROM public.payment_gateway_configs WHERE provider_code = 'paypal_simulator';

-- ---------- 6. Helpers ----------
CREATE OR REPLACE FUNCTION public.payment_is_simulated(_method text, _created_at timestamp with time zone)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $$
  SELECT lower(coalesce(_method,'')) IN ('simulated','gateway_sandbox')
      OR (lower(coalesce(_method,'')) = 'online' AND _created_at < timestamptz '2026-12-03 09:35:00+00')
$$;

CREATE OR REPLACE FUNCTION public.payment_application_is_qa(_application_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.applications a
     WHERE a.id = _application_id
       AND (a.regulator_id = '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'::uuid
            OR a.applicant_id IN (SELECT user_id FROM public.qa_identity_registry)))
$$;

CREATE OR REPLACE FUNCTION public.payment_simulation_allowed(_uid uuid, _application_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT _uid IS NOT NULL
     AND NOT public.is_production_environment()
     AND EXISTS (SELECT 1 FROM public.qa_identity_registry r WHERE r.user_id = _uid)
     AND public.payment_application_is_qa(_application_id)
     AND public.fee_can_view_application_finance(_uid, _application_id)
     AND NOT public.is_internal_staff_user(_uid)
$$;

CREATE OR REPLACE FUNCTION public.payment_charge_quote(_fee_amount numeric, _fee_currency text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE
  v_ccy text := upper(btrim(coalesce(_fee_currency,'')));
  v_rate numeric; v_to text; v_amt numeric;
  c_direct constant text[] := ARRAY['AUD','BRL','CAD','CNY','CZK','DKK','EUR','HKD','ILS','MYR','MXN','NZD','NOK','PHP','PLN','GBP','SGD','SEK','CHF','THB','USD'];
BEGIN
  IF _fee_amount IS NULL OR _fee_amount <= 0 OR v_ccy !~ '^[A-Z]{3}$' THEN
    RETURN jsonb_build_object('ok', false, 'code', 'INVALID');
  END IF;
  IF v_ccy = ANY (c_direct) THEN
    RETURN jsonb_build_object('ok', true, 'fee_amount', ROUND(_fee_amount, 2), 'fee_currency', v_ccy,
      'charge_amount', ROUND(_fee_amount, 2), 'charge_currency', v_ccy, 'rate', 1, 'basis', 'same_currency');
  END IF;
  SELECT charge_currency, units_per_charge_unit INTO v_to, v_rate
    FROM public.payment_charge_pegs
   WHERE fee_currency = v_ccy AND is_active AND charge_currency = ANY (c_direct)
   ORDER BY (charge_currency = 'USD') DESC, charge_currency LIMIT 1;
  IF v_to IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'code', 'CURRENCY_NOT_SUPPORTED', 'fee_currency', v_ccy);
  END IF;
  v_amt := ROUND(_fee_amount / v_rate, 2);
  IF v_amt <= 0 THEN
    RETURN jsonb_build_object('ok', false, 'code', 'CURRENCY_NOT_SUPPORTED', 'fee_currency', v_ccy);
  END IF;
  RETURN jsonb_build_object('ok', true, 'fee_amount', ROUND(_fee_amount, 2), 'fee_currency', v_ccy,
    'charge_amount', v_amt, 'charge_currency', v_to, 'rate', v_rate, 'basis', 'fixed_peg');
END $$;

CREATE OR REPLACE FUNCTION public.payment_gateway_version_readiness(_version_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v public.payment_gateway_config_versions; g public.payment_gateway_configs; m text[] := '{}'::text[];
BEGIN
  SELECT * INTO v FROM public.payment_gateway_config_versions WHERE id = _version_id;
  IF v.id IS NULL THEN RETURN jsonb_build_object('ready', false, 'missing', jsonb_build_array('NO_CREDENTIALS')); END IF;
  SELECT * INTO g FROM public.payment_gateway_configs WHERE id = v.config_id;
  IF g.provider_code = 'paypal_simulator' THEN
    RETURN jsonb_build_object('ready', false, 'missing', jsonb_build_array('SIMULATOR_IS_NEVER_AVAILABLE_TO_PAYERS'));
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.payment_gateway_version_credentials c WHERE c.version_id = v.id) THEN
    m := m || 'NO_CREDENTIALS';
  END IF;
  IF v.credentials_check_outcome IS DISTINCT FROM 'passed' THEN m := m || 'CREDENTIALS_NOT_CHECKED'; END IF;
  IF v.webhook_check_outcome IS DISTINCT FROM 'passed' THEN m := m || 'WEBHOOK_NOT_CHECKED'; END IF;
  IF v.environment = 'sandbox' THEN
    IF v.test_capture_at IS NULL THEN m := m || 'TEST_CAPTURE_MISSING'; END IF;
    IF v.test_webhook_at IS NULL THEN m := m || 'TEST_WEBHOOK_MISSING'; END IF;
  ELSIF NOT EXISTS (
      SELECT 1 FROM public.payment_gateway_config_versions sv
        JOIN public.payment_gateway_configs sg ON sg.id = sv.config_id
       WHERE sg.provider_code = g.provider_code AND sv.environment = 'sandbox'
         AND sv.test_capture_at IS NOT NULL AND sv.test_webhook_at IS NOT NULL) THEN
    m := m || 'SANDBOX_NOT_VERIFIED';
  END IF;
  RETURN jsonb_build_object('ready', cardinality(m) = 0, 'missing', to_jsonb(m));
END $$;

CREATE OR REPLACE FUNCTION public.payment_gateway_version_sync_internal(_version_id uuid, _actor uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v public.payment_gateway_config_versions; r jsonb;
BEGIN
  SELECT * INTO v FROM public.payment_gateway_config_versions WHERE id = _version_id;
  IF v.id IS NULL OR v.status <> 'current' THEN RETURN; END IF;
  r := public.payment_gateway_version_readiness(_version_id);
  IF COALESCE((r->>'ready')::boolean, false) THEN
    UPDATE public.payment_gateway_configs
       SET tested_at = COALESCE(tested_at, now()), tested_by = COALESCE(tested_by, _actor), test_outcome = 'passed', updated_at = now()
     WHERE id = v.config_id AND test_outcome IS DISTINCT FROM 'passed';
  ELSE
    UPDATE public.payment_gateway_configs
       SET tested_at = NULL, tested_by = NULL, test_outcome = NULL, updated_at = now()
     WHERE id = v.config_id AND (tested_at IS NOT NULL OR test_outcome IS NOT NULL);
  END IF;
END $$;

-- ---------- 7. Set-up commands (trusted backend only) ----------
CREATE OR REPLACE FUNCTION public.payment_gateway_version_set_internal(
  _config_id uuid, _actor uuid, _client_id text, _webhook_id text, _secret_values jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE g public.payment_gateway_configs; prev public.payment_gateway_config_versions; v public.payment_gateway_config_versions;
        v_secret jsonb := _secret_values; v_client text := NULLIF(btrim(COALESCE(_client_id,'')),''); v_hook text := NULLIF(btrim(COALESCE(_webhook_id,'')),'');
        v_was_active boolean; v_inflight int;
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  IF _actor IS NULL OR NOT public.is_super_admin(_actor) THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  PERFORM pg_advisory_xact_lock(hashtext('payment_gateway_active'));
  SELECT * INTO g FROM public.payment_gateway_configs WHERE id = _config_id FOR UPDATE;
  IF g.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'code', 'NOT_FOUND', 'message', 'Gateway not found.'); END IF;
  IF g.provider_code = 'paypal_simulator' THEN
    RETURN jsonb_build_object('ok', false, 'code', 'SIMULATOR', 'message', 'The simulator has no credentials.');
  END IF;
  SELECT * INTO prev FROM public.payment_gateway_config_versions WHERE config_id = _config_id AND status = 'current' FOR UPDATE;
  v_client := COALESCE(v_client, prev.client_id);
  v_hook := COALESCE(v_hook, prev.webhook_id);
  IF v_secret IS NULL OR jsonb_typeof(v_secret) <> 'object' OR v_secret = '{}'::jsonb THEN
    SELECT c.secret_values INTO v_secret FROM public.payment_gateway_version_credentials c WHERE c.version_id = prev.id;
  END IF;
  IF v_client IS NULL OR v_hook IS NULL OR v_secret IS NULL OR COALESCE(v_secret->>'client_secret','') = '' THEN
    RETURN jsonb_build_object('ok', false, 'code', 'INVALID', 'message', 'Client ID, Client Secret and Webhook ID are all required.');
  END IF;
  IF prev.id IS NOT NULL THEN
    UPDATE public.payment_gateway_config_versions SET status = 'superseded', superseded_at = now() WHERE id = prev.id;
  END IF;
  INSERT INTO public.payment_gateway_config_versions (config_id, version_no, environment, client_id, webhook_id, created_by)
  VALUES (_config_id, COALESCE(prev.version_no, 0) + 1, g.environment, v_client, v_hook, _actor)
  RETURNING * INTO v;
  INSERT INTO public.payment_gateway_version_credentials (version_id, secret_values, created_by) VALUES (v.id, v_secret, _actor);
  v_was_active := g.is_active;
  UPDATE public.payment_gateway_configs
     SET has_credentials = true, credentials_updated_at = now(), tested_at = NULL, tested_by = NULL, test_outcome = NULL,
         is_active = false, updated_by = _actor, updated_at = now()
   WHERE id = _config_id;
  SELECT count(*) INTO v_inflight FROM public.payments p
   WHERE p.gateway_config_version_id = prev.id AND p.gateway_status IN ('initiated','pending');
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (_actor, 'payment_gateway_version_created', 'payment_gateway', _config_id::text,
          jsonb_build_object('version', v.version_no, 'previous_version', prev.version_no, 'environment', v.environment,
                             'values', 'not recorded', 'switched_off_for_payers', v_was_active,
                             'in_flight_attempts_kept_on_previous_version', v_inflight));
  RETURN jsonb_build_object('ok', true, 'version_id', v.id, 'version_no', v.version_no, 'retest_required', true,
                            'switched_off_for_payers', v_was_active, 'in_flight_on_previous_version', v_inflight);
END $$;

CREATE OR REPLACE FUNCTION public.payment_gateway_version_check_internal(
  _version_id uuid, _actor uuid, _kind text, _passed boolean, _detail text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v public.payment_gateway_config_versions; v_out text;
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  IF _kind NOT IN ('credentials','webhook') THEN RETURN jsonb_build_object('ok', false, 'code', 'INVALID'); END IF;
  v_out := CASE WHEN COALESCE(_passed, false) THEN 'passed' ELSE left('failed: ' || COALESCE(_detail, ''), 300) END;
  IF _kind = 'credentials' THEN
    UPDATE public.payment_gateway_config_versions SET credentials_checked_at = now(), credentials_check_outcome = v_out
     WHERE id = _version_id RETURNING * INTO v;
  ELSE
    UPDATE public.payment_gateway_config_versions SET webhook_checked_at = now(), webhook_check_outcome = v_out
     WHERE id = _version_id RETURNING * INTO v;
  END IF;
  IF v.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'code', 'NOT_FOUND'); END IF;
  PERFORM public.payment_gateway_version_sync_internal(_version_id, _actor);
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (_actor, 'payment_gateway_check', 'payment_gateway', v.config_id::text,
          jsonb_build_object('version', v.version_no, 'check', _kind, 'passed', COALESCE(_passed, false), 'detail', left(COALESCE(_detail, ''), 300)));
  RETURN jsonb_build_object('ok', true, 'passed', COALESCE(_passed, false));
END $$;

CREATE OR REPLACE FUNCTION public.payment_gateway_setup_status()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_uid uuid := auth.uid(); v_prod boolean := public.is_production_environment(); v_rows jsonb;
BEGIN
  IF v_uid IS NULL OR NOT (public.is_super_admin(v_uid) OR public.has_permission(v_uid, 'settings', 'view')) THEN
    RETURN jsonb_build_object('ok', false, 'code', 'FORBIDDEN');
  END IF;
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'id', g.id, 'provider', g.provider_code, 'label', g.label, 'environment', g.environment,
           'currencies', to_jsonb(g.supported_currencies), 'is_active', g.is_active,
           'environment_allowed_for_payers', (v_prod AND g.environment = 'live') OR (NOT v_prod AND g.environment = 'sandbox'),
           'version', CASE WHEN v.id IS NULL THEN NULL ELSE jsonb_build_object(
              'id', v.id, 'version_no', v.version_no, 'client_id', v.client_id, 'webhook_id', v.webhook_id,
              'credentials_saved_at', v.created_at,
              'credentials_checked_at', v.credentials_checked_at, 'credentials_check_outcome', v.credentials_check_outcome,
              'webhook_checked_at', v.webhook_checked_at, 'webhook_check_outcome', v.webhook_check_outcome,
              'test_capture_at', v.test_capture_at, 'test_capture_id', v.test_capture_id, 'test_payment_id', v.test_payment_id,
              'test_webhook_at', v.test_webhook_at, 'test_webhook_event_id', v.test_webhook_event_id,
              'readiness', public.payment_gateway_version_readiness(v.id)) END,
           'in_flight_on_earlier_versions', (SELECT count(*) FROM public.payments p
                JOIN public.payment_gateway_config_versions ov ON ov.id = p.gateway_config_version_id
               WHERE ov.config_id = g.id AND ov.status = 'superseded' AND p.gateway_status IN ('initiated','pending'))
         ) ORDER BY g.environment DESC, g.created_at), '[]'::jsonb)
    INTO v_rows
    FROM public.payment_gateway_configs g
    LEFT JOIN public.payment_gateway_config_versions v ON v.config_id = g.id AND v.status = 'current'
   WHERE g.provider_code <> 'paypal_simulator';
  RETURN jsonb_build_object('ok', true, 'production', v_prod, 'can_manage', public.is_super_admin(v_uid),
                            'availability', public.payment_gateway_availability(), 'gateways', v_rows);
END $$;

-- Online is available to payers only for a switched-on set-up whose current version passed every check,
-- in the matching environment (live in production, sandbox elsewhere).
CREATE OR REPLACE FUNCTION public.payment_gateway_availability()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE g public.payment_gateway_configs; v public.payment_gateway_config_versions; r jsonb;
        v_prod boolean := public.is_production_environment();
BEGIN
  IF auth.uid() IS NULL AND COALESCE(auth.role(),'') <> 'service_role' THEN
    RETURN jsonb_build_object('available', false, 'reason', 'UNAUTHORIZED');
  END IF;
  SELECT * INTO g FROM public.payment_gateway_configs WHERE is_active LIMIT 1;
  IF g.id IS NULL THEN RETURN jsonb_build_object('available', false, 'reason', 'NO_ACTIVE_GATEWAY'); END IF;
  SELECT * INTO v FROM public.payment_gateway_config_versions WHERE config_id = g.id AND status = 'current';
  IF v.id IS NULL THEN RETURN jsonb_build_object('available', false, 'reason', 'GATEWAY_NOT_CONFIGURED'); END IF;
  r := public.payment_gateway_version_readiness(v.id);
  IF NOT COALESCE((r->>'ready')::boolean, false) THEN
    RETURN jsonb_build_object('available', false,
      'reason', CASE WHEN r->'missing' ? 'NO_CREDENTIALS' THEN 'GATEWAY_NOT_CONFIGURED' ELSE 'GATEWAY_NOT_TESTED' END);
  END IF;
  IF (v_prod AND g.environment <> 'live') OR (NOT v_prod AND g.environment <> 'sandbox') THEN
    RETURN jsonb_build_object('available', false, 'reason', 'GATEWAY_ENVIRONMENT_MISMATCH');
  END IF;
  RETURN jsonb_build_object('available', true, 'gateway_config_id', g.id, 'version_id', v.id, 'provider', g.provider_code,
                            'environment', g.environment, 'currencies', to_jsonb(g.supported_currencies));
END $$;

CREATE OR REPLACE FUNCTION public.payment_gateway_set_active(_id uuid, _active boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_uid uuid := auth.uid(); v_row public.payment_gateway_configs; v_prev uuid; v public.payment_gateway_config_versions; r jsonb;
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
            jsonb_build_object('provider', v_row.provider_code, 'label', v_row.label, 'environment', v_row.environment,
                               'note', 'Payments already in progress keep their set-up version'));
    RETURN jsonb_build_object('ok', true, 'id', _id, 'is_active', false, 'changed', true);
  END IF;
  IF v_row.is_active THEN RETURN jsonb_build_object('ok', true, 'id', _id, 'is_active', true, 'changed', false); END IF;
  SELECT * INTO v FROM public.payment_gateway_config_versions WHERE config_id = _id AND status = 'current';
  r := public.payment_gateway_version_readiness(v.id);
  IF NOT COALESCE((r->>'ready')::boolean, false) THEN
    RETURN jsonb_build_object('ok', false, 'code', 'NOT_READY', 'missing', r->'missing',
      'message', 'This set-up cannot be switched on for payers until every check has passed.');
  END IF;
  SELECT id INTO v_prev FROM public.payment_gateway_configs WHERE is_active FOR UPDATE;
  UPDATE public.payment_gateway_configs SET is_active = false, updated_by = v_uid, updated_at = now() WHERE is_active;
  UPDATE public.payment_gateway_configs SET is_active = true, updated_by = v_uid, updated_at = now() WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid, 'payment_gateway_activated', 'payment_gateway', _id::text,
          jsonb_build_object('previous_active_gateway', v_prev),
          jsonb_build_object('provider', v_row.provider_code, 'label', v_row.label, 'environment', v_row.environment,
                             'version', v.version_no, 'note', 'Applies to new payment attempts only'));
  RETURN jsonb_build_object('ok', true, 'id', _id, 'is_active', true, 'changed', true, 'previous', v_prev);
END $$;

-- ---------- 8. Attempts ----------
CREATE OR REPLACE FUNCTION public.payment_attempt_view_internal(_payment_id uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT jsonb_build_object(
    'payment_id', p.id, 'application_id', p.application_id, 'payer_id', p.user_id, 'status', p.status,
    'gateway_status', p.gateway_status, 'fee_amount', p.amount, 'fee_currency', p.currency,
    'charge_amount', p.charge_amount, 'charge_currency', p.charge_currency, 'charge_fx_rate', p.charge_fx_rate,
    'reference', p.transaction_ref, 'order_id', p.gateway_order_id, 'capture_id', p.gateway_capture_id,
    'provider', p.gateway_provider, 'environment', p.gateway_environment, 'gateway_config_id', p.gateway_config_id,
    'version_id', p.gateway_config_version_id, 'client_id', v.client_id,
    'is_simulation', p.is_simulation, 'is_gateway_test', p.is_gateway_test, 'simulation_state', p.simulation_state,
    'finance_status', p.finance_status, 'reversal_state', p.gateway_reversal_state)
    FROM public.payments p
    LEFT JOIN public.payment_gateway_config_versions v ON v.id = p.gateway_config_version_id
   WHERE p.id = _payment_id
$$;

CREATE OR REPLACE FUNCTION public.payment_attempt_open_internal(_payer uuid, _application_id uuid, _kind text, _version_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_app record; v_existing record; p public.payments; g public.payment_gateway_configs;
        v public.payment_gateway_config_versions; v_state jsonb; v_out numeric; v_ccy text; q jsonb; v_ref text;
BEGIN
  IF _kind NOT IN ('payer','simulation','gateway_test') THEN RAISE EXCEPTION 'INVALID_KIND'; END IF;
  SELECT id, status INTO v_app FROM public.applications WHERE id = _application_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'code','FORBIDDEN','message','You do not have access to this application.');
  END IF;
  IF lower(COALESCE(v_app.status,'')) IN ('approved','rejected','cancelled','withdrawn') THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE','message','This application is closed and cannot accept a new payment.');
  END IF;

  -- Finance is reconciling a payment for this fee: nobody is charged again until that is resolved.
  SELECT id INTO v_existing FROM public.payments
   WHERE application_id = _application_id AND finance_status = 'under_reconciliation'
   ORDER BY created_at DESC LIMIT 1;
  IF v_existing.id IS NOT NULL THEN
    RETURN jsonb_build_object('ok', false, 'code', 'UNDER_RECONCILIATION', 'payment_id', v_existing.id,
      'message', 'A payment for this application is being reconciled by Finance. No further payment can be made until that is resolved.');
  END IF;
  SELECT id INTO v_existing FROM public.payments
   WHERE application_id = _application_id AND lower(status) IN ('completed','success','paid','verified','held_duplicate')
   ORDER BY created_at DESC LIMIT 1;
  IF v_existing.id IS NOT NULL THEN
    RETURN jsonb_build_object('ok', false, 'code', 'ALREADY_PAID', 'payment_id', v_existing.id,
      'message', 'A payment has already been received for this application.');
  END IF;
  SELECT id INTO v_existing FROM public.payments
   WHERE application_id = _application_id AND mode = 'offline' AND status IN ('awaiting_proof','pending_verification')
   ORDER BY created_at DESC LIMIT 1;
  IF v_existing.id IS NOT NULL THEN
    RETURN jsonb_build_object('ok', false, 'code','OFFLINE_IN_PROGRESS','payment_id', v_existing.id,
      'message','An offline payment is already in progress for this application.');
  END IF;

  -- An attempt already started is resumed on its own set-up version; a second one never opens beside it.
  SELECT * INTO p FROM public.payments
   WHERE application_id = _application_id AND mode = 'online' AND gateway_status IN ('initiated','pending')
   ORDER BY created_at DESC LIMIT 1 FOR UPDATE;
  IF p.id IS NOT NULL THEN
    IF p.user_id = _payer AND p.is_simulation = (_kind = 'simulation') AND p.is_gateway_test = (_kind = 'gateway_test') THEN
      RETURN public.payment_attempt_view_internal(p.id) || jsonb_build_object('ok', true, 'resumed', true);
    END IF;
    RETURN jsonb_build_object('ok', false, 'code', 'ONLINE_IN_PROGRESS', 'payment_id', p.id,
      'message', 'An online payment for this application is still in progress. Its outcome must be confirmed before another payment can start.');
  END IF;

  SELECT * INTO v FROM public.payment_gateway_config_versions WHERE id = _version_id;
  SELECT * INTO g FROM public.payment_gateway_configs WHERE id = v.config_id;
  IF v.id IS NULL OR g.id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'code','ONLINE_UNAVAILABLE','message','Online payment is not available. Please use an offline payment method.');
  END IF;

  v_state := public.fee_assessment_ensure(_application_id, 'Online payment');
  v_out := ROUND(COALESCE((v_state->>'outstanding')::numeric, 0), 2);
  v_ccy := upper(COALESCE(v_state->>'currency', public.monetary_base_currency()));
  IF v_out <= 0 THEN
    RETURN jsonb_build_object('ok', false, 'code','NO_OUTSTANDING_BALANCE','message','No outstanding assessed amount exists for this application.');
  END IF;
  q := public.payment_charge_quote(v_out, v_ccy);
  IF NOT COALESCE((q->>'ok')::boolean, false)
     OR (cardinality(g.supported_currencies) > 0 AND NOT ((q->>'charge_currency') = ANY (g.supported_currencies))) THEN
    RETURN jsonb_build_object('ok', false, 'code','CURRENCY_NOT_SUPPORTED',
      'message','Online payment is not available in the currency of this fee. Please use an offline payment method.');
  END IF;

  v_ref := 'PAY-' || to_char(clock_timestamp(), 'YYYYMMDDHH24MISS') || '-' || upper(substr(md5(gen_random_uuid()::text),1,8));
  INSERT INTO public.payments (user_id, application_id, amount, currency, status, payment_method, payment_channel,
                               transaction_ref, mode, subject_type, subject_id,
                               gateway_config_id, gateway_provider, gateway_environment, gateway_label, gateway_status,
                               gateway_config_version_id, charge_amount, charge_currency, charge_fx_rate,
                               is_simulation, is_gateway_test, simulation_state)
  VALUES (_payer, _application_id, v_out, v_ccy, 'initiated',
          CASE WHEN _kind = 'simulation' THEN 'simulated' WHEN g.environment = 'sandbox' THEN 'gateway_sandbox' ELSE 'gateway' END,
          'online', v_ref, 'online', 'application', _application_id,
          g.id, g.provider_code, g.environment, g.label, 'initiated',
          v.id, (q->>'charge_amount')::numeric, q->>'charge_currency', (q->>'rate')::numeric,
          _kind = 'simulation', _kind = 'gateway_test', CASE WHEN _kind = 'simulation' THEN 'created' END)
  RETURNING * INTO p;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (_payer, 'online_payment_started', 'payment', p.id::text,
          jsonb_build_object('application_id', _application_id, 'fee_amount', v_out, 'fee_currency', v_ccy,
                             'charge_amount', p.charge_amount, 'charge_currency', p.charge_currency, 'rate', p.charge_fx_rate,
                             'gateway', g.label, 'provider', g.provider_code, 'environment', g.environment,
                             'version', v.version_no, 'kind', _kind, 'reference', v_ref));
  RETURN public.payment_attempt_view_internal(p.id) || jsonb_build_object('ok', true, 'resumed', false);
END $$;

CREATE OR REPLACE FUNCTION public.payment_attempt_start_online(_application_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_uid uuid := auth.uid(); v_av jsonb; v_inflight uuid;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('ok', false, 'code','UNAUTHORIZED','message','You must be signed in.'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.applications WHERE id = _application_id)
     OR NOT public.fee_can_view_application_finance(v_uid, _application_id)
     OR public.is_internal_staff_user(v_uid) THEN
    RETURN jsonb_build_object('ok', false, 'code','FORBIDDEN','message','You do not have access to this application.');
  END IF;
  -- An attempt already in progress keeps its own set-up version, whatever is switched on now.
  SELECT p.gateway_config_version_id INTO v_inflight FROM public.payments p
   WHERE p.application_id = _application_id AND p.mode = 'online' AND p.gateway_status IN ('initiated','pending')
     AND p.user_id = v_uid AND NOT p.is_simulation AND NOT p.is_gateway_test
   ORDER BY p.created_at DESC LIMIT 1;
  IF v_inflight IS NOT NULL THEN
    RETURN public.payment_attempt_open_internal(v_uid, _application_id, 'payer', v_inflight);
  END IF;
  v_av := public.payment_gateway_availability();
  IF NOT COALESCE((v_av->>'available')::boolean, false) THEN
    RETURN jsonb_build_object('ok', false, 'code','ONLINE_UNAVAILABLE', 'reason', v_av->>'reason',
      'message','Online payment is not available. Please use an offline payment method.');
  END IF;
  RETURN public.payment_attempt_open_internal(v_uid, _application_id, 'payer', (v_av->>'version_id')::uuid);
END $$;

CREATE OR REPLACE FUNCTION public.payment_attempt_start_simulated(_application_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_uid uuid := auth.uid(); v_version uuid;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('ok', false, 'code','UNAUTHORIZED','message','You must be signed in.'); END IF;
  IF NOT public.payment_simulation_allowed(v_uid, _application_id) THEN
    RETURN jsonb_build_object('ok', false, 'code','SIMULATION_NOT_ALLOWED',
      'message','Simulated payment is available only to QA accounts on QA applications in the test environment.');
  END IF;
  SELECT v.id INTO v_version FROM public.payment_gateway_config_versions v
    JOIN public.payment_gateway_configs g ON g.id = v.config_id
   WHERE g.provider_code = 'paypal_simulator' AND v.status = 'current';
  RETURN public.payment_attempt_open_internal(v_uid, _application_id, 'simulation', v_version);
END $$;

CREATE OR REPLACE FUNCTION public.payment_gateway_test_start(_application_id uuid, _config_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_uid uuid := auth.uid(); g public.payment_gateway_configs; v public.payment_gateway_config_versions;
BEGIN
  IF v_uid IS NULL OR NOT public.is_super_admin(v_uid) THEN
    RETURN jsonb_build_object('ok', false, 'code','FORBIDDEN','message','Only a Super Administrator can run a gateway test.');
  END IF;
  IF public.is_production_environment() THEN
    RETURN jsonb_build_object('ok', false, 'code','NOT_IN_PRODUCTION','message','A sandbox test cannot be run in the production environment.');
  END IF;
  SELECT * INTO g FROM public.payment_gateway_configs WHERE id = _config_id;
  IF g.id IS NULL OR g.provider_code = 'paypal_simulator' OR g.environment <> 'sandbox' THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID','message','A test checkout runs only on a Sandbox set-up.');
  END IF;
  SELECT * INTO v FROM public.payment_gateway_config_versions WHERE config_id = g.id AND status = 'current';
  IF v.id IS NULL OR NOT EXISTS (SELECT 1 FROM public.payment_gateway_version_credentials c WHERE c.version_id = v.id) THEN
    RETURN jsonb_build_object('ok', false, 'code','GATEWAY_NOT_CONFIGURED','message','Save the Sandbox credentials first.');
  END IF;
  IF NOT public.payment_application_is_qa(_application_id) THEN
    RETURN jsonb_build_object('ok', false, 'code','NOT_A_QA_APPLICATION',
      'message','A test checkout can only be run against a QA application.');
  END IF;
  RETURN public.payment_attempt_open_internal(v_uid, _application_id, 'gateway_test', v.id);
END $$;

-- What the caller's own attempt is bound to (the payer, or the Super Administrator who started a test).
CREATE OR REPLACE FUNCTION public.payment_attempt_binding(_payment_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_uid uuid := auth.uid(); v jsonb;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('ok', false, 'code', 'UNAUTHORIZED'); END IF;
  v := public.payment_attempt_view_internal(_payment_id);
  IF v IS NULL OR (v->>'payer_id')::uuid IS DISTINCT FROM v_uid OR v->>'version_id' IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'code', 'FORBIDDEN');
  END IF;
  RETURN v || jsonb_build_object('ok', true);
END $$;

CREATE OR REPLACE FUNCTION public.payment_gateway_attempt_order_internal(_payment_id uuid, _order_id text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE p public.payments;
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  IF COALESCE(btrim(_order_id), '') = '' THEN RETURN jsonb_build_object('ok', false, 'code', 'INVALID'); END IF;
  SELECT * INTO p FROM public.payments WHERE id = _payment_id FOR UPDATE;
  IF p.id IS NULL OR p.mode IS DISTINCT FROM 'online' THEN RETURN jsonb_build_object('ok', false, 'code', 'NOT_FOUND'); END IF;
  IF p.gateway_order_id IS NOT NULL THEN
    RETURN jsonb_build_object('ok', p.gateway_order_id = _order_id, 'code',
      CASE WHEN p.gateway_order_id = _order_id THEN 'UNCHANGED' ELSE 'ORDER_ALREADY_BOUND' END, 'order_id', p.gateway_order_id);
  END IF;
  IF p.gateway_status NOT IN ('initiated','pending') THEN RETURN jsonb_build_object('ok', false, 'code', 'ATTEMPT_CLOSED'); END IF;
  UPDATE public.payments SET gateway_order_id = _order_id, gateway_reference = COALESCE(gateway_reference, _order_id) WHERE id = p.id;
  RETURN jsonb_build_object('ok', true, 'code', 'BOUND', 'order_id', _order_id);
END $$;

-- "Capture requested": from here the outcome is unknown until the gateway says otherwise.
CREATE OR REPLACE FUNCTION public.payment_gateway_attempt_mark_pending_internal(_payment_id uuid, _simulation_state text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  UPDATE public.payments
     SET gateway_status = 'pending',
         simulation_state = CASE WHEN is_simulation THEN COALESCE(_simulation_state, simulation_state) ELSE simulation_state END
   WHERE id = _payment_id AND mode = 'online' AND gateway_status IN ('initiated','pending');
  RETURN jsonb_build_object('ok', FOUND);
END $$;

CREATE OR REPLACE FUNCTION public.payment_simulation_state_set_internal(_payment_id uuid, _state text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  UPDATE public.payments SET simulation_state = _state WHERE id = _payment_id AND is_simulation;
  RETURN jsonb_build_object('ok', FOUND);
END $$;

-- Closed only after the gateway has said, definitely, that nothing was paid.
CREATE OR REPLACE FUNCTION public.payment_attempt_cancel_internal(_payment_id uuid, _provider_state text, _actor uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE p public.payments;
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  SELECT * INTO p FROM public.payments WHERE id = _payment_id FOR UPDATE;
  IF p.id IS NULL OR p.mode IS DISTINCT FROM 'online' THEN RETURN jsonb_build_object('ok', false, 'code', 'NOT_FOUND'); END IF;
  IF p.gateway_status = 'cancelled' THEN RETURN jsonb_build_object('ok', true, 'code', 'ALREADY_CANCELLED'); END IF;
  IF p.gateway_status NOT IN ('initiated','pending') THEN
    RETURN jsonb_build_object('ok', false, 'code', 'ATTEMPT_CLOSED', 'gateway_status', p.gateway_status);
  END IF;
  UPDATE public.payments SET gateway_status = 'cancelled', status = 'cancelled' WHERE id = p.id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (COALESCE(_actor, p.user_id), 'online_payment_cancelled', 'payment', p.id::text,
          jsonb_build_object('gateway', p.gateway_label, 'gateway_state', left(COALESCE(_provider_state, ''), 120),
                             'note', 'Closed after the gateway confirmed that nothing was paid'));
  RETURN jsonb_build_object('ok', true, 'code', 'CANCELLED');
END $$;

-- ---------- 9. Confirmations: saved first, applied exactly once ----------
CREATE OR REPLACE FUNCTION public.payment_gateway_event_record_internal(
  _version_id uuid, _provider_event_id text, _kind text, _source text, _order_id text, _capture_id text,
  _amount numeric, _currency text, _fee_amount numeric, _fee_currency text, _payload_digest text, _signature_verified boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v public.payment_gateway_config_versions; e public.payment_gateway_events; v_new boolean := true;
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  IF COALESCE(btrim(_provider_event_id),'') = ''
     OR _kind NOT IN ('capture_completed','capture_pending','capture_failed','capture_reversed','capture_refunded','order_approved')
     OR _source NOT IN ('webhook','capture','reconcile','simulation','legacy') THEN
    RETURN jsonb_build_object('ok', false, 'code', 'INVALID');
  END IF;
  SELECT * INTO v FROM public.payment_gateway_config_versions WHERE id = _version_id;
  IF v.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'code', 'UNKNOWN_GATEWAY'); END IF;
  INSERT INTO public.payment_gateway_events (gateway_config_id, version_id, provider_event_id, event_type, source, order_id, capture_id,
                                             amount, currency, gateway_fee_amount, gateway_fee_currency, payload_digest, signature_verified)
  VALUES (v.config_id, v.id, _provider_event_id, _kind, _source, NULLIF(btrim(COALESCE(_order_id,'')),''), NULLIF(btrim(COALESCE(_capture_id,'')),''),
          _amount, upper(_currency), _fee_amount, upper(_fee_currency), _payload_digest, COALESCE(_signature_verified, false))
  ON CONFLICT (gateway_config_id, provider_event_id) DO NOTHING
  RETURNING * INTO e;
  IF e.id IS NULL THEN
    v_new := false;
    UPDATE public.payment_gateway_events SET delivery_count = delivery_count + 1
     WHERE gateway_config_id = v.config_id AND provider_event_id = _provider_event_id
    RETURNING * INTO e;
  END IF;
  RETURN jsonb_build_object('ok', true, 'event_id', e.id, 'new', v_new, 'processing_state', e.processing_state,
                            'delivery_count', e.delivery_count);
END $$;

CREATE OR REPLACE FUNCTION public.payment_gateway_event_apply_internal(_event_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE e public.payment_gateway_events; p public.payments; v_state text; v_outcome text; v_detail text;
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  SELECT * INTO e FROM public.payment_gateway_events WHERE id = _event_id FOR UPDATE;
  IF e.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'code', 'NOT_FOUND'); END IF;
  IF e.processing_state <> 'received' THEN
    RETURN jsonb_build_object('ok', true, 'duplicate', true, 'code', 'ALREADY_PROCESSED',
                              'processing_state', e.processing_state, 'outcome', e.outcome, 'payment_id', e.payment_id);
  END IF;

  SELECT * INTO p FROM public.payments
   WHERE gateway_config_version_id = e.version_id AND mode = 'online'
     AND ((e.order_id IS NOT NULL AND gateway_order_id = e.order_id)
          OR (e.capture_id IS NOT NULL AND gateway_capture_id = e.capture_id))
   ORDER BY created_at DESC LIMIT 1 FOR UPDATE;
  IF p.id IS NULL THEN
    UPDATE public.payment_gateway_events
       SET processing_state = 'refused', outcome = 'unmatched', detail = 'No payment attempt matches this order', applied_at = now()
     WHERE id = e.id;
    RETURN jsonb_build_object('ok', false, 'code', 'UNMATCHED', 'processing_state', 'refused');
  END IF;

  v_state := 'applied';
  IF e.event_type = 'order_approved' THEN
    v_outcome := 'information_only'; v_detail := 'An approval is not a payment';

  ELSIF e.event_type = 'capture_pending' THEN
    IF p.gateway_status IN ('initiated','pending') THEN
      UPDATE public.payments SET gateway_status = 'pending' WHERE id = p.id;
      v_outcome := 'pending_recorded';
    ELSE
      v_outcome := 'ignored_attempt_closed';
    END IF;

  ELSIF e.event_type = 'capture_failed' THEN
    IF p.gateway_status IN ('initiated','pending') THEN
      UPDATE public.payments SET gateway_status = 'failed', status = 'failed' WHERE id = p.id;
      v_outcome := 'failed_recorded';
      INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
      VALUES (p.user_id, 'online_payment_failed', 'payment', p.id::text,
              jsonb_build_object('gateway', p.gateway_label, 'event', e.provider_event_id, 'source', e.source));
    ELSE
      v_outcome := 'ignored_attempt_closed';
    END IF;

  ELSIF e.event_type IN ('capture_reversed','capture_refunded') THEN
    IF p.gateway_reversal_state IS NOT NULL THEN
      v_outcome := 'reversal_already_recorded';
    ELSE
      -- The transaction is kept. Finance decides; nothing is undone automatically.
      UPDATE public.payments
         SET gateway_reversal_state = CASE WHEN e.event_type = 'capture_refunded' THEN 'refunded' ELSE 'reversed' END,
             gateway_reversed_at = now(),
             finance_status = 'under_reconciliation',
             finance_reason = CASE WHEN e.event_type = 'capture_refunded'
                                   THEN 'The gateway reported a refund of this payment'
                                   ELSE 'The gateway reported a reversal of this payment' END
       WHERE id = p.id;
      v_outcome := 'reversal_recorded';
      INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
      VALUES (p.user_id, 'online_payment_reversal_reported', 'payment', p.id::text,
              jsonb_build_object('status', p.status, 'finance_status', p.finance_status, 'gateway_status', p.gateway_status),
              jsonb_build_object('reported', e.event_type, 'finance_status', 'under_reconciliation', 'event', e.provider_event_id,
                                 'note', 'Transaction retained; any institution already created is unaffected'));
    END IF;

  ELSE -- capture_completed
    IF p.gateway_reversal_state IS NOT NULL OR p.finance_status = 'under_reconciliation' THEN
      -- A late completion never clears a hold. Only Finance releases it.
      v_state := 'held_for_finance'; v_outcome := 'held_open_reconciliation';
      v_detail := 'Completion reported while a reversal or reconciliation hold is open';
    ELSIF p.gateway_status = 'confirmed' THEN
      v_outcome := 'duplicate_confirmation';
    ELSIF e.amount IS NULL OR p.charge_amount IS NULL OR ROUND(e.amount, 2) <> ROUND(p.charge_amount, 2)
          OR upper(COALESCE(e.currency,'')) <> upper(COALESCE(p.charge_currency,'')) THEN
      v_state := 'refused'; v_outcome := 'mismatch'; v_detail := 'Amount or currency differs from the quoted charge';
      INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
      VALUES (p.user_id, 'online_payment_confirmation_refused', 'payment', p.id::text,
              jsonb_build_object('reason', 'amount_or_currency_mismatch', 'expected_amount', p.charge_amount, 'expected_currency', p.charge_currency,
                                 'reported_amount', e.amount, 'reported_currency', e.currency, 'event', e.provider_event_id));
    ELSIF public.is_production_environment() AND (p.gateway_environment <> 'live' OR p.is_simulation OR p.is_gateway_test) THEN
      v_state := 'refused'; v_outcome := 'environment_refused'; v_detail := 'Test money cannot settle a production fee';
    ELSIF p.gateway_status NOT IN ('initiated','pending') THEN
      -- The attempt had been closed, yet the gateway says money was taken: keep it for Finance.
      UPDATE public.payments
         SET finance_status = 'under_reconciliation',
             finance_reason = 'The gateway reported a completed payment after this attempt had been closed',
             gateway_capture_id = COALESCE(gateway_capture_id, e.capture_id)
       WHERE id = p.id;
      v_state := 'held_for_finance'; v_outcome := 'completed_after_close';
      v_detail := 'Completion reported for a closed attempt';
      INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
      VALUES (p.user_id, 'online_payment_completed_after_close', 'payment', p.id::text,
              jsonb_build_object('previous_gateway_status', p.gateway_status, 'event', e.provider_event_id));
    ELSE
      BEGIN
        UPDATE public.payments
           SET status = 'completed', paid_at = COALESCE(paid_at, now()),
               gateway_status = 'confirmed', gateway_confirmed_at = now(),
               gateway_capture_id = COALESCE(gateway_capture_id, e.capture_id),
               gateway_fee_amount = e.gateway_fee_amount, gateway_fee_currency = e.gateway_fee_currency,
               simulation_state = CASE WHEN is_simulation THEN 'completed' ELSE simulation_state END,
               finance_status = 'pending'
         WHERE id = p.id;
        v_outcome := 'confirmed';
      EXCEPTION WHEN unique_violation THEN
        -- Another payment already settled this application: the money is preserved and held for Finance.
        UPDATE public.payments
           SET status = 'held_duplicate', gateway_status = 'confirmed', gateway_confirmed_at = now(),
               gateway_capture_id = COALESCE(gateway_capture_id, e.capture_id),
               gateway_fee_amount = e.gateway_fee_amount, gateway_fee_currency = e.gateway_fee_currency,
               finance_status = 'under_reconciliation',
               finance_reason = 'Confirmed by the gateway after another payment had settled this application'
         WHERE id = p.id;
        v_outcome := 'held_duplicate';
      END;
      INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
      VALUES (p.user_id, 'online_payment_confirmed', 'payment', p.id::text,
              jsonb_build_object('gateway', p.gateway_label, 'provider', p.gateway_provider, 'environment', p.gateway_environment,
                                 'fee_amount', p.amount, 'fee_currency', p.currency,
                                 'charge_amount', p.charge_amount, 'charge_currency', p.charge_currency,
                                 'event', e.provider_event_id, 'source', e.source, 'outcome', v_outcome,
                                 'simulated', p.is_simulation, 'gateway_test', p.is_gateway_test));
    END IF;

    -- Test evidence for the set-up version: the capture, and separately its signed webhook.
    IF p.is_gateway_test AND v_state = 'applied' AND v_outcome IN ('confirmed','duplicate_confirmation') THEN
      IF e.source = 'capture' THEN
        UPDATE public.payment_gateway_config_versions
           SET test_payment_id = p.id, test_capture_id = COALESCE(e.capture_id, p.gateway_capture_id), test_capture_at = COALESCE(test_capture_at, now())
         WHERE id = e.version_id AND test_capture_at IS NULL;
      ELSIF e.source = 'webhook' AND e.signature_verified THEN
        UPDATE public.payment_gateway_config_versions
           SET test_payment_id = COALESCE(test_payment_id, p.id), test_webhook_event_id = e.provider_event_id, test_webhook_at = COALESCE(test_webhook_at, now())
         WHERE id = e.version_id AND test_webhook_at IS NULL;
      END IF;
      PERFORM public.payment_gateway_version_sync_internal(e.version_id, p.user_id);
    END IF;
  END IF;

  UPDATE public.payment_gateway_events
     SET processing_state = v_state, outcome = v_outcome, detail = v_detail, payment_id = p.id, applied_at = now()
   WHERE id = e.id;
  RETURN jsonb_build_object('ok', v_state <> 'refused', 'code', upper(v_outcome), 'processing_state', v_state,
                            'outcome', v_outcome, 'payment_id', p.id);
END $$;

-- The earlier single-step confirmation is retired: every confirmation is saved, then applied once.
CREATE OR REPLACE FUNCTION public.payment_gateway_confirm_internal(
  _gateway_config_id uuid, _provider_event_id text, _payment_reference text, _gateway_reference text,
  _amount numeric, _currency text, _outcome text, _payload_digest text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_version uuid; r jsonb;
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  IF _outcome NOT IN ('confirmed','failed') THEN RETURN jsonb_build_object('ok', false, 'code', 'INVALID'); END IF;
  SELECT p.gateway_config_version_id INTO v_version FROM public.payments p
   WHERE p.gateway_config_id = _gateway_config_id AND p.mode = 'online'
     AND ((_gateway_reference IS NOT NULL AND p.gateway_order_id = _gateway_reference)
          OR (_payment_reference IS NOT NULL AND p.transaction_ref = _payment_reference))
   ORDER BY p.created_at DESC LIMIT 1;
  IF v_version IS NULL THEN RETURN jsonb_build_object('ok', false, 'code', 'UNMATCHED'); END IF;
  r := public.payment_gateway_event_record_internal(v_version, _provider_event_id,
         CASE WHEN _outcome = 'confirmed' THEN 'capture_completed' ELSE 'capture_failed' END, 'legacy',
         _gateway_reference, NULL, _amount, _currency, NULL, NULL, _payload_digest, false);
  IF NOT COALESCE((r->>'ok')::boolean, false) THEN RETURN r; END IF;
  RETURN public.payment_gateway_event_apply_internal((r->>'event_id')::uuid);
END $$;

-- ---------- 10. The older simulated "Pay Online" route follows the same QA limit ----------
DO $do$
DECLARE v_def text; v_new text;
BEGIN
  v_def := pg_get_functiondef('public.complete_or_get_application_payment(uuid, numeric)'::regprocedure);
  v_new := replace(v_def,
    E'  IF public.is_production_environment() THEN\n    RETURN jsonb_build_object(''action'',''block'',''code'',''SIMULATED_PAYMENT_UNAVAILABLE'',',
    E'  IF public.is_production_environment() OR NOT public.payment_simulation_allowed(v_uid, _application_id) THEN\n    RETURN jsonb_build_object(''action'',''block'',''code'',''SIMULATED_PAYMENT_UNAVAILABLE'',');
  IF v_new = v_def THEN RAISE EXCEPTION 'complete_or_get_application_payment: environment check not found'; END IF;
  EXECUTE v_new;
END $do$;

-- ---------- 11. Read model: attempt binding, quote and simulation availability ----------
DO $do$
DECLARE v_def text; v_new text;
BEGIN
  v_def := pg_get_functiondef('public.payment_state(uuid)'::regprocedure);
  v_new := replace(v_def,
    E'      ''created_at'', p.created_at) END);',
    E'      ''created_at'', p.created_at,\n'
    || E'      ''gateway_provider'', p.gateway_provider, ''gateway_order_id'', p.gateway_order_id, ''gateway_capture_id'', p.gateway_capture_id,\n'
    || E'      ''charge_amount'', p.charge_amount, ''charge_currency'', p.charge_currency, ''charge_fx_rate'', p.charge_fx_rate,\n'
    || E'      ''gateway_fee_amount'', p.gateway_fee_amount, ''gateway_fee_currency'', p.gateway_fee_currency,\n'
    || E'      ''is_simulation'', p.is_simulation, ''is_gateway_test'', p.is_gateway_test, ''simulation_state'', p.simulation_state,\n'
    || E'      ''reversal_state'', p.gateway_reversal_state, ''reversed_at'', p.gateway_reversed_at,\n'
    || E'      ''is_own'', p.user_id = v_uid) END);');
  IF v_new = v_def THEN RAISE EXCEPTION 'payment_state: attempt block not found'; END IF;
  v_def := v_new;
  v_new := replace(v_def,
    E'    ''new_attempt_blocked'', v_block,',
    E'    ''new_attempt_blocked'', COALESCE(v_block, CASE WHEN EXISTS (SELECT 1 FROM public.payments px WHERE px.application_id = _application_id AND px.finance_status = ''under_reconciliation'') THEN ''UNDER_RECONCILIATION'' END),\n'
    || E'    ''simulation_available'', public.payment_simulation_allowed(v_uid, _application_id),\n'
    || E'    ''online_quote'', public.payment_charge_quote(v_out, (SELECT fa.currency FROM public.fee_assessments fa WHERE fa.application_id = _application_id AND fa.status <> ''VOID'' ORDER BY fa.assessed_at DESC LIMIT 1)),');
  IF v_new = v_def THEN RAISE EXCEPTION 'payment_state: block marker not found'; END IF;
  v_def := v_new;
  v_new := replace(v_def,
    E'''online'', jsonb_build_object(''available'', COALESCE((v_av->>''available'')::boolean, false), ''reason'', v_av->>''reason''),',
    E'''online'', jsonb_build_object(''available'', COALESCE((v_av->>''available'')::boolean, false), ''reason'', v_av->>''reason'', ''provider'', v_av->>''provider''),');
  IF v_new = v_def THEN RAISE EXCEPTION 'payment_state: online marker not found'; END IF;
  EXECUTE v_new;
END $do$;

-- ---------- 12. Privileges ----------
REVOKE ALL ON FUNCTION public.payment_application_is_qa(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_simulation_allowed(uuid, uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_charge_quote(numeric, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_gateway_version_readiness(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_gateway_version_sync_internal(uuid, uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_gateway_version_set_internal(uuid, uuid, text, text, jsonb) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_gateway_version_check_internal(uuid, uuid, text, boolean, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_attempt_view_internal(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_attempt_open_internal(uuid, uuid, text, uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_gateway_attempt_order_internal(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_gateway_attempt_mark_pending_internal(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_simulation_state_set_internal(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_attempt_cancel_internal(uuid, text, uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_gateway_event_record_internal(uuid, text, text, text, text, text, numeric, text, numeric, text, text, boolean) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_gateway_event_apply_internal(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.tg_payment_gateway_version_immutable() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.tg_payments_gateway_binding_guard() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.tg_payment_receipts_no_test_money() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.payment_application_is_qa(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_simulation_allowed(uuid, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_charge_quote(numeric, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_version_readiness(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_version_sync_internal(uuid, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_version_set_internal(uuid, uuid, text, text, jsonb) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_version_check_internal(uuid, uuid, text, boolean, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_attempt_view_internal(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_attempt_open_internal(uuid, uuid, text, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_attempt_order_internal(uuid, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_attempt_mark_pending_internal(uuid, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_simulation_state_set_internal(uuid, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_attempt_cancel_internal(uuid, text, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_event_record_internal(uuid, text, text, text, text, text, numeric, text, numeric, text, text, boolean) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_event_apply_internal(uuid) TO service_role;

REVOKE ALL ON FUNCTION public.payment_gateway_setup_status() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.payment_attempt_start_simulated(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.payment_gateway_test_start(uuid, uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.payment_attempt_binding(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.payment_gateway_setup_status() TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.payment_attempt_start_simulated(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_test_start(uuid, uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.payment_attempt_binding(uuid) TO authenticated, service_role;
