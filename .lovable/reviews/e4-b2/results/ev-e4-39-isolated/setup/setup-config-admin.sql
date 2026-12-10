-- EV-E4-39 isolated draft: one extra synthetic QA account to verify the working-regulator chooser for a single-regulator administrator.
-- Account created through the draft's account service (POST /auth/v1/admin/users, email_confirm true, no email sent); registered as a QA identity automatically.
-- Role granted directly because Save Roles fails (D-ISO-02); granted by the setup Super Administrator, never self-granted.
BEGIN;
UPDATE public.profiles SET user_type='employee', role='analyst', regulator_id='22ac9416-074c-458d-a837-40e26a6c9384' WHERE email='qa-iso-configadmin@qa.olras.invalid';
DELETE FROM public.user_roles WHERE role='applicant' AND user_id='1c0371c5-3d9d-4f0e-a1bc-0c2dca702246';
INSERT INTO public.user_roles (user_id, role) VALUES ('1c0371c5-3d9d-4f0e-a1bc-0c2dca702246','analyst') ON CONFLICT DO NOTHING;
INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by) VALUES ('1c0371c5-3d9d-4f0e-a1bc-0c2dca702246','1b90afe3-c17b-4904-ae91-bb8e26f949a3','active','a6b7cad6-faae-4f47-bfea-58b324641c41'); -- System Administrator
INSERT INTO public.user_dynamic_roles (user_id, role_id) VALUES ('1c0371c5-3d9d-4f0e-a1bc-0c2dca702246','1b90afe3-c17b-4904-ae91-bb8e26f949a3') ON CONFLICT DO NOTHING;
UPDATE public.profiles SET role_id='1b90afe3-c17b-4904-ae91-bb8e26f949a3' WHERE id='1c0371c5-3d9d-4f0e-a1bc-0c2dca702246';
DELETE FROM public.user_roles WHERE role='applicant' AND user_id='1c0371c5-3d9d-4f0e-a1bc-0c2dca702246';
COMMIT;

-- Correction (same session): the System Administrator role is mirrored to the Super Administrator level, which is more than this
-- persona needs. Replaced by the "Insurance Regulator" role (fees, forms and returns configuration; no explicit scope -> own regulator).
BEGIN;
DELETE FROM public.sec_user_roles WHERE user_id='1c0371c5-3d9d-4f0e-a1bc-0c2dca702246' AND role_id='1b90afe3-c17b-4904-ae91-bb8e26f949a3';
DELETE FROM public.user_dynamic_roles WHERE user_id='1c0371c5-3d9d-4f0e-a1bc-0c2dca702246' AND role_id='1b90afe3-c17b-4904-ae91-bb8e26f949a3';
INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by) VALUES ('1c0371c5-3d9d-4f0e-a1bc-0c2dca702246','cf425653-646c-4d8e-83b7-67fc07d4bb47','active','a6b7cad6-faae-4f47-bfea-58b324641c41');
INSERT INTO public.user_dynamic_roles (user_id, role_id) VALUES ('1c0371c5-3d9d-4f0e-a1bc-0c2dca702246','cf425653-646c-4d8e-83b7-67fc07d4bb47') ON CONFLICT DO NOTHING;
UPDATE public.profiles SET role_id='cf425653-646c-4d8e-83b7-67fc07d4bb47', role='analyst' WHERE id='1c0371c5-3d9d-4f0e-a1bc-0c2dca702246';
DELETE FROM public.user_roles WHERE user_id='1c0371c5-3d9d-4f0e-a1bc-0c2dca702246' AND role IN ('super_admin','applicant');
INSERT INTO public.user_roles (user_id, role) VALUES ('1c0371c5-3d9d-4f0e-a1bc-0c2dca702246','analyst') ON CONFLICT DO NOTHING;
COMMIT;
