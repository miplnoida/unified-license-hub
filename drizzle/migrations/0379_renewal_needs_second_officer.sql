-- Whoever started a licence renewal cannot approve it, Super Administrators included.
-- One exception: when the server itself completes an institution's renewal application, it opens and approves the renewal in
-- one step in the final approver's name. It applies only while every one of these holds, each read from the stored records:
--   * the server connection is running the governed final decision for that same approver;
--   * the renewal was opened in this very transaction (never one opened by hand earlier);
--   * an approved renewal application for this same licence, its approval steps finished, still waits for its effect;
--   * the approver is neither its applicant nor the person who filed it.
CREATE FUNCTION public.license_renewal_decider_independent(_license_id uuid, _initiated_by uuid, _opened_at timestamptz, _actor uuid) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT _actor IS NOT NULL AND _initiated_by IS NOT NULL AND (_actor <> _initiated_by OR (
   COALESCE(NULLIF(current_setting('request.jwt.claim.role', true), ''), NULLIF(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '') = 'service_role'
   AND COALESCE(current_setting('app.workflow_mutation_context', true), '') = 'trusted'
   AND public.safe_uuid(current_setting('app.workflow_actor_id', true)) = _actor
   AND _opened_at = transaction_timestamp()
   AND EXISTS (
     SELECT 1 FROM public.applications a
     JOIN public.post_license_effect_map m ON m.service_code = public.post_license_effect_key(public.safe_uuid(a.data->>'service_id')) AND m.effect_kind = 'RENEWAL' AND m.is_supported
      WHERE public.safe_uuid(a.data->>'license_id') = _license_id AND a.status = 'approved'
        AND a.applicant_id <> _actor AND a.filed_by IS DISTINCT FROM _actor
        AND NOT EXISTS (SELECT 1 FROM public.post_license_effects e WHERE e.application_id = a.id)
        AND EXISTS (SELECT 1 FROM public.workflow_instances w WHERE w.entity_id = a.id AND w.entity_type = 'application' AND w.status = 'completed')
        AND NOT EXISTS (SELECT 1 FROM public.workflow_instances w WHERE w.entity_id = a.id AND w.entity_type = 'application' AND w.status = 'active')))) $f$;
REVOKE ALL ON FUNCTION public.license_renewal_decider_independent(uuid,uuid,timestamptz,uuid) FROM PUBLIC, anon, authenticated;

CREATE FUNCTION public.tg_license_renewal_second_officer() RETURNS trigger
 LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
BEGIN
 IF TG_OP = 'UPDATE' AND (NEW.initiated_by IS DISTINCT FROM OLD.initiated_by OR NEW.created_at IS DISTINCT FROM OLD.created_at OR NEW.license_id IS DISTINCT FROM OLD.license_id) THEN
  RAISE EXCEPTION 'The officer, licence and start time of a renewal cannot be changed.' USING ERRCODE = '42501';
 END IF;
 IF NEW.status = 'approved' AND (TG_OP = 'INSERT' OR OLD.status IS DISTINCT FROM 'approved' OR NEW.reviewed_by IS DISTINCT FROM OLD.reviewed_by)
    AND NOT public.license_renewal_decider_independent(NEW.license_id, NEW.initiated_by, NEW.created_at, NEW.reviewed_by) THEN
  RAISE EXCEPTION 'RENEWAL_SECOND_OFFICER_REQUIRED' USING ERRCODE = '42501', DETAIL = 'The officer who started this renewal cannot approve it. A different authorised officer must decide.';
 END IF;
 RETURN NEW;
END $f$;
REVOKE ALL ON FUNCTION public.tg_license_renewal_second_officer() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER trg_license_renewal_second_officer BEFORE INSERT OR UPDATE ON public.license_renewals FOR EACH ROW EXECUTE FUNCTION public.tg_license_renewal_second_officer();

-- The licence page shows the reason before the officer tries.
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
                           ELSE '[]'::jsonb END
                      || CASE WHEN public.license_renewal_decider_independent(l.id, r.initiated_by, r.created_at, uid) THEN '[]'::jsonb
                           ELSE jsonb_build_array(jsonb_build_object('key','second_officer_required',
                                'label','You started this renewal. A different authorised officer must approve it.')) END,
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

-- Letter notices open the letter itself, not the retired address.
CREATE OR REPLACE FUNCTION public.notification_source_route(_entity_type text, _entity_id text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _entity_type IS NULL OR coalesce(_entity_id, '') = '' THEN NULL
    WHEN _entity_id !~ '^[A-Za-z0-9._-]+$' THEN NULL
    ELSE (
      SELECT CASE lower(_entity_type)
        WHEN 'application'            THEN '/applications/'   || _entity_id
        WHEN 'applications'           THEN '/applications/'   || _entity_id
        WHEN 'registration'           THEN '/admin/registrations/' || _entity_id
        WHEN 'license'                THEN '/licenses/'       || _entity_id
        WHEN 'licensee'               THEN '/admin/licensees/' || _entity_id
        WHEN 'licensee_web_users'     THEN '/admin/licensees/' || _entity_id || '?tab=web-users'
        WHEN 'license_appeal'         THEN '/admin/license-appeals?appeal=' || _entity_id
        WHEN 'return'                 THEN '/returns-mgmt/'   || _entity_id
        WHEN 'return_filed'           THEN '/returns-mgmt/'   || _entity_id
        WHEN 'returns_filed'          THEN '/returns-mgmt/'   || _entity_id
        WHEN 'compliance_return'      THEN '/compliance/'     || _entity_id
        WHEN 'complaint'              THEN '/complaints/'     || _entity_id
        WHEN 'correspondence'         THEN '/correspondence/' || _entity_id
        WHEN 'correspondence_thread'  THEN '/correspondence/' || _entity_id
        WHEN 'escalation'             THEN '/escalations?escalation=' || _entity_id
        WHEN 'fp_individual'          THEN '/fit-and-proper/individuals/' || _entity_id
        WHEN 'fp_assessment'          THEN '/fit-and-proper/assessments/' || _entity_id
        WHEN 'prudential_assessment'  THEN '/prudential/assessments/' || _entity_id
        WHEN 'enforcement_action'     THEN '/enforcement/'    || _entity_id
        WHEN 'inspection'             THEN '/inspections/'    || _entity_id
        WHEN 'payment'                THEN '/payments/'       || _entity_id
        WHEN 'report'                 THEN '/reports/'        || _entity_id
        WHEN 'form_template'          THEN '/admin/forms/'    || _entity_id
        ELSE NULL
      END
    )
  END;
$function$
;

-- Portal-access requests are read from their own table.
CREATE OR REPLACE FUNCTION public.staff_record_in_scope(_user uuid, _type text, _id text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
    ent := CASE WHEN t = 'entity_access_request' THEN (SELECT r.entity_id FROM public.entity_user_access_requests r WHERE r.id = v) ELSE v END;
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
END $function$
;
