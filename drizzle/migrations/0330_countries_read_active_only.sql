DROP POLICY IF EXISTS "Public read countries" ON public.countries;
DROP POLICY IF EXISTS "Auth read countries" ON public.countries;

-- Signed-out registration needs the active list only (same rule as public.states).
CREATE POLICY "Visitors read active countries" ON public.countries
  FOR SELECT TO anon
  USING (status = 'active');

-- Staff keep withdrawn countries so historic records still show the country name.
CREATE POLICY "Signed-in users read active countries" ON public.countries
  FOR SELECT TO authenticated
  USING (status = 'active' OR (SELECT public.is_internal_staff((SELECT auth.uid()))));

REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON public.countries FROM anon;