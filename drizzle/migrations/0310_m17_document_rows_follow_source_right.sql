-- Module 17 (T17-03): a document record is readable directly only by its owner, by someone the
-- document rule lets see it (scope and sensitivity), or by staff holding the view right of the
-- process the document came from. A general document right no longer opens every row.
CREATE OR REPLACE FUNCTION public.dms_staff_reads_source(_user uuid, _entity_type text)
 RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL OR NOT public.is_internal_staff(_user) THEN RETURN false; END IF;
  RETURN CASE
    WHEN _entity_type IN ('application','form_submission','registration')
      THEN public.has_permission(_user,'application_management','view')
    WHEN _entity_type = 'post_license_application'
      THEN public.has_permission(_user,'application_management','view') OR public.has_permission(_user,'license_management','view')
    WHEN _entity_type IN ('return_filing_requirement','return_filing','return')
      THEN public.has_permission(_user,'returns_management','view')
    WHEN _entity_type LIKE 'prudential%'
      THEN public.has_permission(_user,'prudential_supervision','view')
    WHEN _entity_type LIKE 'complaint%'
      THEN public.has_permission(_user,'complaint_management','view')
    WHEN _entity_type LIKE 'examination%' OR _entity_type = 'inspection'
      THEN public.has_permission(_user,'inspection_management','view')
    WHEN _entity_type LIKE 'fp_%' OR _entity_type LIKE 'fit_and_proper%'
      THEN public.has_permission(_user,'fit_and_proper','view')
    WHEN _entity_type LIKE 'enforcement%'
      THEN public.has_permission(_user,'enforcement_management','view')
    ELSE false END;
END $function$;
REVOKE ALL ON FUNCTION public.dms_staff_reads_source(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dms_staff_reads_source(uuid, text) TO authenticated, service_role;

DROP POLICY IF EXISTS doc_groups_select_own_or_staff ON public.document_groups;
CREATE POLICY doc_groups_select_own_or_staff ON public.document_groups FOR SELECT TO authenticated
  USING (
    CASE WHEN disposition_status = 'disposed'
      THEN public.is_super_admin(auth.uid()) OR public.dms_has('manage_retention')
      ELSE owner_id = auth.uid()
        OR public.dms_staff_reads_source(auth.uid(), entity_type)
        OR public.dms_can_view_document(id)
    END);

DROP FUNCTION IF EXISTS public.dms_staff_module_reader(uuid);
