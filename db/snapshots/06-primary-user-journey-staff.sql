-- Invented staff for checking the licence-issue / Primary User journey in a draft.
-- Applied by hand after the seed. Two officers of the QA-B1 regulator so the approver
-- differs from the filer. Reserved undeliverable addresses; throwaway password; never real people.
INSERT INTO auth.users (instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at,raw_app_meta_data,raw_user_meta_data,confirmation_token,recovery_token,email_change,email_change_token_new)
SELECT '00000000-0000-0000-0000-000000000000', u.id, 'authenticated','authenticated', u.email,
       extensions.crypt('DraftDemo!2026',extensions.gen_salt('bf')), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z','2026-01-01T00:00:00Z',
       '{"provider":"email","providers":["email"],"olras_provisioned":"true"}',
       jsonb_build_object('full_name', u.name, 'role', 'licensing_officer', 'user_type', 'employee'), '','','',''
FROM (VALUES
  ('00000000-0000-4000-8000-000000000011'::uuid, 'draft-officer-one@qa.olras.invalid', 'Draft Licensing Officer One'),
  ('00000000-0000-4000-8000-000000000012'::uuid, 'draft-officer-two@qa.olras.invalid', 'Draft Licensing Officer Two')
) u(id,email,name)
ON CONFLICT (id) DO NOTHING;

INSERT INTO auth.identities (id,user_id,provider,provider_id,identity_data,created_at,updated_at)
SELECT gen_random_uuid(), u.id, 'email', u.id::text,
       jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z'
FROM auth.users u
WHERE u.id IN ('00000000-0000-4000-8000-000000000011','00000000-0000-4000-8000-000000000012')
  AND NOT EXISTS (SELECT 1 FROM auth.identities i WHERE i.user_id = u.id);

INSERT INTO public.user_roles (user_id, role) VALUES
  ('00000000-0000-4000-8000-000000000011','licensing_officer'),
  ('00000000-0000-4000-8000-000000000012','licensing_officer')
ON CONFLICT DO NOTHING;

UPDATE public.profiles
   SET regulator_id = '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece', role = 'licensing_officer', user_type = 'employee', status = 'active'
 WHERE id IN ('00000000-0000-4000-8000-000000000011','00000000-0000-4000-8000-000000000012');

INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by)
SELECT u, r.id, 'active', '00000000-0000-4000-8000-000000000001'
  FROM public.sec_roles r,
       unnest(ARRAY['00000000-0000-4000-8000-000000000011','00000000-0000-4000-8000-000000000012']::uuid[]) u
 WHERE r.key = 'licensing_officer'
ON CONFLICT (user_id, role_id) DO NOTHING;

-- Staff created through the Employee screen also get this assignment row; workflow steps
-- match an officer to a step through it (user_can_act_on_workflow_step).
INSERT INTO public.user_dynamic_roles (user_id, role_id)
SELECT u, '4058a557-54e5-4ecc-bb91-a71a909b6c89'
  FROM unnest(ARRAY['00000000-0000-4000-8000-000000000011','00000000-0000-4000-8000-000000000012']::uuid[]) u
 WHERE NOT EXISTS (SELECT 1 FROM public.user_dynamic_roles d WHERE d.user_id = u AND d.role_id = '4058a557-54e5-4ecc-bb91-a71a909b6c89');

-- QA addresses receive no email: let the draft keep the registration code for the journey check.
INSERT INTO public.qa_otp_capture_settings (id, enabled) VALUES (true, true)
ON CONFLICT (id) DO UPDATE SET enabled = true;

-- A regulator administrator with no permission role: the officers above hold no
-- user_management.create, so the "administrators told instead" fallback of
-- license.primary_user_required can be observed on a real licence issue.
INSERT INTO auth.users (instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at,raw_app_meta_data,raw_user_meta_data,confirmation_token,recovery_token,email_change,email_change_token_new)
VALUES ('00000000-0000-0000-0000-000000000000','00000000-0000-4000-8000-000000000013','authenticated','authenticated','draft-regulator-admin@qa.olras.invalid',
        extensions.crypt('DraftDemo!2026',extensions.gen_salt('bf')),'2026-01-01T00:00:00Z','2026-01-01T00:00:00Z','2026-01-01T00:00:00Z',
        '{"provider":"email","providers":["email"],"olras_provisioned":"true"}',
        '{"full_name":"Draft Regulator Administrator","role":"admin","user_type":"employee"}','','','','')
ON CONFLICT (id) DO NOTHING;
INSERT INTO auth.identities (id,user_id,provider,provider_id,identity_data,created_at,updated_at)
SELECT gen_random_uuid(), u.id, 'email', u.id::text, jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z'
FROM auth.users u WHERE u.id = '00000000-0000-4000-8000-000000000013'
  AND NOT EXISTS (SELECT 1 FROM auth.identities i WHERE i.user_id = u.id);
INSERT INTO public.user_roles (user_id, role) VALUES ('00000000-0000-4000-8000-000000000013','admin') ON CONFLICT DO NOTHING;
UPDATE public.profiles SET regulator_id = '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece', role = 'admin', user_type = 'employee', status = 'active'
 WHERE id = '00000000-0000-4000-8000-000000000013';
