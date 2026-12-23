-- Draft-only prerequisites for the Modules 14-15 run (2026-12-22). Applied by hand after the seed.
-- Invented institutions, licences, staff and one examination. Reserved undeliverable addresses,
-- throwaway password. No finding, corrective action, complaint, investigation, enforcement case
-- or decision is placed here: those are created on screen during the run.
INSERT INTO public.qa_otp_capture_settings (id, enabled) VALUES (true, true) ON CONFLICT (id) DO UPDATE SET enabled = true;

CREATE TEMP TABLE _m1415_u(id uuid, email text, name text, meta_role text, ut text, sec_key text, reg uuid) ON COMMIT DROP;
INSERT INTO _m1415_u VALUES
 ('00000000-0000-4000-8000-000000001401','m1415-examiner@qa.olras.invalid','Marcia Joseph','analyst','employee','prudential_analyst','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001402','m1415-supervisor@qa.olras.invalid','Leon Augustin','supervisor','employee','prudential_supervisor','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001403','m1415-supervisor2@qa.olras.invalid','Tessa Polius','supervisor','employee','prudential_supervisor','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001404','m1415-outofscope@qa.olras.invalid','Kervin Daniel','supervisor','employee','prudential_supervisor','8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3'),
 ('00000000-0000-4000-8000-000000001405','m1415-readonly@qa.olras.invalid','Shanice Felix','analyst','employee','read_only','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001406','m1415-complaints@qa.olras.invalid','Odette Charles','analyst','employee','complaints_officer','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001407','m1415-complaints-sup@qa.olras.invalid','Garvin Mathurin','supervisor','employee','complaints_supervisor','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001408','m1415-conduct@qa.olras.invalid','Nadia Edward','analyst','employee','conduct_analyst','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001409','m1415-conduct-sup@qa.olras.invalid','Rohan St. Clair','supervisor','employee','conduct_supervisor','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001410','m1415-enforcement@qa.olras.invalid','Dwayne Hippolyte','analyst','employee','enforcement_officer','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001411','m1415-decision@qa.olras.invalid','Celia Modeste','supervisor','employee','enforcement_supervisor','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001412','m1415-appeals@qa.olras.invalid','Vernon Lubin','supervisor','employee','appeals_panel_member','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-000000001413','m1415-conduct-other@qa.olras.invalid','Bianca Serieux','supervisor','employee','conduct_supervisor','8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3'),
 ('00000000-0000-4000-8000-000000001421','m1415-institution-a@qa.olras.invalid','Anselm Francois','licensee_primary','primary','licensee_primary_user',NULL),
 ('00000000-0000-4000-8000-000000001422','m1415-institution-b@qa.olras.invalid','Lydia Emmanuel','licensee_primary','primary','licensee_primary_user',NULL);

INSERT INTO auth.users (instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at,raw_app_meta_data,raw_user_meta_data,confirmation_token,recovery_token,email_change,email_change_token_new)
SELECT '00000000-0000-0000-0000-000000000000', u.id, 'authenticated','authenticated', u.email,
       extensions.crypt('DraftDemo!2026',extensions.gen_salt('bf')), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z','2026-01-01T00:00:00Z',
       '{"provider":"email","providers":["email"],"olras_provisioned":"true"}',
       jsonb_build_object('full_name', u.name, 'role', u.meta_role, 'user_type', u.ut), '','','',''
FROM _m1415_u u ON CONFLICT (id) DO NOTHING;
INSERT INTO auth.identities (id,user_id,provider,provider_id,identity_data,created_at,updated_at)
SELECT gen_random_uuid(), u.id, 'email', u.id::text, jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true), '2026-01-01T00:00:00Z','2026-01-01T00:00:00Z'
FROM _m1415_u u WHERE NOT EXISTS (SELECT 1 FROM auth.identities i WHERE i.user_id = u.id);

INSERT INTO public.user_roles (user_id, role)
SELECT u.id, u.meta_role::public.app_role FROM _m1415_u u ON CONFLICT DO NOTHING;
UPDATE public.profiles p SET regulator_id = u.reg, role = u.meta_role::public.app_role, user_type = u.ut::public.user_type, status = 'active'
  FROM _m1415_u u WHERE p.id = u.id;
INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by)
SELECT u.id, r.id, 'active', '00000000-0000-4000-8000-000000000001' FROM _m1415_u u JOIN public.sec_roles r ON r.key = u.sec_key
ON CONFLICT (user_id, role_id) DO NOTHING;

