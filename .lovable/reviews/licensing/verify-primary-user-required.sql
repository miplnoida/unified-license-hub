-- Draft-only check of the routines added by 0114. Everything runs inside one
-- transaction that is rolled back: no row is kept.
\set ON_ERROR_STOP on
\pset pager off
BEGIN;
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}', true);

-- Synthetic staff (reserved undeliverable domain), created only for this transaction.
INSERT INTO auth.users (instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at,raw_app_meta_data,raw_user_meta_data,confirmation_token,recovery_token,email_change,email_change_token_new)
SELECT '00000000-0000-0000-0000-000000000000', u.id, 'authenticated','authenticated', u.email, '', now(), now(), now(),
       '{"provider":"email","providers":["email"],"olras_provisioned":"true"}',
       jsonb_build_object('full_name', u.name, 'role', u.role, 'user_type', 'employee'), '','','',''
FROM (VALUES
  ('10000000-0000-4000-8000-000000000001'::uuid, 'verify-officer-r1@qa.olras.invalid', 'Verify Officer R1', 'licensing_officer'),
  ('10000000-0000-4000-8000-000000000002'::uuid, 'verify-officer-r2@qa.olras.invalid', 'Verify Officer R2', 'licensing_officer'),
  ('10000000-0000-4000-8000-000000000003'::uuid, 'verify-admin-r1@qa.olras.invalid',   'Verify Admin R1',   'admin'),
  ('10000000-0000-4000-8000-000000000004'::uuid, 'verify-admin-r2@qa.olras.invalid',   'Verify Admin R2',   'admin'),
  ('10000000-0000-4000-8000-000000000005'::uuid, 'verify-admin-none@qa.olras.invalid', 'Verify Admin Unattached', 'admin'),
  ('10000000-0000-4000-8000-000000000006'::uuid, 'verify-breakglass@qa.olras.invalid', 'Verify Break-glass Unattached', 'super_admin'),
  ('10000000-0000-4000-8000-000000000007'::uuid, 'verify-plain-r1@qa.olras.invalid',   'Verify Analyst R1 (no permission)', 'analyst')
) u(id,email,name,role);

UPDATE public.profiles SET regulator_id = '00c4544b-1f9b-4495-b752-5d516623457f'
 WHERE id IN ('10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000007');
UPDATE public.profiles SET regulator_id = '074dbd46-12dd-43da-9076-8a335d88b9cf'
 WHERE id IN ('10000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000004');
INSERT INTO public.user_roles (user_id, role)
SELECT p.id, p.role::public.app_role FROM public.profiles p WHERE p.email LIKE 'verify-%@qa.olras.invalid'
ON CONFLICT DO NOTHING;

-- Officers R1 and R2 receive a role carrying user_management.create.
INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by)
SELECT u, r.id, 'active', '00000000-0000-4000-8000-000000000001'
  FROM public.sec_roles r, unnest(ARRAY['10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002']::uuid[]) u
 WHERE r.key = 'registration_licensing_officer_arti';

\echo '--- H1 holders for regulator R1 (expect only verify-officer-r1, permission_holder)'
SELECT p.email, h.basis FROM public.notification_regulator_permission_holders('00c4544b-1f9b-4495-b752-5d516623457f','user_management','create') h JOIN public.profiles p ON p.id = h.user_id ORDER BY 1;

\echo '--- H2 unattached break-glass / other regulators never appear (expect 0)'
SELECT count(*) FROM public.notification_regulator_permission_holders('00c4544b-1f9b-4495-b752-5d516623457f','user_management','create') h
 WHERE h.user_id IN ('10000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000004','10000000-0000-4000-8000-000000000005','10000000-0000-4000-8000-000000000006','00000000-0000-4000-8000-000000000001');

\echo '--- H3 no holder -> fallback is exactly the admin-role accounts of R1 (expect only verify-admin-r1, regulator_admin_fallback)'
DELETE FROM public.sec_user_roles WHERE user_id = '10000000-0000-4000-8000-000000000001';
SELECT p.email, h.basis FROM public.notification_regulator_permission_holders('00c4544b-1f9b-4495-b752-5d516623457f','user_management','create') h JOIN public.profiles p ON p.id = h.user_id ORDER BY 1;

\echo '--- H4 regulator with nobody attached (expect 0 rows)'
SELECT count(*) FROM public.notification_regulator_permission_holders('7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece','user_management','create');

\echo '--- S1 institution with no Primary User (expect has_primary false, 0)'
SELECT public.entity_primary_user_status_internal('aa220000-0000-4000-8000-000000000006') - 'checked_at';

