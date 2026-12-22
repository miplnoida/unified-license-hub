-- Rollback for 0197: restores the earlier term-history read rule.
DROP POLICY IF EXISTS license_terms_read ON public.license_terms;
CREATE POLICY license_terms_read ON public.license_terms
  FOR SELECT TO authenticated
  USING (
    public.is_super_admin(auth.uid())
    OR public.has_permission(auth.uid(), 'license_management'::text, 'view'::text)
    OR EXISTS (SELECT 1 FROM public.licenses l WHERE l.id = license_terms.license_id AND l.holder_id = auth.uid())
  );
