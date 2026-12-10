-- EV-E4-39 isolated draft: direct account setup (no secrets)
UPDATE public.profiles SET user_type='employee', role='super_admin'       WHERE email='qa-iso-superadmin@qa.olras.invalid';
UPDATE public.profiles SET user_type='employee', role='licensing_officer' WHERE email='qa-iso-reviewer@qa.olras.invalid';
UPDATE public.profiles SET user_type='employee', role='supervisor'        WHERE email='qa-iso-approver@qa.olras.invalid';
UPDATE public.profiles SET user_type='employee', role='analyst'           WHERE email='qa-iso-finance@qa.olras.invalid';
DELETE FROM public.user_roles WHERE role='applicant' AND user_id IN (SELECT id FROM public.profiles WHERE email IN ('qa-iso-superadmin@qa.olras.invalid','qa-iso-reviewer@qa.olras.invalid','qa-iso-approver@qa.olras.invalid','qa-iso-finance@qa.olras.invalid'));
INSERT INTO public.user_roles (user_id, role) SELECT id, 'super_admin' FROM public.profiles WHERE email='qa-iso-superadmin@qa.olras.invalid';
