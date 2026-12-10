-- EV-E4-39 isolated draft: Finance verifier. The role screen cannot tick "Verify payments" (defect D-ISO-03) and cannot save role grants (D-ISO-02).
INSERT INTO public.sec_role_permissions (role_id, permission_id, created_by) VALUES
 ('b9587e37-91b1-4e9e-8ef3-3a6c6b4265e5','7eb0986b-e93b-4e3b-9f0b-c6c87c442fbf','a6b7cad6-faae-4f47-bfea-58b324641c41'); -- Finance Verification Officer: fee_management.verify_payment
INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by) VALUES
 ('75248d50-2b98-494e-b777-7b4a1f7f70b1','b9587e37-91b1-4e9e-8ef3-3a6c6b4265e5','active','a6b7cad6-faae-4f47-bfea-58b324641c41');
INSERT INTO public.user_dynamic_roles (user_id, role_id) SELECT '75248d50-2b98-494e-b777-7b4a1f7f70b1','b9587e37-91b1-4e9e-8ef3-3a6c6b4265e5' WHERE EXISTS (SELECT 1 FROM public.roles WHERE id='b9587e37-91b1-4e9e-8ef3-3a6c6b4265e5') ON CONFLICT DO NOTHING;
INSERT INTO public.user_roles (user_id, role) VALUES ('75248d50-2b98-494e-b777-7b4a1f7f70b1','analyst') ON CONFLICT DO NOTHING;
DELETE FROM public.user_roles WHERE role='applicant' AND user_id='75248d50-2b98-494e-b777-7b4a1f7f70b1';
UPDATE public.profiles SET role_id='b9587e37-91b1-4e9e-8ef3-3a6c6b4265e5' WHERE id='75248d50-2b98-494e-b777-7b4a1f7f70b1';
