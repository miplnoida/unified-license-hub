WITH revoked AS (
  DELETE FROM public.sec_user_roles
  WHERE id = 'c4a27ea3-8bf9-4c13-9b3f-cfdca5e1f6a2'
    AND user_id = 'cbce55aa-4310-4dc9-a4e1-dcf1bc71b5e9'
    AND role_id = 'aad3fd80-c6be-47ec-a816-144eebc5fff0'
  RETURNING *
)
INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value, metadata, user_role)
SELECT NULL, 'qa.access.revoked', 'sec_user_roles', revoked.id::text,
  jsonb_build_object('user_id', revoked.user_id, 'role_id', revoked.role_id, 'status', revoked.status),
  NULL,
  jsonb_build_object('source', 'standing QA access approval', 'reason', 'Apex Return Workflow creation and publication finished'),
  NULL
FROM revoked;
