-- Removes only the nine temporary QA assignments added on 2026-12-01; original QA roles stay.
DELETE FROM public.sec_user_roles ur
USING auth.users u, public.sec_roles r
WHERE ur.user_id = u.id AND ur.role_id = r.id AND ur.created_at >= '2026-12-01 06:50+00'
  AND (u.email, r.key) IN (
  ('qa-e1-officer@qa.olras.invalid','fit_proper_officer'),
  ('qa-e1-officer@qa.olras.invalid','enforcement_officer'),
  ('qa-e1-approver@qa.olras.invalid','prudential_supervisor'),
  ('qa-e1-approver@qa.olras.invalid','fit_proper_supervisor'),
  ('qa-e1-approver@qa.olras.invalid','returns_supervisor'),
  ('qa-e1-analyst@qa.olras.invalid','conduct_analyst'),
  ('qa-e1-analyst@qa.olras.invalid','regulatory_analyst'),
  ('qa-e1-analyst@qa.olras.invalid','returns_officer'),
  ('qa-e1-analyst@qa.olras.invalid','correspondence_officer'));

DELETE FROM public.sec_user_roles WHERE user_id='c4164d3b-2cd0-4d46-9a72-489d3cb879f6' AND role_id=(SELECT id FROM public.sec_roles WHERE key='inspector');
DELETE FROM public.sec_user_roles WHERE user_id='6350bd7b-1948-4b04-b116-6bf7848eb9e3' AND role_id=(SELECT id FROM public.sec_roles WHERE key='enforcement_supervisor');
