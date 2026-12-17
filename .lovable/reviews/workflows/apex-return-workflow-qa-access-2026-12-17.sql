WITH granted AS (
  INSERT INTO public.sec_user_roles (id, user_id, role_id, status, assigned_by)
  VALUES (
    'c4a27ea3-8bf9-4c13-9b3f-cfdca5e1f6a2',
    'cbce55aa-4310-4dc9-a4e1-dcf1bc71b5e9',
    'aad3fd80-c6be-47ec-a816-144eebc5fff0',
    'active',
    '4248640c-3397-4cf6-a274-fa09bad4ba64'
  )
  RETURNING *
)
INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value, metadata, user_role)
SELECT NULL, 'qa.access.granted', 'sec_user_roles', granted.id::text, NULL,
  jsonb_build_object('user_id', granted.user_id, 'role_id', granted.role_id, 'status', granted.status, 'temporary', true),
  jsonb_build_object('source', 'standing QA access approval', 'purpose', 'Create and publish the owner-approved Apex Return Workflow; revoke immediately afterwards'),
  NULL
FROM granted;
