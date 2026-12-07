-- =====================================================================
-- Payment workflow core. Additive: no existing payments / receipts / applications rows are changed.
-- Rollback notes are in .lovable/reviews/payments/rollback-0087.sql
-- =====================================================================

-- ---------- 1. Finance verification permission (granted to no role) ----------
INSERT INTO public.sec_permissions (module_id, key, label, description, sort_order, is_sensitive, is_enforced, is_system, is_active)
SELECT m.id, 'verify_payment', 'Verify payments',
       'Confirm that a payment was received, or mark it as not received, for records of the officer''s own regulators. Not granted to any role automatically.',
       40, true, true, true, true
  FROM public.sec_modules m WHERE m.key = 'fee_management'
ON CONFLICT (module_id, key) DO UPDATE SET
  label = EXCLUDED.label, description = EXCLUDED.description,
  is_sensitive = true, is_enforced = true, is_active = true, updated_at = now();

-- ---------- 2. Gateway configuration ----------
CREATE TABLE public.payment_gateway_configs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  provider_code text NOT NULL CHECK (provider_code ~ '^[a-z0-9_]{2,40}$'),
  label text NOT NULL CHECK (length(btrim(label)) BETWEEN 2 AND 120),
  environment text NOT NULL CHECK (environment IN ('sandbox','live')),
  settings jsonb NOT NULL DEFAULT '{}'::jsonb,
  supported_currencies text[] NOT NULL DEFAULT '{}'::text[],
  is_active boolean NOT NULL DEFAULT false,
  has_credentials boolean NOT NULL DEFAULT false,
  credentials_updated_at timestamptz,
  tested_at timestamptz,
  tested_by uuid,
  test_outcome text,
  created_by uuid,
  updated_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider_code, environment, label)
);
CREATE UNIQUE INDEX payment_gateway_one_active ON public.payment_gateway_configs ((true)) WHERE is_active;
GRANT SELECT ON public.payment_gateway_configs TO authenticated;
GRANT ALL ON public.payment_gateway_configs TO service_role;
ALTER TABLE public.payment_gateway_configs ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Settings readers may see gateway set-ups" ON public.payment_gateway_configs
  FOR SELECT TO authenticated USING (public.has_permission(auth.uid(), 'settings', 'view'));

CREATE TABLE public.payment_gateway_credentials (
  config_id uuid PRIMARY KEY REFERENCES public.payment_gateway_configs(id) ON DELETE CASCADE,
  secret_values jsonb NOT NULL,
  updated_by uuid,
  updated_at timestamptz NOT NULL DEFAULT now()
);
REVOKE ALL ON public.payment_gateway_credentials FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.payment_gateway_credentials TO service_role;
ALTER TABLE public.payment_gateway_credentials ENABLE ROW LEVEL SECURITY;
CREATE POLICY "No client access to gateway credentials" ON public.payment_gateway_credentials
  FOR ALL TO authenticated, anon USING (false) WITH CHECK (false);

-- ---------- 3. Payment attempt columns ----------
ALTER TABLE public.payments
  ADD COLUMN mode text CHECK (mode IN ('online','offline')),
  ADD COLUMN subject_type text CHECK (subject_type IN ('application','enforcement_penalty')),
  ADD COLUMN subject_id uuid,
  ADD COLUMN gateway_config_id uuid REFERENCES public.payment_gateway_configs(id),
  ADD COLUMN gateway_provider text,
  ADD COLUMN gateway_environment text,
  ADD COLUMN gateway_label text,
  ADD COLUMN gateway_status text CHECK (gateway_status IN ('initiated','pending','confirmed','failed','expired')),
  ADD COLUMN gateway_reference text,
  ADD COLUMN gateway_confirmed_at timestamptz,
  ADD COLUMN finance_status text CHECK (finance_status IN ('pending','verified','not_received','under_reconciliation')),
  ADD COLUMN finance_decided_by uuid,
  ADD COLUMN finance_decided_at timestamptz,
  ADD COLUMN finance_reason text,
  ADD COLUMN declared_at timestamptz;
CREATE UNIQUE INDEX payments_gateway_reference_uq ON public.payments (gateway_config_id, gateway_reference) WHERE gateway_reference IS NOT NULL;
CREATE INDEX payments_gateway_config_idx ON public.payments (gateway_config_id) WHERE gateway_config_id IS NOT NULL;
CREATE INDEX payments_finance_status_idx ON public.payments (finance_status) WHERE finance_status IS NOT NULL;
CREATE INDEX payments_subject_idx ON public.payments (subject_type, subject_id) WHERE subject_id IS NOT NULL;

CREATE TABLE public.payment_gateway_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  gateway_config_id uuid NOT NULL REFERENCES public.payment_gateway_configs(id),
  provider_event_id text NOT NULL,
  payment_id uuid REFERENCES public.payments(id),
  event_type text NOT NULL,
  amount numeric,
  currency text,
  payload_digest text,
  outcome text NOT NULL DEFAULT 'received',
  detail text,
  received_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (gateway_config_id, provider_event_id)
);
CREATE INDEX payment_gateway_events_payment_idx ON public.payment_gateway_events (payment_id);
GRANT SELECT ON public.payment_gateway_events TO authenticated;
GRANT ALL ON public.payment_gateway_events TO service_role;
ALTER TABLE public.payment_gateway_events ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Finance staff may read gateway confirmations" ON public.payment_gateway_events
  FOR SELECT TO authenticated
  USING (public.is_internal_staff_user(auth.uid()) AND public.has_permission(auth.uid(), 'fee_management', 'view'));

-- ---------- 4. Guards ----------
-- The cutover instant: payments recorded before it keep their previous standing.
CREATE OR REPLACE FUNCTION public.payment_finance_cutover() RETURNS timestamptz
LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $$ SELECT timestamptz '2026-12-07 14:30:00+00' $$;

