WITH granted AS (
  UPDATE public.entity_user_memberships
  SET status = 'APPROVED',
      effective_from = now(),
      effective_to = NULL,
      revoked_at = NULL,
      revocation_reason = NULL,
      approved_at = now(),
      updated_at = now(),
      authority_evidence_reference = 'Temporary certification Secondary User review-submission scroll browser verification on 2026-12-17; revoke immediately after the check.'
  WHERE id = 'c547e4af-92db-4dbb-9608-e5f632db670d'::uuid
    AND user_id = 'f7f97c1d-e172-461c-87e0-b6d5ebb61195'::uuid
    AND status = 'REVOKED'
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
  'qa.access.granted',
  'entity_user_membership',
  granted.id::text,
  jsonb_build_object('status', 'REVOKED'),
  jsonb_build_object('status', 'APPROVED', 'temporary', true),
  jsonb_build_object('source', 'standing QA access approval', 'change_record', '.lovable/reviews/returns/cert-secondary-review-scroll-regrant-2026-12-17.sql'),
  NULL
FROM granted;
