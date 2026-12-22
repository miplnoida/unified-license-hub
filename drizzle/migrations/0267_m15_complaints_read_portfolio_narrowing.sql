-- Complaint rows: an officer whose staffing portfolio limits them to particular regulators
-- reads only those regulators' complaints (the commands already refuse; the list did not).
-- Officers without a portfolio, complainants, creators and institution users are unaffected.
CREATE OR REPLACE FUNCTION public.complaint_read_within_portfolio(_uid uuid, _regulator_id uuid, _licensee_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
  SELECT public.staff_portfolio_allows(
           _uid, _regulator_id, public.regulatory_function_for_module('complaint_management'),
           (SELECT l.sector_id FROM public.licensees l WHERE l.id = _licensee_id),
           (SELECT l.sub_sector_id FROM public.licensees l WHERE l.id = _licensee_id),
           _licensee_id);
$fn$;
REVOKE ALL ON FUNCTION public.complaint_read_within_portfolio(uuid, uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.complaint_read_within_portfolio(uuid, uuid, uuid) TO authenticated, service_role;

DROP POLICY IF EXISTS complaints_select_portfolio_narrowing ON public.complaints;
CREATE POLICY complaints_select_portfolio_narrowing ON public.complaints
  AS RESTRICTIVE FOR SELECT TO authenticated
  USING (
    public.is_super_admin(auth.uid())
    OR complainant_id = auth.uid()
    OR (internal_created_by IS NOT NULL AND internal_created_by = auth.uid())
    OR NOT public.is_internal_staff(auth.uid())
    OR public.complaint_read_within_portfolio(auth.uid(), regulator_id, licensee_id)
  );
