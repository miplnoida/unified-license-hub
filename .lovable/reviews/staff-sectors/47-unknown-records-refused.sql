-- One rule decides whether a member of staff may see a record behind a file or a notice. A record type the rule does not
-- know, a record that does not exist, or a record whose institution and regulator cannot be established is refused.
-- Outside users keep their own rules (they are checked by the portal policies, not here). AML/CFT records keep today's rule.
CREATE FUNCTION public.staff_record_in_scope(_user uuid, _type text, _id text) RETURNS boolean
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE t text := lower(COALESCE(_type,'')); v uuid := public.safe_uuid(_id); ent uuid; dom text; app uuid; reg uuid; lic uuid; x uuid; st text; people uuid[];
  conduct constant text[] := ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations'];
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF NOT public.is_internal_staff(_user) OR public.is_super_admin(_user) OR t LIKE 'aml%' THEN RETURN true; END IF;

  -- Settings and system records: they name no institution, applicant or person.
  IF t IN ('approval_workflow','escalation_rule','sla_configuration','sla_escalation_tier','engine_rule','monitoring_rule',
           'notification_template','notification_system','form_version','form_template') THEN RETURN true; END IF;

  -- A registration is known by its id or its reference; staff read registrations only with the registration view right.
  IF t = 'registration' THEN
    RETURN public.has_permission(_user,'registration_management','view')
       AND EXISTS (SELECT 1 FROM public.registrations r WHERE r.id = v OR r.registration_reference = _id);
  END IF;
  IF v IS NULL THEN RETURN false; END IF;

  -- Applications and everything filed under one.
  IF t IN ('application','applications','pre_application','post_application','pre_license_application','post_license_application','form_submission','form_field') THEN app := v;
  ELSIF t IN ('rfi','application_rfi') THEN SELECT r.application_id INTO app FROM public.application_rfis r WHERE r.id = v;
  ELSIF t IN ('rfi_response','application_rfi_response') THEN
    SELECT r.application_id INTO app FROM public.application_rfi_items i JOIN public.application_rfis r ON r.id = i.rfi_id WHERE i.id = v;
  ELSIF t IN ('payment','payments') THEN
    SELECT p.application_id, CASE WHEN p.subject_type = 'enforcement_penalty' THEN (SELECT e.entity_id FROM public.enforcement_actions e WHERE e.id = p.subject_id) END
      INTO app, ent FROM public.payments p WHERE p.id = v;
    IF app IS NULL THEN RETURN public.payment_finance_can_read(_user, v) OR (ent IS NOT NULL AND public.can_read_enforcement(_user, ent)); END IF;
  END IF;
  IF t IN ('application','applications','pre_application','post_application','pre_license_application','post_license_application','form_submission','form_field',
           'rfi','application_rfi','rfi_response','application_rfi_response','payment','payments') THEN
    RETURN EXISTS (SELECT 1 FROM public.applications a WHERE a.id = app) AND public.application_within_responsibility(_user, app);
  END IF;

  IF t LIKE 'correspondence%' THEN
    SELECT COALESCE((SELECT c.id FROM public.correspondence_threads c WHERE c.id = v),(SELECT m.thread_id FROM public.correspondence_messages m WHERE m.id = v)) INTO x;
    RETURN x IS NOT NULL AND public.correspondence_staff_in_scope(_user, x);

  ELSIF t LIKE 'fp\_%' OR t LIKE 'fit_and_proper%' THEN
    SELECT COALESCE((SELECT a.id FROM public.fp_assessments a WHERE a.id = v),(SELECT d.assessment_id FROM public.fp_determinations d WHERE d.id = v)) INTO x;
    IF x IS NOT NULL THEN RETURN public.fp_staff_covers_assessment(_user, x); END IF;
    SELECT COALESCE((SELECT i.id FROM public.fp_individuals i WHERE i.id = v),(SELECT f.individual_id FROM public.fp_findings f WHERE f.id = v),
                    (SELECT c.individual_id FROM public.fp_conditions c WHERE c.id = v),(SELECT p.individual_id FROM public.fp_appeals p WHERE p.id = v),
                    (SELECT e.individual_id FROM public.fp_monitoring_events e WHERE e.id = v),
                    (SELECT d.individual_id FROM public.fp_determinations d WHERE d.id = v)) INTO x;
    RETURN x IS NOT NULL AND public.fp_staff_covers_individual(_user, x);

  ELSIF t IN ('complaint','complaints','complaint_rfi') THEN
    SELECT c.id, c.regulator_id, c.licensee_id INTO x, reg, ent FROM public.complaints c
     WHERE c.id = COALESCE((SELECT q.complaint_id FROM public.complaint_rfis q WHERE t = 'complaint_rfi' AND q.id = v), v);
    RETURN x IS NOT NULL AND public.complaint_read_within_portfolio(_user, reg, ent);

  ELSIF t LIKE 'inspection%' OR t LIKE 'examination%' THEN
    SELECT COALESCE((SELECT q.examination_id FROM public.examination_data_requests q WHERE q.id = v),(SELECT q.examination_id FROM public.examination_workpapers q WHERE q.id = v),
                    (SELECT q.examination_id FROM public.examination_reports q WHERE q.id = v),(SELECT q.examination_id FROM public.examination_findings q WHERE q.id = v), v) INTO x;
    SELECT e.id, e.entity_id, e.domain_code INTO lic, ent, dom FROM public.examinations e WHERE e.id = x;
    IF lic IS NOT NULL THEN
      IF upper(COALESCE(dom,'PRUDENTIAL')) IN ('AML_CFT','AML') THEN RETURN public.has_permission(_user,'inspection_management','view'); END IF;
      RETURN public.can_read_examination_in_domain(_user, ent, dom);
    END IF;
    SELECT i.entity_id, ARRAY[i.lead_inspector_id, i.inspector_id] INTO ent, people FROM public.inspections i
     WHERE i.id = COALESCE((SELECT f.inspection_id FROM public.inspection_findings f WHERE f.id = v), v);
    RETURN public.module_entity_in_scope(_user, ent, ARRAY['inspection_management']) OR (ent IS NULL AND COALESCE(_user = ANY(people), false));

  ELSIF t LIKE 'return%' OR t IN ('compliance_return','reporting_period') THEN
    SELECT COALESCE(
      (SELECT f.entity_id FROM public.return_filings f WHERE f.id = v),
      (SELECT f.entity_id FROM public.return_filing_form_requirements q JOIN public.return_filing_versions w ON w.id = q.return_filing_version_id JOIN public.return_filings f ON f.id = w.return_filing_id WHERE q.id = v),
      (SELECT COALESCE(f.entity_id, f.on_behalf_of_licensee_id) FROM public.returns_filed f WHERE f.id = v),
      (SELECT o.entity_id FROM public.reporting_periods p JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id WHERE p.id = v),
      (SELECT COALESCE(c.on_behalf_of_licensee_id, public.entity_for_license(c.license_id)) FROM public.compliance_returns c WHERE c.id = v)) INTO ent;
    RETURN public.module_entity_in_scope(_user, ent, CASE WHEN t = 'compliance_return' THEN ARRAY['returns_management','compliance_management'] ELSE ARRAY['returns_management'] END);

  ELSIF t LIKE 'enforcement%' THEN
    SELECT e.id, e.entity_id INTO x, ent FROM public.enforcement_actions e WHERE e.id = v;
    RETURN x IS NOT NULL AND ent IS NOT NULL AND public.can_read_enforcement(_user, ent);

  ELSIF t IN ('payment_incident','pfmi_assessment') THEN
    SELECT o.entity_id, o.regulator_id INTO ent, reg FROM public.payment_system_operators o
     WHERE o.id = COALESCE((SELECT i.operator_id FROM public.payment_system_incidents i WHERE i.id = v),(SELECT p.operator_id FROM public.pfmi_assessments p WHERE p.id = v));
    RETURN public.can_read_payment_oversight(_user) AND (public.supervision_entity_in_scope(_user, ent, 'PRUDENTIAL')
        OR (ent IS NULL AND reg IS NOT NULL AND reg = ANY(public.module_staff_regulators(_user, ARRAY['prudential_supervision']))));

  ELSIF t LIKE 'prudential%' THEN
    SELECT q.e, q.p INTO ent, people FROM (
      SELECT a.entity_id e, NULL::uuid[] p FROM public.prudential_assessments a WHERE a.id = v
      UNION ALL SELECT a.entity_id, ARRAY[a.assigned_to, a.created_by] FROM public.prudential_actions a WHERE a.id = v
      UNION ALL SELECT a.entity_id, ARRAY[a.created_by] FROM public.prudential_escalations a WHERE a.id = v
      UNION ALL SELECT a.entity_id, NULL FROM public.prudential_stress_events a WHERE a.id = v) q LIMIT 1;
    RETURN (ent IS NOT NULL AND public.supervision_entity_in_scope(_user, ent, 'PRUDENTIAL')) OR (ent IS NULL AND COALESCE(_user = ANY(people), false));

  ELSIF t LIKE 'conduct%' THEN
    SELECT q.e, q.r, q.p INTO ent, reg, people FROM (
      SELECT i.licensee_id e, NULL::uuid r, ARRAY[i.assigned_investigator, i.opened_by] p FROM public.conduct_investigations i WHERE i.id = v
      UNION ALL SELECT i.licensee_id, NULL, NULL FROM public.conduct_interviews i WHERE i.id = v
      UNION ALL SELECT a.licensee_id, a.regulator_id, ARRAY[a.assigned_to] FROM public.conduct_alerts a WHERE a.id = v
      UNION ALL SELECT a.entity_id, NULL, ARRAY[a.created_by] FROM public.conduct_actions a WHERE a.id = v
      UNION ALL SELECT COALESCE(e.entity_id,(SELECT i.licensee_id FROM public.conduct_investigations i WHERE i.id = e.investigation_id)), NULL, NULL FROM public.conduct_evidence e WHERE e.id = v
      UNION ALL SELECT m.licensee_id, NULL, ARRAY[m.owner_id] FROM public.conduct_post_closure_monitoring m WHERE m.id = v OR m.id = (SELECT w.monitoring_id FROM public.conduct_monitoring_reviews w WHERE w.id = v)
      UNION ALL SELECT NULL, c.regulator_id, ARRAY[c.created_by, c.approver_id] FROM public.conduct_intelligence_reports c WHERE c.id = v
      -- The digest of unresolved conduct risks is sent once per regulator, about that regulator's institutions only.
      UNION ALL SELECT NULL, g.id, NULL FROM public.regulators g WHERE t = 'conduct_supervision_loop' AND g.id = v) q LIMIT 1;
    RETURN (ent IS NOT NULL AND public.supervision_entity_in_scope(_user, ent, 'CONDUCT'))
        OR (ent IS NULL AND ((reg IS NOT NULL AND reg = ANY(public.module_staff_regulators(_user, conduct))) OR COALESCE(_user = ANY(people), false)));

  ELSIF t LIKE 'supervisory%' THEN
    SELECT q.e, q.d INTO ent, dom FROM (
      SELECT f.entity_id e, f.domain_code d FROM public.supervisory_finding f WHERE f.id = COALESCE((SELECT r.finding_id FROM public.supervisory_remediation_action r WHERE r.id = v), v)
      UNION ALL SELECT a.entity_id, a.domain_code FROM public.supervisory_assessment a WHERE a.id = v
      UNION ALL SELECT a.entity_id, a.domain_code FROM public.supervisory_reassessment_requirement a WHERE a.id = v) q LIMIT 1;
    RETURN ent IS NOT NULL AND public.supervision_entity_in_scope(_user, ent, dom);

  ELSIF t IN ('thematic_review','thematic_review_action') THEN
    SELECT COALESCE((SELECT a.review_id FROM public.thematic_review_actions a WHERE a.id = v), v) INTO x;
    RETURN public.thematic_review_in_scope(_user, x);

  ELSIF t IN ('licensee','licensees','entity','institution','licensee_web_users','entity_access_request') THEN
    ent := CASE WHEN t = 'entity_access_request' THEN (SELECT r.entity_id FROM public.entity_access_requests r WHERE r.id = v) ELSE v END;
    RETURN EXISTS (SELECT 1 FROM public.licensees l WHERE l.id = ent) AND public.institution_in_scope(_user, ent, 'case');

  ELSIF t = 'license_appeal' THEN
    SELECT a.application_id, a.license_id, a.licensee_id, a.regulator_id INTO app, lic, ent, reg FROM public.license_appeals a WHERE a.id = v;
    RETURN public.is_appeal_panel_member(_user, v)
        OR (app IS NOT NULL AND EXISTS (SELECT 1 FROM public.applications a WHERE a.id = app) AND public.application_within_responsibility(_user, app))
        OR (app IS NULL AND lic IS NOT NULL AND public.license_case_in_scope(_user, lic))
        OR (app IS NULL AND lic IS NULL AND ent IS NOT NULL AND public.institution_in_scope(_user, ent, 'case'))
        OR (app IS NULL AND lic IS NULL AND ent IS NULL AND reg IS NOT NULL AND reg = ANY(public.institution_staff_regulators(_user)));

  ELSIF t IN ('license','licenses','licence') OR t LIKE 'license\_%' THEN
    SELECT COALESCE((SELECT l.id FROM public.licenses l WHERE l.id = v),(SELECT c.license_id FROM public.license_certificates c WHERE c.id = v),
                    (SELECT a.license_id FROM public.license_actions a WHERE a.id = v),(SELECT d.license_id FROM public.license_decision_appeals d WHERE d.id = v)) INTO lic;
    RETURN lic IS NOT NULL AND public.license_case_in_scope(_user, lic);

  ELSIF t = 'escalation' THEN
    SELECT lower(e.source_entity_type), e.source_entity_id::text, e.regulator_id, ARRAY[e.assigned_user_id, e.created_by] INTO st, dom, reg, people FROM public.escalations e WHERE e.id = v;
    RETURN COALESCE(_user = ANY(people), false)
        OR (st IS NOT NULL AND st <> 'escalation' AND dom IS NOT NULL AND public.staff_record_in_scope(_user, st, dom))
        OR (dom IS NULL AND reg IS NOT NULL AND reg = ANY(public.institution_staff_regulators(_user)));

  ELSIF t IN ('profile','user') THEN
    RETURN v = _user OR public.has_permission(_user,'user_management','view');
  END IF;
  RETURN false;
