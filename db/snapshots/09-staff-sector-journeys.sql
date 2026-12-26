-- Draft-only prerequisites for the staff-sector responsibility run (2026-12-24). Applied by hand after the
-- seed and packs 01-07, never replayed automatically, never part of a database change.
-- Invented staff, reserved undeliverable addresses, throwaway password. No responsibility, application,
-- assignment or decision is placed here: those are created on screen during the run.
DO $$ BEGIN
  IF public.is_production_environment()
     OR NOT EXISTS (SELECT 1 FROM auth.users WHERE id='00000000-0000-4000-8000-000000000001' AND email='demo@example.com')
     OR EXISTS (SELECT 1 FROM auth.users WHERE email NOT LIKE '%@qa.olras.invalid' AND email NOT LIKE '%@example.com') THEN
    RAISE EXCEPTION 'This file is for a draft with example data only. Nothing was loaded.';
  END IF;
END $$;

INSERT INTO public.qa_otp_capture_settings (id, enabled) VALUES (true, true) ON CONFLICT (id) DO UPDATE SET enabled = true;

CREATE TEMP TABLE _ss_u(id uuid, email text, name text, meta_role text, sec_key text, dyn uuid, reg uuid) ON COMMIT DROP;
INSERT INTO _ss_u VALUES
 ('00000000-0000-4000-8000-000000000101','officer-101@qa.olras.invalid','Avery Laurent','licensing_officer','licensing_officer','745d7e65-6d87-4014-9b7f-0cc9d07d0054','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000000102','officer-102@qa.olras.invalid','Brianna Joseph','licensing_officer','licensing_officer','745d7e65-6d87-4014-9b7f-0cc9d07d0054','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000000103','officer-103@qa.olras.invalid','Caleb Augustin','licensing_officer','licensing_officer','745d7e65-6d87-4014-9b7f-0cc9d07d0054','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000000104','supervisor-104@qa.olras.invalid','Simone Prospere','licensing_officer','licensing_supervisor','324cd2a4-97f9-414f-8e13-afa890e48d87','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000000105','approver-105@qa.olras.invalid','Julian Mondesir','admin','approver_decision_maker_b5c0d563','b5c0d563-3923-4164-88d3-4b93bdb45509','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000000106','readonly-106@qa.olras.invalid','Lisette Fontenelle','analyst','read_only',NULL,'7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000000107','officer-107@qa.olras.invalid','Tobias Regis','licensing_officer','licensing_officer','745d7e65-6d87-4014-9b7f-0cc9d07d0054','8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3'),
 ('00000000-0000-4000-8000-000000000108','structure-108@qa.olras.invalid','Yvette Charlemagne','analyst','security_administrator',NULL,'7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000000109','finance-109@qa.olras.invalid','Desmond Isidore','analyst','ss_finance_verifier',NULL,'7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000000110','fitproper-110@qa.olras.invalid','Marisol Gaspard','analyst','fit_proper_officer',NULL,'7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece');

-- A Finance role holding view and verify only (no standard role in the example data holds payment verification).
INSERT INTO public.sec_roles (id, key, name, description, role_type, role_category, status, is_system, created_by)
VALUES ('00000000-0000-4000-8000-0000000009a1','ss_finance_verifier','Finance Verification Officer (test)','Draft only: views fees and verifies payments.','internal','custom','active',false,'00000000-0000-4000-8000-000000000001')
ON CONFLICT (id) DO NOTHING;
INSERT INTO public.sec_role_permissions (role_id, permission_id, created_by)
SELECT '00000000-0000-4000-8000-0000000009a1', p.id, '00000000-0000-4000-8000-000000000001'
  FROM public.sec_permissions p JOIN public.sec_modules m ON m.id=p.module_id
 WHERE m.key='fee_management' AND p.key IN ('view','verify_payment')
   AND NOT EXISTS (SELECT 1 FROM public.sec_role_permissions x WHERE x.role_id='00000000-0000-4000-8000-0000000009a1' AND x.permission_id=p.id);

