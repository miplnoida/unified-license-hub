-- E3 temporary QA role assignments (owner approved 2026-12-01 06:50 UTC). Existing standard roles only; no role definition changed.
-- BEFORE: qa-e1-officer = licensing_officer; qa-e1-approver = approver_decision_maker_b5c0d563; qa-e1-analyst = licensing_analyst;
--         qa-e1-supervisor = executive_supervisor (untouched); qa-e3-applicant = applicant; qa-e3-reg1 = none. Legacy roles untouched.
INSERT INTO public.sec_user_roles (user_id, role_id, status, effective_from)
SELECT u.id, r.id, 'active', now()
FROM (VALUES
  ('qa-e1-officer@qa.olras.invalid','fit_proper_officer'),
  ('qa-e1-officer@qa.olras.invalid','enforcement_officer'),
  ('qa-e1-approver@qa.olras.invalid','prudential_supervisor'),
  ('qa-e1-approver@qa.olras.invalid','fit_proper_supervisor'),
  ('qa-e1-approver@qa.olras.invalid','returns_supervisor'),
  ('qa-e1-analyst@qa.olras.invalid','conduct_analyst'),
  ('qa-e1-analyst@qa.olras.invalid','regulatory_analyst'),
  ('qa-e1-analyst@qa.olras.invalid','returns_officer'),
  ('qa-e1-analyst@qa.olras.invalid','correspondence_officer')
) AS v(email, role_key)
JOIN auth.users u ON u.email = v.email
JOIN public.sec_roles r ON r.key = v.role_key AND r.status = 'active'
WHERE NOT EXISTS (SELECT 1 FROM public.sec_user_roles x WHERE x.user_id = u.id AND x.role_id = r.id);

-- 1 Dec 2026 08:05 UTC: + qa-e1-officer = inspector (existing standard role; lead examiner must hold inspection edit to manage the examination team).
INSERT INTO public.sec_user_roles (user_id, role_id, status, effective_from)
SELECT 'c4164d3b-2cd0-4d46-9a72-489d3cb879f6', r.id, 'active', now() FROM public.sec_roles r WHERE r.key='inspector' AND r.status='active';

-- 1 Dec 2026 08:20 UTC: + qa-e1-approver = enforcement_supervisor (existing standard role; independent enforcement decision).
INSERT INTO public.sec_user_roles (user_id, role_id, status, effective_from)
SELECT '6350bd7b-1948-4b04-b116-6bf7848eb9e3', r.id, 'active', now() FROM public.sec_roles r WHERE r.key='enforcement_supervisor' AND r.status='active';