-- Institutions (two under the QA-B1 regulator, one under another regulator) and their licences
INSERT INTO public.parties(id, party_kind, display_name) VALUES
 ('00000000-0000-4000-8000-0000000014a1','ORGANIZATION','Soufriere Credit Services Ltd'),
 ('00000000-0000-4000-8000-0000000014a2','ORGANIZATION','Gros Islet Savings and Loans Ltd'),
 ('00000000-0000-4000-8000-0000000014a3','ORGANIZATION','Vieux Fort Credit Union Ltd') ON CONFLICT (id) DO NOTHING;
INSERT INTO public.organizations(party_id, legal_name, display_name) VALUES
 ('00000000-0000-4000-8000-0000000014a1','Soufriere Credit Services Ltd','Soufriere Credit Services Ltd'),
 ('00000000-0000-4000-8000-0000000014a2','Gros Islet Savings and Loans Ltd','Gros Islet Savings and Loans Ltd'),
 ('00000000-0000-4000-8000-0000000014a3','Vieux Fort Credit Union Ltd','Vieux Fort Credit Union Ltd') ON CONFLICT (party_id) DO NOTHING;
INSERT INTO public.licensees(id, name, sector_id, status, party_id) VALUES
 ('00000000-0000-4000-8000-0000000014b1','Soufriere Credit Services Ltd','44a3fe78-346a-4252-885b-cd6fac61f59d','active','00000000-0000-4000-8000-0000000014a1'),
 ('00000000-0000-4000-8000-0000000014b2','Gros Islet Savings and Loans Ltd','44a3fe78-346a-4252-885b-cd6fac61f59d','active','00000000-0000-4000-8000-0000000014a2'),
 ('00000000-0000-4000-8000-0000000014b3','Vieux Fort Credit Union Ltd','17a9fbec-5377-4f3d-a7b8-e2c357966d23','active','00000000-0000-4000-8000-0000000014a3') ON CONFLICT (id) DO NOTHING;
INSERT INTO public.licenses(id, holder_id, license_number, license_type, sector_id, status, issued_at, valid_from, valid_until, regulator_id) VALUES
 ('00000000-0000-4000-8000-0000000014c1','00000000-0000-4000-8000-0000000014b1','LIC-2026-001401','QA-B1 Sector','44a3fe78-346a-4252-885b-cd6fac61f59d','active','2026-01-05','2026-01-05','2028-12-31','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-0000000014c2','00000000-0000-4000-8000-0000000014b2','LIC-2026-001402','QA-B1 Sector','44a3fe78-346a-4252-885b-cd6fac61f59d','active','2026-01-05','2026-01-05','2028-12-31','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'),
 ('00000000-0000-4000-8000-0000000014c3','00000000-0000-4000-8000-0000000014b3','LIC-2026-001403','Credit Unions','17a9fbec-5377-4f3d-a7b8-e2c357966d23','active','2026-01-05','2026-01-05','2028-12-31','8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3') ON CONFLICT (id) DO NOTHING;

-- Institution users
INSERT INTO public.entity_user_access(id, user_id, entity_id, access_type, is_active, start_date) VALUES
 ('00000000-0000-4000-8000-0000000014d1','00000000-0000-4000-8000-000000001421','00000000-0000-4000-8000-0000000014b1','primary_user',true,'2026-01-10'),
 ('00000000-0000-4000-8000-0000000014d2','00000000-0000-4000-8000-000000001422','00000000-0000-4000-8000-0000000014b2','primary_user',true,'2026-01-10') ON CONFLICT (id) DO NOTHING;
UPDATE public.profiles SET licensee_id = '00000000-0000-4000-8000-0000000014b1', entity_name='Soufriere Credit Services Ltd' WHERE id = '00000000-0000-4000-8000-000000001421';
UPDATE public.profiles SET licensee_id = '00000000-0000-4000-8000-0000000014b2', entity_name='Gros Islet Savings and Loans Ltd' WHERE id = '00000000-0000-4000-8000-000000001422';

