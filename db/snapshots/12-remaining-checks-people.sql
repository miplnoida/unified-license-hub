-- Draft-only people for the returns, documents, committee and audit checks (2026-12-24). Applied by hand, never by the automatic seed.
-- Invented people on reserved undeliverable addresses with a throwaway password. No decision is placed here.
CREATE TEMP TABLE _r_u(id uuid, email text, name text, meta_role text, ut text, sec_key text, reg uuid) ON COMMIT DROP;
INSERT INTO _r_u VALUES
 -- the officer the return workflow already names for its first level, so the workflow itself stays unchanged
 ('67ef83ff-3502-473a-9200-c4eb11f7426d','m09-returns-level1@qa.olras.invalid','Adrian Felix','analyst','employee','returns_officer','8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3'),
 ('00000000-0000-4000-8000-000000001441','m17-documents@qa.olras.invalid','Simone Charlery','analyst','employee','qa_document_checker','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001442','m17-documents-other@qa.olras.invalid','Lester Prospere','analyst','employee','qa_document_checker','8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3'),
 ('00000000-0000-4000-8000-000000001443','m19-auditor@qa.olras.invalid','Corinne Edward','analyst','employee','auditor','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001445','m04-supervisor-other@qa.olras.invalid','Hyacinth Cadette','supervisor','employee','licensing_supervisor','8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3'),
 ('00000000-0000-4000-8000-000000001444','m05-committee@qa.olras.invalid','Desmond Pierre','supervisor','employee','committee_member','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece');
INSERT INTO auth.users (instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at,raw_app_meta_data,raw_user_meta_data,confirmation_token,recovery_token,email_change,email_change_token_new)
SELECT '00000000-0000-0000-0000-000000000000', u.id, 'authenticated','authenticated', u.email, extensions.crypt('DraftDemo!2026',extensions.gen_salt('bf')), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z','2026-01-01T00:00:00Z',
       '{"provider":"email","providers":["email"],"olras_provisioned":"true"}', jsonb_build_object('full_name', u.name, 'role', u.meta_role, 'user_type', u.ut), '','','','' FROM _r_u u ON CONFLICT (id) DO NOTHING;
INSERT INTO auth.identities (id,user_id,provider,provider_id,identity_data,created_at,updated_at)
SELECT gen_random_uuid(), u.id, 'email', u.id::text, jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z' FROM _r_u u WHERE NOT EXISTS (SELECT 1 FROM auth.identities i WHERE i.user_id = u.id);
INSERT INTO public.user_roles (user_id, role) SELECT u.id, u.meta_role::public.app_role FROM _r_u u ON CONFLICT DO NOTHING;
UPDATE public.profiles p SET regulator_id = u.reg, role = u.meta_role::public.app_role, user_type = u.ut::public.user_type, status = 'active' FROM _r_u u WHERE p.id = u.id;
INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by)
SELECT u.id, r.id, 'active', '00000000-0000-4000-8000-000000000001' FROM _r_u u JOIN public.sec_roles r ON r.key = u.sec_key ON CONFLICT (user_id, role_id) DO NOTHING;
-- The published return workflow (v1) asks for an Approver/Decision-Maker at both levels.
INSERT INTO public.user_dynamic_roles(user_id,role_id) VALUES ('67ef83ff-3502-473a-9200-c4eb11f7426d','b5c0d563-3923-4164-88d3-4b93bdb45509'),('00000000-0000-4000-8000-000000001432','b5c0d563-3923-4164-88d3-4b93bdb45509') ON CONFLICT DO NOTHING;

-- The step-escalation notice setting ships with the app; the older configuration copy in 05 predates it.
INSERT INTO public.notification_event_configs
  (event_key, description, title_template, message_template, channels, recipient_rules,
   notification_type, dedupe_window_seconds, severity, allow_mute, system_required, category, module)
SELECT 'workflow.step_escalation',
       'Sent by the SLA sweep when a workflow step stays overdue past the escalation time set on that step. Goes to holders of the step''s escalation recipient role.',
       'Escalated: {{step_name}} overdue — {{entity_name}}',
       '{{entity_name}} has been waiting at {{step_name}} for {{hours_overdue}} hour(s) past its deadline. It has been escalated to you as {{escalation_role_name}}.',
       ARRAY['in_app'],
       '[{"type":"payload_user","key":"escalation_user_ids"}]'::jsonb,
       'sla', 900, 'high', false, true, 'alert', 'workflow'
WHERE NOT EXISTS (SELECT 1 FROM public.notification_event_configs WHERE event_key = 'workflow.step_escalation');