CREATE OR REPLACE FUNCTION public.tg_payments_workflow_guard() RETURNS trigger
LANGUAGE plpgsql SET search_path TO 'public' AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF OLD.gateway_status = 'confirmed' THEN
      RAISE EXCEPTION 'GATEWAY_CONFIRMED_PAYMENT_PRESERVED' USING ERRCODE = '23514',
        DETAIL = 'A payment confirmed by the gateway is never deleted.';
    END IF;
    RETURN OLD;
  END IF;

  -- Workflow fields are written only by the server commands, never by a browser session.
  IF current_user IN ('authenticated','anon') THEN
    IF TG_OP = 'INSERT' THEN
      IF NEW.mode IS NOT NULL OR NEW.subject_type IS NOT NULL OR NEW.subject_id IS NOT NULL
         OR NEW.gateway_config_id IS NOT NULL OR NEW.gateway_provider IS NOT NULL OR NEW.gateway_environment IS NOT NULL
         OR NEW.gateway_label IS NOT NULL OR NEW.gateway_status IS NOT NULL OR NEW.gateway_reference IS NOT NULL
         OR NEW.gateway_confirmed_at IS NOT NULL OR NEW.finance_status IS NOT NULL OR NEW.finance_decided_by IS NOT NULL
         OR NEW.finance_decided_at IS NOT NULL OR NEW.finance_reason IS NOT NULL OR NEW.declared_at IS NOT NULL THEN
        RAISE EXCEPTION 'PAYMENT_WORKFLOW_FIELDS_ARE_SERVER_ONLY' USING ERRCODE = '42501';
      END IF;
    ELSIF (NEW.mode, NEW.subject_type, NEW.subject_id, NEW.gateway_config_id, NEW.gateway_provider, NEW.gateway_environment,
           NEW.gateway_label, NEW.gateway_status, NEW.gateway_reference, NEW.gateway_confirmed_at, NEW.finance_status,
           NEW.finance_decided_by, NEW.finance_decided_at, NEW.finance_reason, NEW.declared_at)
          IS DISTINCT FROM
          (OLD.mode, OLD.subject_type, OLD.subject_id, OLD.gateway_config_id, OLD.gateway_provider, OLD.gateway_environment,
           OLD.gateway_label, OLD.gateway_status, OLD.gateway_reference, OLD.gateway_confirmed_at, OLD.finance_status,
           OLD.finance_decided_by, OLD.finance_decided_at, OLD.finance_reason, OLD.declared_at) THEN
      RAISE EXCEPTION 'PAYMENT_WORKFLOW_FIELDS_ARE_SERVER_ONLY' USING ERRCODE = '42501';
    ELSIF OLD.mode IS NOT NULL AND (NEW.status, NEW.amount, NEW.currency, NEW.verification_status)
          IS DISTINCT FROM (OLD.status, OLD.amount, OLD.currency, OLD.verification_status) THEN
      RAISE EXCEPTION 'PAYMENT_WORKFLOW_FIELDS_ARE_SERVER_ONLY' USING ERRCODE = '42501';
    END IF;
  END IF;

  -- A gateway-confirmed transaction keeps its gateway facts for everyone.
  IF TG_OP = 'UPDATE' AND OLD.gateway_status = 'confirmed' THEN
    IF (NEW.gateway_config_id, NEW.gateway_provider, NEW.gateway_environment, NEW.gateway_label, NEW.gateway_status,
        NEW.gateway_reference, NEW.gateway_confirmed_at, NEW.amount, NEW.currency, NEW.application_id, NEW.user_id)
       IS DISTINCT FROM
       (OLD.gateway_config_id, OLD.gateway_provider, OLD.gateway_environment, OLD.gateway_label, OLD.gateway_status,
        OLD.gateway_reference, OLD.gateway_confirmed_at, OLD.amount, OLD.currency, OLD.application_id, OLD.user_id) THEN
      RAISE EXCEPTION 'GATEWAY_CONFIRMED_PAYMENT_PRESERVED' USING ERRCODE = '23514',
        DETAIL = 'The gateway record of a confirmed payment cannot be changed.';
    END IF;
  END IF;
  -- An attempt keeps the gateway it was started on.
  IF TG_OP = 'UPDATE' AND OLD.gateway_config_id IS NOT NULL
     AND NEW.gateway_config_id IS DISTINCT FROM OLD.gateway_config_id THEN
    RAISE EXCEPTION 'PAYMENT_GATEWAY_IS_FIXED_PER_ATTEMPT' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER payments_workflow_guard BEFORE INSERT OR UPDATE OR DELETE ON public.payments
  FOR EACH ROW EXECUTE FUNCTION public.tg_payments_workflow_guard();

CREATE OR REPLACE FUNCTION public.tg_payment_attachments_workflow() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_declared timestamptz;
BEGIN
  IF TG_OP = 'DELETE' THEN
    SELECT declared_at INTO v_declared FROM public.payments WHERE id = OLD.payment_id;
    IF v_declared IS NOT NULL AND session_user NOT IN ('postgres','supabase_admin')
       AND COALESCE(auth.role(), '') <> 'service_role' THEN
      RAISE EXCEPTION 'PAYMENT_PROOF_IS_PRESERVED' USING ERRCODE = '23514',
        DETAIL = 'Proof of payment cannot be removed once the declaration has been accepted.';
    END IF;
    RETURN OLD;
  END IF;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (COALESCE(auth.uid(), NEW.uploaded_by), 'payment_proof_uploaded', 'payment', NEW.payment_id::text,
          jsonb_build_object('attachment_id', NEW.id, 'file_name', NEW.file_name,
                             'file_size', NEW.file_size, 'mime_type', NEW.mime_type));
  RETURN NEW;
END $$;
CREATE TRIGGER payment_attachments_workflow_del BEFORE DELETE ON public.payment_attachments
  FOR EACH ROW EXECUTE FUNCTION public.tg_payment_attachments_workflow();
CREATE TRIGGER payment_attachments_workflow_ins AFTER INSERT ON public.payment_attachments
  FOR EACH ROW EXECUTE FUNCTION public.tg_payment_attachments_workflow();

-- ---------- 5. Gateway commands ----------
CREATE OR REPLACE FUNCTION public.payment_gateway_save(
  _id uuid, _provider_code text, _label text, _environment text, _settings jsonb, _currencies text[])
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_uid uuid := auth.uid(); v_row public.payment_gateway_configs; v_old public.payment_gateway_configs;
        v_ccy text[]; v_settings jsonb := COALESCE(_settings, '{}'::jsonb); k text;
