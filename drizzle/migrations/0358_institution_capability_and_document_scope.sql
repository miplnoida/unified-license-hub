-- 1. A portal right counts only for an institution the person belongs to.
CREATE OR REPLACE FUNCTION public.external_user_belongs_to_entity(_user uuid, _entity uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT _user IS NOT NULL AND _entity IS NOT NULL AND (
   EXISTS (SELECT 1 FROM public.external_user_entity_ids(_user) x WHERE x = _entity)
   OR EXISTS (SELECT 1 FROM public.entity_user_memberships m WHERE m.user_id = _user AND m.entity_id = _entity
               AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))
   OR public.can_user_access_licensee(_user, _entity, NULL)
   OR EXISTS (SELECT 1 FROM public.licensees l WHERE l.id = _entity AND l.applicant_id = _user));
$function$;
REVOKE ALL ON FUNCTION public.external_user_belongs_to_entity(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.external_user_belongs_to_entity(uuid, uuid) TO service_role;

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

  RETURN public.sec_has_permission(_user_id, v_module, v_action)
     AND (_entity_id IS NULL OR public.external_user_belongs_to_entity(_user_id, _entity_id));
END;
$function$;

-- A complainant is not a member of the institution they complain about: ownership of the complaint is the test.
CREATE OR REPLACE FUNCTION public.external_can_access_complaint_values(_user_id uuid, _complainant_id uuid, _license_holder_id uuid, _capability text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _complainant_id = _user_id
     AND public.has_portal_capability(_user_id, NULL, 'complaints'::public.portal_area, _capability);
$function$;

-- 2. This rule added access for every account without an institution role; it now only adds the stated capabilities.
ALTER POLICY external_file_uploads_select_capability_gate ON public.file_uploads USING (
  public.external_can_access_document_ref(auth.uid(), entity_type, public.safe_uuid(entity_id), 'can_view_status'::text)
  OR public.external_can_access_document_ref(auth.uid(), entity_type, public.safe_uuid(entity_id), 'can_submit_returns'::text)
  OR public.external_can_access_document_ref(auth.uid(), entity_type, public.safe_uuid(entity_id), 'can_submit_complaints'::text)
  OR (lower(COALESCE(entity_type, ''::text)) = ANY (ARRAY['rfi_response'::text, 'application_rfi_response'::text, 'rfi'::text, 'application_rfi'::text])
      AND public.external_can_upload_document_ref(auth.uid(), entity_type, public.safe_uuid(entity_id))));

-- 3. Document details follow the record they were filed on.
CREATE OR REPLACE FUNCTION public.document_source_in_scope(_user uuid, _type text, _id text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE t text := lower(COALESCE(_type,'')); v uuid := public.safe_uuid(_id); ent uuid; dom text; app uuid; ass uuid; ind uuid; reg uuid; found_row boolean := false;
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  -- Outside users keep their own document rules; an unlinked upload has no record to follow.
  IF v IS NULL OR NOT public.is_internal_staff(_user) OR public.is_super_admin(_user) OR t LIKE 'aml%' THEN RETURN true; END IF;

  IF t IN ('application','applications','pre_application','post_application','pre_license_application','post_license_application','form_submission') THEN
    RETURN public.application_link_within_responsibility(_user, v);
  ELSIF t IN ('rfi','application_rfi') THEN
    SELECT r.application_id INTO app FROM public.application_rfis r WHERE r.id = v;
    RETURN public.application_link_within_responsibility(_user, app);
  ELSIF t IN ('rfi_response','application_rfi_response') THEN
    SELECT r.application_id INTO app FROM public.application_rfi_items i JOIN public.application_rfis r ON r.id = i.rfi_id WHERE i.id = v;
    RETURN public.application_link_within_responsibility(_user, app);
  ELSIF t IN ('payment','payments') THEN
    SELECT p.application_id INTO app FROM public.payments p WHERE p.id = v;
    RETURN public.application_link_within_responsibility(_user, app);
  ELSIF t LIKE 'examination%' OR t = 'inspection' THEN
    SELECT e.entity_id, e.domain_code, true INTO ent, dom, found_row FROM public.examinations e WHERE e.id = COALESCE(
      CASE t WHEN 'examination_data_request' THEN (SELECT x.examination_id FROM public.examination_data_requests x WHERE x.id = v)
             WHEN 'examination_workpaper'    THEN (SELECT x.examination_id FROM public.examination_workpapers x WHERE x.id = v)
             WHEN 'examination_report'       THEN (SELECT x.examination_id FROM public.examination_reports x WHERE x.id = v)
             WHEN 'examination_finding'      THEN (SELECT x.examination_id FROM public.examination_findings x WHERE x.id = v)
      END, v);
    IF NOT COALESCE(found_row,false) THEN RETURN public.has_permission(_user,'inspection_management','view'); END IF;
    IF upper(COALESCE(dom,'PRUDENTIAL')) IN ('AML_CFT','AML') THEN RETURN public.has_permission(_user,'inspection_management','view'); END IF;
    RETURN public.can_read_examination_in_domain(_user, ent, dom);
  ELSIF t LIKE 'return%' OR t = 'compliance_return' THEN
    SELECT COALESCE(
      (SELECT f.entity_id FROM public.return_filings f WHERE f.id = v),
      (SELECT f.entity_id FROM public.return_filing_form_requirements q JOIN public.return_filings f ON f.id = q.filing_id WHERE q.id = v),
      (SELECT COALESCE(f.entity_id, f.on_behalf_of_licensee_id) FROM public.returns_filed f WHERE f.id = v)) INTO ent;
    RETURN ent IS NULL OR public.module_entity_in_scope(_user, ent, ARRAY['returns_management']);
  ELSIF t IN ('complaint','complaints','complaint_rfi') THEN
    SELECT c.regulator_id, c.licensee_id, true INTO reg, ent, found_row FROM public.complaints c
     WHERE c.id = COALESCE((SELECT q.complaint_id FROM public.complaint_rfis q WHERE t = 'complaint_rfi' AND q.id = v), v);
    RETURN NOT COALESCE(found_row,false) OR public.complaint_read_within_portfolio(_user, reg, ent);
  ELSIF t LIKE 'fp\_%' OR t LIKE 'fit_and_proper%' THEN
    SELECT x.id INTO ass FROM public.fp_assessments x WHERE x.id = v;
    SELECT x.assessment_id INTO ass FROM public.fp_determinations x WHERE ass IS NULL AND x.id = v;
    IF ass IS NOT NULL THEN RETURN public.fp_staff_covers_assessment(_user, ass); END IF;
    SELECT COALESCE((SELECT x.id FROM public.fp_individuals x WHERE x.id = v),(SELECT x.individual_id FROM public.fp_findings x WHERE x.id = v),
                    (SELECT x.individual_id FROM public.fp_conditions x WHERE x.id = v),(SELECT x.individual_id FROM public.fp_appeals x WHERE x.id = v)) INTO ind;
    RETURN ind IS NULL OR public.fp_staff_covers_individual(_user, ind);
  ELSIF t LIKE 'enforcement%' THEN
    SELECT x.entity_id INTO ent FROM public.enforcement_actions x WHERE x.id = v;
    RETURN ent IS NULL OR public.can_read_enforcement(_user, ent);
  ELSIF t LIKE 'prudential%' THEN
    SELECT COALESCE((SELECT x.entity_id FROM public.prudential_assessments x WHERE x.id = v),(SELECT x.entity_id FROM public.prudential_actions x WHERE x.id = v)) INTO ent;
    RETURN ent IS NULL OR public.supervision_entity_in_scope(_user, ent, 'PRUDENTIAL');
  ELSIF t LIKE 'conduct%' THEN
    SELECT COALESCE((SELECT x.licensee_id FROM public.conduct_investigations x WHERE x.id = v),(SELECT x.licensee_id FROM public.conduct_interviews x WHERE x.id = v),
                    (SELECT x.licensee_id FROM public.conduct_alerts x WHERE x.id = v)) INTO ent;
    RETURN ent IS NULL OR public.supervision_entity_in_scope(_user, ent, 'CONDUCT');
  ELSIF t IN ('supervisory_finding','supervisory_remediation_action') THEN
    SELECT f.entity_id, f.domain_code INTO ent, dom FROM public.supervisory_finding f
     WHERE f.id = COALESCE((SELECT r.finding_id FROM public.supervisory_remediation_action r WHERE r.id = v), v);
    RETURN ent IS NULL OR public.supervision_entity_in_scope(_user, ent, dom);
  ELSIF t IN ('thematic_review','thematic_review_action') THEN
    SELECT COALESCE((SELECT a.review_id FROM public.thematic_review_actions a WHERE a.id = v),(SELECT r.id FROM public.thematic_reviews r WHERE r.id = v)) INTO ass;
    RETURN ass IS NULL OR public.thematic_review_in_scope(_user, ass);
  ELSIF t IN ('licensee','licensees','entity','institution') THEN
    RETURN NOT EXISTS (SELECT 1 FROM public.licensees l WHERE l.id = v) OR public.institution_in_scope(_user, v, 'case');
  ELSIF t IN ('license','licenses','licence') THEN
    RETURN NOT EXISTS (SELECT 1 FROM public.licenses l WHERE l.id = v) OR public.license_case_in_scope(_user, v);
  END IF;
  RETURN true;
END $function$;
REVOKE ALL ON FUNCTION public.document_source_in_scope(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.document_source_in_scope(uuid, text, text) TO authenticated, service_role;

CREATE POLICY document_follows_record ON public.file_uploads AS RESTRICTIVE FOR SELECT TO authenticated
  USING (uploaded_by = (SELECT auth.uid()) OR public.document_source_in_scope((SELECT auth.uid()), entity_type, entity_id::text));
CREATE POLICY document_follows_record ON public.document_groups AS RESTRICTIVE FOR SELECT TO authenticated
  USING (owner_id = (SELECT auth.uid()) OR public.document_source_in_scope((SELECT auth.uid()), entity_type, entity_id::text));
CREATE POLICY document_follows_record ON public.documents AS RESTRICTIVE FOR SELECT TO authenticated
  USING (uploaded_by = (SELECT auth.uid()) OR public.document_source_in_scope((SELECT auth.uid()), entity_type, entity_id::text));

-- The file itself follows the same rule as its details.
CREATE OR REPLACE FUNCTION public.institution_file_within_scope(_user uuid, _name text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT NOT EXISTS(SELECT 1 FROM public.file_uploads f WHERE f.file_path=_name AND NOT public.document_source_in_scope(_user, f.entity_type, f.entity_id::text))
    AND (public.institution_scope_open(_user,'case') OR NOT EXISTS(SELECT 1 FROM public.file_uploads f WHERE f.file_path=_name AND public.safe_uuid(f.entity_id::text) IS NOT NULL AND (
    (lower(f.entity_type) IN ('licensee','entity','institution') AND NOT public.institution_in_scope(_user,public.safe_uuid(f.entity_id::text),'case'))
    OR (lower(f.entity_type) IN ('license','licence') AND NOT public.license_case_in_scope(_user,public.safe_uuid(f.entity_id::text)))))) $function$;

-- Prudential staff who may read an examination see the documents filed on it (the record rule above still applies).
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
      THEN public.has_permission(_user,'inspection_management','view') OR public.has_permission(_user,'prudential_supervision','view')
    WHEN _entity_type LIKE 'fp_%' OR _entity_type LIKE 'fit_and_proper%'
      THEN public.has_permission(_user,'fit_and_proper','view')
    WHEN _entity_type LIKE 'enforcement%'
      THEN public.has_permission(_user,'enforcement_management','view')
    ELSE false END;
END $function$;