-- Compatibility with the AML/CFT freeze: activity entries about AML/CFT records keep the visibility they have in the app.
-- Other supervisory entries keep this draft's narrower rule.
CREATE FUNCTION public.activity_entry_is_aml(_type text, _id text) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
 WITH k AS (SELECT public.safe_uuid(_id) i) SELECT EXISTS (
  SELECT 1 FROM public.entity_risk_state x WHERE _type='entity_risk_state' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.entity_risk_state_movement x WHERE _type='entity_risk_state_movement' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_assessment x WHERE _type='supervisory_assessment' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_assessment_policy_snapshot x WHERE _type='supervisory_assessment_policy_snapshot' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_assessment_programme_set x WHERE _type='supervisory_assessment_programme_set' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_assessment_risk_publication x WHERE _type='supervisory_assessment_risk_publication' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_assurance_policy x WHERE _type='supervisory_assurance_policy' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_attention x WHERE _type='supervisory_attention' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_consequence_decision x WHERE _type='supervisory_consequence_decision' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_detector x WHERE _type='supervisory_detector' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_domain_perimeter x WHERE _type='supervisory_domain_perimeter' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_finding x WHERE _type='supervisory_finding' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_intervention x WHERE _type='supervisory_intervention' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_methodology x WHERE _type='supervisory_methodology' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_methodology_reference_decision x WHERE _type='supervisory_methodology_reference_decision' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_methodology_semantic_profile x WHERE _type='supervisory_methodology_semantic_profile' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_outcome_evaluation x WHERE _type='supervisory_outcome_evaluation' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_plan x WHERE _type='supervisory_plan' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_policy_component x WHERE _type='supervisory_policy_component' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_policy_profile x WHERE _type='supervisory_policy_profile' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_reassessment_requirement x WHERE _type='supervisory_reassessment_requirement' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_remediation_action x WHERE _type='supervisory_remediation_action' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_residual_acceptance x WHERE _type='supervisory_residual_acceptance' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_response_sla_obligation x WHERE _type='supervisory_response_sla_obligation' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_risk_monitoring_decision x WHERE _type='supervisory_risk_monitoring_decision' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_signal x WHERE _type='supervisory_signal' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_signal_review x WHERE _type='supervisory_signal_review' AND x.id=(SELECT i FROM k) AND x.domain_code LIKE 'AML%'
  UNION ALL SELECT 1 FROM public.supervisory_detector_run r JOIN public.supervisory_detector d ON d.code=r.detector_code WHERE _type='supervisory_detector_run' AND r.id=(SELECT i FROM k) AND d.domain_code LIKE 'AML%') $$;
