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
    'da6f9b42-71c3-4e58-9a20-bfd1fb863594'::uuid,
    '63f05552-b081-41a8-bac5-0dc3666e4fc9'::uuid,
    'e83deb62-2345-448b-96cb-a9f6c306e6c7'::uuid,
    '7e477191-a770-4d1d-83ec-3e7aed4f16e7'::uuid,
    'APPROVED',
    now(),
    now(),
    '63f05552-b081-41a8-bac5-0dc3666e4fc9'::uuid,
    now(),
    now(),
    'Temporary synthetic QA Filing User membership for the requested Start Return browser verification on 2026-12-17; revoke immediately after the check.'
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
  jsonb_build_object('source', 'standing QA access approval', 'change_record', '.lovable/reviews/returns/qa-filing-user-access-2026-12-17.sql'),
  NULL
FROM granted;
