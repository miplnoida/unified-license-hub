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
      (SELECT f.entity_id FROM public.return_filing_form_requirements q JOIN public.return_filing_versions w ON w.id = q.return_filing_version_id JOIN public.return_filings f ON f.id = w.return_filing_id WHERE q.id = v),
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