INSERT INTO auth.users (instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at,raw_app_meta_data,raw_user_meta_data,confirmation_token,recovery_token,email_change,email_change_token_new)
SELECT '00000000-0000-0000-0000-000000000000', u.id, 'authenticated','authenticated', u.email,
       extensions.crypt('DraftDemo!2026',extensions.gen_salt('bf')), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z','2026-01-01T00:00:00Z',
       '{"provider":"email","providers":["email"],"olras_provisioned":"true"}',
       jsonb_build_object('full_name', u.name, 'role', u.meta_role, 'user_type', 'employee'), '','','',''
FROM _ss_u u ON CONFLICT (id) DO NOTHING;
INSERT INTO auth.identities (id,user_id,provider,provider_id,identity_data,created_at,updated_at)
SELECT gen_random_uuid(), u.id, 'email', u.id::text, jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z'
FROM _ss_u u WHERE NOT EXISTS (SELECT 1 FROM auth.identities i WHERE i.user_id = u.id);
INSERT INTO public.user_roles (user_id, role) SELECT u.id, u.meta_role::public.app_role FROM _ss_u u ON CONFLICT DO NOTHING;
UPDATE public.profiles p SET regulator_id=u.reg, role=u.meta_role::public.app_role, user_type='employee', status='active' FROM _ss_u u WHERE p.id=u.id;
INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by)
SELECT u.id, r.id, 'active', '00000000-0000-4000-8000-000000000001' FROM _ss_u u JOIN public.sec_roles r ON r.key=u.sec_key
ON CONFLICT (user_id, role_id) DO NOTHING;
-- The supervisor also holds the Licensing Officer role: assigning applications needs the edit right, which
-- the Licensing Supervisor role does not carry. Both are standard roles, unchanged.
INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by)
SELECT '00000000-0000-4000-8000-000000000104', r.id, 'active', '00000000-0000-4000-8000-000000000001' FROM public.sec_roles r WHERE r.key='licensing_officer'
ON CONFLICT (user_id, role_id) DO NOTHING;
INSERT INTO public.user_dynamic_roles (user_id, role_id)
SELECT u.id, u.dyn FROM _ss_u u WHERE u.dyn IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.user_dynamic_roles d WHERE d.user_id=u.id AND d.role_id=u.dyn);
DELETE FROM public.user_roles WHERE role='applicant' AND user_id IN (SELECT id FROM _ss_u);
INSERT INTO public.qa_identity_registry (user_id, matched_email, source) SELECT u.id, u.email, 'profile' FROM _ss_u u ON CONFLICT DO NOTHING;

INSERT INTO public.sectors (id,name,code,regulator_id,status) VALUES
 ('00000000-0000-4000-8000-000000000201','Banking','SS-201','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece','active'),
 ('00000000-0000-4000-8000-000000000202','Insurance','SS-202','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece','active'),
 ('00000000-0000-4000-8000-000000000203','Real Estate','SS-203','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece','active') ON CONFLICT DO NOTHING;

-- No screen sets these two licensing gates: an application fee is payable, Fit & Proper is not part of these licences.
INSERT INTO public.licensing_gate_configs (gate_key, applicability, regulator_id, sector_id, notes, created_by)
SELECT g.k, g.a, '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece', s.id, 'Staff-sector run prerequisite', '00000000-0000-4000-8000-000000000001'
  FROM (VALUES ('fees','REQUIRED'),('fit_and_proper','NOT_APPLICABLE')) g(k,a)
 CROSS JOIN (VALUES ('00000000-0000-4000-8000-000000000201'::uuid),('00000000-0000-4000-8000-000000000202'),('00000000-0000-4000-8000-000000000203')) s(id)
 WHERE NOT EXISTS (SELECT 1 FROM public.licensing_gate_configs c WHERE c.gate_key=g.k AND c.sector_id=s.id);
