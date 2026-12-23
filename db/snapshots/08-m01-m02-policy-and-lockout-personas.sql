-- Invented staff for checking policy governance (T01-04) and account lockout in a draft.
-- Applied by hand after 04-supervisory-setup. Reserved undeliverable addresses; throwaway
-- password; never real people. Two QA-only roles hold the prudential policy rights for one
-- regulator each, so maker/approver separation and regulator isolation can be observed.
INSERT INTO auth.users (instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at,raw_app_meta_data,raw_user_meta_data,confirmation_token,recovery_token,email_change,email_change_token_new)
SELECT '00000000-0000-0000-0000-000000000000', u.id, 'authenticated','authenticated', u.email,
       extensions.crypt('DraftDemo!2026',extensions.gen_salt('bf')), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z','2026-01-01T00:00:00Z',
       '{"provider":"email","providers":["email"],"olras_provisioned":"true"}',
       jsonb_build_object('full_name', u.name, 'role', u.base_role, 'user_type', 'employee'), '','','',''
FROM (VALUES
  ('00000000-0000-4000-8000-000000000021'::uuid, 'qa-m01-policy-maker@qa.olras.invalid', 'QA Policy Maker', 'analyst'),
  ('00000000-0000-4000-8000-000000000022'::uuid, 'qa-m01-policy-approver@qa.olras.invalid', 'QA Policy Approver', 'supervisor'),
  ('00000000-0000-4000-8000-000000000023'::uuid, 'qa-m01-policy-approver-other@qa.olras.invalid', 'QA Policy Approver Other Regulator', 'supervisor'),
  ('00000000-0000-4000-8000-000000000024'::uuid, 'qa-m01-read-only@qa.olras.invalid', 'QA Read Only Officer', 'analyst'),
  ('00000000-0000-4000-8000-000000000025'::uuid, 'qa-m02-lockout-officer@qa.olras.invalid', 'QA Lockout Officer', 'licensing_officer'),
  ('00000000-0000-4000-8000-000000000026'::uuid, 'qa-m02-lockout-admin@qa.olras.invalid', 'QA Lockout Administrator', 'super_admin'),
  ('00000000-0000-4000-8000-000000000027'::uuid, 'qa-m02-lockout-second@qa.olras.invalid', 'QA Lockout Second Officer', 'licensing_officer')
) u(id,email,name,base_role)
ON CONFLICT (id) DO NOTHING;

INSERT INTO auth.identities (id,user_id,provider,provider_id,identity_data,created_at,updated_at)
SELECT gen_random_uuid(), u.id, 'email', u.id::text,
       jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z'
FROM auth.users u
WHERE u.id::text LIKE '00000000-0000-4000-8000-00000000002_'
  AND NOT EXISTS (SELECT 1 FROM auth.identities i WHERE i.user_id = u.id);

INSERT INTO public.user_roles (user_id, role) VALUES
  ('00000000-0000-4000-8000-000000000021','analyst'),
  ('00000000-0000-4000-8000-000000000022','supervisor'),
  ('00000000-0000-4000-8000-000000000023','supervisor'),
  ('00000000-0000-4000-8000-000000000024','analyst'),
  ('00000000-0000-4000-8000-000000000025','licensing_officer'),
  ('00000000-0000-4000-8000-000000000026','super_admin'),
  ('00000000-0000-4000-8000-000000000027','licensing_officer')
ON CONFLICT DO NOTHING;

UPDATE public.profiles p
   SET regulator_id = CASE WHEN p.id = '00000000-0000-4000-8000-000000000023' THEN '074dbd46-12dd-43da-9076-8a335d88b9cf'::uuid
                           ELSE '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'::uuid END,
       user_type = 'employee', status = 'active'
 WHERE p.id::text LIKE '00000000-0000-4000-8000-00000000002_';

INSERT INTO public.qa_identity_registry (user_id, matched_email, source)
SELECT u.id, u.email, 'profile' FROM auth.users u
 WHERE u.id::text LIKE '00000000-0000-4000-8000-00000000002_'
ON CONFLICT DO NOTHING;

