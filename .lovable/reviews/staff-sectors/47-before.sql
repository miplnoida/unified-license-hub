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
END $function$
;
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
    WHEN t IN ('application','applications','pre_application','post_application','pre_license_application','post_license_application','form_submission','rfi','application_rfi','rfi_response','application_rfi_response')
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
CREATE OR REPLACE FUNCTION public.record_notice_recipients(_type text, _id text, _users uuid[])
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT COALESCE((SELECT array_agg(u) FROM unnest(_users) u WHERE public.document_source_in_scope(u, _type, _id)), '{}'::uuid[]) $function$
;
CREATE OR REPLACE FUNCTION public.escalation_notice_recipients(_type text, _id text, _users uuid[])
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT COALESCE((SELECT array_agg(u) FROM unnest(_users) u WHERE public.document_source_in_scope(u, _type, _id)
   AND (lower(COALESCE(_type,'')) !~ '^(pre_|post_)?(license_)?applications?$|^registration|^return|^complaint|^examination|^enforcement|^prudential|^fp_' OR public.document_staff_right(u, _type, _id))), '{}'::uuid[]) $function$
;
CREATE OR REPLACE FUNCTION public.license_lifecycle_available_actions(_license_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  l record; pol jsonb; m record; r record; am record;
  v_open_conditions int; v_overdue_conditions int;
  v_days numeric; v_expired boolean;
  out_actions jsonb := '[]'::jsonb;
  can_workflow boolean; can_approve boolean; can_adverse boolean; can_conditions boolean;
  cfg jsonb; pre jsonb; pre_progress jsonb; v_notice record;
  v_kind_label text; v_decide_key text; v_decide_label text;
BEGIN
  PERFORM public.license_scope_require(_license_id);
  SELECT * INTO l FROM public.licenses WHERE id = _license_id;
  IF l IS NULL THEN RAISE EXCEPTION 'LICENSE_NOT_FOUND' USING ERRCODE='22023'; END IF;
  IF uid IS NULL THEN RETURN '[]'::jsonb; END IF;

  can_workflow   := public.is_super_admin(uid) OR public.has_permission(uid,'license_management','workflow_action');
  can_approve    := public.is_super_admin(uid) OR public.has_permission(uid,'license_management','approve');
  can_adverse    := public.is_super_admin(uid) OR public.has_permission(uid,'license_management','manage_license_actions');
  can_conditions := public.is_super_admin(uid) OR public.has_permission(uid,'license_management','manage_conditions');
  IF NOT (can_workflow OR can_approve OR can_adverse OR can_conditions) THEN RETURN '[]'::jsonb; END IF;

  pol := public.license_lifecycle_policy(l.sector_id, l.sub_sector_id, l.category_id);

  SELECT count(*) FILTER (WHERE status IN ('open','in_progress','evidence_due')),
         count(*) FILTER (WHERE status IN ('open','in_progress','evidence_due') AND due_date < current_date)
    INTO v_open_conditions, v_overdue_conditions
    FROM public.license_conditions WHERE license_id = l.id;

  SELECT * INTO m FROM public.license_lifecycle_matters
   WHERE license_id = l.id AND status = 'open'
   ORDER BY CASE matter_kind WHEN 'revocation' THEN 1 WHEN 'suspension' THEN 2 WHEN 'renewal' THEN 3 ELSE 4 END, opened_at
   LIMIT 1;

  SELECT * INTO r FROM public.license_renewals
   WHERE license_id = l.id AND status NOT IN ('approved','refused','withdrawn')
   ORDER BY created_at DESC LIMIT 1;

  v_days := CASE WHEN l.valid_until IS NULL THEN NULL ELSE EXTRACT(EPOCH FROM (l.valid_until - now()))/86400 END;
  v_expired := v_days IS NOT NULL AND v_days < 0;

  IF l.status IN ('revoked','surrendered') THEN RETURN '[]'::jsonb; END IF;

  -- ---------------- renewal -----------------------------------------
  IF r.id IS NOT NULL THEN
    IF can_workflow AND r.status <> 'information_requested' THEN
      out_actions := out_actions || jsonb_build_array(jsonb_build_object(
        'key','REQUEST_RENEWAL_INFORMATION','label','Request renewal information',
        'permission','license_management.workflow_action','adverse',false,'requires_reason',true,
        'blockers','[]'::jsonb,'section','renewal'));
    END IF;
    IF can_approve THEN
      out_actions := out_actions || jsonb_build_array(
        jsonb_build_object('key','APPROVE_RENEWAL','label','Approve renewal',
          'permission','license_management.approve','adverse',false,'requires_reason',false,
          'blockers', CASE WHEN v_overdue_conditions > 0
                           THEN jsonb_build_array(jsonb_build_object('key','overdue_conditions',
                                'label', v_overdue_conditions || ' overdue condition(s) outstanding',
                                'href','/licenses/' || l.id || '?tab=conditions'))
                           ELSE '[]'::jsonb END,
          'section','renewal'),
        jsonb_build_object('key','REFUSE_RENEWAL','label','Refuse renewal',
          'permission','license_management.approve','adverse',true,'requires_reason',true,
          'blockers','[]'::jsonb,'section','renewal'));
    END IF;
  ELSIF can_workflow AND l.status IN ('active','restricted','expired') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','START_RENEWAL','label','Start renewal',
      'permission','license_management.workflow_action','adverse',false,'requires_reason',false,
      'blockers','[]'::jsonb,'section','renewal'));
  END IF;

  -- ---------------- variation ---------------------------------------
  IF m.matter_kind = 'variation' THEN
    IF can_approve THEN
      out_actions := out_actions || jsonb_build_array(jsonb_build_object(
        'key','APPROVE_VARIATION','label','Approve variation',
        'permission','license_management.approve','adverse',false,'requires_reason',false,
        'blockers','[]'::jsonb,'section','variation'));
    END IF;
  ELSIF can_workflow AND l.status = 'active' THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','APPLY_VARIATION','label','Open variation matter',
      'permission','license_management.workflow_action','adverse',false,'requires_reason',false,
      'blockers','[]'::jsonb,'section','variation'));
  END IF;

  -- ============ A.9–A.13 adverse lifecycle, stage driven =============
  FOR am IN
    SELECT * FROM public.license_lifecycle_matters
     WHERE license_id = l.id AND status = 'open'
       AND matter_kind IN ('suspension','revocation','reinstatement','surrender','expiry')
     ORDER BY opened_at
  LOOP
    IF NOT can_adverse THEN CONTINUE; END IF;
    cfg := public.license_lifecycle_config_resolve(l.id, am.matter_kind);
    pre := public.license_matter_prerequisites(am.id);
    pre_progress := COALESCE((SELECT jsonb_agg(b) FROM jsonb_array_elements(pre) b
                               WHERE b->>'key' NOT IN ('NOTICE_NOT_ISSUED','REPRESENTATION_WINDOW_OPEN',
                                                       'EVIDENCE_REVIEW_INCOMPLETE','VERIFICATION_INCOMPLETE',
                                                       'SURRENDER_REVIEW_INCOMPLETE','MAKER_CHECKER',
                                                       'DECISION_AUTHORITY','LEGAL_BASIS')), '[]'::jsonb);
    v_kind_label := replace(initcap(am.matter_kind),'_',' ');

    SELECT * INTO v_notice FROM public.license_matter_notices
     WHERE matter_id = am.id AND notice_kind='proposed_action' ORDER BY issued_at DESC LIMIT 1;

    -- Every open adverse matter can be concluded without adverse action.
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','CLOSE_MATTER_NO_ACTION','label','Close matter — no further action',
      'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse','matter_id', am.id, 'matter_kind', am.matter_kind,
      'stage', am.stage));

    IF am.matter_kind IN ('suspension','revocation') THEN
      v_decide_key := CASE am.matter_kind WHEN 'suspension' THEN 'SUSPEND' ELSE 'REVOKE' END;
      v_decide_label := CASE am.matter_kind WHEN 'suspension' THEN 'Suspend licence' ELSE 'Revoke licence' END;

      IF am.stage = 'OPEN' AND COALESCE((cfg->>'notice_required')::boolean,true) THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key','ISSUE_NOTICE','label','Issue notice of proposed ' || lower(am.matter_kind),
          'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
          'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,
          'stage', am.stage));
      ELSIF am.stage IN ('NOTICE_OF_PROPOSED_ACTION','REPRESENTATION_WINDOW') THEN
        out_actions := out_actions || jsonb_build_array(
          jsonb_build_object('key','RECORD_REPRESENTATION','label','Record representation received',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',false,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage),
          jsonb_build_object('key','CLOSE_REPRESENTATION_WINDOW','label','Close representation period',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',false,
            'blockers', CASE WHEN v_notice.representation_deadline IS NOT NULL
                              AND v_notice.representation_deadline > now()
                              AND NOT EXISTS (SELECT 1 FROM public.license_matter_representations x WHERE x.matter_id = am.id)
                         THEN jsonb_build_array(jsonb_build_object('key','REPRESENTATION_WINDOW_OPEN',
                              'label','Representation period closes ' || to_char(v_notice.representation_deadline,'DD Mon YYYY'),
                              'href','/licenses/' || l.id || '?tab=adverse'))
                         ELSE '[]'::jsonb END,
            'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
        IF COALESCE((cfg->>'representation_waiver_allowed')::boolean,true) THEN
          out_actions := out_actions || jsonb_build_array(jsonb_build_object(
            'key','WAIVE_REPRESENTATION_PERIOD','label','Record waiver of representation period',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
        END IF;
      ELSIF am.stage = 'EVIDENCE_REVIEW' OR (am.stage = 'OPEN' AND NOT COALESCE((cfg->>'notice_required')::boolean,true)) THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key','COMPLETE_EVIDENCE_REVIEW','label','Conclude evidence review',
          'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
          'blockers', pre_progress,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
        IF COALESCE((cfg->>'late_representation_allowed')::boolean,true) THEN
          out_actions := out_actions || jsonb_build_array(jsonb_build_object(
            'key','RECORD_REPRESENTATION','label','Record late representation',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',false,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
        END IF;
      ELSIF am.stage = 'DECISION_READY' THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key', v_decide_key,'label', v_decide_label,
          'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
          'blockers', pre,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      END IF;

    ELSIF am.matter_kind = 'reinstatement' THEN
      IF am.stage IN ('OPEN','VERIFICATION') THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key','COMPLETE_REINSTATEMENT_VERIFICATION','label','Complete reinstatement verification',
          'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
          'blockers', pre_progress,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      ELSIF am.stage = 'DECISION_READY' THEN
        out_actions := out_actions || jsonb_build_array(
          jsonb_build_object('key','REINSTATE','label','Reinstate licence',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
            'blockers', pre,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage),
          jsonb_build_object('key','REFUSE_REINSTATEMENT','label','Refuse reinstatement',
            'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      END IF;

    ELSIF am.matter_kind = 'surrender' THEN
      IF am.stage IN ('OPEN','SURRENDER_REVIEW') THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key','COMPLETE_SURRENDER_REVIEW','label','Conclude surrender review',
          'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
          'blockers', pre_progress,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      ELSIF am.stage = 'DECISION_READY' THEN
        out_actions := out_actions || jsonb_build_array(
          jsonb_build_object('key','ACCEPT_SURRENDER','label','Accept surrender',
            'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
            'blockers', pre,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage),
          jsonb_build_object('key','REFUSE_SURRENDER','label','Refuse surrender',
            'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      END IF;

    ELSIF am.matter_kind = 'expiry' THEN
      out_actions := out_actions || jsonb_build_array(jsonb_build_object(
        'key','MARK_EXPIRED','label','Confirm lapse (mark expired)',
        'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
        'blockers', pre,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
    END IF;
  END LOOP;

  -- ---------------- entry points (no open matter of that kind) -------
  IF can_adverse AND l.status IN ('active','restricted')
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='suspension') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_SUSPENSION','label','Begin suspension review',
      'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  IF can_adverse AND l.status IN ('active','restricted','suspended')
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='revocation') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_REVOCATION','label','Begin revocation review',
      'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  IF can_adverse AND l.status = 'suspended'
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='reinstatement') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_REINSTATEMENT','label','Begin reinstatement review',
      'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  IF can_workflow AND l.status IN ('active','restricted','suspended')
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='surrender') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_SURRENDER','label','Open surrender matter',
      'permission','license_management.workflow_action','adverse',false,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  IF can_adverse AND v_expired AND l.status IN ('active','restricted')
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='expiry') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_EXPIRY_REVIEW','label','Open expiry review',
      'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  RETURN out_actions;
END
$function$
;
-- after restoring the above: DROP FUNCTION public.staff_record_in_scope(uuid,text,text);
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
           WHEN lower(COALESCE(t.source_type,'')) IN ('application','applications') AND t.source_id IS NOT NULL THEN public.application_link_within_responsibility(_user,t.source_id)
           WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(public.institution_staff_regulators(_user))
           ELSE true END)) $function$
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
           WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(e.regs) ELSE true END) $function$
;