REVOKE ALL ON FUNCTION public.activity_entry_is_aml(text,text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.activity_entry_is_aml(text,text) TO authenticated, service_role;
DROP POLICY case_regulator_boundary ON public.audit_logs;
CREATE POLICY case_regulator_boundary ON public.audit_logs AS RESTRICTIVE FOR SELECT TO authenticated USING ((( SELECT case_scope_open(auth.uid()) AS case_scope_open) OR ( SELECT has_permission(auth.uid(), 'audit_management'::text, 'view'::text) AS has_permission) OR (user_id = ( SELECT auth.uid() AS uid)) OR
CASE
    WHEN (entity_type LIKE 'supervisory%' OR entity_type LIKE 'entity\_risk%') AND public.activity_entry_is_aml(entity_type, entity_id::text) THEN true
    WHEN (entity_type = ANY (ARRAY['application'::text, 'applications'::text])) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM applications x))
    WHEN (entity_type = 'payment'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM payments x))
    WHEN (entity_type = 'payment_receipt'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM payment_receipts x))
    WHEN (entity_type = 'fee_assessment'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fee_assessments x))
    WHEN (entity_type = 'document'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM documents x))
    WHEN (entity_type = 'complaint'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM complaints x))
    WHEN (entity_type = ANY (ARRAY['examination'::text, 'examinations'::text])) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM examinations x))
    WHEN (entity_type = ANY (ARRAY['enforcement_action'::text, 'enforcement_actions'::text])) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM enforcement_actions x))
    WHEN (entity_type = 'prudential_assessment'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM prudential_assessments x))
    WHEN (entity_type = 'prudential_action'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM prudential_actions x))
    WHEN (entity_type = 'supervisory_plan'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM supervisory_plan x))
    WHEN (entity_type = 'supervisory_intervention'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM supervisory_intervention x))
    WHEN (entity_type = 'supervisory_attention'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM supervisory_attention x))
    WHEN (entity_type = 'supervisory_remediation_action'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM supervisory_remediation_action x))
    WHEN (entity_type = 'conduct_alert'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM conduct_alerts x))
    WHEN (entity_type = 'fp_assessment'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fp_assessments x))
    WHEN (entity_type = 'fp_individual'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fp_individuals x))
    WHEN (entity_type = 'fp_finding'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fp_findings x))
    WHEN (entity_type = 'fp_determination'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fp_determinations x))
    WHEN (entity_type = 'fp_condition'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fp_conditions x))
    WHEN (entity_type = 'fp_appeal'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fp_appeals x))
    WHEN (entity_type = 'fp_screening_run'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fp_screening_runs x))
    WHEN (entity_type = 'fp_committee'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fp_committees x))
    WHEN (entity_type = 'fp_committee_vote'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fp_committee_votes x))
    WHEN (entity_type = 'fp_monitoring_event'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fp_monitoring_events x))
    WHEN (entity_type = 'return_filing'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM return_filings x))
    WHEN (entity_type = ANY (ARRAY['return'::text, 'returns_filed'::text, 'return_filed'::text])) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM returns_filed x))
    WHEN (entity_type = 'compliance_return'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM compliance_returns x))
    WHEN (entity_type = 'examination_team_member'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM examination_team_members x))
    WHEN (entity_type = 'examination_finding'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM examination_findings x))
    WHEN (entity_type = 'examination_data_request'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM examination_data_requests x))
    WHEN (entity_type = 'examination_workpaper'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM examination_workpapers x))
    WHEN (entity_type = 'examination_report'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM examination_reports x))
    WHEN (entity_type = 'inspection'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM inspections x))
    WHEN (entity_type = 'inspection_finding'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM inspection_findings x))
    WHEN (entity_type = ANY (ARRAY['license'::text, 'licenses'::text])) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM licenses x))
    WHEN (entity_type = 'license_condition'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM license_conditions x))
    WHEN (entity_type = 'license_variation'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM license_variations x))
    WHEN (entity_type = 'license_decision_appeal'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM license_decision_appeals x))
    WHEN (entity_type = 'license_appeal'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM license_appeals x))
    WHEN (entity_type = 'license_verification_case'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM license_verification_cases x))
    WHEN (entity_type = 'license_renewal'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM license_renewals x))
    WHEN (entity_type = 'license_certificate'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM license_certificates x))
    WHEN (entity_type = ANY (ARRAY['licensee'::text, 'licensees'::text, 'entity'::text])) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM licensees x))
    WHEN (entity_type = 'entity_appointment'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM entity_appointments x))
    WHEN (entity_type = 'entity_license'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM entity_licenses x))
    WHEN (entity_type = 'entity_user_membership'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM entity_user_memberships x))
    WHEN (entity_type = 'financial_group'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM financial_groups x))
    WHEN (entity_type = 'registration'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM registrations x))
    WHEN (entity_type = 'application_rfis'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM application_rfis x))
    WHEN (entity_type = 'application_ai_assessments'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM application_ai_assessments x))
    WHEN (entity_type = 'payment_attachments'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM payment_attachments x))
    WHEN (entity_type = 'fee_waiver'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fee_waivers x))
    WHEN (entity_type = 'fee_reconciliation_item'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM fee_reconciliation_items x))
    WHEN (entity_type = 'complaint_escalation_case'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM complaint_escalation_cases x))
    WHEN (entity_type = 'complaint_rfi'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM complaint_rfis x))
    WHEN (entity_type = 'complaint_duplicate_pair'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM complaint_duplicate_pairs x))
    WHEN (entity_type = 'conduct_investigation'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM conduct_investigations x))
    WHEN (entity_type = 'conduct_action'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM conduct_actions x))
    WHEN (entity_type = 'conduct_evidence'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM conduct_evidence x))
    WHEN (entity_type = 'conduct_interview'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM conduct_interviews x))
    WHEN (entity_type = 'conduct_finding'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM conduct_findings x))
    WHEN (entity_type = 'prudential_escalation'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM prudential_escalations x))
    WHEN (entity_type = 'prudential_stress_event'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM prudential_stress_events x))
    WHEN (entity_type = 'supervisory_finding'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM supervisory_finding x))
    WHEN (entity_type = 'supervisory_assessment'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM supervisory_assessment x))
    WHEN (entity_type = 'supervisory_reassessment_requirement'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM supervisory_reassessment_requirement x))
    WHEN (entity_type = 'correspondence_thread'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM correspondence_threads x))
    WHEN (entity_type = 'file_upload'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM file_uploads x))
    WHEN (entity_type = 'document_group'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM document_groups x))
    WHEN (entity_type = 'document_version'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM document_versions x))
    WHEN (entity_type = 'notification'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM notifications x))
    WHEN (entity_type = 'staff_portfolio'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM staff_portfolios x))
    WHEN (entity_type = 'staff_portfolio_scope'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM staff_portfolio_scopes x))
    WHEN (entity_type = 'escalation'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM escalations x))
    WHEN (entity_type = 'coordination_cases'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM coordination_cases x))
    WHEN (entity_type = 'coordination_flags'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM coordination_flags x))
    WHEN (entity_type = 'entity_user_access_request'::text) THEN (entity_id IN ( SELECT (x.id)::text AS id
       FROM entity_user_access_requests x))
    WHEN (entity_type ~~ 'aml%'::text) THEN true
    WHEN (entity_type ~~ 'supervisory%'::text) THEN ( SELECT has_any_permission(( SELECT auth.uid() AS uid), ARRAY['supervisory_spine.view'::text, 'prudential_supervision.view'::text, 'market_conduct.view'::text, 'aml_supervision.view'::text, 'inspection_management.view'::text]) AS has_any_permission)
    WHEN (entity_type = ANY (ARRAY['profile'::text, 'user'::text])) THEN ((entity_id = (( SELECT auth.uid() AS uid))::text) OR ( SELECT has_permission(( SELECT auth.uid() AS uid), 'user_management'::text, 'view'::text) AS has_permission))
    WHEN (entity_type = ANY (ARRAY['classification_schemes'::text, 'classification_values'::text, 'data_domains'::text, 'entity_identifier_types'::text, 'entity_identity_statuses'::text, 'entity_registry_failure_policies'::text, 'entity_resolution_policies'::text, 'form_purposes'::text, 'form_trigger_types'::text, 'lifecycle_stages'::text, 'relationship_types'::text, 'role_types'::text, 'approval_workflow'::text, 'approval_workflows'::text, 'form_template'::text, 'form_version'::text, 'form_management'::text, 'registration_form_config'::text, 'monetary_config'::text, 'fx_rate'::text, 'ubo_policies'::text, 'site_settings'::text, 'engine_rule'::text, 'payment_gateway'::text, 'notification_template'::text, 'sla_configuration'::text, 'sla_escalation_tier'::text, 'escalation_rule'::text, 'monitoring_rule'::text, 'sec_role'::text, 'captcha_configurations'::text, 'integration_connection'::text, 'report_definition'::text, 'report_schedule'::text])) THEN true
    ELSE ( SELECT has_permission(( SELECT auth.uid() AS uid), 'settings'::text, 'view'::text) AS has_permission)
