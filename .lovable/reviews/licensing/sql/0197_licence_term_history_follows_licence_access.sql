-- Module 04 (T04-05-A): an institution user could open their licence and its conditions but the
-- term history was empty, because the term rule still expected the holder to be a person.
-- The term history now follows the same rule as the licence itself and its conditions.
DROP POLICY IF EXISTS license_terms_read ON public.license_terms;
CREATE POLICY license_terms_read ON public.license_terms
  FOR SELECT TO authenticated
  USING (
    public.is_super_admin(auth.uid())
    OR public.has_permission(auth.uid(), 'license_management'::text, 'view'::text)
    OR public.can_read_license(auth.uid(), license_id)
  );
