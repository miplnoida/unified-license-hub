WITH retired AS (
  UPDATE public.monetary_configs
  SET is_active = false,
      updated_at = now(),
      notes = COALESCE(notes || ' ', '') || 'Retired by the recorded rollback on ' || to_char(now(), 'YYYY-MM-DD') || '.'
  WHERE id = 'c8df2b70-6a54-4e91-9f3d-21d8f5b0a6c2'::uuid
    AND regulator_id = '074dbd46-12dd-43da-9076-8a335d88b9cf'::uuid
    AND is_active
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
  'monetary.config.retired',
  'monetary_config',
  retired.id::text,
  jsonb_build_object('is_active', true),
  jsonb_build_object('is_active', false, 'reason', 'Rollback of the Apex XCD monetary configuration'),
  jsonb_build_object('source', 'recorded rollback', 'change_record', '.lovable/reviews/returns/rollback-real-estate-return-currency-2026-12-17.sql'),
  NULL
FROM retired;
