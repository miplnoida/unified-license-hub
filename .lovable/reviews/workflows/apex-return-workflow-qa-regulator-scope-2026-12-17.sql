WITH changed AS (
  UPDATE public.profiles
  SET regulator_id = '074dbd46-12dd-43da-9076-8a335d88b9cf'
  WHERE id = 'cbce55aa-4310-4dc9-a4e1-dcf1bc71b5e9'
    AND regulator_id IS NULL
  RETURNING id, regulator_id
)
INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value, metadata, user_role)
SELECT NULL, 'qa.access.regulator_scope_granted', 'profiles', changed.id::text,
  jsonb_build_object('regulator_id', NULL),
  jsonb_build_object('regulator_id', changed.regulator_id, 'temporary', true),
  jsonb_build_object('source', 'standing QA access approval', 'purpose', 'Allow the synthetic administrator to create the owner-approved Apex Return Workflow; restore NULL immediately afterwards'),
  NULL
FROM changed;
