CREATE OR REPLACE FUNCTION public.monetary_config_regulator_setup(
  _regulator_id uuid, _base_currency text, _reporting_currency text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_def public.monetary_configs;
  v_id uuid;
  v_base text := upper(btrim(COALESCE(_base_currency, '')));
  v_rep text := upper(btrim(COALESCE(_reporting_currency, '')));
  v_codes text[];
BEGIN
  IF v_uid IS NULL OR NOT (public.is_super_admin(v_uid) OR public.has_permission(v_uid, 'settings', 'edit')) THEN
    RAISE EXCEPTION 'FX_FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  IF _regulator_id IS NULL OR NOT EXISTS (SELECT 1 FROM public.regulators r WHERE r.id = _regulator_id) THEN
    RAISE EXCEPTION 'REGULATOR_NOT_FOUND: choose a regulator' USING ERRCODE = '22023';
  END IF;
  IF NOT public.is_super_admin(v_uid)
     AND NOT public.regulatory_scope_allows(v_uid, 'settings', 'edit', _regulator_id,
                                            NULL::uuid, NULL::uuid, NULL::uuid, NULL::uuid) THEN
    RAISE EXCEPTION 'REGULATOR_OUT_OF_SCOPE: this regulator is outside your scope' USING ERRCODE = '42501';
  END IF;
  IF EXISTS (SELECT 1 FROM public.monetary_configs c WHERE c.regulator_id = _regulator_id AND c.is_active) THEN
    RAISE EXCEPTION 'MONETARY_CONFIG_EXISTS: this regulator already has a currency setup; change it instead'
      USING ERRCODE = '23505';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.currencies c WHERE c.code = v_base AND c.is_active) THEN
    RAISE EXCEPTION 'CURRENCY_INVALID: choose an active base currency' USING ERRCODE = '22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.currencies c WHERE c.code = v_rep AND c.is_active) THEN
    RAISE EXCEPTION 'CURRENCY_INVALID: choose an active reporting currency' USING ERRCODE = '22023';
  END IF;

  -- Policies start from the platform default; only the currencies are chosen here.
  SELECT * INTO v_def FROM public.monetary_configs WHERE regulator_id IS NULL AND is_active LIMIT 1;
  v_codes := ARRAY(SELECT DISTINCT x FROM unnest(ARRAY[v_base, v_rep]) x ORDER BY x);

  INSERT INTO public.monetary_configs(
    regulator_id, base_currency, reporting_currency,
    supported_transaction_currencies, accepted_payment_currencies, settlement_currencies,
    cross_currency_settlement_allowed, fx_resolution_policy, fx_source_policy, rounding_policy,
    decimal_precision, payment_fx_date_policy, refund_fx_date_policy, cross_currency_refund_allowed,
    backdating_requires_authority, returns_fx_date_policy, entity_currency_override_approval_mode,
    fx_platform_shared_rates_allowed, enforcement_penalty_currency_policy, notes, created_by, updated_by)
  VALUES (
    _regulator_id, v_base, v_rep, v_codes, v_codes, ARRAY[v_base],
    COALESCE(v_def.cross_currency_settlement_allowed, false),
    COALESCE(v_def.fx_resolution_policy, 'LAST_APPROVED_EFFECTIVE_RATE'),
    COALESCE(v_def.fx_source_policy, 'REGULATOR_MAINTAINED'),
    COALESCE(v_def.rounding_policy, 'HALF_UP'),
    COALESCE(v_def.decimal_precision, 2),
    COALESCE(v_def.payment_fx_date_policy, 'PAYMENT_DATE'),
    COALESCE(v_def.refund_fx_date_policy, 'ORIGINAL_PAYMENT_DATE'),
    COALESCE(v_def.cross_currency_refund_allowed, false),
    COALESCE(v_def.backdating_requires_authority, true),
    COALESCE(v_def.returns_fx_date_policy, 'PERIOD_END'),
    COALESCE(v_def.entity_currency_override_approval_mode, 'DIRECT_AUTHORIZED'),
    COALESCE(v_def.fx_platform_shared_rates_allowed, true),
    COALESCE(v_def.enforcement_penalty_currency_policy, 'REGULATOR_BASE'),
    NULLIF(btrim(COALESCE(_reason, '')), ''), v_uid, v_uid)
  RETURNING id INTO v_id;

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid, 'monetary.config.created', 'monetary_config', v_id, NULL,
          jsonb_build_object('regulator_id', _regulator_id, 'base_currency', v_base,
                             'reporting_currency', v_rep, 'reason', btrim(COALESCE(_reason, ''))));
  RETURN jsonb_build_object('ok', true, 'monetary_config_id', v_id);
END $function$;
REVOKE EXECUTE ON FUNCTION public.monetary_config_regulator_setup(uuid, text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.monetary_config_regulator_setup(uuid, text, text, text) TO authenticated, service_role;
