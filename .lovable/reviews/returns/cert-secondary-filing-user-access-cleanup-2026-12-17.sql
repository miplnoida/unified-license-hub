WITH revoked AS (
  UPDATE public.entity_user_memberships
  SET status = 'REVOKED',
      effective_to = now(),
      revoked_at = now(),
      revocation_reason = 'Temporary certification Secondary User Start Return browser verification completed; temporary access removed.',
      updated_at = now()
  WHERE id = 'ae78c44d-9f62-4f31-b5c8-2f4c76d10b93'::uuid
    AND user_id = 'f7f97c1d-e172-461c-87e0-b6d5ebb61195'::uuid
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
  jsonb_build_object('source', 'standing QA access cleanup', 'change_record', '.lovable/reviews/returns/cert-secondary-filing-user-access-cleanup-2026-12-17.sql'),
  NULL
FROM revoked;
