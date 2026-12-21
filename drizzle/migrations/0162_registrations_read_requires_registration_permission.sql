-- DEF-E3-119 (owner approved 2026-12-21): staff read registration records only when they hold
-- the registration view permission, instead of by older base staff type.
-- Applicants keep reading their own registration through the separate own-record rule.
DROP POLICY IF EXISTS "Internal staff read all registrations" ON public.registrations;
CREATE POLICY "Internal staff read all registrations" ON public.registrations
  FOR SELECT TO authenticated
  USING (
    public.is_super_admin((select auth.uid()))
    OR (
      public.sec_is_internal_user((select auth.uid()))
      AND public.has_permission((select auth.uid()), 'registration_management', 'view')
    )
  );