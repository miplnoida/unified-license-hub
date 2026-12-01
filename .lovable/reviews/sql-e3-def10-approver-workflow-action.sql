-- DEF-E3-10 (owner approved 2026-12-01 05:32 UTC, option "Add it directly, nothing else")
-- Adds ONLY application_management.workflow_action to Approver/Decision-Maker (b5c0d563…), canonical grant table.
-- Sole holder: qa-e1-approver@qa.olras.invalid. No other role, permission, scope or assignment is touched.
INSERT INTO public.sec_role_permissions (role_id, permission_id, created_by)
SELECT 'b5c0d563-3923-4164-88d3-4b93bdb45509', '43e472f2-fc5d-4d0f-8678-9cc659c76d6d', 'f26c4940-d64a-4734-bc79-04cc37567b2d'
WHERE NOT EXISTS (SELECT 1 FROM public.sec_role_permissions
  WHERE role_id='b5c0d563-3923-4164-88d3-4b93bdb45509' AND permission_id='43e472f2-fc5d-4d0f-8678-9cc659c76d6d');
INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value, metadata)
VALUES ('f26c4940-d64a-4734-bc79-04cc37567b2d', 'security.role_permission_granted', 'sec_role',
  'b5c0d563-3923-4164-88d3-4b93bdb45509',
  jsonb_build_object('permission_count', 30),
  jsonb_build_object('permission_count', 31, 'added', 'application_management.workflow_action'),
  jsonb_build_object('reference','DEF-E3-10','method','direct database change approved by owner; Roles screen not used (DEF-E3-11)','role_name','Approver/Decision-Maker'));
