-- Draft-only people for the Fit & Proper decision and correspondence deadlines (2026-12-24). Applied by hand, never by the automatic seed.
-- Invented people on reserved undeliverable addresses with a throwaway password. No decision is placed here.
CREATE TEMP TABLE _r_u(id uuid, email text, name text, meta_role text, ut text, sec_key text, reg uuid) ON COMMIT DROP;
INSERT INTO _r_u VALUES
 ('00000000-0000-4000-8000-000000001446','m05-committee-two@qa.olras.invalid','Lucille Emmanuel','supervisor','employee','committee_member','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001447','m05-fitproper-supervisor@qa.olras.invalid','Everard Joseph','supervisor','employee','fit_proper_supervisor','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001449','m16-correspondence@qa.olras.invalid','Priscilla Antoine','analyst','employee','correspondence_officer','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-00000000144a','m16-correspondence-other@qa.olras.invalid','Bernard Fevrier','analyst','employee','correspondence_officer','8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3'),
 ('00000000-0000-4000-8000-000000001448','m05-fitproper-supervisor-other@qa.olras.invalid','Gemma Alexander','supervisor','employee','fit_proper_supervisor','8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3');
INSERT INTO auth.users (instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at,raw_app_meta_data,raw_user_meta_data,confirmation_token,recovery_token,email_change,email_change_token_new)
SELECT '00000000-0000-0000-0000-000000000000', u.id, 'authenticated','authenticated', u.email, extensions.crypt('DraftDemo!2026',extensions.gen_salt('bf')), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z','2026-01-01T00:00:00Z',
       '{"provider":"email","providers":["email"],"olras_provisioned":"true"}', jsonb_build_object('full_name', u.name, 'role', u.meta_role, 'user_type', u.ut), '','','','' FROM _r_u u ON CONFLICT (id) DO NOTHING;
INSERT INTO auth.identities (id,user_id,provider,provider_id,identity_data,created_at,updated_at)
SELECT gen_random_uuid(), u.id, 'email', u.id::text, jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z' FROM _r_u u WHERE NOT EXISTS (SELECT 1 FROM auth.identities i WHERE i.user_id = u.id);
INSERT INTO public.user_roles (user_id, role) SELECT u.id, u.meta_role::public.app_role FROM _r_u u ON CONFLICT DO NOTHING;
UPDATE public.profiles p SET regulator_id = u.reg, role = u.meta_role::public.app_role, user_type = u.ut::public.user_type, status = 'active' FROM _r_u u WHERE p.id = u.id;
INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by)
SELECT u.id, r.id, 'active', '00000000-0000-4000-8000-000000000001' FROM _r_u u JOIN public.sec_roles r ON r.key = u.sec_key ON CONFLICT (user_id, role_id) DO NOTHING;
