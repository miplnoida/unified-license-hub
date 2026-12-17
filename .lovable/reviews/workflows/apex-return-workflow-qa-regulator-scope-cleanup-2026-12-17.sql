WITH changed AS (
  UPDATE public.profiles
  SET regulator_id = NULL
  WHERE id = 'cbce55aa-4310-4dc9-a4e1-dcf1bc71b5e9'
    AND regulator_id = '074dbd46-12dd-43da-9076-8a335d88b9cf'
  RETURNING id, regulator_id
)
INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value, metadata, user_role)
SELECT NULL, 'qa.access.regulator_scope_revoked', 'profiles', changed.id::text,
  jsonb_build_object('regulator_id', '074dbd46-12dd-43da-9076-8a335d88b9cf'),
  jsonb_build_object('regulator_id', NULL),
  jsonb_build_object('source', 'standing QA access approval', 'reason', 'Apex Return Workflow creation and publication finished'),
  NULL
FROM changed;
