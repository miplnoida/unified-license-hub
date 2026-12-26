-- Licence and institution lists use the once-per-request record lists of 08. Compared for every account
-- against can_read_license / can_read_licensee before this change (see README in this folder).
ALTER POLICY licenses_read ON public.licenses USING (
  (SELECT public.license_read_all((SELECT auth.uid()))) OR id = ANY ((SELECT public.license_readable_ids((SELECT auth.uid())))::uuid[]));
ALTER POLICY licensees_read ON public.licensees USING (
  (SELECT public.licensee_read_all((SELECT auth.uid()))) OR id = ANY ((SELECT public.licensee_readable_ids((SELECT auth.uid())))::uuid[]));