-- Supervision responsibility: examiner and the two supervisors cover institutions A and B; the other regulator's officer covers C only
INSERT INTO public.entity_supervision_assignments(id, entity_id, regulator_id, lead_supervisor_user_id, alternate_supervisor_user_id, supervisor_id, supervisor_name, status, is_primary, assignment_reason, assigned_by) VALUES
 ('00000000-0000-4000-8000-0000000014e1','00000000-0000-4000-8000-0000000014b1','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece','00000000-0000-4000-8000-000000001402','00000000-0000-4000-8000-000000001403','00000000-0000-4000-8000-000000001401','Leon Augustin','active',true,'Supervision team for the 2026 cycle','00000000-0000-4000-8000-000000000001'),
 ('00000000-0000-4000-8000-0000000014e2','00000000-0000-4000-8000-0000000014b2','7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece','00000000-0000-4000-8000-000000001402','00000000-0000-4000-8000-000000001403','00000000-0000-4000-8000-000000001401','Leon Augustin','active',true,'Supervision team for the 2026 cycle','00000000-0000-4000-8000-000000000001'),
 ('00000000-0000-4000-8000-0000000014e3','00000000-0000-4000-8000-0000000014b3','8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3','00000000-0000-4000-8000-000000001404',NULL,NULL,'Kervin Daniel','active',true,'Supervision team for the 2026 cycle','00000000-0000-4000-8000-000000000001') ON CONFLICT (id) DO NOTHING;

-- One open examination of institution A (fieldwork stage), led by the examiner
INSERT INTO public.examinations (id, entity_id, title, examination_type, engagement_type, stage, domain_code, lead_examiner_id, created_by, origin_provenance, period_under_review_start, period_under_review_end)
VALUES ('00000000-0000-4000-8000-0000000014f1','00000000-0000-4000-8000-0000000014b1','2026 targeted examination of lending and arrears management','TARGETED_ONSITE','TARGETED_ONSITE','fieldwork','PRUDENTIAL','00000000-0000-4000-8000-000000001401','00000000-0000-4000-8000-000000001402','GOVERNED','2026-01-01','2026-09-30') ON CONFLICT (id) DO NOTHING;
INSERT INTO public.examination_team_members (examination_id, user_id, member_name, team_role, created_by)
SELECT '00000000-0000-4000-8000-0000000014f1','00000000-0000-4000-8000-000000001401','Marcia Joseph','lead_examiner','00000000-0000-4000-8000-000000001402'
WHERE NOT EXISTS (SELECT 1 FROM public.examination_team_members WHERE examination_id='00000000-0000-4000-8000-0000000014f1');

-- One work paper on that examination, so a finding can be raised from it on screen
INSERT INTO public.examination_workpapers (id, examination_id, reference, area, objective, procedure_performed, analysis, conclusion, status, prepared_by, prepared_at, population_description, population_size, sampling_method, sample_size, exceptions_count, material_exceptions_count, control_assessment)
VALUES ('00000000-0000-4000-8000-0000000014f2','00000000-0000-4000-8000-0000000014f1','WP-001','Loan arrears management','Test whether loans in arrears over 90 days are classified and provisioned on time.','Reperformed arrears ageing for a sample of 40 loan accounts against the September 2026 loan ledger.','Seven of 40 sampled accounts were over 90 days in arrears but still classified as performing.','Arrears classification is not applied consistently.','draft','00000000-0000-4000-8000-000000001401', now(),'Loan accounts in arrears at 30 September 2026',412,'Random',40,7,3,'Weak')
ON CONFLICT (id) DO NOTHING;

-- Module 15 fixture (2026-12-22): the two complaints officers work for the QA-B1 regulator only,
-- so regulator isolation of complaints can be checked. Created with the staffing command.
INSERT INTO public.staff_portfolios (user_id, regulator_id, regulatory_function_id, status, notes)
SELECT u, '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece', '4a3492aa-c0c6-41e8-b4b0-04bae0b7b575', 'active',
       'QA-B1 complaints portfolio for certification testing'
  FROM (VALUES ('00000000-0000-4000-8000-000000001406'::uuid), ('00000000-0000-4000-8000-000000001407'::uuid)) v(u)
 WHERE NOT EXISTS (SELECT 1 FROM public.staff_portfolios sp WHERE sp.user_id = v.u);