BEGIN
  IF v_uid IS NULL OR NOT public.is_super_admin(v_uid) THEN
    RETURN jsonb_build_object('ok', false, 'code', 'FORBIDDEN', 'message', 'Only a Super Administrator can change payment gateways.');
  END IF;
  IF jsonb_typeof(v_settings) <> 'object' THEN
    RETURN jsonb_build_object('ok', false, 'code', 'INVALID', 'message', 'Settings must be a list of named values.');
  END IF;
  FOR k IN SELECT jsonb_object_keys(v_settings) LOOP
    IF k ~* '(secret|password|token|private|api_?key|signature)' THEN
      RETURN jsonb_build_object('ok', false, 'code', 'SECRET_IN_SETTINGS',
        'message', 'Keys and secrets are stored separately and cannot be saved as ordinary settings.');
    END IF;
  END LOOP;
  SELECT COALESCE(array_agg(DISTINCT upper(btrim(c))), '{}'::text[]) INTO v_ccy
    FROM unnest(COALESCE(_currencies, '{}'::text[])) c WHERE btrim(c) <> '';
  IF EXISTS (SELECT 1 FROM unnest(v_ccy) c WHERE c !~ '^[A-Z]{3}$') THEN
    RETURN jsonb_build_object('ok', false, 'code', 'INVALID', 'message', 'Currencies must be three-letter codes.');
  END IF;

  IF _id IS NULL THEN
    IF COALESCE(_environment,'') NOT IN ('sandbox','live') OR COALESCE(lower(btrim(_provider_code)),'') !~ '^[a-z0-9_]{2,40}$'
       OR length(btrim(COALESCE(_label,''))) < 2 THEN
      RETURN jsonb_build_object('ok', false, 'code', 'INVALID', 'message', 'Provider, name and environment are required.');
    END IF;
    BEGIN
      INSERT INTO public.payment_gateway_configs (provider_code, label, environment, settings, supported_currencies, created_by, updated_by)
      VALUES (lower(btrim(_provider_code)), btrim(_label), _environment, v_settings, v_ccy, v_uid, v_uid)
      RETURNING * INTO v_row;
    EXCEPTION WHEN unique_violation THEN
      RETURN jsonb_build_object('ok', false, 'code', 'DUPLICATE', 'message', 'A gateway with this provider, environment and name already exists.');
    END;
    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
    VALUES (v_uid, 'payment_gateway_created', 'payment_gateway', v_row.id::text,
            jsonb_build_object('provider', v_row.provider_code, 'label', v_row.label, 'environment', v_row.environment,
                               'currencies', v_row.supported_currencies, 'setting_names', (SELECT COALESCE(jsonb_agg(x),'[]'::jsonb) FROM jsonb_object_keys(v_settings) x)));
    RETURN jsonb_build_object('ok', true, 'id', v_row.id, 'created', true);
  END IF;

  SELECT * INTO v_old FROM public.payment_gateway_configs WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'code', 'NOT_FOUND', 'message', 'Gateway not found.'); END IF;
  IF lower(btrim(COALESCE(_provider_code, v_old.provider_code))) <> v_old.provider_code
     OR COALESCE(_environment, v_old.environment) <> v_old.environment THEN
    RETURN jsonb_build_object('ok', false, 'code', 'IMMUTABLE',
      'message', 'The provider and environment of a saved gateway cannot be changed. Add a new gateway instead.');
  END IF;
  BEGIN
    UPDATE public.payment_gateway_configs
       SET label = COALESCE(NULLIF(btrim(_label),''), label),
           settings = v_settings, supported_currencies = v_ccy,
           tested_at = CASE WHEN settings IS DISTINCT FROM v_settings THEN NULL ELSE tested_at END,
           tested_by = CASE WHEN settings IS DISTINCT FROM v_settings THEN NULL ELSE tested_by END,
           test_outcome = CASE WHEN settings IS DISTINCT FROM v_settings THEN NULL ELSE test_outcome END,
           updated_by = v_uid, updated_at = now()
     WHERE id = _id RETURNING * INTO v_row;
  EXCEPTION WHEN unique_violation THEN
    RETURN jsonb_build_object('ok', false, 'code', 'DUPLICATE', 'message', 'A gateway with this provider, environment and name already exists.');
  END;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid, 'payment_gateway_updated', 'payment_gateway', v_row.id::text,
          jsonb_build_object('label', v_old.label, 'currencies', v_old.supported_currencies, 'tested', v_old.tested_at IS NOT NULL),
          jsonb_build_object('label', v_row.label, 'currencies', v_row.supported_currencies, 'tested', v_row.tested_at IS NOT NULL,
                             'setting_names', (SELECT COALESCE(jsonb_agg(x),'[]'::jsonb) FROM jsonb_object_keys(v_settings) x)));
  RETURN jsonb_build_object('ok', true, 'id', v_row.id, 'created', false, 'retest_required', v_row.tested_at IS NULL);
END $$;

