# Applicant profile and Two-Factor saving — 2026-12-15

Cause: `authenticated` held only SELECT on `public.pre_license_users`, so the Profile page's own-row updates
(Two-Factor switch, name/phone/department/bio, photo) were refused with "permission denied for table pre_license_users".

Change (owner approved "Two-Factor and profile details"): `drizzle/migrations/0118_applicant_self_profile_update.sql`

    GRANT UPDATE (full_name, phone, department, bio, avatar_url, two_factor_enabled)
      ON public.pre_license_users TO authenticated;

Rollback:

    REVOKE UPDATE (full_name, phone, department, bio, avatar_url, two_factor_enabled)
      ON public.pre_license_users FROM authenticated;

Unchanged: row scope (`pre_license_users_update_self`, id = auth.uid()), switch-off guard trigger,
email / entity_name / taxonomy / status stay non-writable.

Read-only check after apply: has_column_privilege → two_factor_enabled, full_name, avatar_url = true; status, email = false.
Writers of this table in the browser: `src/pages/Profile.tsx` only (three paths). Not clicked through signed in.
