WITH granted AS (
  INSERT INTO public.entity_user_memberships (
    id,
    user_id,
    entity_id,
    membership_role_id,
    status,
    effective_from,
    requested_at,
    requested_by,
    verified_at,
    approved_at,
    authority_evidence_reference
  )
  VALUES (
    'c547e4af-92db-4dbb-9608-e5f632db670d'::uuid,
    'f7f97c1d-e172-461c-87e0-b6d5ebb61195'::uuid,
    'e83deb62-2345-448b-96cb-a9f6c306e6c7'::uuid,
    '7e477191-a770-4d1d-83ec-3e7aed4f16e7'::uuid,
    'APPROVED',
    now(),
    now(),
    'f7f97c1d-e172-461c-87e0-b6d5ebb61195'::uuid,
    now(),
    now(),
    'Temporary certification Secondary User Filing User membership for read-only submitted-return browser verification on 2026-12-17; revoke immediately after the check.'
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
  'qa.access.granted',
  'entity_user_membership',
  granted.id::text,
  NULL,
  jsonb_build_object(
    'user_id', granted.user_id,
    'entity_id', granted.entity_id,
    'membership_role_id', granted.membership_role_id,
    'status', granted.status,
    'temporary', true
  ),
  jsonb_build_object('source', 'standing QA access approval', 'change_record', '.lovable/reviews/returns/cert-secondary-submitted-view-access-2026-12-17.sql'),
  NULL
FROM granted;