\echo '--- S2 expired primary link does not count (expect false)'
INSERT INTO public.entity_user_access (id, user_id, entity_id, access_type, is_active, start_date, end_date)
VALUES ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000007','aa220000-0000-4000-8000-000000000006','primary_user', true, now() - interval '10 days', now() - interval '1 day');
SELECT public.entity_primary_user_status_internal('aa220000-0000-4000-8000-000000000006') - 'checked_at';

\echo '--- S3 current primary link counts (expect true, 1)'
UPDATE public.entity_user_access SET end_date = NULL WHERE id = '20000000-0000-4000-8000-000000000001';
SELECT public.entity_primary_user_status_internal('aa220000-0000-4000-8000-000000000006') - 'checked_at';
DELETE FROM public.entity_user_access WHERE id = '20000000-0000-4000-8000-000000000001';

\echo '--- S4 expired approved Primary membership does not count (expect false)'
INSERT INTO public.entity_user_memberships (id, user_id, entity_id, membership_role_id, status, effective_from, effective_to)
SELECT '20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000007','aa220000-0000-4000-8000-000000000006', r.id, 'APPROVED', now() - interval '10 days', now() - interval '1 day'
  FROM public.entity_membership_roles r WHERE r.key = 'PRIMARY_REPRESENTATIVE';
SELECT public.entity_primary_user_status_internal('aa220000-0000-4000-8000-000000000006') - 'checked_at';

\echo '--- S5 current approved Primary membership counts (expect true, 1)'
UPDATE public.entity_user_memberships SET effective_to = NULL WHERE id = '20000000-0000-4000-8000-000000000002';
SELECT public.entity_primary_user_status_internal('aa220000-0000-4000-8000-000000000006') - 'checked_at';

\echo '--- S6 Super Administrator may ask (expect has_primary true)'
SELECT (public.entity_primary_user_status('aa220000-0000-4000-8000-000000000006'))->>'has_primary';

\echo '--- S7 officer who does not cover the institution, unknown institution, and no sign-in are refused identically'
DO $$
DECLARE v text; r record;
BEGIN
  FOR r IN SELECT * FROM (VALUES
      ('out-of-scope officer', '{"sub":"10000000-0000-4000-8000-000000000002","role":"authenticated"}', 'aa220000-0000-4000-8000-000000000006'::uuid),
      ('unknown institution',  '{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}', '99999999-0000-4000-8000-000000000009'::uuid),
      ('not signed in',        '{}', 'aa220000-0000-4000-8000-000000000006'::uuid)) t(label, claims, entity)
  LOOP
    PERFORM set_config('request.jwt.claims', r.claims, true);
    BEGIN
      PERFORM public.entity_primary_user_status(r.entity);
      RAISE NOTICE '% -> ANSWERED (unexpected)', r.label;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE '% -> refused: % [%]', r.label, SQLERRM, SQLSTATE;
    END;
  END LOOP;
END $$;

\echo '--- G1 who may call each routine'
SELECT p.proname,
       has_function_privilege('anon', p.oid, 'EXECUTE') AS anon,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated,
       has_function_privilege('service_role', p.oid, 'EXECUTE') AS service_role
  FROM pg_proc p WHERE p.proname IN ('entity_primary_user_status','entity_primary_user_status_internal','notification_regulator_permission_holders') ORDER BY 1;

\echo '--- N1 one queue row per licence (expect 1 after three attempts)'
SELECT public.notification_enqueue_event('license.primary_user_required','licensee_web_users','aa220000-0000-4000-8000-000000000006','{}'::jsonb,'30000000-0000-4000-8000-000000000001') IS NOT NULL AS first_attempt_queued;
SELECT public.notification_enqueue_event('license.primary_user_required','licensee_web_users','aa220000-0000-4000-8000-000000000006','{}'::jsonb,'30000000-0000-4000-8000-000000000001') IS NOT NULL AS second_attempt_queued;
SELECT public.notification_enqueue_event('license.primary_user_required','licensee_web_users','aa220000-0000-4000-8000-000000000006','{}'::jsonb,'30000000-0000-4000-8000-000000000001') IS NOT NULL AS third_attempt_queued;
SELECT count(*) AS queue_rows FROM public.notification_event_queue WHERE event_key = 'license.primary_user_required' AND entity_id = 'aa220000-0000-4000-8000-000000000006';

\echo '--- N2 event, templates and route'
SELECT c.event_key, c.channels, c.recipient_rules, c.is_active, (SELECT count(*) FROM public.notification_event_channel_templates b WHERE b.event_config_id = c.id) AS bindings
  FROM public.notification_event_configs c WHERE c.event_key = 'license.primary_user_required';
SELECT public.notification_source_route('licensee_web_users','aa220000-0000-4000-8000-000000000006');

ROLLBACK;