-- QA-only roles (never offered outside this draft).
INSERT INTO public.sec_roles (id, key, name, description, role_type, role_category, status, is_system, created_by) VALUES
  ('00000000-0000-4000-8000-0000000000a1','qa_m01_policy_maker','QA-M01 Policy Maker (QA-B1)','QA only: writes prudential policy components for the QA-B1 regulator.','internal','custom','active',false,'00000000-0000-4000-8000-000000000001'),
  ('00000000-0000-4000-8000-0000000000a2','qa_m01_policy_approver','QA-M01 Policy Approver (QA-B1)','QA only: approves prudential policy components for the QA-B1 regulator.','internal','custom','active',false,'00000000-0000-4000-8000-000000000001'),
  ('00000000-0000-4000-8000-0000000000a3','qa_m01_policy_approver_other','QA-M01 Policy Approver (other regulator)','QA only: prudential policy rights for another regulator.','internal','custom','active',false,'00000000-0000-4000-8000-000000000001')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.sec_role_permissions (role_id, permission_id, created_by)
SELECT x.role_id, p.id, '00000000-0000-4000-8000-000000000001'
  FROM (VALUES
    ('00000000-0000-4000-8000-0000000000a1'::uuid,'view'),('00000000-0000-4000-8000-0000000000a1','manage_config'),
    ('00000000-0000-4000-8000-0000000000a2','view'),('00000000-0000-4000-8000-0000000000a2','manage_config'),('00000000-0000-4000-8000-0000000000a2','policy_approve'),
    ('00000000-0000-4000-8000-0000000000a3','view'),('00000000-0000-4000-8000-0000000000a3','manage_config'),('00000000-0000-4000-8000-0000000000a3','policy_approve')
  ) x(role_id, perm)
  JOIN public.sec_modules m ON m.key = 'prudential_supervision'
  JOIN public.sec_permissions p ON p.module_id = m.id AND p.key = x.perm
 WHERE NOT EXISTS (SELECT 1 FROM public.sec_role_permissions rp WHERE rp.role_id = x.role_id AND rp.permission_id = p.id);

INSERT INTO public.sec_role_scopes (id, role_id, module_id, scope_type_id, created_by)
SELECT x.id, x.role_id, m.id, 'a7f2dac1-0390-45ad-8971-8437fdd4125e', '00000000-0000-4000-8000-000000000001'
  FROM (VALUES
    ('00000000-0000-4000-8000-0000000000b1'::uuid,'00000000-0000-4000-8000-0000000000a1'::uuid),
    ('00000000-0000-4000-8000-0000000000b2','00000000-0000-4000-8000-0000000000a2'),
    ('00000000-0000-4000-8000-0000000000b3','00000000-0000-4000-8000-0000000000a3')) x(id, role_id)
  JOIN public.sec_modules m ON m.key = 'prudential_supervision'
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.sec_role_scope_values (role_scope_id, value_kind, value_id)
SELECT x.scope_id, 'regulator', x.reg
  FROM (VALUES
    ('00000000-0000-4000-8000-0000000000b1'::uuid,'7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'::uuid),
    ('00000000-0000-4000-8000-0000000000b2','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
    ('00000000-0000-4000-8000-0000000000b3','074dbd46-12dd-43da-9076-8a335d88b9cf')) x(scope_id, reg)
 WHERE NOT EXISTS (SELECT 1 FROM public.sec_role_scope_values v WHERE v.role_scope_id = x.scope_id);

INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by)
SELECT x.u, r.id, 'active', '00000000-0000-4000-8000-000000000001'
  FROM (VALUES
    ('00000000-0000-4000-8000-000000000021'::uuid,'qa_m01_policy_maker'),
    ('00000000-0000-4000-8000-000000000022','qa_m01_policy_approver'),
    ('00000000-0000-4000-8000-000000000023','qa_m01_policy_approver_other'),
    ('00000000-0000-4000-8000-000000000024','read_only'),
    ('00000000-0000-4000-8000-000000000025','licensing_officer'),
    ('00000000-0000-4000-8000-000000000026','super_admin'),
    ('00000000-0000-4000-8000-000000000027','licensing_officer')) x(u, role_key)
  JOIN public.sec_roles r ON r.key = x.role_key
ON CONFLICT (user_id, role_id) DO NOTHING;
