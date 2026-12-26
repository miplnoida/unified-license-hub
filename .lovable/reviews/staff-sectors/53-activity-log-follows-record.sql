-- An activity record is read only with the record it is about. Kinds of record the rule did not know (Fit & Proper findings,
-- votes and decisions, notices, returns, people) were open to every member of staff of every regulator.
DROP POLICY case_regulator_boundary ON public.audit_logs;
CREATE POLICY case_regulator_boundary ON public.audit_logs AS RESTRICTIVE FOR SELECT TO authenticated USING ((( SELECT case_scope_open(auth.uid()) AS case_scope_open) OR ( SELECT has_permission(auth.uid(), 'audit_management'::text, 'view'::text) AS has_permission) OR (user_id = ( SELECT auth.uid() AS uid)) OR
CASE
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
    WHEN entity_type IN ('fp_individual') THEN entity_id IN (SELECT x.id::text FROM public.fp_individuals x)
    WHEN entity_type IN ('fp_finding') THEN entity_id IN (SELECT x.id::text FROM public.fp_findings x)
    WHEN entity_type IN ('fp_determination') THEN entity_id IN (SELECT x.id::text FROM public.fp_determinations x)
    WHEN entity_type IN ('fp_condition') THEN entity_id IN (SELECT x.id::text FROM public.fp_conditions x)
    WHEN entity_type IN ('fp_appeal') THEN entity_id IN (SELECT x.id::text FROM public.fp_appeals x)
    WHEN entity_type IN ('fp_screening_run') THEN entity_id IN (SELECT x.id::text FROM public.fp_screening_runs x)
    WHEN entity_type IN ('fp_committee') THEN entity_id IN (SELECT x.id::text FROM public.fp_committees x)
    WHEN entity_type IN ('fp_committee_vote') THEN entity_id IN (SELECT x.id::text FROM public.fp_committee_votes x)
    WHEN entity_type IN ('fp_monitoring_event') THEN entity_id IN (SELECT x.id::text FROM public.fp_monitoring_events x)
    WHEN entity_type IN ('return_filing') THEN entity_id IN (SELECT x.id::text FROM public.return_filings x)
    WHEN entity_type IN ('return','returns_filed','return_filed') THEN entity_id IN (SELECT x.id::text FROM public.returns_filed x)
    WHEN entity_type IN ('compliance_return') THEN entity_id IN (SELECT x.id::text FROM public.compliance_returns x)
    WHEN entity_type IN ('examination_team_member') THEN entity_id IN (SELECT x.id::text FROM public.examination_team_members x)
    WHEN entity_type IN ('examination_finding') THEN entity_id IN (SELECT x.id::text FROM public.examination_findings x)
    WHEN entity_type IN ('examination_data_request') THEN entity_id IN (SELECT x.id::text FROM public.examination_data_requests x)
    WHEN entity_type IN ('examination_workpaper') THEN entity_id IN (SELECT x.id::text FROM public.examination_workpapers x)
    WHEN entity_type IN ('examination_report') THEN entity_id IN (SELECT x.id::text FROM public.examination_reports x)
    WHEN entity_type IN ('inspection') THEN entity_id IN (SELECT x.id::text FROM public.inspections x)
    WHEN entity_type IN ('inspection_finding') THEN entity_id IN (SELECT x.id::text FROM public.inspection_findings x)
    WHEN entity_type IN ('license','licenses') THEN entity_id IN (SELECT x.id::text FROM public.licenses x)
    WHEN entity_type IN ('license_condition') THEN entity_id IN (SELECT x.id::text FROM public.license_conditions x)
    WHEN entity_type IN ('license_variation') THEN entity_id IN (SELECT x.id::text FROM public.license_variations x)
    WHEN entity_type IN ('license_decision_appeal') THEN entity_id IN (SELECT x.id::text FROM public.license_decision_appeals x)
    WHEN entity_type IN ('license_appeal') THEN entity_id IN (SELECT x.id::text FROM public.license_appeals x)
    WHEN entity_type IN ('license_verification_case') THEN entity_id IN (SELECT x.id::text FROM public.license_verification_cases x)
    WHEN entity_type IN ('license_renewal') THEN entity_id IN (SELECT x.id::text FROM public.license_renewals x)
    WHEN entity_type IN ('license_certificate') THEN entity_id IN (SELECT x.id::text FROM public.license_certificates x)
    WHEN entity_type IN ('licensee','licensees','entity') THEN entity_id IN (SELECT x.id::text FROM public.licensees x)
    WHEN entity_type IN ('entity_appointment') THEN entity_id IN (SELECT x.id::text FROM public.entity_appointments x)
    WHEN entity_type IN ('entity_relationship') THEN entity_id IN (SELECT x.id::text FROM public.entity_relationships x)
    WHEN entity_type IN ('entity_change_set') THEN entity_id IN (SELECT x.id::text FROM public.entity_change_sets x)
    WHEN entity_type IN ('entity_license') THEN entity_id IN (SELECT x.id::text FROM public.entity_licenses x)
    WHEN entity_type IN ('entity_user_membership') THEN entity_id IN (SELECT x.id::text FROM public.entity_user_memberships x)
    WHEN entity_type IN ('entity_resolution_case') THEN entity_id IN (SELECT x.id::text FROM public.entity_resolution_cases x)
    WHEN entity_type IN ('financial_group') THEN entity_id IN (SELECT x.id::text FROM public.financial_groups x)
    WHEN entity_type IN ('registration') THEN entity_id IN (SELECT x.id::text FROM public.registrations x)
    WHEN entity_type IN ('application_rfis') THEN entity_id IN (SELECT x.id::text FROM public.application_rfis x)
    WHEN entity_type IN ('application_ai_assessments') THEN entity_id IN (SELECT x.id::text FROM public.application_ai_assessments x)
    WHEN entity_type IN ('payment_attachments') THEN entity_id IN (SELECT x.id::text FROM public.payment_attachments x)
    WHEN entity_type IN ('fee_waiver') THEN entity_id IN (SELECT x.id::text FROM public.fee_waivers x)
    WHEN entity_type IN ('fee_reconciliation_item') THEN entity_id IN (SELECT x.id::text FROM public.fee_reconciliation_items x)
    WHEN entity_type IN ('complaint_escalation_case') THEN entity_id IN (SELECT x.id::text FROM public.complaint_escalation_cases x)
    WHEN entity_type IN ('complaint_rfi') THEN entity_id IN (SELECT x.id::text FROM public.complaint_rfis x)
    WHEN entity_type IN ('complaint_duplicate_pair') THEN entity_id IN (SELECT x.id::text FROM public.complaint_duplicate_pairs x)
    WHEN entity_type IN ('conduct_investigation') THEN entity_id IN (SELECT x.id::text FROM public.conduct_investigations x)
    WHEN entity_type IN ('conduct_action') THEN entity_id IN (SELECT x.id::text FROM public.conduct_actions x)
    WHEN entity_type IN ('conduct_evidence') THEN entity_id IN (SELECT x.id::text FROM public.conduct_evidence x)
    WHEN entity_type IN ('conduct_interview') THEN entity_id IN (SELECT x.id::text FROM public.conduct_interviews x)
    WHEN entity_type IN ('conduct_finding') THEN entity_id IN (SELECT x.id::text FROM public.conduct_findings x)
    WHEN entity_type IN ('prudential_escalation') THEN entity_id IN (SELECT x.id::text FROM public.prudential_escalations x)
    WHEN entity_type IN ('prudential_stress_event') THEN entity_id IN (SELECT x.id::text FROM public.prudential_stress_events x)
    WHEN entity_type IN ('supervisory_finding') THEN entity_id IN (SELECT x.id::text FROM public.supervisory_finding x)
    WHEN entity_type IN ('supervisory_assessment') THEN entity_id IN (SELECT x.id::text FROM public.supervisory_assessment x)
    WHEN entity_type IN ('supervisory_reassessment_requirement') THEN entity_id IN (SELECT x.id::text FROM public.supervisory_reassessment_requirement x)
    WHEN entity_type IN ('correspondence_thread') THEN entity_id IN (SELECT x.id::text FROM public.correspondence_threads x)
    WHEN entity_type IN ('file_upload') THEN entity_id IN (SELECT x.id::text FROM public.file_uploads x)
    WHEN entity_type IN ('document_group') THEN entity_id IN (SELECT x.id::text FROM public.document_groups x)
    WHEN entity_type IN ('document_version') THEN entity_id IN (SELECT x.id::text FROM public.document_versions x)
    WHEN entity_type IN ('notification') THEN entity_id IN (SELECT x.id::text FROM public.notifications x)
    WHEN entity_type IN ('staff_portfolio') THEN entity_id IN (SELECT x.id::text FROM public.staff_portfolios x)
    WHEN entity_type IN ('staff_portfolio_scope') THEN entity_id IN (SELECT x.id::text FROM public.staff_portfolio_scopes x)
    WHEN entity_type IN ('escalation') THEN entity_id IN (SELECT x.id::text FROM public.escalations x)
    WHEN entity_type IN ('coordination_cases') THEN entity_id IN (SELECT x.id::text FROM public.coordination_cases x)
    WHEN entity_type IN ('coordination_flags') THEN entity_id IN (SELECT x.id::text FROM public.coordination_flags x)
    WHEN entity_type IN ('entity_user_access_request') THEN entity_id IN (SELECT x.id::text FROM public.entity_user_access_requests x)
    -- Records of the AML/CFT module keep today's rule; other supervisory records need a supervision view right.
    WHEN entity_type LIKE 'aml%' THEN true
    WHEN entity_type LIKE 'supervisory%' THEN (SELECT public.has_any_permission((SELECT auth.uid()), ARRAY['supervisory_spine.view','prudential_supervision.view','market_conduct.view','aml_supervision.view','inspection_management.view']))
    WHEN entity_type IN ('profile','user') THEN entity_id = (SELECT auth.uid())::text OR (SELECT public.has_permission((SELECT auth.uid()),'user_management','view'))
    -- Settings history names no institution, applicant or person.
    WHEN entity_type IN ('classification_schemes','classification_values','data_domains','entity_identifier_types','entity_identity_statuses','entity_registry_failure_policies','entity_resolution_policies','form_purposes','form_trigger_types','lifecycle_stages','relationship_types','role_types','approval_workflow','approval_workflows','form_template','form_version','form_management','registration_form_config','monetary_config','fx_rate','ubo_policies','site_settings','engine_rule','payment_gateway','notification_template','sla_configuration','sla_escalation_tier','escalation_rule','monitoring_rule','sec_role','captcha_configurations','integration_connection','report_definition','report_schedule') THEN true
    -- Any other kind of record: settings administrators (and, above, auditors and the person who acted).
    ELSE (SELECT public.has_permission((SELECT auth.uid()),'settings','view'))
END));