-- Final acceptance check 2026-12-22: starting records placed directly (test fixtures, this draft only).
-- A second QA-B1 Enforcement Supervisor (independent publication authoriser) and one for another regulator.
INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by)
SELECT u, r.id, 'active', '00000000-0000-4000-8000-000000000001'
FROM (VALUES ('00000000-0000-4000-8000-000000001402'::uuid), ('00000000-0000-4000-8000-000000001404'::uuid)) AS x(u)
JOIN public.sec_roles r ON r.key = 'enforcement_supervisor'
ON CONFLICT (user_id, role_id) DO NOTHING;
-- An enforcement case awaiting its decision (notice issued, representations and evidence review complete).
INSERT INTO public.enforcement_actions (id, entity_id, case_number, enforcement_type, date_opened, status, stage, severity, description, findings,
  source_kind, source_reference, referred_by, referred_at, referral_reason, opened_by, legal_basis,
  notice_issued_at, notice_reference, notice_recipient, notice_dispatch_method, representation_deadline, representations_closed_at,
  evidence_review_at, evidence_review_note)
VALUES ('00000000-0000-4000-8000-0000000014e3','00000000-0000-4000-8000-0000000014b1','ENF-2026-00003','monetary_penalty','2026-11-20','response_received','DECISION','high',
  'Late correction of the published fee schedule after a supervisory finding.','The institution continued to publish an incorrect fee schedule after the remediation date.',
  'EXAMINATION_FINDING','SF-2026-00003','00000000-0000-4000-8000-000000001403','2026-11-20T10:00:00Z','Remediation action overdue and escalated without correction.','00000000-0000-4000-8000-000000001403','Financial Services Regulations, section on disclosure of fees',
  '2026-11-25T10:00:00Z','EN-2026-0003','Soufriere Credit Services Ltd','registered post','2026-12-10','2026-12-11T09:00:00Z',
  '2026-12-15T09:00:00Z','Representations considered; the published schedule remained incorrect on the review date.')
ON CONFLICT (id) DO NOTHING;

-- Module 15 redress journey (2026-12-23): the QA-B1 regulator needs a published jurisdiction rule set
-- before a complaint can be assessed. Configuration only, copied from the platform's initial set
-- and its factor list; no complaint record is placed here.
INSERT INTO public.complaint_jurisdiction_rule_sets (id, regulator_id, code, name, version, status, effective_from, config, change_rationale, published_at)
SELECT '00000000-0000-4000-8000-0000000015a1', '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece', 'QAB1_CONSUMER_COMPLAINT',
       'QA-B1 consumer complaint jurisdiction rules', 1, 'DRAFT', '2026-12-01', rs.config,
       'Certification testing rule set for the QA-B1 regulator', '2026-12-01T00:00:00Z'
  FROM public.complaint_jurisdiction_rule_sets rs WHERE rs.id = '87423bee-9b8f-4431-bf20-91ef8074c6b6'
ON CONFLICT (id) DO NOTHING;
INSERT INTO public.complaint_jurisdiction_rule_set_factors (rule_set_id, factor_code, requirement, expected_result, guidance, legal_basis, policy_basis, parameters, sort_order)
SELECT '00000000-0000-4000-8000-0000000015a1', f.factor_code, f.requirement, f.expected_result, f.guidance, f.legal_basis, f.policy_basis, f.parameters, f.sort_order
  FROM public.complaint_jurisdiction_rule_set_factors f
 WHERE f.rule_set_id = '00eaed84-83b8-4e6e-b30b-26aa32abf03f'
   AND NOT EXISTS (SELECT 1 FROM public.complaint_jurisdiction_rule_set_factors x WHERE x.rule_set_id = '00000000-0000-4000-8000-0000000015a1');
-- Factors can only be added while the set is a draft; it is published once they are in place.
UPDATE public.complaint_jurisdiction_rule_sets SET status = 'PUBLISHED'
 WHERE id = '00000000-0000-4000-8000-0000000015a1' AND status = 'DRAFT';

-- The other regulator's conduct supervisor works for that regulator only, so "out-of-regulator"
-- refusals on complaint outcome and redress can be checked (same staffing record as above).
INSERT INTO public.staff_portfolios (user_id, regulator_id, regulatory_function_id, status, notes)
SELECT '00000000-0000-4000-8000-000000001413', '8dd8ac87-4e11-4a6b-8991-bf88cb03d7c3', '4a3492aa-c0c6-41e8-b4b0-04bae0b7b575', 'active',
       'Complaints portfolio of the other regulator for certification testing'
 WHERE NOT EXISTS (SELECT 1 FROM public.staff_portfolios sp WHERE sp.user_id = '00000000-0000-4000-8000-000000001413');
