-- Draft-only prerequisites for the returns and Fit & Proper checks (2026-12-24). Applied by hand, never by the automatic seed.
-- Invented people on reserved undeliverable addresses with a throwaway password. No return, answer or decision is placed here.
CREATE TEMP TABLE _r_u(id uuid, email text, name text, meta_role text, ut text, sec_key text, reg uuid) ON COMMIT DROP;
INSERT INTO _r_u VALUES
 ('00000000-0000-4000-8000-000000001423','m1415-institution-c@qa.olras.invalid','Merlyn Isaac','licensee_primary','primary','licensee_primary_user',NULL),
 ('00000000-0000-4000-8000-000000001431','m09-returns-officer@qa.olras.invalid','Hollis Emmanuel','analyst','employee','returns_officer','8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3'),
 ('00000000-0000-4000-8000-000000001432','m09-returns-supervisor@qa.olras.invalid','Petra Louis','supervisor','employee','returns_supervisor','8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3'),
 ('00000000-0000-4000-8000-000000001433','m09-returns-other@qa.olras.invalid','Curtis Alphonse','analyst','employee','returns_officer','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001434','m05-fitproper-other@qa.olras.invalid','Janelle Theodore','analyst','employee','fit_proper_officer','8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3');
INSERT INTO auth.users (instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at,raw_app_meta_data,raw_user_meta_data,confirmation_token,recovery_token,email_change,email_change_token_new)
SELECT '00000000-0000-0000-0000-000000000000', u.id, 'authenticated','authenticated', u.email, extensions.crypt('DraftDemo!2026',extensions.gen_salt('bf')), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z','2026-01-01T00:00:00Z',
       '{"provider":"email","providers":["email"],"olras_provisioned":"true"}', jsonb_build_object('full_name', u.name, 'role', u.meta_role, 'user_type', u.ut), '','','','' FROM _r_u u ON CONFLICT (id) DO NOTHING;
INSERT INTO auth.identities (id,user_id,provider,provider_id,identity_data,created_at,updated_at)
SELECT gen_random_uuid(), u.id, 'email', u.id::text, jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z' FROM _r_u u WHERE NOT EXISTS (SELECT 1 FROM auth.identities i WHERE i.user_id = u.id);
INSERT INTO public.user_roles (user_id, role) SELECT u.id, u.meta_role::public.app_role FROM _r_u u ON CONFLICT DO NOTHING;
UPDATE public.profiles p SET regulator_id = u.reg, role = u.meta_role::public.app_role, user_type = u.ut::public.user_type, status = 'active' FROM _r_u u WHERE p.id = u.id;
INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by)
SELECT u.id, r.id, 'active', '00000000-0000-4000-8000-000000000001' FROM _r_u u JOIN public.sec_roles r ON r.key = u.sec_key ON CONFLICT (user_id, role_id) DO NOTHING;
INSERT INTO public.entity_user_access(id, user_id, entity_id, access_type, is_active, start_date) VALUES
 ('00000000-0000-4000-8000-0000000014d3','00000000-0000-4000-8000-000000001423','00000000-0000-4000-8000-0000000014b3','primary_user',true,'2026-01-10') ON CONFLICT (id) DO NOTHING;
UPDATE public.profiles SET licensee_id = '00000000-0000-4000-8000-0000000014b3', entity_name='Vieux Fort Credit Union Ltd' WHERE id = '00000000-0000-4000-8000-000000001423';
INSERT INTO public.entity_user_memberships(user_id, entity_id, membership_role_id, status, effective_from, requested_by, approved_at, approved_by)
SELECT x.u, x.e, '7e1cbb4a-b052-4fc5-bc7c-8e479029e542', 'APPROVED', '2026-01-10', x.u, '2026-01-10', '00000000-0000-4000-8000-000000000001'
  FROM (VALUES ('00000000-0000-4000-8000-000000001421'::uuid,'00000000-0000-4000-8000-0000000014b1'::uuid),('00000000-0000-4000-8000-000000001422','00000000-0000-4000-8000-0000000014b2'),('00000000-0000-4000-8000-000000001423','00000000-0000-4000-8000-0000000014b3')) x(u,e)
 WHERE NOT EXISTS (SELECT 1 FROM public.entity_user_memberships m WHERE m.user_id = x.u AND m.entity_id = x.e);