END $f$;
REVOKE ALL ON FUNCTION public.staff_record_in_scope(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.staff_record_in_scope(uuid,text,text) TO authenticated, service_role;

-- Files: the same rule. A file filed on no record at all is opened by its uploader (decided by the caller) and by people
-- holding the audit or document register view right.
CREATE OR REPLACE FUNCTION public.document_source_in_scope(_user uuid, _type text, _id text) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT public.staff_record_in_scope(_user, _type, _id)
     OR (_user IS NOT NULL AND NULLIF(btrim(COALESCE(_id,'')),'') IS NULL
         AND (public.has_permission(_user,'audit_management','view') OR public.has_permission(_user,'document_management','view'))) $f$;

-- Notices: no exception for a missing record.
CREATE OR REPLACE FUNCTION public.record_notice_recipients(_type text, _id text, _users uuid[]) RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT COALESCE((SELECT array_agg(u) FROM unnest(_users) u WHERE public.staff_record_in_scope(u, _type, _id)), '{}'::uuid[]) $f$;

CREATE OR REPLACE FUNCTION public.escalation_notice_recipients(_type text, _id text, _users uuid[]) RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT COALESCE((SELECT array_agg(u) FROM unnest(_users) u WHERE public.staff_record_in_scope(u, _type, _id)
   AND (lower(COALESCE(_type,'')) !~ '^(pre_|post_)?(license_)?applications?$|^registration|^return|^complaint|^examination|^enforcement|^prudential|^fp_' OR public.document_staff_right(u, _type, _id))), '{}'::uuid[]) $f$;

-- A file uploaded inside an application form is filed under the application (it was refused to the application's own officers).
CREATE OR REPLACE FUNCTION public.document_staff_right(_user uuid, _type text, _id text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE t text := lower(COALESCE(_type,''));
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF NOT public.is_internal_staff(_user) OR public.is_super_admin(_user) OR t LIKE 'aml%' THEN RETURN true; END IF;
  IF public.has_permission(_user,'audit_management','view') OR public.has_permission(_user,'document_management','view') THEN RETURN true; END IF;
  RETURN CASE
    WHEN t IN ('application','applications','pre_application','post_application','pre_license_application','post_license_application','form_submission','form_field','rfi','application_rfi','rfi_response','application_rfi_response')
      THEN public.has_permission(_user,'application_management','view')
        OR (t IN ('post_application','post_license_application') AND public.has_permission(_user,'license_management','view'))
        OR (public.safe_uuid(_id) IS NOT NULL AND public.can_read_application(_user, public.safe_uuid(_id)))
    WHEN t = 'registration' THEN public.has_permission(_user,'registration_management','view')
    WHEN t IN ('payment','payments') THEN public.has_permission(_user,'application_management','view') OR public.payment_finance_can_read(_user, public.safe_uuid(_id))
    WHEN t LIKE 'return%' OR t = 'compliance_return' THEN public.has_permission(_user,'returns_management','view') OR (t = 'compliance_return' AND public.has_permission(_user,'compliance_management','view'))
    WHEN t LIKE 'examination%' OR t = 'inspection' THEN public.has_permission(_user,'inspection_management','view') OR public.has_permission(_user,'prudential_supervision','view')
    WHEN t LIKE 'prudential%' THEN public.has_permission(_user,'prudential_supervision','view')
    WHEN t LIKE 'complaint%' THEN public.has_permission(_user,'complaint_management','view')
    WHEN t LIKE 'conduct%' THEN public.has_permission(_user,'market_conduct','view') OR public.has_permission(_user,'market_conduct_investigation','view')
    WHEN t LIKE 'supervisory%' OR t LIKE 'thematic%' THEN public.has_permission(_user,'supervisory_spine','view') OR public.has_permission(_user,'prudential_supervision','view')
        OR public.has_permission(_user,'inspection_management','view') OR public.has_permission(_user,'market_conduct','view')
    WHEN t LIKE 'enforcement%' THEN public.has_permission(_user,'enforcement_management','view')
    WHEN t LIKE 'fp\_%' OR t LIKE 'fit_and_proper%' THEN public.has_permission(_user,'fit_and_proper','view')
    WHEN t LIKE 'correspondence%' THEN public.has_permission(_user,'correspondence_management','view')
    WHEN t IN ('license','licenses','licence') OR t LIKE 'license\_%' THEN public.has_permission(_user,'license_management','view')
    WHEN t IN ('licensee','licensees','entity','institution') THEN public.has_permission(_user,'licensee_management','view') OR public.has_permission(_user,'document_management','view_entity')
    ELSE false END;
END $function$
;

-- A letter not yet linked to an institution, application or regulator belongs to the regulator of the officer who recorded it;
-- when that is not known either, only its owner, participants and a Super Administrator see it.
CREATE OR REPLACE FUNCTION public.correspondence_staff_in_scope(_user uuid, _thread uuid, _personal boolean DEFAULT true)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT _user IS NOT NULL AND EXISTS(SELECT 1 FROM public.correspondence_threads t WHERE t.id=_thread AND (
   public.is_super_admin(_user)
   OR (_personal AND (t.assigned_officer_id=_user OR t.created_by=_user OR EXISTS(SELECT 1 FROM public.correspondence_thread_participants p WHERE p.thread_id=t.id AND p.user_id=_user AND p.is_internal)))
   OR CASE WHEN t.licensee_id IS NOT NULL THEN public.institution_in_scope(_user,t.licensee_id,'case')
           WHEN lower(COALESCE(t.source_type,'')) IN ('application','applications') AND t.source_id IS NOT NULL THEN EXISTS(SELECT 1 FROM public.applications ap WHERE ap.id=t.source_id) AND public.application_within_responsibility(_user,t.source_id)
           WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(public.institution_staff_regulators(_user))
           ELSE COALESCE(public.is_internal_staff(t.created_by) AND public.institution_staff_regulators(t.created_by) && public.institution_staff_regulators(_user), false) END)) $function$
;

CREATE OR REPLACE FUNCTION public.correspondence_staff_thread_ids(_user uuid)
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 WITH e AS (SELECT public.institution_scope_ids(_user) ids, public.institution_staff_regulators(_user) regs)
 SELECT COALESCE(array_agg(t.id),'{}'::uuid[]) FROM public.correspondence_threads t, e WHERE _user IS NOT NULL AND (
   t.assigned_officer_id=_user OR t.created_by=_user OR EXISTS(SELECT 1 FROM public.correspondence_thread_participants p WHERE p.thread_id=t.id AND p.user_id=_user AND p.is_internal)
   OR CASE WHEN t.licensee_id IS NOT NULL THEN t.licensee_id=ANY(e.ids)
           WHEN lower(COALESCE(t.source_type,'')) IN ('application','applications') AND t.source_id IS NOT NULL THEN true -- the application rule on this table decides
           WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(e.regs) ELSE COALESCE(public.is_internal_staff(t.created_by) AND public.institution_staff_regulators(t.created_by) && e.regs, false) END) $function$
;
