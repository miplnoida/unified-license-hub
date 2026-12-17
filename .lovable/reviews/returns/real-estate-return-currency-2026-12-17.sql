WITH inserted AS (
  INSERT INTO public.monetary_configs (
    id,
    regulator_id,
    base_currency,
    reporting_currency,
    supported_transaction_currencies,
    accepted_payment_currencies,
    settlement_currencies,
    cross_currency_settlement_allowed,
    cross_currency_refund_allowed,
    fx_resolution_policy,
    fx_source_policy,
    rounding_policy,
    decimal_precision,
    payment_fx_date_policy,
    refund_fx_date_policy,
    backdating_requires_authority,
    is_active,
    notes
  )
  SELECT
    'c8df2b70-6a54-4e91-9f3d-21d8f5b0a6c2'::uuid,
    '074dbd46-12dd-43da-9076-8a335d88b9cf'::uuid,
    'XCD',
    'XCD',
    ARRAY['XCD']::text[],
    ARRAY['XCD']::text[],
    ARRAY['XCD']::text[],
    false,
    false,
    'LAST_APPROVED_EFFECTIVE_RATE',
    'REGULATOR_MAINTAINED',
    'HALF_UP',
    2,
    'PAYMENT_DATE',
    'ORIGINAL_PAYMENT_DATE',
    true,
    true,
    'Configured for Apex regulated filing and payments; XCD matches the Real Estate application fee currency.'
  WHERE NOT EXISTS (
    SELECT 1
    FROM public.monetary_configs
    WHERE regulator_id = '074dbd46-12dd-43da-9076-8a335d88b9cf'::uuid
      AND is_active
  )
  RETURNING *
)
INSERT INTO public.audit_logs (
  user_id,
  action,
  entity_type,
  entity_id,
  old_value,
  new_value,
  metadata,
  user_role
)
SELECT
  NULL,
  'monetary.config.provisioned',
  'monetary_config',
  inserted.id::text,
  NULL,
  jsonb_build_object(
    'regulator_id', inserted.regulator_id,
    'base_currency', inserted.base_currency,
    'reporting_currency', inserted.reporting_currency,
    'supported_transaction_currencies', inserted.supported_transaction_currencies,
    'accepted_payment_currencies', inserted.accepted_payment_currencies,
    'settlement_currencies', inserted.settlement_currencies,
    'reason', 'Enable Real Estate Developer Quarterly Return filing with the established XCD fee currency'
  ),
  jsonb_build_object('source', 'requested return-journey repair', 'change_record', '.lovable/reviews/returns/real-estate-return-currency-2026-12-17.sql'),
  NULL
FROM inserted;
