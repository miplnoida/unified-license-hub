-- Applicants may change only their own profile details and second-factor switch.
-- Row scope stays with the existing pre_license_users_update_self policy (id = auth.uid());
-- email, entity_name, taxonomy and status remain non-writable from the browser.
-- Rollback: REVOKE UPDATE (full_name, phone, department, bio, avatar_url, two_factor_enabled)
--           ON public.pre_license_users FROM authenticated;
GRANT UPDATE (full_name, phone, department, bio, avatar_url, two_factor_enabled)
  ON public.pre_license_users TO authenticated;