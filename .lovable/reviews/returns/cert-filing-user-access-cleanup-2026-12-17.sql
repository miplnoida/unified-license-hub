WITH revoked AS (
  UPDATE public.entity_user_memberships
  SET status = 'REVOKED',
      effective_to = now(),
      revoked_at = now(),
      revocation_reason = 'Temporary certification Start Return browser verification completed; temporary access removed.',
      updated_at = now()
  WHERE id = 'bf67aa20-d51c-4e8b-92f4-9dbfb5e3a718'::uuid
    AND user_id = '79267820-04f3-4ae3-a18e-bdf1d97653e0'::uuid
    AND status = 'APPROVED'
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
  'qa.access.revoked',
  'entity_user_membership',
  revoked.id::text,
  jsonb_build_object('status', 'APPROVED'),
  jsonb_build_object('status', 'REVOKED', 'reason', revoked.revocation_reason),
  jsonb_build_object('source', 'standing QA access cleanup', 'change_record', '.lovable/reviews/returns/cert-filing-user-access-cleanup-2026-12-17.sql'),
  NULL
FROM revoked;
