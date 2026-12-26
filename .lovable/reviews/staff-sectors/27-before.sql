CREATE OR REPLACE FUNCTION public.dms_staff_reads_source(_user uuid, _entity_type text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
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
END $function$
;
CREATE OR REPLACE FUNCTION public.has_portal_capability(_user_id uuid, _entity_id uuid, _area portal_area, _capability text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_module text;
  v_action text;
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;
  IF auth.uid() IS NOT NULL AND auth.uid() <> _user_id AND NOT public.is_internal_staff_user(auth.uid()) THEN
    RETURN false;
  END IF;
  IF public.is_internal_staff_user(_user_id) OR public.has_role(_user_id, 'super_admin'::app_role) THEN
    RETURN true;
  END IF;

  v_module := CASE _area
    WHEN 'licensing'        THEN 'licensing'
    WHEN 'returns'          THEN 'returns_management'
    WHEN 'complaints'       THEN 'complaint_management'
    WHEN 'fp_declarations'  THEN 'fit_and_proper'
  END;

  v_action := CASE _capability
    WHEN 'can_submit'                  THEN 'submit'
    WHEN 'can_submit_returns'          THEN 'submit'
    WHEN 'can_submit_complaints'       THEN 'submit'
    WHEN 'can_submit_fp_declarations'  THEN 'submit'
    WHEN 'can_upload_documents'        THEN 'upload_documents'
    WHEN 'can_view_status'             THEN 'view_status'
    WHEN 'can_respond_rfi'             THEN 'respond_rfi'
    ELSE _capability
  END;

  RETURN public.sec_has_permission(_user_id, v_module, v_action);
END;
$function$
;
CREATE OR REPLACE FUNCTION public.external_can_access_complaint_values(_user_id uuid, _complainant_id uuid, _license_holder_id uuid, _capability text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _complainant_id = _user_id
     AND (
       (_license_holder_id IS NULL AND public.has_portal_capability(_user_id, NULL, 'complaints'::public.portal_area, _capability))
       OR (_license_holder_id IS NOT NULL AND public.has_portal_capability(_user_id, _license_holder_id, 'complaints'::public.portal_area, _capability))
     );
$function$
;
ALTER POLICY external_file_uploads_select_capability_gate ON public.file_uploads USING (((NOT has_external_role(auth.uid())) OR external_can_access_document_ref(auth.uid(), entity_type, safe_uuid(entity_id), 'can_view_status'::text) OR external_can_access_document_ref(auth.uid(), entity_type, safe_uuid(entity_id), 'can_submit_returns'::text) OR external_can_access_document_ref(auth.uid(), entity_type, safe_uuid(entity_id), 'can_submit_complaints'::text) OR ((lower(COALESCE(entity_type, ''::text)) = ANY (ARRAY['rfi_response'::text, 'application_rfi_response'::text, 'rfi'::text, 'application_rfi'::text])) AND external_can_upload_document_ref(auth.uid(), entity_type, safe_uuid(entity_id)))));