CREATE OR REPLACE FUNCTION public.payment_gateway_set_active(_id uuid, _active boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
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
END $$;

CREATE OR REPLACE FUNCTION public.payment_gateway_credentials_set_internal(_config_id uuid, _secret_values jsonb, _actor uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  IF _actor IS NULL OR NOT public.is_super_admin(_actor) THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  IF _secret_values IS NULL OR jsonb_typeof(_secret_values) <> 'object' OR _secret_values = '{}'::jsonb THEN
    RETURN jsonb_build_object('ok', false, 'code', 'INVALID', 'message', 'At least one key is required.');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.payment_gateway_configs WHERE id = _config_id) THEN
    RETURN jsonb_build_object('ok', false, 'code', 'NOT_FOUND', 'message', 'Gateway not found.');
  END IF;
  INSERT INTO public.payment_gateway_credentials (config_id, secret_values, updated_by, updated_at)
  VALUES (_config_id, _secret_values, _actor, now())
  ON CONFLICT (config_id) DO UPDATE SET secret_values = EXCLUDED.secret_values, updated_by = EXCLUDED.updated_by, updated_at = now();
  UPDATE public.payment_gateway_configs
     SET has_credentials = true, credentials_updated_at = now(), tested_at = NULL, tested_by = NULL, test_outcome = NULL,
         updated_by = _actor, updated_at = now()
   WHERE id = _config_id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (_actor, 'payment_gateway_credentials_replaced', 'payment_gateway', _config_id::text,
          jsonb_build_object('key_names', (SELECT jsonb_agg(x) FROM jsonb_object_keys(_secret_values) x), 'values', 'not recorded'));
  RETURN jsonb_build_object('ok', true, 'retest_required', true);
END $$;

CREATE OR REPLACE FUNCTION public.payment_gateway_mark_tested_internal(_config_id uuid, _actor uuid, _passed boolean, _detail text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  UPDATE public.payment_gateway_configs
     SET tested_at = CASE WHEN _passed THEN now() ELSE NULL END,
         tested_by = CASE WHEN _passed THEN _actor ELSE NULL END,
         test_outcome = CASE WHEN _passed THEN 'passed' ELSE left('failed: ' || COALESCE(_detail,''), 300) END,
         updated_at = now()
   WHERE id = _config_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'code', 'NOT_FOUND'); END IF;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (_actor, 'payment_gateway_tested', 'payment_gateway', _config_id::text,
          jsonb_build_object('passed', COALESCE(_passed,false), 'detail', left(COALESCE(_detail,''), 300)));
  RETURN jsonb_build_object('ok', true, 'passed', COALESCE(_passed,false));
END $$;

-- Online is available only for a switched-on gateway with stored keys that passed its test,
-- in the matching environment (live in production, sandbox elsewhere).
CREATE OR REPLACE FUNCTION public.payment_gateway_availability()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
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
END $$;

-- ---------- 6. The three separate decisions ----------
CREATE OR REPLACE FUNCTION public.payment_application_outstanding(_application_id uuid)
RETURNS numeric LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT public.fee_assessment_outstanding(fa.id)
    FROM public.fee_assessments fa
   WHERE fa.application_id = _application_id AND fa.status <> 'VOID'
   ORDER BY fa.assessed_at DESC LIMIT 1
$$;

-- (1) May the application be submitted? Settled money, or an accepted offline declaration with proof.
CREATE OR REPLACE FUNCTION public.payment_submission_eligible(_application_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT public.application_has_settled_payment(_application_id)
      OR EXISTS (
        SELECT 1 FROM public.payments p
         WHERE p.application_id = _application_id
           AND p.mode = 'offline' AND p.status = 'pending_verification'
           AND p.finance_status = 'pending' AND p.declared_at IS NOT NULL
           AND EXISTS (SELECT 1 FROM public.payment_attachments a WHERE a.payment_id = p.id)
           AND p.amount >= COALESCE(public.payment_application_outstanding(_application_id), p.amount))
$$;

-- (3) Has Finance verified the full payable amount? The only payment input to institution creation.
CREATE OR REPLACE FUNCTION public.payment_finance_verified_in_full(_application_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.payments p
     WHERE p.application_id = _application_id
       AND lower(p.status) IN ('success','completed','paid','verified')
       AND public.payment_satisfies_requirement(p.payment_method, p.created_at)
       AND (
            -- recorded before the Finance step existed: previous standing kept
            (p.finance_status IS NULL AND p.created_at < public.payment_finance_cutover())
         OR p.amount = 0
         OR (p.finance_status = 'verified'
             AND COALESCE(public.payment_application_outstanding(_application_id), 0) <= 0)
       ))
$$;

-- ---------- 7. Offline declaration: details, then proof, then acceptance ----------
CREATE OR REPLACE FUNCTION public.submit_offline_payment(_application_id uuid, _amount numeric, _offline_method text, _payment_date date, _reference text, _bank_name text DEFAULT NULL::text, _remarks text DEFAULT NULL::text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app record; v_existing record; v_pay record; v_state jsonb;
  v_out numeric; v_currency text; v_norm text;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'code','UNAUTHORIZED','message','You must be signed in.');
  END IF;
  IF _offline_method IS NULL OR _offline_method NOT IN ('bank_transfer','wire_transfer','cheque','cash','demand_draft','manager_cheque') THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID','message','Select a valid offline payment method.');
  END IF;
  IF _offline_method <> 'cash' AND (_reference IS NULL OR length(TRIM(_reference)) < 3) THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID','message','Enter the cheque number or transaction reference (min 3 characters).');
  END IF;
  IF _offline_method <> 'cash' AND length(TRIM(COALESCE(_bank_name,''))) < 2 THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID','message','Enter the bank name.');
  END IF;
  IF _payment_date IS NULL OR _payment_date > (now()::date) OR _payment_date < (now()::date - interval '2 years') THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID','message','Enter a valid payment date.');
  END IF;

  SELECT id, applicant_id, status INTO v_app FROM public.applications WHERE id = _application_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'code','NOT_FOUND','message','Application not found.');
  END IF;
  IF NOT public.fee_can_view_application_finance(v_uid, _application_id) THEN
    RETURN jsonb_build_object('ok', false, 'code','FORBIDDEN','message','You do not have access to this application.');
  END IF;
  IF lower(COALESCE(v_app.status,'')) IN ('approved','rejected','cancelled','withdrawn') THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE',
      'message','This application is closed and cannot accept a new payment.');
  END IF;

  -- One mode per attempt, and never a second charge while a payment is held or being reconciled.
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
   WHERE application_id = _application_id AND mode = 'online' AND gateway_status IN ('initiated','pending')
   ORDER BY created_at DESC LIMIT 1;
  IF v_existing.id IS NOT NULL THEN
    RETURN jsonb_build_object('ok', false, 'code','ONLINE_IN_PROGRESS','payment_id', v_existing.id,
      'message','An online payment is in progress for this application. Wait for it to finish before paying another way.');
  END IF;
  SELECT id INTO v_existing FROM public.payments
   WHERE application_id = _application_id AND payment_channel = 'offline' AND status = 'pending_verification'
   ORDER BY created_at DESC LIMIT 1;
  IF v_existing.id IS NOT NULL THEN
    RETURN jsonb_build_object('ok', false, 'code','ALREADY_EXISTS','payment_id', v_existing.id,
      'message','An offline payment for this application is already awaiting verification.');
  END IF;
  SELECT id, status, verification_status INTO v_existing FROM public.payments
   WHERE application_id = _application_id AND mode = 'offline' AND status = 'awaiting_proof'
   ORDER BY created_at DESC LIMIT 1;
  IF v_existing.id IS NOT NULL THEN
    RETURN jsonb_build_object('ok', true, 'resumed', true, 'payment_id', v_existing.id, 'status', v_existing.status,
      'proof_required', true, 'message','Your payment details are saved. Attach proof of payment to complete the declaration.');
  END IF;

  v_state := public.fee_assessment_ensure(_application_id, 'Offline payment declaration');
  v_out := ROUND(COALESCE((v_state->>'outstanding')::numeric, 0), 2);
  v_currency := COALESCE(v_state->>'currency',public.monetary_base_currency());
  IF v_out <= 0 THEN
    RETURN jsonb_build_object('ok', false, 'code','NO_OUTSTANDING_BALANCE',
      'message','No outstanding assessed amount exists for this application.');
  END IF;
  -- The amount is the server's: a declared figure is only accepted when it equals the amount payable.
  IF _amount IS NOT NULL AND ROUND(_amount,2) <> v_out THEN
    RETURN jsonb_build_object('ok', false, 'code','AMOUNT_MISMATCH',
      'outstanding', v_out, 'currency', v_currency,
      'message','The payment must be for the full amount payable.');
  END IF;

  INSERT INTO public.payments (
    user_id, application_id, amount, currency, status, payment_method, payment_channel,
    offline_method, payment_date, bank_name, transaction_ref, verification_status, verification_remarks,
    mode, subject_type, subject_id
  ) VALUES (
    v_uid, _application_id, v_out, v_currency, 'awaiting_proof', 'offline', 'offline',
    _offline_method, _payment_date, NULLIF(TRIM(COALESCE(_bank_name,'')),''),
    NULLIF(TRIM(COALESCE(_reference,'')),''), NULL, NULLIF(TRIM(COALESCE(_remarks,'')),''),
    'offline', 'application', _application_id
  ) RETURNING id, status, verification_status INTO v_pay;

  v_norm := lower(regexp_replace(COALESCE(_reference,''), '[^a-zA-Z0-9]', '', 'g'));
  IF v_norm <> '' THEN
    BEGIN
      INSERT INTO public.fee_payment_references(reference_norm, raw_reference, source, payment_id, created_by)
      VALUES (v_norm, btrim(_reference), 'OFFLINE', v_pay.id, v_uid);
    EXCEPTION WHEN unique_violation THEN
      RAISE EXCEPTION 'DUPLICATE_PAYMENT_REFERENCE' USING ERRCODE = '23505',
        DETAIL = 'This payment reference has already been recorded.';
    END;
  END IF;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (v_uid, 'offline_payment_details_saved', 'payment', v_pay.id,
          jsonb_build_object('application_id', _application_id, 'amount', v_out,
                             'currency', v_currency, 'offline_method', _offline_method,
                             'payment_date', _payment_date, 'status','awaiting_proof'));

  RETURN jsonb_build_object('ok', true, 'payment_id', v_pay.id, 'status', v_pay.status,
    'proof_required', true, 'outstanding_before', v_out, 'currency', v_currency);
