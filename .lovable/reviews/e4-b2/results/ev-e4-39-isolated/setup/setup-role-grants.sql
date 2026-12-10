-- EV-E4-39 isolated draft: role grants made directly because Employee Management > Edit roles > Save Roles fails (defect D-ISO-02).
-- Granted by the setup Super Administrator (assigned_by), never self-granted. Mirrors the statements inside sec_assign_user_roles.
INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by) VALUES
 ('b7746c72-9161-4c4a-b284-b7f430c2f483','745d7e65-6d87-4014-9b7f-0cc9d07d0054','active','a6b7cad6-faae-4f47-bfea-58b324641c41'),  -- reviewer: Licensing Officer
 ('f56d0212-aea9-45a8-8e69-b56d33633fc7','b5c0d563-3923-4164-88d3-4b93bdb45509','active','a6b7cad6-faae-4f47-bfea-58b324641c41'); -- approver: Approver/Decision-Maker
INSERT INTO public.user_dynamic_roles (user_id, role_id) VALUES
 ('b7746c72-9161-4c4a-b284-b7f430c2f483','745d7e65-6d87-4014-9b7f-0cc9d07d0054'),
 ('f56d0212-aea9-45a8-8e69-b56d33633fc7','b5c0d563-3923-4164-88d3-4b93bdb45509') ON CONFLICT DO NOTHING;
INSERT INTO public.user_roles (user_id, role) VALUES
 ('b7746c72-9161-4c4a-b284-b7f430c2f483','licensing_officer'),
 ('f56d0212-aea9-45a8-8e69-b56d33633fc7','admin') ON CONFLICT DO NOTHING;
UPDATE public.profiles SET role_id='745d7e65-6d87-4014-9b7f-0cc9d07d0054' WHERE id='b7746c72-9161-4c4a-b284-b7f430c2f483';
UPDATE public.profiles SET role_id='b5c0d563-3923-4164-88d3-4b93bdb45509', role='admin' WHERE id='f56d0212-aea9-45a8-8e69-b56d33633fc7';
-- the role-mirroring trigger re-added the legacy 'applicant' level to the two staff accounts; removed again
DELETE FROM public.user_roles WHERE role='applicant' AND user_id IN ('b7746c72-9161-4c4a-b284-b7f430c2f483','f56d0212-aea9-45a8-8e69-b56d33633fc7');