END));
-- The Supervision Loop's number of institutions counts only those the reader may see.
CREATE OR REPLACE FUNCTION public.conduct_supervision_loop_summary(_entity_id uuid DEFAULT NULL::uuid, _from date DEFAULT ((CURRENT_DATE - '1 year'::interval))::date, _to date DEFAULT CURRENT_DATE, _sector_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v jsonb;
  ents uuid[];
BEGIN
  IF NOT public.can_view_conduct_intelligence() THEN
    RAISE EXCEPTION 'Not authorised to view conduct supervision data';
  END IF;

  SELECT array_agg(l.id) INTO ents
  FROM public.licensees l
  WHERE (_entity_id IS NULL OR l.id = _entity_id)
    AND (_sector_id IS NULL OR l.sector_id = _sector_id)
    AND ((SELECT public.conduct_sees_all()) OR l.id = ANY((SELECT public.conduct_visible_entity_ids())::uuid[]));

  ents := COALESCE(ents, ARRAY[]::uuid[]);

  WITH c AS (
    SELECT * FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) complaints
    WHERE licensee_id = ANY(ents)
      AND created_at::date BETWEEN _from AND _to
  ), inv AS (
    SELECT * FROM (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_investigations
    WHERE licensee_id = ANY(ents)
      AND created_at::date BETWEEN _from AND _to
  ), enf AS (
    SELECT * FROM (SELECT * FROM public.enforcement_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) enforcement_actions
    WHERE entity_id = ANY(ents)
      AND date_opened::date BETWEEN _from AND _to
  ), mon AS (
    SELECT * FROM (SELECT * FROM public.conduct_post_closure_monitoring WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_post_closure_monitoring
    WHERE licensee_id = ANY(ents)
  ), rec AS (
    SELECT DISTINCT m.id
    FROM (SELECT * FROM public.conduct_post_closure_monitoring WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) m
    JOIN (SELECT * FROM public.conduct_monitoring_results WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) r
      ON r.entity_id = m.licensee_id AND r.matched
     AND r.evaluated_at >= COALESCE(m.start_date, m.created_at::date)
    WHERE m.licensee_id = ANY(ents)
  ), t2e AS (
    SELECT e.id,
           (SELECT MIN(x.created_at) FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) x
             WHERE x.licensee_id = e.entity_id AND x.created_at <= e.date_opened) AS first_complaint,
           e.date_opened, e.resolution_date, e.closed_at, e.status, e.entity_id
    FROM enf e
  ), prepost AS (
    SELECT e.entity_id, e.date_opened,
      (SELECT COUNT(*) FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) x
        WHERE x.licensee_id = e.entity_id
          AND x.created_at >= e.date_opened - INTERVAL '180 days'
          AND x.created_at < e.date_opened) AS pre_ct,
      (SELECT COUNT(*) FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) x
        WHERE x.licensee_id = e.entity_id
          AND x.created_at > e.date_opened
          AND x.created_at <= e.date_opened + INTERVAL '180 days') AS post_ct
    FROM enf e
  )
  SELECT jsonb_build_object(
    'entity_count', cardinality(ents),
    'funnel', jsonb_build_object(
      'complaints_received', (SELECT COUNT(*) FROM c),
      'classified', (SELECT COUNT(*) FROM c WHERE conduct_risk_category_id IS NOT NULL OR complaint_type_id IS NOT NULL),
      'investigated', (SELECT COUNT(*) FROM inv),
      'enforcement', (SELECT COUNT(*) FROM enf),
      'compliance', (SELECT COUNT(*) FROM enf WHERE resolution_date IS NOT NULL OR closed_at IS NOT NULL OR status IN ('closed','resolved','complied','completed')),
      'closed', (SELECT COUNT(*) FROM c WHERE closed_at IS NOT NULL OR resolved_at IS NOT NULL OR status IN ('closed','resolved')),
      'monitoring', (SELECT COUNT(*) FROM mon),
      'recurrences', (SELECT COUNT(*) FROM rec)
    ),
    'severity_mix', COALESCE((
      SELECT jsonb_object_agg(COALESCE(severity,'unspecified'), n)
      FROM (SELECT severity, COUNT(*) n FROM c GROUP BY severity) s
    ), '{}'::jsonb),
    'effectiveness', jsonb_build_object(
      'time_to_enforcement_avg_days', (SELECT ROUND(AVG(EXTRACT(EPOCH FROM (date_opened - first_complaint))/86400)::numeric,1) FROM t2e WHERE first_complaint IS NOT NULL),
      'time_to_enforcement_min_days', (SELECT ROUND(MIN(EXTRACT(EPOCH FROM (date_opened - first_complaint))/86400)::numeric,1) FROM t2e WHERE first_complaint IS NOT NULL),
      'time_to_enforcement_max_days', (SELECT ROUND(MAX(EXTRACT(EPOCH FROM (date_opened - first_complaint))/86400)::numeric,1) FROM t2e WHERE first_complaint IS NOT NULL),
      'time_to_compliance_avg_days', (SELECT ROUND(AVG(EXTRACT(EPOCH FROM (COALESCE(resolution_date::timestamptz, closed_at) - date_opened))/86400)::numeric,1) FROM t2e WHERE COALESCE(resolution_date::timestamptz, closed_at) IS NOT NULL),
      'interventions', (SELECT COUNT(*) FROM prepost),
      'pre_intervention_avg', (SELECT ROUND(AVG(pre_ct)::numeric,2) FROM prepost),
      'post_intervention_avg', (SELECT ROUND(AVG(post_ct)::numeric,2) FROM prepost),
      'improved_interventions', (SELECT COUNT(*) FROM prepost WHERE post_ct < pre_ct),
      'recurrence_rate', CASE WHEN (SELECT COUNT(*) FROM mon) > 0
        THEN ROUND(((SELECT COUNT(*) FROM rec)::numeric / (SELECT COUNT(*) FROM mon)) * 100, 1) ELSE 0 END
    ),
    'period', jsonb_build_object('from', _from, 'to', _to)
  ) INTO v;

  RETURN v;
END;
$function$;