END $function$;

CREATE OR REPLACE FUNCTION public.offline_payment_declare(_payment_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_uid uuid := auth.uid(); p public.payments; v_proofs int; v_out numeric;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('ok', false, 'code','UNAUTHORIZED','message','You must be signed in.'); END IF;
  SELECT * INTO p FROM public.payments WHERE id = _payment_id FOR UPDATE;
  IF NOT FOUND OR NOT (p.user_id = v_uid OR public.external_can_access_payment(v_uid, _payment_id, 'can_submit')) THEN
    RETURN jsonb_build_object('ok', false, 'code','FORBIDDEN','message','You do not have access to this payment.');
  END IF;
  IF p.mode IS DISTINCT FROM 'offline' THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID','message','Only an offline payment can be declared.');
  END IF;
  SELECT count(*) INTO v_proofs FROM public.payment_attachments WHERE payment_id = _payment_id;
  IF p.status = 'pending_verification' THEN
    RETURN jsonb_build_object('ok', true, 'idempotent', true, 'payment_id', p.id, 'status', p.status,
                              'finance_status', p.finance_status, 'proof_count', v_proofs);
  END IF;
  IF p.status <> 'awaiting_proof' THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE','message','This payment can no longer be declared.');
  END IF;
  IF v_proofs = 0 THEN
    RETURN jsonb_build_object('ok', false, 'code','PROOF_REQUIRED',
      'message','Attach proof of payment before submitting the declaration.');
  END IF;
  IF p.application_id IS NOT NULL THEN
    v_out := ROUND(COALESCE(public.payment_application_outstanding(p.application_id), p.amount), 2);
    IF v_out <> ROUND(p.amount, 2) THEN
      RETURN jsonb_build_object('ok', false, 'code','AMOUNT_CHANGED', 'outstanding', v_out,
        'message','The amount payable has changed since these details were saved. Withdraw this declaration and start again.');
    END IF;
  END IF;
  UPDATE public.payments
     SET status = 'pending_verification', verification_status = 'pending', finance_status = 'pending', declared_at = now()
   WHERE id = _payment_id RETURNING * INTO p;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (v_uid, 'offline_payment_declared', 'payment', p.id::text,
          jsonb_build_object('application_id', p.application_id, 'amount', p.amount, 'currency', p.currency,
                             'offline_method', p.offline_method, 'proof_count', v_proofs,
                             'status', p.status, 'finance_status', p.finance_status));
  RETURN jsonb_build_object('ok', true, 'payment_id', p.id, 'status', p.status,
                            'finance_status', p.finance_status, 'proof_count', v_proofs);
END $$;

CREATE OR REPLACE FUNCTION public.offline_payment_withdraw(_payment_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_uid uuid := auth.uid(); p public.payments;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('ok', false, 'code','UNAUTHORIZED','message','You must be signed in.'); END IF;
  SELECT * INTO p FROM public.payments WHERE id = _payment_id FOR UPDATE;
  IF NOT FOUND OR NOT (p.user_id = v_uid OR public.external_can_access_payment(v_uid, _payment_id, 'can_submit')) THEN
    RETURN jsonb_build_object('ok', false, 'code','FORBIDDEN','message','You do not have access to this payment.');
  END IF;
  IF p.status = 'cancelled' THEN RETURN jsonb_build_object('ok', true, 'idempotent', true, 'payment_id', p.id); END IF;
  IF p.mode IS DISTINCT FROM 'offline' OR p.status <> 'awaiting_proof' THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE',
      'message','Only payment details that have not yet been submitted can be withdrawn.');
  END IF;
  UPDATE public.payments SET status = 'cancelled' WHERE id = _payment_id;
  DELETE FROM public.fee_payment_references WHERE payment_id = _payment_id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (v_uid, 'offline_payment_withdrawn', 'payment', p.id::text, jsonb_build_object('application_id', p.application_id));
  RETURN jsonb_build_object('ok', true, 'payment_id', p.id, 'status', 'cancelled');
END $$;

-- ---------- 8. Online attempt (provider-neutral) ----------
CREATE OR REPLACE FUNCTION public.payment_attempt_start_online(_application_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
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
END $$;

CREATE OR REPLACE FUNCTION public.payment_gateway_attempt_reference_internal(_payment_id uuid, _gateway_reference text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  UPDATE public.payments SET gateway_reference = _gateway_reference, gateway_status = 'pending'
   WHERE id = _payment_id AND mode = 'online' AND gateway_status = 'initiated';
  RETURN jsonb_build_object('ok', FOUND);
END $$;

-- A provider confirmation is accepted once, and only when reference, amount and currency match the attempt.
CREATE OR REPLACE FUNCTION public.payment_gateway_confirm_internal(
  _gateway_config_id uuid, _provider_event_id text, _payment_reference text, _gateway_reference text,
  _amount numeric, _currency text, _outcome text, _payload_digest text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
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
END $$;

-- ---------- 9. Finance decision ----------
CREATE OR REPLACE FUNCTION public.payment_finance_decide(_payment_id uuid, _decision text, _reason text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE
  v_uid uuid := auth.uid();
  p public.payments; v_prev public.payments;
  v_app record; v_reg uuid; v_settled boolean; v_cur text; v_reason text := NULLIF(btrim(COALESCE(_reason,'')),'');
  v_proofs int; v_invoice jsonb; v_prov jsonb; v_ref text; v_route text; v_payload jsonb; v_receipt text;
  v_can boolean;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'code','UNAUTHORIZED','message','You must be signed in.');
  END IF;
  IF _decision IS NULL OR _decision NOT IN ('verify','not_received','flag_discrepancy') THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID','message','Choose Verify Payment or Mark as Not Received.');
  END IF;

  SELECT * INTO p FROM public.payments WHERE id = _payment_id FOR UPDATE;
  IF p.id IS NOT NULL AND p.application_id IS NOT NULL THEN
    SELECT a.id, a.status, a.regulator_id, a.application_number, a.applicant_id, a.request_kind
      INTO v_app FROM public.applications a WHERE a.id = p.application_id;
    v_reg := v_app.regulator_id;
  ELSIF p.id IS NOT NULL AND p.subject_type = 'enforcement_penalty' THEN
    SELECT ea.penalty_regulator_id INTO v_reg FROM public.enforcement_actions ea WHERE ea.id = p.subject_id;
  END IF;

  -- Regulator-scoped Finance authority; unknown and out-of-scope payments are refused identically.
  v_can := public.is_super_admin(v_uid)
        OR (public.has_permission(v_uid, 'fee_management', 'verify_payment')
            AND v_reg IS NOT NULL
            AND public.sec_actor_covers_regulators(v_uid, ARRAY[v_reg]));
  IF p.id IS NULL OR NOT v_can THEN
    RETURN jsonb_build_object('ok', false, 'code','FORBIDDEN','message','You are not authorised to verify this payment.');
  END IF;
  IF p.user_id = v_uid THEN
    RETURN jsonb_build_object('ok', false, 'code','SELF_VERIFICATION','message','A payment cannot be verified by the person who made it.');
  END IF;

  v_settled := lower(COALESCE(p.status,'')) IN ('success','completed','paid','verified','held_duplicate');
  v_cur := COALESCE(p.finance_status,
                    CASE WHEN v_settled OR p.status = 'pending_verification' THEN 'pending' END);
  v_ref := COALESCE(NULLIF(p.receipt_number,''), p.transaction_ref, v_app.application_number);
  v_route := CASE WHEN p.application_id IS NULL THEN '/payments/' || p.id ELSE '/applications/' || p.application_id END;

  -- Repeats return the stored outcome: no second receipt, notice or institution.
  IF p.finance_status = 'verified' AND _decision = 'verify' THEN
    IF v_app.id IS NOT NULL AND v_app.status = 'approved' AND COALESCE(v_app.request_kind,'INITIAL') <> 'POST_LICENSE'
       AND NOT EXISTS (SELECT 1 FROM public.licenses l WHERE l.application_id = v_app.id) THEN
      BEGIN
        v_prov := public.provision_application_entity(v_app.id);
        IF COALESCE((v_prov->>'success')::boolean, false) THEN PERFORM public.licensing_provisioning_enqueue(v_app.id); END IF;
      EXCEPTION WHEN OTHERS THEN
        v_prov := jsonb_build_object('success', false, 'code', 'PROVISION_FAILED', 'detail', SQLERRM);
      END;
    END IF;
    RETURN jsonb_build_object('ok', true, 'idempotent', true, 'payment_id', p.id, 'finance_status', p.finance_status,
      'status', p.status, 'decided_at', p.finance_decided_at, 'provision', v_prov);
  END IF;
  IF p.finance_status = 'not_received' AND _decision = 'not_received' THEN
    RETURN jsonb_build_object('ok', true, 'idempotent', true, 'payment_id', p.id, 'finance_status', p.finance_status,
      'status', p.status, 'decided_at', p.finance_decided_at);
  END IF;
  IF p.finance_status = 'under_reconciliation' AND _decision = 'flag_discrepancy' THEN
    RETURN jsonb_build_object('ok', true, 'idempotent', true, 'payment_id', p.id, 'finance_status', p.finance_status,
      'status', p.status, 'decided_at', p.finance_decided_at);
  END IF;
  IF p.finance_status IN ('verified','not_received') THEN
    RETURN jsonb_build_object('ok', false, 'code','ALREADY_DECIDED', 'finance_status', p.finance_status,
      'message','Finance has already decided this payment.');
  END IF;
  IF v_cur IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE',
      'message','This payment is not ready for Finance review.');
  END IF;

  v_prev := p;

  IF _decision = 'verify' THEN
    IF p.status = 'pending_verification' THEN
      SELECT count(*) INTO v_proofs FROM public.payment_attachments WHERE payment_id = p.id;
      IF v_proofs = 0 THEN
        RETURN jsonb_build_object('ok', false, 'code','PROOF_REQUIRED',
          'message','Proof of payment must be attached before this payment can be verified.');
      END IF;
      BEGIN
        UPDATE public.payments
           SET finance_status = 'verified', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason,
               status = 'completed', verification_status = 'approved', paid_at = COALESCE(paid_at, now()),
               verified_by = v_uid, verified_at = now()
         WHERE id = p.id RETURNING * INTO p;
      EXCEPTION WHEN unique_violation THEN
        RETURN jsonb_build_object('ok', false, 'code','ALREADY_SETTLED',
          'message','Another payment has already settled this application. This declaration cannot also be verified.');
      END;
    ELSIF p.status = 'held_duplicate' THEN
      RETURN jsonb_build_object('ok', false, 'code','HELD_DUPLICATE',
        'message','This payment was received after another payment had settled the application. It is held for reconciliation and cannot be verified against this fee.');
    ELSIF v_settled THEN
      IF NOT public.payment_satisfies_requirement(p.payment_method, p.created_at) THEN
        RETURN jsonb_build_object('ok', false, 'code','SIMULATED_NOT_ACCEPTED',
          'message','A simulated payment cannot be verified as money received.');
      END IF;
      UPDATE public.payments
         SET finance_status = 'verified', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason,
             verified_by = COALESCE(verified_by, v_uid), verified_at = COALESCE(verified_at, now())
       WHERE id = p.id RETURNING * INTO p;
    ELSE
      RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE','message','This payment is not ready for Finance review.');
    END IF;

    BEGIN
      v_invoice := public.issue_payment_invoice(p.id, NULL, 0);
    EXCEPTION WHEN OTHERS THEN
      v_invoice := jsonb_build_object('ok', false, 'code', 'NO_RECEIPT');
    END;
    SELECT receipt_number INTO v_receipt FROM public.payment_receipts WHERE payment_id = p.id AND voided_at IS NULL ORDER BY created_at LIMIT 1;

  ELSIF _decision = 'not_received' THEN
    IF v_reason IS NULL OR length(v_reason) < 10 THEN
      RETURN jsonb_build_object('ok', false, 'code','REASON_REQUIRED','message','Give a reason of at least 10 characters.');
    END IF;
    IF p.status <> 'pending_verification' THEN
      RETURN jsonb_build_object('ok', false, 'code','CONFIRMED_PAYMENT_PRESERVED',
        'message','A payment that has been confirmed as received cannot be marked as not received. Hold it for reconciliation instead.');
    END IF;
    UPDATE public.payments
       SET finance_status = 'not_received', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason,
           status = 'not_received', verification_status = 'rejected', verified_by = v_uid, verified_at = now()
     WHERE id = p.id RETURNING * INTO p;
    -- The fee stays outstanding; the reference is released so the payer can declare again.
    DELETE FROM public.fee_payment_references WHERE payment_id = p.id;

  ELSE -- flag_discrepancy
    IF v_reason IS NULL OR length(v_reason) < 10 THEN
      RETURN jsonb_build_object('ok', false, 'code','REASON_REQUIRED','message','Give a reason of at least 10 characters.');
    END IF;
    IF NOT v_settled THEN
      RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE',
        'message','Only a payment already confirmed as received can be held for reconciliation.');
    END IF;
    UPDATE public.payments
       SET finance_status = 'under_reconciliation', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason
     WHERE id = p.id RETURNING * INTO p;
  END IF;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid,
          CASE _decision WHEN 'verify' THEN 'payment_finance_verified'
                         WHEN 'not_received' THEN 'payment_finance_not_received'
                         ELSE 'payment_finance_reconciliation_hold' END,
          'payment', p.id::text,
          jsonb_build_object('status', v_prev.status, 'finance_status', v_prev.finance_status, 'gateway_status', v_prev.gateway_status),
          jsonb_build_object('status', p.status, 'finance_status', p.finance_status, 'gateway_status', p.gateway_status,
                             'reason', v_reason, 'application_id', p.application_id, 'regulator_id', v_reg,
                             'amount', p.amount, 'currency', p.currency, 'receipt_number', v_receipt));

  IF _decision IN ('verify','not_received') THEN
    v_payload := jsonb_build_object(
      'application_number', COALESCE(v_app.application_number, ''), 'application_id', p.application_id,
      'amount', p.amount, 'currency', p.currency,
      'payment_reference', COALESCE(p.transaction_ref, ''), 'receipt_number', COALESCE(v_receipt, ''),
      'payment_method', COALESCE(NULLIF(replace(COALESCE(p.offline_method, p.payment_method, ''), '_', ' '), ''), 'payment'),
      'reason', COALESCE(v_reason, ''), 'payer_user_id', p.user_id, 'applicant_id', COALESCE(v_app.applicant_id, p.user_id));
    PERFORM public.notif_enqueue(
      CASE _decision WHEN 'verify' THEN 'payment.finance_verified' ELSE 'payment.finance_not_received' END,
      'payment', p.id, v_ref, v_route, v_payload, 'finance_decision');
  END IF;

  -- Institution creation: approval AND full Finance verification, in either order, exactly once.
  IF _decision = 'verify' AND v_app.id IS NOT NULL AND v_app.status = 'approved'
     AND COALESCE(v_app.request_kind,'INITIAL') <> 'POST_LICENSE' THEN
    BEGIN
      v_prov := public.provision_application_entity(v_app.id);
      IF COALESCE((v_prov->>'success')::boolean, false) THEN
        PERFORM public.licensing_provisioning_enqueue(v_app.id);
        IF NOT COALESCE((v_prov->>'idempotent')::boolean, false) THEN
          INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
          VALUES (v_uid, 'entity_created_after_payment_verification', 'application', v_app.id::text,
                  jsonb_build_object('license_id', v_prov->>'license_id', 'license_number', v_prov->>'license_number',
                                     'licensee_id', v_prov->>'licensee_id', 'payment_id', p.id));
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      v_prov := jsonb_build_object('success', false, 'code', 'PROVISION_FAILED', 'detail', SQLERRM);
      INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
      VALUES (v_uid, 'entity_creation_failed_after_payment_verification', 'application', v_app.id::text,
              jsonb_build_object('detail', SQLERRM, 'payment_id', p.id, 'retry', 'Verify Payment may be repeated safely'));
    END;
  END IF;

  RETURN jsonb_build_object('ok', true, 'payment_id', p.id, 'status', p.status, 'finance_status', p.finance_status,
    'verification_status', p.verification_status, 'decided_at', p.finance_decided_at,
    'invoice', v_invoice, 'provision', v_prov,
    'application_status', v_app.status);
END $$;

-- Older verification entry points now go through the same Finance decision.
CREATE OR REPLACE FUNCTION public.verify_offline_payment(_payment_id uuid, _approve boolean, _remarks text DEFAULT NULL::text, _fee_breakdown jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $function$
BEGIN
  PERFORM _fee_breakdown;
  RETURN public.payment_finance_decide(_payment_id, CASE WHEN COALESCE(_approve,false) THEN 'verify' ELSE 'not_received' END, _remarks);
END $function$;

CREATE OR REPLACE FUNCTION public.application_payment_verify(_payment_id uuid, _application_id uuid, _note text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $function$
DECLARE _target uuid; _res jsonb; _after jsonb;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501';
  END IF;
  IF _payment_id IS NOT NULL THEN
    _target := _payment_id;
  ELSIF _application_id IS NOT NULL THEN
    SELECT id INTO _target FROM public.payments WHERE application_id=_application_id
     ORDER BY (COALESCE(finance_status,'pending') = 'pending' AND status IN ('pending_verification','completed','success','paid')) DESC, created_at DESC LIMIT 1;
  END IF;
  _res := public.payment_finance_decide(_target, 'verify', _note);
  IF NOT COALESCE((_res->>'ok')::boolean, false) THEN
    RAISE EXCEPTION '%', COALESCE(_res->>'message','Payment could not be verified')
      USING ERRCODE = CASE WHEN _res->>'code' IN ('FORBIDDEN','UNAUTHORIZED','SELF_VERIFICATION') THEN '42501' ELSE 'P0001' END;
  END IF;
  SELECT to_jsonb(pp) INTO _after FROM public.payments pp WHERE pp.id = _target;
  RETURN _after || jsonb_build_object('finance_result', _res);
END; $function$;

-- "Payment received" is not repeated when the same change is Finance's verification.
CREATE OR REPLACE FUNCTION public.trg_notify_payment()
 RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $function$
DECLARE v_event text; v_ref text; v_rcpt text;
BEGIN
  IF TG_OP = 'INSERT' AND lower(coalesce(NEW.status, '')) IN ('pending', 'unpaid', 'due') THEN
    v_event := 'payment.required';
  ELSIF TG_OP = 'UPDATE' AND NEW.status IS DISTINCT FROM OLD.status
        AND lower(NEW.status) IN ('paid', 'completed', 'success', 'verified')
        AND NEW.finance_status IS DISTINCT FROM 'verified' THEN
    v_event := 'payment.received';
  END IF;
  IF v_event IS NULL THEN RETURN NEW; END IF;
  SELECT application_number INTO v_ref FROM public.applications WHERE id = NEW.application_id;
  SELECT receipt_number INTO v_rcpt FROM public.payment_receipts
   WHERE payment_id = NEW.id AND voided_at IS NULL ORDER BY created_at LIMIT 1;
  v_rcpt := coalesce(NULLIF(NEW.receipt_number, ''), v_rcpt, '');
  PERFORM public.notif_enqueue(
    v_event, 'payment', NEW.id, coalesce(NULLIF(v_rcpt, ''), NEW.transaction_ref, v_ref),
    CASE WHEN NEW.application_id IS NULL THEN '/payments' ELSE '/applications/' || NEW.application_id END,
    jsonb_build_object(
      'application_number', coalesce(v_ref, ''), 'amount', NEW.amount,
      'currency', coalesce(NEW.currency, public.monetary_base_currency()), 'status', NEW.status,
      'receipt_number', v_rcpt,
      'payment_reference', coalesce(NEW.transaction_ref, ''),
      'transaction_ref', coalesce(NEW.transaction_ref, ''),
      'payer_user_id', NEW.user_id
    ),
    v_event
  );
  RETURN NEW;
END;
$function$;

-- ---------- 10. One read model for payer and staff screens ----------
CREATE OR REPLACE FUNCTION public.payment_state(_application_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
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
END $$;

-- "Approved - Awaiting Payment Verification" for lists.
CREATE OR REPLACE FUNCTION public.applications_payment_verification_flags(_application_ids uuid[])
RETURNS TABLE (application_id uuid, awaiting_payment_verification boolean, finance_status text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT a.id,
         (a.status = 'approved' AND COALESCE(a.request_kind,'INITIAL') <> 'POST_LICENSE'
          AND NOT public.payment_finance_verified_in_full(a.id)
          AND NOT EXISTS (SELECT 1 FROM public.licenses l WHERE l.application_id = a.id)),
         (SELECT pp.finance_status FROM public.payments pp
           WHERE pp.application_id = a.id AND pp.status <> 'cancelled' AND pp.finance_status IS NOT NULL
           ORDER BY pp.created_at DESC LIMIT 1)
    FROM public.applications a
   WHERE a.id = ANY (COALESCE(_application_ids, '{}'::uuid[]))
     AND auth.uid() IS NOT NULL
     AND public.fee_can_view_application_finance(auth.uid(), a.id)
$$;

-- ---------- 11. Existing routines: point at the new decisions ----------
DO $do$
DECLARE v_def text; v_new text;
BEGIN
  -- (a) institution creation: Finance verification of the full amount
  v_def := pg_get_functiondef('public.provision_application_entity(uuid)'::regprocedure);
  v_new := regexp_replace(v_def,
    'SELECT EXISTS \(\s*SELECT 1 FROM public\.payments\s+WHERE application_id = _application_id\s+AND status IN \(''success'',''completed'',''paid'',''verified''\)\s+AND public\.payment_satisfies_requirement\(payment_method, created_at\)\s*\) INTO v_paid;',
    'v_paid := public.payment_finance_verified_in_full(_application_id);');
  IF v_new = v_def THEN RAISE EXCEPTION 'provision_application_entity: payment check not found'; END IF;
  EXECUTE v_new;

  -- (b) submission: eligibility, not settlement
  v_def := pg_get_functiondef('public.submit_application(uuid, text)'::regprocedure);
  v_new := regexp_replace(v_def,
    'SELECT count\(\*\) INTO v_payment_count\s+FROM public\.payments\s+WHERE application_id = _application_id\s+AND status IN \(''completed'',''success'',''paid''\);',
    'v_payment_count := CASE WHEN public.payment_submission_eligible(_application_id) THEN 1 ELSE 0 END;');
  IF v_new = v_def THEN RAISE EXCEPTION 'submit_application: payment check not found'; END IF;
  EXECUTE v_new;

  -- (c) receipts: the Finance verifier may issue the receipt of a payment they verified
  v_def := pg_get_functiondef('public.payment_receipt_issue(uuid)'::regprocedure);
  v_new := replace(v_def,
    'OR public.has_permission(v_uid, ''fee_management'', ''edit'')',
    'OR public.has_permission(v_uid, ''fee_management'', ''edit'')
          OR public.has_permission(v_uid, ''fee_management'', ''verify_payment'')');
  IF v_new = v_def THEN RAISE EXCEPTION 'payment_receipt_issue: authority check not found'; END IF;
  EXECUTE v_new;
END $do$;

-- ---------- 12. Notices ----------
INSERT INTO public.notification_event_configs
  (event_key, description, title_template, message_template, email_subject_template, email_body_template,
   channels, recipient_rules, notification_type, category, severity, module, action_required)
VALUES
  ('payment.finance_verified', 'Finance verified a payment',
   'Payment verified | {{application_number}}',
   'Your payment of {{currency}} {{amount}} for application {{application_number}} has been verified by the Authority{{#receipt_number}} (receipt {{receipt_number}}){{/receipt_number}}.',
   'Payment verified | {{application_number}}',
   E'We confirm that your payment of {{currency}} {{amount}} for application {{application_number}} (reference {{payment_reference}}) has been verified by the Authority{{#receipt_number}} and recorded under receipt number {{receipt_number}}{{/receipt_number}}.\n\nAction required\nNo action is required from you.\n\nWhat happens next\nYour application continues through assessment. You will be notified of the decision and of any further requirements.\n\nRegards,\n{{app_name}}',
   ARRAY['in_app','email'], '[{"type":"applicant"},{"type":"entity_primary_users"}]'::jsonb,
   'success', 'info', 'medium', 'payment', false),
  ('payment.finance_not_received', 'Finance marked a payment as not received',
   'Payment not received | {{application_number}}',
   'The Authority could not confirm receipt of your payment of {{currency}} {{amount}} for application {{application_number}}. Reason: {{reason}}. The fee remains payable.',
   'Payment not received | {{application_number}}',
   E'The Authority has reviewed the payment you declared for application {{application_number}} ({{currency}} {{amount}}, reference {{payment_reference}}) and could not confirm that it was received.\n\nReason\n{{reason}}\n\nAction required\nThe fee remains payable. Please sign in, open the application and make the payment again, attaching proof of payment.\n\nRegards,\n{{app_name}}',
   ARRAY['in_app','email'], '[{"type":"applicant"},{"type":"entity_primary_users"}]'::jsonb,
   'warning', 'action_required', 'high', 'payment', true)
ON CONFLICT DO NOTHING;

-- ---------- 13. Who may call what ----------
REVOKE ALL ON FUNCTION public.payment_gateway_save(uuid, text, text, text, jsonb, text[]) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.payment_gateway_set_active(uuid, boolean) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.payment_gateway_availability() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.offline_payment_declare(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.offline_payment_withdraw(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.payment_attempt_start_online(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.payment_finance_decide(uuid, text, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.payment_state(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.applications_payment_verification_flags(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.payment_gateway_save(uuid, text, text, text, jsonb, text[]) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_set_active(uuid, boolean) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_availability() TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.offline_payment_declare(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.offline_payment_withdraw(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.payment_attempt_start_online(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.payment_finance_decide(uuid, text, text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.payment_state(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.applications_payment_verification_flags(uuid[]) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.payment_gateway_credentials_set_internal(uuid, jsonb, uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_gateway_mark_tested_internal(uuid, uuid, boolean, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_gateway_attempt_reference_internal(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_gateway_confirm_internal(uuid, text, text, text, numeric, text, text, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_submission_eligible(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_finance_verified_in_full(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.payment_application_outstanding(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.tg_payments_workflow_guard() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.tg_payment_attachments_workflow() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.payment_gateway_credentials_set_internal(uuid, jsonb, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_mark_tested_internal(uuid, uuid, boolean, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_attempt_reference_internal(uuid, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_gateway_confirm_internal(uuid, text, text, text, numeric, text, text, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_submission_eligible(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_finance_verified_in_full(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.payment_application_outstanding(uuid) TO service_role;