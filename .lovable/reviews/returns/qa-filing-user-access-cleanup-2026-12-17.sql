WITH revoked AS (
  UPDATE public.entity_user_memberships
  SET status = 'REVOKED',
      effective_to = now(),
      revoked_at = now(),
      revocation_reason = 'Temporary QA Start Return browser verification completed; temporary access removed.',
      updated_at = now()
  WHERE id = 'da6f9b42-71c3-4e58-9a20-bfd1fb863594'::uuid
    AND user_id = '63f05552-b081-41a8-bac5-0dc3666e4fc9'::uuid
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
  jsonb_build_object('source', 'standing QA access cleanup', 'change_record', '.lovable/reviews/returns/qa-filing-user-access-cleanup-2026-12-17.sql'),
  NULL
FROM revoked;
