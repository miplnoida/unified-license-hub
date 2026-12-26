-- Speed: checks that do not depend on the record ("is this person a super administrator", "do they
-- hold this permission") are settled once per request instead of once per record. Meaning unchanged:
--  * f(auth.uid(), constants) becomes ( SELECT f(auth.uid(), constants) );
--  * has_scoped_permission(..record..) is preceded by its record-independent answers: "all records", "no permission";
--  * can_read_licensee / can_read_license use the once-per-request lists of 0416, compared there for every account.
-- Generated from the live rules by tools/once_per_request.py; AML/CFT and shared supervisory tables are not touched (freeze).
-- compare_rules.py puts every rule back to its old wording and proves the text is the same.
-- Rules that call checks a signed-out visitor cannot run now say so: for signed-in people only.
ALTER POLICY "compliance_returns_read" ON public."compliance_returns"
  USING (can_read_compliance_return(( SELECT auth.uid() AS uid), id));
ALTER POLICY "compliance_returns_update" ON public."compliance_returns"
  USING (can_mutate_compliance_return(( SELECT auth.uid() AS uid), id))
  WITH CHECK ((can_mutate_compliance_return(( SELECT auth.uid() AS uid), id) AND ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR external_can_access_compliance_return_values(( SELECT auth.uid() AS uid), license_id, on_behalf_of_licensee_id, submitter_id, 'can_submit_returns'::text))));
ALTER POLICY "ai_gov_surfaces_read" ON public."ai_governance_surfaces"
  USING (( SELECT ai_gov_can_read(auth.uid()) AS ai_gov_can_read));
ALTER POLICY "Admins manage refunds" ON public."refunds"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Users request refunds" ON public."refunds"
  WITH CHECK ((( SELECT auth.uid() AS uid) = requested_by));
ALTER POLICY "erc_read" ON public."entity_resolution_cases"
  USING (( SELECT sec_has_permission(auth.uid(), 'entity_resolution'::text, 'view'::text) AS sec_has_permission));
ALTER POLICY "rfreq_read" ON public."return_filing_requests"
  USING ((EXISTS ( SELECT 1
   FROM return_filings f
  WHERE ((f.id = return_filing_requests.return_filing_id) AND can_read_entity_returns(( SELECT auth.uid() AS uid), f.entity_id)))));
ALTER POLICY "return_notifications_log_read" ON public."return_notifications_log"
  USING (can_read_return_filed(( SELECT auth.uid() AS uid), return_id));
ALTER POLICY "fee_assessments_read" ON public."fee_assessments"
  USING ((( SELECT is_internal_staff_user(auth.uid()) AS is_internal_staff_user) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = fee_assessments.application_id) AND (a.applicant_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "conduct_emerging_risks_read" ON public."conduct_emerging_risks"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission) AND regulatory_scope_allows(( SELECT auth.uid() AS uid), 'market_conduct'::text, 'view'::text, regulator_id, sector_id, NULL::uuid, NULL::uuid, ( SELECT auth.uid() AS uid)))));
ALTER POLICY "workflow_versions_read" ON public."approval_workflow_versions"
  USING (( SELECT can_read_approval_config(auth.uid()) AS can_read_approval_config));
ALTER POLICY "engine_rule_versions_read" ON public."engine_rule_versions"
  USING (( SELECT can_view_rule_engine() AS can_view_rule_engine));
ALTER POLICY "engine_rule_versions_write" ON public."engine_rule_versions"
  WITH CHECK (( SELECT can_manage_rule_engine() AS can_manage_rule_engine));
ALTER POLICY "entity_sync_conflicts_read" ON public."entity_sync_conflicts"
  USING (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff));
ALTER POLICY "pfmi_principles_read" ON public."pfmi_principles"
  USING (( SELECT can_read_payment_oversight(auth.uid()) AS can_read_payment_oversight));
ALTER POLICY "exam_events_read" ON public."examination_events"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_events.examination_id) AND can_read_examination(( SELECT auth.uid() AS uid), e.entity_id)))));
ALTER POLICY "classification_schemes_read" ON public."classification_schemes"
  USING (( SELECT rdm_can_read() AS rdm_can_read));
ALTER POLICY "classification_values_read" ON public."classification_values"
  USING (( SELECT rdm_can_read() AS rdm_can_read));
ALTER POLICY "lifecycle_stages_read" ON public."lifecycle_stages"
  USING (( SELECT rdm_can_read() AS rdm_can_read));
ALTER POLICY "return_types_write" ON public."return_types"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "Internal read complaint rfi items" ON public."complaint_rfi_items"
  USING ((EXISTS ( SELECT 1
   FROM complaint_rfis r
  WHERE ((r.id = complaint_rfi_items.rfi_id) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)) AND ((r.approval_state = 'dispatched'::text) OR (r.raised_by = ( SELECT auth.uid() AS uid)) OR (r.approver_id = ( SELECT auth.uid() AS uid)) OR ( SELECT can_approve_complaint_rfi(auth.uid()) AS can_approve_complaint_rfi))))));
ALTER POLICY "conduct_cfg_read" ON public."conduct_channels"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "conduct_cfg_write" ON public."conduct_channels" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission)));
ALTER POLICY "aip_read" ON public."appeal_independence_policies"
  USING ((( SELECT has_permission(auth.uid(), 'license_appeals'::text, 'view'::text) AS has_permission) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)));
ALTER POLICY "Read cmr" ON public."conduct_monitoring_rules" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "Write cmr" ON public."conduct_monitoring_rules" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission)));
ALTER POLICY "workflow_types_read" ON public."approval_workflow_types"
  USING (( SELECT can_read_approval_config(auth.uid()) AS can_read_approval_config));
ALTER POLICY "workflow_types_write" ON public."approval_workflow_types"
  USING (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config))
  WITH CHECK (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config));
ALTER POLICY "Staff manage api keys" ON public."api_keys"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)));
ALTER POLICY "cresp_own_read" ON public."complaint_respondents"
  USING ((EXISTS ( SELECT 1
   FROM complaints c
  WHERE ((c.id = complaint_respondents.complaint_id) AND (c.complainant_id = ( SELECT auth.uid() AS uid))))));
ALTER POLICY "cresp_staff_all" ON public."complaint_respondents"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'edit'::text) AS has_complaint_perm)));
ALTER POLICY "Admins manage master data types" ON public."master_data_types"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Admin deletes escalations" ON public."coordination_escalations"
  USING (( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role));
ALTER POLICY "Participants raise escalations" ON public."coordination_escalations"
  WITH CHECK (((raised_by = ( SELECT auth.uid() AS uid)) AND (is_coordination_participant(case_id, ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role))));
ALTER POLICY "Participants read escalations" ON public."coordination_escalations"
  USING ((is_coordination_participant(case_id, ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Raiser assignee owner or admin update" ON public."coordination_escalations"
  USING (((raised_by = ( SELECT auth.uid() AS uid)) OR (assigned_to = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
   FROM coordination_cases c
  WHERE ((c.id = coordination_escalations.case_id) AND (c.owner_user_id = ( SELECT auth.uid() AS uid))))) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Admins manage field conditions" ON public."field_conditions"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "return_validation_rule_versions_write" ON public."return_validation_rule_versions"
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "sec_crit01_internal_read" ON public."return_validation_rule_versions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Admins delete sectors" ON public."sectors"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Admins insert sectors" ON public."sectors"
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Admins update sectors" ON public."sectors"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "corr_events_read" ON public."correspondence_events"
  USING ((correspondence_thread_visible(thread_id, ( SELECT auth.uid() AS uid)) AND ((visible_to_licensee = true) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff))));
ALTER POLICY "corr_threads_insert" ON public."correspondence_threads"
  WITH CHECK ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR ((licensee_id IS NOT NULL) AND (licensee_id = ( SELECT user_licensee_id(auth.uid()) AS user_licensee_id)))));
ALTER POLICY "corr_threads_read" ON public."correspondence_threads"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR ((is_entity_facing = true) AND ((EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = correspondence_threads.source_id) AND (correspondence_threads.source_type = 'application'::text) AND (a.applicant_id = ( SELECT auth.uid() AS uid))))) OR ((NOT (EXISTS ( SELECT 1
   FROM pre_license_users u
  WHERE ((u.id = ( SELECT auth.uid() AS uid)) AND (( SELECT user_licensee_id(auth.uid()) AS user_licensee_id) IS NULL))))) AND (((licensee_id IS NOT NULL) AND (licensee_id = ( SELECT user_licensee_id(auth.uid()) AS user_licensee_id))) OR (created_by = ( SELECT auth.uid() AS uid))))))));
ALTER POLICY "corr_threads_staff_write" ON public."correspondence_threads"
  USING (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff))
  WITH CHECK (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff));
ALTER POLICY "correspondence_follows_institution" ON public."correspondence_threads"
  USING ((( SELECT ((NOT ( SELECT is_internal_staff(( SELECT auth.uid() AS uid)) AS is_internal_staff)) OR ( SELECT is_super_admin(( SELECT auth.uid() AS uid)) AS is_super_admin))) OR (id = ANY (( SELECT correspondence_staff_thread_ids(( SELECT auth.uid() AS uid)) AS correspondence_staff_thread_ids)::uuid[]))));
ALTER POLICY "staff_responsibility_application_read" ON public."correspondence_threads"
  USING (((source_type IS DISTINCT FROM 'application'::text) OR application_within_responsibility(( SELECT auth.uid() AS uid), source_id)));
ALTER POLICY "form lifecycle readable" ON public."form_lifecycle_applicability"
  USING (( SELECT has_permission(auth.uid(), 'form_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "form package items readable" ON public."form_package_items"
  USING (( SELECT has_permission(auth.uid(), 'form_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "staff_responsibility_application_read" ON public."form_responses"
  USING (((entity_type IS NULL) OR (entity_type <> ALL (ARRAY['application'::text, 'pre_application'::text, 'post_application'::text])) OR application_within_responsibility(( SELECT auth.uid() AS uid), safe_uuid((entity_id)::text))));
ALTER POLICY "exam_team_read" ON public."examination_team_members"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_team_members.examination_id) AND can_read_examination(( SELECT auth.uid() AS uid), e.entity_id)))));
ALTER POLICY "exam_team_write" ON public."examination_team_members"
  USING ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)))
  WITH CHECK ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)));
ALTER POLICY "examination_team_members_scope_delete" ON public."examination_team_members"
  USING (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_team_members_scope_insert" ON public."examination_team_members"
  WITH CHECK (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_team_members_scope_read" ON public."examination_team_members"
  USING (examination_child_read_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_team_members_scope_update" ON public."examination_team_members"
  USING (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "submission values readable by staff" ON public."form_submission_values"
  USING ((( SELECT has_permission(auth.uid(), 'form_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM form_responses r
  WHERE ((r.id = form_submission_values.response_id) AND (r.user_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "fp_condition_events_read" ON public."fp_condition_events"
  USING ((( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'view'::text) AS has_permission) AND (((individual_id IS NULL) AND fp_regulator_visible(regulator_id)) OR can_read_fp_individual(( SELECT auth.uid() AS uid), individual_id))));
ALTER POLICY "fp_condition_evidence_read" ON public."fp_condition_evidence"
  USING ((((individual_id IS NULL) AND ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'view'::text) AS has_permission) AND fp_regulator_visible(regulator_id)) OR can_read_fp_individual(( SELECT auth.uid() AS uid), individual_id)));
ALTER POLICY "fp_condition_evidence_review" ON public."fp_condition_evidence"
  USING ((( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) AND (((individual_id IS NULL) AND fp_regulator_visible(regulator_id)) OR can_read_fp_individual(( SELECT auth.uid() AS uid), individual_id))))
  WITH CHECK ((( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) AND (((individual_id IS NULL) AND fp_regulator_visible(regulator_id)) OR can_read_fp_individual(( SELECT auth.uid() AS uid), individual_id))));
ALTER POLICY "fp_condition_evidence_write" ON public."fp_condition_evidence"
  WITH CHECK ((( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) AND (((individual_id IS NULL) AND fp_regulator_visible(regulator_id)) OR can_read_fp_individual(( SELECT auth.uid() AS uid), individual_id))));
ALTER POLICY "fp_individual_roles_delete" ON public."fp_individual_roles"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'delete'::text) AS has_permission)));
ALTER POLICY "fp_individual_roles_insert" ON public."fp_individual_roles"
  WITH CHECK (((created_by = ( SELECT auth.uid() AS uid)) AND ( SELECT can_act_on_fp(auth.uid()) AS can_act_on_fp) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'view_all_entities'::text) AS has_permission) OR user_has_entity_assignment(( SELECT auth.uid() AS uid), licensee_id, ( SELECT regulatory_function_for_module('fit_and_proper'::text) AS regulatory_function_for_module)))));
ALTER POLICY "fp_individual_roles_read" ON public."fp_individual_roles"
  USING ((can_read_fp_licensee(( SELECT auth.uid() AS uid), licensee_id) OR can_read_fp_individual(( SELECT auth.uid() AS uid), individual_id)));
ALTER POLICY "fp_individual_roles_update" ON public."fp_individual_roles"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission)));
ALTER POLICY "exam_findings_read" ON public."examination_findings"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_findings.examination_id) AND can_read_examination_in_domain(( SELECT auth.uid() AS uid), e.entity_id, e.domain_code)))));
ALTER POLICY "exam_findings_write" ON public."examination_findings"
  USING ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)))
  WITH CHECK ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)));
ALTER POLICY "examination_findings_scope_delete" ON public."examination_findings"
  USING (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_findings_scope_insert" ON public."examination_findings"
  WITH CHECK (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_findings_scope_read" ON public."examination_findings"
  USING (examination_child_read_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_findings_scope_update" ON public."examination_findings"
  USING (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "fp_monitoring_events_read" ON public."fp_monitoring_events"
  USING (can_read_fp_individual(( SELECT auth.uid() AS uid), individual_id));
ALTER POLICY "fp_monitoring_events_write" ON public."fp_monitoring_events"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "fp_screening_runs_read" ON public."fp_screening_runs"
  USING ((can_read_fp_individual(( SELECT auth.uid() AS uid), individual_id) OR can_read_fp_assessment(( SELECT auth.uid() AS uid), assessment_id)));
ALTER POLICY "fp_screening_runs_write" ON public."fp_screening_runs"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "fp_task_evidence_read" ON public."fp_task_evidence"
  USING ((EXISTS ( SELECT 1
   FROM fp_manual_screening_tasks t
  WHERE ((t.id = fp_task_evidence.task_id) AND (can_read_fp_individual(( SELECT auth.uid() AS uid), t.individual_id) OR (t.assigned_to = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "fp_task_evidence_write" ON public."fp_task_evidence"
  USING (((uploaded_by = ( SELECT auth.uid() AS uid)) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission)))
  WITH CHECK (((uploaded_by = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM fp_manual_screening_tasks t
  WHERE ((t.id = fp_task_evidence.task_id) AND ((t.assigned_to = ( SELECT auth.uid() AS uid)) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)))))));
ALTER POLICY "fp_training_attestations_insert" ON public."fp_training_attestations"
  WITH CHECK ((user_id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "fp_training_attestations_read" ON public."fp_training_attestations"
  USING (((user_id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_fp_staff(auth.uid()) AS is_fp_staff)));
ALTER POLICY "gcm_read" ON public."group_consolidation_methods"
  USING (can_read_financial_group(( SELECT auth.uid() AS uid), group_id));
ALTER POLICY "gcm_write" ON public."group_consolidation_methods"
  USING (can_manage_financial_group_in_scope(( SELECT auth.uid() AS uid), group_id))
  WITH CHECK (can_manage_financial_group_in_scope(( SELECT auth.uid() AS uid), group_id));
ALTER POLICY "gea_delete" ON public."group_ewi_alerts"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "gea_insert" ON public."group_ewi_alerts"
  WITH CHECK (( SELECT can_manage_financial_group(auth.uid()) AS can_manage_financial_group));
ALTER POLICY "gea_read" ON public."group_ewi_alerts"
  USING (can_read_financial_group(( SELECT auth.uid() AS uid), group_id));
ALTER POLICY "gea_update" ON public."group_ewi_alerts"
  USING (( SELECT can_manage_financial_group(auth.uid()) AS can_manage_financial_group))
  WITH CHECK (( SELECT can_manage_financial_group(auth.uid()) AS can_manage_financial_group));
ALTER POLICY "grs_read" ON public."group_risk_scores"
  USING (can_read_financial_group(( SELECT auth.uid() AS uid), group_id));
ALTER POLICY "lap_read" ON public."license_appeal_participation"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'license_appeals'::text, 'view'::text) AS has_permission) OR (user_id = ( SELECT auth.uid() AS uid))));
ALTER POLICY "ige_read" ON public."intragroup_exposures"
  USING (can_read_financial_group(( SELECT auth.uid() AS uid), group_id));
ALTER POLICY "ige_write" ON public."intragroup_exposures"
  USING (can_manage_financial_group_in_scope(( SELECT auth.uid() AS uid), group_id))
  WITH CHECK (can_manage_financial_group_in_scope(( SELECT auth.uid() AS uid), group_id));
ALTER POLICY "Admins insert queue" ON public."job_queue"
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Admins read queue" ON public."job_queue"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "return_validation_rules_write" ON public."return_validation_rules"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "sec_crit01_internal_read" ON public."return_validation_rules"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "application_rfi_auto_rules_read" ON public."application_rfi_auto_rules"
  USING ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)));
ALTER POLICY "application_rfi_auto_rules_write" ON public."application_rfi_auto_rules"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'manage_config'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "Internal staff read UBO policy" ON public."ubo_policies"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) AS has_permission)));
ALTER POLICY "return_notification_templates_write" ON public."return_notification_templates"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "Admins or super_admins manage" ON public."business_calendar_holidays"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "entity_identifier_types_read" ON public."entity_identifier_types"
  USING (( SELECT rdm_can_read() AS rdm_can_read));
ALTER POLICY "esc_cases_read" ON public."complaint_escalation_cases"
  USING ((( SELECT has_complaint_perm(auth.uid(), 'triage'::text) AS has_complaint_perm) OR ( SELECT has_complaint_perm(auth.uid(), 'view_all'::text) AS has_complaint_perm) OR ( SELECT has_complaint_perm(auth.uid(), 'escalate'::text) AS has_complaint_perm)));
ALTER POLICY "esc_log_read" ON public."complaint_escalation_log"
  USING ((( SELECT has_complaint_perm(auth.uid(), 'triage'::text) AS has_complaint_perm) OR ( SELECT has_complaint_perm(auth.uid(), 'view_all'::text) AS has_complaint_perm)));
ALTER POLICY "Admins manage ppoc mapping sectors" ON public."ppoc_mapping_sectors"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "PPOC views own mapping sectors" ON public."ppoc_mapping_sectors"
  USING ((EXISTS ( SELECT 1
   FROM ppoc_entity_mappings m
  WHERE ((m.id = ppoc_mapping_sectors.mapping_id) AND (m.ppoc_user_id = ( SELECT auth.uid() AS uid))))));
ALTER POLICY "ai_governance_models_read" ON public."ai_governance_models"
  USING (( SELECT ai_gov_can_read(auth.uid()) AS ai_gov_can_read));
ALTER POLICY "gcs_read" ON public."group_consolidated_snapshots"
  USING (can_read_financial_group(( SELECT auth.uid() AS uid), group_id));
ALTER POLICY "return_due_dates_write" ON public."return_due_dates"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "sec_crit01_internal_read" ON public."return_due_dates"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "return_form_data_delete" ON public."return_form_data"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'delete'::text) AS has_permission)));
ALTER POLICY "return_form_data_insert" ON public."return_form_data"
  WITH CHECK (can_mutate_return_filed(( SELECT auth.uid() AS uid), return_id));
ALTER POLICY "return_form_data_read" ON public."return_form_data"
  USING (can_read_return_filed(( SELECT auth.uid() AS uid), return_id));
ALTER POLICY "return_form_data_update" ON public."return_form_data"
  USING (can_mutate_return_filed(( SELECT auth.uid() AS uid), return_id))
  WITH CHECK (can_mutate_return_filed(( SELECT auth.uid() AS uid), return_id));
ALTER POLICY "return_comments_delete" ON public."return_comments"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'delete'::text) AS has_permission)));
ALTER POLICY "return_comments_insert" ON public."return_comments"
  WITH CHECK ((can_read_return_filed(( SELECT auth.uid() AS uid), return_id) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) AS has_permission) OR can_mutate_return_filed(( SELECT auth.uid() AS uid), return_id))));
ALTER POLICY "return_comments_read" ON public."return_comments"
  USING (can_read_return_filed(( SELECT auth.uid() AS uid), return_id));
ALTER POLICY "return_comments_update" ON public."return_comments"
  USING (can_mutate_return_filed(( SELECT auth.uid() AS uid), return_id))
  WITH CHECK (can_mutate_return_filed(( SELECT auth.uid() AS uid), return_id));
ALTER POLICY "sla escalation dispatches admin read" ON public."sla_escalation_dispatches"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "return_requests_delete" ON public."return_requests"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "return_requests_insert" ON public."return_requests"
  WITH CHECK ((( SELECT has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) AS has_permission) OR can_mutate_return_filed(( SELECT auth.uid() AS uid), return_id)));
ALTER POLICY "return_requests_read" ON public."return_requests"
  USING ((can_read_return_filed(( SELECT auth.uid() AS uid), return_id) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "return_requests_update" ON public."return_requests"
  USING ((( SELECT has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) AS has_permission) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)))
  WITH CHECK ((( SELECT has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) AS has_permission) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)));
ALTER POLICY "appointments readable" ON public."entity_appointments"
  USING (((( SELECT sec_is_internal_user(auth.uid()) AS sec_is_internal_user) AND (( SELECT has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'view'::text) AS has_permission))) OR wb_entity_member(entity_id)));
ALTER POLICY "ownership readable" ON public."ownership_interests"
  USING (((( SELECT sec_is_internal_user(auth.uid()) AS sec_is_internal_user) AND ( SELECT has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) AS has_permission)) OR wb_entity_member(owned_entity_id)));
ALTER POLICY "ai_governance_activity_attempts_read" ON public."ai_governance_activity_attempts"
  USING (( SELECT ai_gov_can_read(auth.uid()) AS ai_gov_can_read));
ALTER POLICY "rfv_read" ON public."return_filing_versions"
  USING ((EXISTS ( SELECT 1
   FROM return_filings f
  WHERE ((f.id = return_filing_versions.return_filing_id) AND can_read_entity_returns(( SELECT auth.uid() AS uid), f.entity_id)))));
ALTER POLICY "doc_versions_insert_via_group" ON public."document_versions"
  WITH CHECK (((uploaded_by = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM document_groups g
  WHERE ((g.id = document_versions.group_id) AND ((g.owner_id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_doc_staff(auth.uid()) AS is_doc_staff)))))));
ALTER POLICY "doc_versions_select_via_group" ON public."document_versions"
  USING ((EXISTS ( SELECT 1
   FROM document_groups g
  WHERE ((g.id = document_versions.group_id) AND ((g.owner_id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_doc_staff(auth.uid()) AS is_doc_staff))))));
ALTER POLICY "effect map readable by internal staff" ON public."post_license_effect_map"
  USING (( SELECT has_permission(auth.uid(), 'license_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "report_runtime_config admin write" ON public."report_runtime_config"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."report_runtime_config"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "examination_origin_read" ON public."examination_origin"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_any_permission(auth.uid(), ARRAY['supervisory_spine.view'::text, 'prudential_supervision.view'::text, 'market_conduct.run_conduct_analytics'::text, 'aml_supervision.view'::text]) AS has_any_permission)));
ALTER POLICY "examination_origin_write" ON public."examination_origin"
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_any_permission(auth.uid(), ARRAY['supervisory_spine.create'::text, 'supervisory_spine.edit'::text, 'prudential_supervision.record_camels_assessment'::text, 'market_conduct.run_conduct_analytics'::text]) AS has_any_permission)));
ALTER POLICY "Author can delete own message" ON public."coordination_messages"
  USING (((author_id = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Participants can post messages" ON public."coordination_messages"
  WITH CHECK (((author_id = ( SELECT auth.uid() AS uid)) AND is_coordination_participant(case_id, ( SELECT auth.uid() AS uid))));
ALTER POLICY "Participants can read messages" ON public."coordination_messages"
  USING ((is_coordination_participant(case_id, ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "prudential_risk_taxonomy_write" ON public."prudential_risk_taxonomy"
  USING (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config))
  WITH CHECK (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config));
ALTER POLICY "sec_crit01_internal_read" ON public."prudential_risk_taxonomy"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Owner can add participants" ON public."coordination_participants"
  WITH CHECK (((EXISTS ( SELECT 1
   FROM coordination_cases c
  WHERE ((c.id = coordination_participants.case_id) AND (c.owner_user_id = ( SELECT auth.uid() AS uid))))) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Owner can remove participants" ON public."coordination_participants"
  USING (((EXISTS ( SELECT 1
   FROM coordination_cases c
  WHERE ((c.id = coordination_participants.case_id) AND (c.owner_user_id = ( SELECT auth.uid() AS uid))))) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Participants can view participant list" ON public."coordination_participants"
  USING ((is_coordination_participant(case_id, ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Self or owner can update clearance" ON public."coordination_participants"
  USING (((user_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
   FROM coordination_cases c
  WHERE ((c.id = coordination_participants.case_id) AND (c.owner_user_id = ( SELECT auth.uid() AS uid))))) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "appeal_panel_members_manage" ON public."license_appeal_panel_members"
  USING (( SELECT has_permission(auth.uid(), 'license_appeals'::text, 'manage_config'::text) AS has_permission))
  WITH CHECK (( SELECT has_permission(auth.uid(), 'license_appeals'::text, 'manage_config'::text) AS has_permission));
ALTER POLICY "appeal_panel_members_select" ON public."license_appeal_panel_members"
  USING (( SELECT has_permission(auth.uid(), 'license_appeals'::text, 'view'::text) AS has_permission));
ALTER POLICY "Internal staff can read the public config allowlist" ON public."config_public_read_allowlist"
  USING (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff));
ALTER POLICY "encc_read" ON public."enforcement_case_number_counters"
  USING (( SELECT can_act_on_enforcement(auth.uid(), 'view'::text) AS can_act_on_enforcement));
ALTER POLICY "conduct_priority_configs_read" ON public."conduct_priority_configs"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "acknowledgements readable by staff and the filing entity" ON public."post_license_acknowledgements"
  USING ((( SELECT has_permission(auth.uid(), 'license_management'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = post_license_acknowledgements.application_id) AND ((a.applicant_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
           FROM entity_user_memberships m
          WHERE ((m.entity_id = a.entity_id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND entity_membership_current(m.status, m.effective_from, m.effective_to))))))))));
ALTER POLICY "return_form_versions_read" ON public."return_form_versions"
  USING (can_read_return_filed(( SELECT auth.uid() AS uid), return_id));
ALTER POLICY "return_form_versions_write" ON public."return_form_versions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "Manage report definitions" ON public."report_definitions" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "Read report definitions" ON public."report_definitions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "external_users_denied_report_definitions" ON public."report_definitions"
  USING ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)))
  WITH CHECK ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)));
ALTER POLICY "share classes readable" ON public."share_classes"
  USING ((( SELECT has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) AS has_permission) OR ((entity_id IS NOT NULL) AND wb_entity_member(entity_id))));
ALTER POLICY "cva_staff_all" ON public."complaint_vulnerability_assessments"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'edit'::text) AS has_complaint_perm)));
ALTER POLICY "dup_clusters_read" ON public."complaint_duplicate_clusters"
  USING ((( SELECT has_complaint_perm(auth.uid(), 'triage'::text) AS has_complaint_perm) OR ( SELECT has_complaint_perm(auth.uid(), 'view_all'::text) AS has_complaint_perm)));
ALTER POLICY "dup_clusters_write" ON public."complaint_duplicate_clusters"
  USING (( SELECT has_complaint_perm(auth.uid(), 'triage'::text) AS has_complaint_perm))
  WITH CHECK (( SELECT has_complaint_perm(auth.uid(), 'triage'::text) AS has_complaint_perm));
ALTER POLICY "Staff can read event channel templates" ON public."notification_event_channel_templates"
  USING (( SELECT has_permission(auth.uid(), 'notification_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "rpt_cfg_read" ON public."report_dashboard_widgets"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT has_permission(auth.uid(), 'report_management'::text, 'view'::text) AS has_permission) AND (NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)))));
ALTER POLICY "rpt_cfg_write" ON public."report_dashboard_widgets" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "Admins can manage ppoc mappings" ON public."ppoc_entity_mappings"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Users can view own ppoc mappings" ON public."ppoc_entity_mappings"
  USING ((ppoc_user_id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "pre_license_users_admin_write" ON public."pre_license_users"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'manage_pre_license'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'manage_pre_license'::text) AS has_permission)));
ALTER POLICY "pre_license_users_insert_self" ON public."pre_license_users"
  WITH CHECK ((id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "pre_license_users_read" ON public."pre_license_users"
  USING (((id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'manage_pre_license'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'view_all_entities'::text) AS has_permission)));
ALTER POLICY "pre_license_users_update_self" ON public."pre_license_users"
  USING ((id = ( SELECT auth.uid() AS uid)))
  WITH CHECK ((id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "reb_read" ON public."registration_entity_bindings"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (EXISTS ( SELECT 1
   FROM registrations r
  WHERE ((r.id = registration_entity_bindings.registration_id) AND (r.user_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "Read conduct signal events" ON public."conduct_signal_events"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "scan events readable by owner or internal staff" ON public."file_upload_scan_events"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR (EXISTS ( SELECT 1
   FROM file_uploads fu
  WHERE ((fu.id = file_upload_scan_events.file_upload_id) AND (fu.uploaded_by = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "engine_rule_tests_read" ON public."engine_rule_tests"
  USING (( SELECT can_view_rule_engine() AS can_view_rule_engine));
ALTER POLICY "engine_rule_tests_write" ON public."engine_rule_tests"
  WITH CHECK (( SELECT can_manage_rule_engine() AS can_manage_rule_engine));
ALTER POLICY "Internal staff insert results" ON public."sufficiency_evaluation_results"
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role)));
ALTER POLICY "Read own or internal results" ON public."sufficiency_evaluation_results"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role) OR (evaluation_id IN ( SELECT se.id
   FROM (sufficiency_evaluations se
     JOIN applications a ON ((a.id = se.application_id)))
  WHERE (a.applicant_id = ( SELECT auth.uid() AS uid))))));
ALTER POLICY "form domains readable" ON public."form_data_domains"
  USING (( SELECT has_permission(auth.uid(), 'form_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "Super admin reads package history" ON public."system_subscription_package_history"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "Internal staff insert evaluations" ON public."sufficiency_evaluations"
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role)));
ALTER POLICY "Read own or internal evaluations" ON public."sufficiency_evaluations"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role) OR (application_id IN ( SELECT applications.id
   FROM applications
  WHERE (applications.applicant_id = ( SELECT auth.uid() AS uid))))));
ALTER POLICY "staff_responsibility_read" ON public."sufficiency_evaluations"
  USING (((application_id IS NULL) OR application_within_responsibility(( SELECT auth.uid() AS uid), application_id)));
ALTER POLICY "Internal insert overrides" ON public."sufficiency_overrides"
  WITH CHECK ((( SELECT auth.uid() AS uid) = overridden_by));
ALTER POLICY "Internal staff read sufficiency overrides" ON public."sufficiency_overrides"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role)));
ALTER POLICY "form applicability readable" ON public."form_applicability_rules"
  USING (( SELECT has_permission(auth.uid(), 'form_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "Admins manage complaint types" ON public."complaint_types"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "role_types_read" ON public."role_types"
  USING (( SELECT rdm_can_read() AS rdm_can_read));
ALTER POLICY "relationship_types_read" ON public."relationship_types"
  USING (( SELECT rdm_can_read() AS rdm_can_read));
ALTER POLICY "Complaint staff read reconsiderations" ON public."complaint_reconsiderations"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
ALTER POLICY "Read conduct AI use cases" ON public."conduct_ai_use_cases"
  USING (( SELECT ai_gov_can_read(auth.uid()) AS ai_gov_can_read));
ALTER POLICY "Read conduct AI insights" ON public."conduct_ai_insights"
  USING (( SELECT ai_gov_can_read(auth.uid()) AS ai_gov_can_read));
ALTER POLICY "ews_read" ON public."enforcement_workflow_stages"
  USING ((( SELECT can_act_on_enforcement(auth.uid(), 'view'::text) AS can_act_on_enforcement) OR ( SELECT can_read_enforcement(auth.uid(), NULL::uuid) AS can_read_enforcement)));
ALTER POLICY "ewt_read" ON public."enforcement_workflow_transitions"
  USING ((( SELECT can_act_on_enforcement(auth.uid(), 'view'::text) AS can_act_on_enforcement) OR ( SELECT can_read_enforcement(auth.uid(), NULL::uuid) AS can_read_enforcement)));
ALTER POLICY "par_read" ON public."prudential_action_responses"
  USING ((prudential_action_staff_can_read(( SELECT auth.uid() AS uid), action_id) OR prudential_action_visible_to_institution_user(( SELECT auth.uid() AS uid), action_id)));
ALTER POLICY "Manage conduct alerts" ON public."conduct_alerts" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT has_scoped_permission(auth.uid(), 'conduct_alerts'::text, 'edit'::text, NULL::uuid, NULL::uuid, NULL::uuid, NULL::uuid) AS has_scoped_permission) OR (( SELECT has_permission(auth.uid(), 'conduct_alerts'::text, 'edit'::text) AS has_permission) AND has_scoped_permission(( SELECT auth.uid() AS uid), 'conduct_alerts'::text, 'edit'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_alerts.licensee_id)), NULL::uuid))) OR (( SELECT has_scoped_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text, NULL::uuid, NULL::uuid, NULL::uuid, NULL::uuid) AS has_scoped_permission) OR (( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text) AS has_permission) AND has_scoped_permission(( SELECT auth.uid() AS uid), 'market_conduct'::text, 'manage_complaints'::text, NULL::uuid, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_alerts.licensee_id)), NULL::uuid)))))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR has_scoped_permission(( SELECT auth.uid() AS uid), 'conduct_alerts'::text, 'edit'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_alerts.licensee_id)), NULL::uuid) OR has_scoped_permission(( SELECT auth.uid() AS uid), 'market_conduct'::text, 'manage_complaints'::text, NULL::uuid, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_alerts.licensee_id)), NULL::uuid)));
ALTER POLICY "Read conduct alerts" ON public."conduct_alerts" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT has_scoped_permission(auth.uid(), 'conduct_alerts'::text, 'view'::text, NULL::uuid, NULL::uuid, NULL::uuid, NULL::uuid) AS has_scoped_permission) OR (( SELECT has_permission(auth.uid(), 'conduct_alerts'::text, 'view'::text) AS has_permission) AND has_scoped_permission(( SELECT auth.uid() AS uid), 'conduct_alerts'::text, 'view'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_alerts.licensee_id)), NULL::uuid))) OR (( SELECT has_scoped_permission(auth.uid(), 'market_conduct'::text, 'view'::text, NULL::uuid, NULL::uuid, NULL::uuid, NULL::uuid) AS has_scoped_permission) OR (( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission) AND has_scoped_permission(( SELECT auth.uid() AS uid), 'market_conduct'::text, 'view'::text, NULL::uuid, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_alerts.licensee_id)), NULL::uuid)))));
ALTER POLICY "sec_crit01_internal_read" ON public."classification_change_log"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "staff_responsibility_read" ON public."sufficiency_determinations"
  USING (((application_id IS NULL) OR application_within_responsibility(( SELECT auth.uid() AS uid), application_id)));
ALTER POLICY "sufficiency_determinations_read" ON public."sufficiency_determinations"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role)));
ALTER POLICY "engine_rule_tasks_read" ON public."engine_rule_tasks"
  USING (( SELECT can_view_rule_engine() AS can_view_rule_engine));
ALTER POLICY "engine_rule_tasks_update" ON public."engine_rule_tasks"
  USING (( SELECT can_view_rule_engine() AS can_view_rule_engine))
  WITH CHECK (( SELECT can_view_rule_engine() AS can_view_rule_engine));
ALTER POLICY "Admins manage captcha configurations" ON public."captcha_configurations"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "ai_insights_feedback_update" ON public."ai_insights"
  USING (((module = 'prudential'::text) AND ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission)))
  WITH CHECK (((module = 'prudential'::text) AND ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission)));
ALTER POLICY "ai_insights_insert" ON public."ai_insights"
  WITH CHECK (((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)) AND (review_status = 'pending'::text) AND (reviewer_id IS NULL) AND (reviewed_at IS NULL)));
ALTER POLICY "ai_insights_insert_prudential" ON public."ai_insights"
  WITH CHECK (((module = 'prudential'::text) AND ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission) AND (review_status = 'pending'::text) AND (reviewer_id IS NULL) AND (reviewed_at IS NULL)));
ALTER POLICY "ai_insights_read" ON public."ai_insights"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'executive_oversight'::text, 'receive_ils'::text) AS has_permission)));
ALTER POLICY "ai_insights_read_prudential" ON public."ai_insights"
  USING (((module = 'prudential'::text) AND ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission)));
ALTER POLICY "decision_authority_rules_read" ON public."decision_authority_rules"
  USING (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff));
ALTER POLICY "sec_crit01_internal_read" ON public."authorization_classes"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Admins manage master data items" ON public."master_data_items"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "regulatory requests readable" ON public."regulatory_requests"
  USING (((( SELECT sec_is_internal_user(auth.uid()) AS sec_is_internal_user) AND ( SELECT has_permission(auth.uid(), 'regulatory_requests'::text, 'view'::text) AS has_permission)) OR wb_entity_member(entity_id)));
ALTER POLICY "Admins manage reinsurance contracts" ON public."reinsurance_contracts"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Entity users read own reinsurance contracts" ON public."reinsurance_contracts"
  USING ((EXISTS ( SELECT 1
   FROM entity_user_access eua
  WHERE ((eua.user_id = ( SELECT auth.uid() AS uid)) AND (eua.entity_id = reinsurance_contracts.entity_id) AND (eua.is_active = true) AND ((eua.end_date IS NULL) OR (eua.end_date > now()))))));
ALTER POLICY "Internal staff read reinsurance contracts" ON public."reinsurance_contracts"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role)));
ALTER POLICY "Delete own favorites" ON public."report_favorites"
  USING ((user_id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "Insert own favorites" ON public."report_favorites"
  WITH CHECK ((user_id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "Read own favorites" ON public."report_favorites"
  USING ((user_id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "Create report filters" ON public."report_filters"
  WITH CHECK ((( SELECT auth.uid() AS uid) = created_by));
ALTER POLICY "Delete own filters" ON public."report_filters"
  USING (((created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Read report filters" ON public."report_filters"
  USING (((is_global = true) OR (created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Update own filters" ON public."report_filters"
  USING (((created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Insert own report logs" ON public."report_logs"
  WITH CHECK ((executed_by = ( SELECT auth.uid() AS uid)));
ALTER POLICY "Insert report logs" ON public."report_logs"
  WITH CHECK ((( SELECT auth.uid() AS uid) = executed_by));
ALTER POLICY "Read report logs" ON public."report_logs" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (executed_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'report_management.view'::text) AS has_permission)));
ALTER POLICY "Insert files for own runs" ON public."report_run_files"
  WITH CHECK ((EXISTS ( SELECT 1
   FROM reports r
  WHERE ((r.id = report_run_files.report_run_id) AND ((r.created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role))))));
ALTER POLICY "Read files of accessible runs" ON public."report_run_files"
  USING ((EXISTS ( SELECT 1
   FROM reports r
  WHERE ((r.id = report_run_files.report_run_id) AND ((r.created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role))))));
ALTER POLICY "document_categories_admin_write" ON public."document_categories"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin))
  WITH CHECK (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "Admins delete reports" ON public."reports" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "Internal users create reports" ON public."reports" TO authenticated
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "Internal users read reports" ON public."reports" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ((created_by = ( SELECT auth.uid() AS uid)) AND ( SELECT has_permission(auth.uid(), 'report_management'::text, 'view'::text) AS has_permission))));
ALTER POLICY "Owners update reports" ON public."reports"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "external_users_denied_reports" ON public."reports"
  USING ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)))
  WITH CHECK ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)));
ALTER POLICY "res_arr_read" ON public."resilience_arrangements"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'operational_resilience'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission)));
ALTER POLICY "res_arr_write" ON public."resilience_arrangements"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'operational_resilience'::text, 'edit'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'operational_resilience'::text, 'edit'::text) AS has_permission)));
ALTER POLICY "ceal_ins" ON public."conduct_evidence_access_log"
  WITH CHECK ((actor_id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "ceal_read" ON public."conduct_evidence_access_log"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "cir internal read" ON public."conduct_intelligence_reports"
  USING (( SELECT can_view_conduct_intelligence() AS can_view_conduct_intelligence));
ALTER POLICY "cir write" ON public."conduct_intelligence_reports"
  USING (( SELECT can_manage_conduct_intelligence() AS can_manage_conduct_intelligence))
  WITH CHECK (( SELECT can_manage_conduct_intelligence() AS can_manage_conduct_intelligence));
ALTER POLICY "lce_read" ON public."license_condition_evidence"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'license_management'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM licenses l
  WHERE ((l.id = license_condition_evidence.license_id) AND (l.holder_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "return_edit_requests_delete" ON public."return_edit_requests"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "return_edit_requests_insert" ON public."return_edit_requests"
  WITH CHECK ((can_read_return_filed(( SELECT auth.uid() AS uid), return_id) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "return_edit_requests_read" ON public."return_edit_requests"
  USING ((can_read_return_filed(( SELECT auth.uid() AS uid), return_id) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "return_edit_requests_update" ON public."return_edit_requests"
  USING ((( SELECT has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) AS has_permission) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)))
  WITH CHECK ((( SELECT has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) AS has_permission) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)));
ALTER POLICY "change items readable" ON public."entity_change_items"
  USING ((EXISTS ( SELECT 1
   FROM entity_change_sets cs
  WHERE ((cs.id = entity_change_items.change_set_id) AND ((( SELECT sec_is_internal_user(auth.uid()) AS sec_is_internal_user) AND ( SELECT has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) AS has_permission)) OR wb_entity_member(cs.entity_id))))));
ALTER POLICY "Add conduct signal evidence" ON public."conduct_signal_evidence"
  WITH CHECK (((added_by = ( SELECT auth.uid() AS uid)) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'run_conduct_analytics'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text) AS has_permission))));
ALTER POLICY "Read conduct signal evidence" ON public."conduct_signal_evidence"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "Requesters reply on own tickets" ON public."support_ticket_messages"
  WITH CHECK (((author_id = ( SELECT auth.uid() AS uid)) AND (is_internal = false) AND (EXISTS ( SELECT 1
   FROM support_tickets t
  WHERE ((t.id = support_ticket_messages.ticket_id) AND (t.requester_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "Requesters view own ticket messages" ON public."support_ticket_messages"
  USING (((is_internal = false) AND (EXISTS ( SELECT 1
   FROM support_tickets t
  WHERE ((t.id = support_ticket_messages.ticket_id) AND (t.requester_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "Support staff reply on tickets" ON public."support_ticket_messages"
  WITH CHECK (((author_id = ( SELECT auth.uid() AS uid)) AND ( SELECT support_is_staff(auth.uid()) AS support_is_staff)));
ALTER POLICY "Support staff view all ticket messages" ON public."support_ticket_messages"
  USING (( SELECT support_is_staff(auth.uid()) AS support_is_staff));
ALTER POLICY "Admins manage late fees" ON public."late_fee_structures"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "license_conditions_write" ON public."license_conditions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'license_management'::text, 'manage_conditions'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'license_management'::text, 'manage_conditions'::text) AS has_permission)));
ALTER POLICY "fp links readable by licensing and applicant" ON public."application_fp_links"
  USING ((( SELECT has_permission(auth.uid(), 'application_management'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = application_fp_links.application_id) AND ((a.applicant_id = ( SELECT auth.uid() AS uid)) OR wb_entity_member(a.entity_id)))))));
ALTER POLICY "Staff read triage audit" ON public."conduct_triage_audit_events"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role)));
ALTER POLICY "Internal staff read audit determinations" ON public."licensing_audit_determinations"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role)));
ALTER POLICY "Licensing staff update audit determinations" ON public."licensing_audit_determinations"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role)));
ALTER POLICY "Licensing staff write audit determinations" ON public."licensing_audit_determinations"
  WITH CHECK (((issued_by = ( SELECT auth.uid() AS uid)) AND (( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role))));
ALTER POLICY "Requesters create own tickets" ON public."support_tickets"
  WITH CHECK ((requester_id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "Requesters view own tickets" ON public."support_tickets"
  USING ((requester_id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "Support staff update tickets" ON public."support_tickets"
  USING (( SELECT support_is_staff(auth.uid()) AS support_is_staff))
  WITH CHECK (( SELECT support_is_staff(auth.uid()) AS support_is_staff));
ALTER POLICY "Support staff view all tickets" ON public."support_tickets"
  USING (( SELECT support_is_staff(auth.uid()) AS support_is_staff));
ALTER POLICY "doc_groups_delete_own_or_staff" ON public."document_groups"
  USING (((owner_id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)));
ALTER POLICY "doc_groups_insert_own" ON public."document_groups"
  WITH CHECK ((owner_id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "doc_groups_select_own_or_staff" ON public."document_groups"
  USING (
CASE
    WHEN (disposition_status = 'disposed'::text) THEN (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT dms_has('manage_retention'::text) AS dms_has))
    ELSE ((owner_id = ( SELECT auth.uid() AS uid)) OR dms_staff_reads_source(( SELECT auth.uid() AS uid), entity_type) OR dms_can_view_document(id))
END);
ALTER POLICY "document_relationships_select_via_group" ON public."document_relationships"
  USING ((EXISTS ( SELECT 1
   FROM document_groups g
  WHERE ((g.id = document_relationships.document_group_id) AND ((g.owner_id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_doc_staff(auth.uid()) AS is_doc_staff))))));
ALTER POLICY "document_relationships_staff_write" ON public."document_relationships"
  USING (( SELECT is_doc_staff(auth.uid()) AS is_doc_staff))
  WITH CHECK (( SELECT is_doc_staff(auth.uid()) AS is_doc_staff));
ALTER POLICY "ca_staff_read" ON public."complaint_allegations"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)));
ALTER POLICY "entity_data_authority_rules_read" ON public."entity_data_authority_rules"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) AND ( SELECT rdm_can_read() AS rdm_can_read)));
ALTER POLICY "conduct_cfg_read" ON public."conduct_products"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "conduct_cfg_write" ON public."conduct_products" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission)));
ALTER POLICY "fp_screening_configs_write" ON public."fp_screening_configs"
  USING (( SELECT can_manage_fp_config(auth.uid()) AS can_manage_fp_config))
  WITH CHECK (( SELECT can_manage_fp_config(auth.uid()) AS can_manage_fp_config));
ALTER POLICY "sec_crit01_internal_read" ON public."fp_screening_configs"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Admins or super_admins manage" ON public."sla_configurations"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."sla_configurations"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "cmrr_read" ON public."conduct_monitoring_rule_runs" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "cmrr_write" ON public."conduct_monitoring_rule_runs" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'run_conduct_analytics'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'run_conduct_analytics'::text) AS has_permission)));
ALTER POLICY "Internal staff manage correspondence templates" ON public."correspondence_templates"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role)));
ALTER POLICY "Admins manage status catalogue" ON public."complaint_status_catalogue"
  USING (( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role))
  WITH CHECK (( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role));
ALTER POLICY "rpt_cfg_read" ON public."report_source_filters"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT has_permission(auth.uid(), 'report_management'::text, 'view'::text) AS has_permission) AND (NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)))));
ALTER POLICY "rpt_cfg_write" ON public."report_source_filters" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "ger_write" ON public."group_ewi_rules"
  USING (( SELECT can_manage_financial_group(auth.uid()) AS can_manage_financial_group))
  WITH CHECK (( SELECT can_manage_financial_group(auth.uid()) AS can_manage_financial_group));
ALTER POLICY "sec_crit01_internal_read" ON public."group_ewi_rules"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "prudential_ratio_versions_write" ON public."prudential_ratio_versions"
  USING (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config))
  WITH CHECK (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config));
ALTER POLICY "sec_crit01_internal_read" ON public."prudential_ratio_versions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "return_filing_extensions_read" ON public."return_filing_extensions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR returns_can_view_filing_scope(entity_id)));
ALTER POLICY "Admins or super_admins manage" ON public."sla_escalation_tiers"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."sla_escalation_tiers"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "acknowledgements_read" ON public."application_acknowledgements"
  USING (can_read_application(( SELECT auth.uid() AS uid), application_id));
ALTER POLICY "staff_responsibility_read" ON public."application_acknowledgements"
  USING (((application_id IS NULL) OR application_within_responsibility(( SELECT auth.uid() AS uid), application_id)));
ALTER POLICY "prudential_threshold_versions_write" ON public."prudential_threshold_versions"
  USING (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config))
  WITH CHECK (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config));
ALTER POLICY "sec_crit01_internal_read" ON public."prudential_threshold_versions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "admins manage scoring config" ON public."complaint_duplicate_scoring_config"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "fp_screening_execution_rules_write" ON public."fp_screening_execution_rules"
  USING (( SELECT can_manage_fp_config(auth.uid()) AS can_manage_fp_config))
  WITH CHECK (( SELECT can_manage_fp_config(auth.uid()) AS can_manage_fp_config));
ALTER POLICY "sec_crit01_internal_read" ON public."fp_screening_execution_rules"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Admins manage weights" ON public."risk_score_weights"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Internal read weights" ON public."risk_score_weights"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role)));
ALTER POLICY "conduct_cfg_read" ON public."conduct_risk_categories"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "conduct_cfg_write" ON public."conduct_risk_categories" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission)));
ALTER POLICY "rpt_cfg_read" ON public."report_source_columns"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT has_permission(auth.uid(), 'report_management'::text, 'view'::text) AS has_permission) AND (NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)))));
ALTER POLICY "rpt_cfg_write" ON public."report_source_columns" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "cpic_admin_write" ON public."complaint_public_intake_config"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'edit'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'edit'::text) AS has_permission)));
ALTER POLICY "cparties_own_read" ON public."complaint_parties"
  USING ((EXISTS ( SELECT 1
   FROM complaints c
  WHERE ((c.id = complaint_parties.complaint_id) AND (c.complainant_id = ( SELECT auth.uid() AS uid))))));
ALTER POLICY "cparties_staff_all" ON public."complaint_parties"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'edit'::text) AS has_complaint_perm)));
ALTER POLICY "aia_read" ON public."ai_insight_actions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'executive_oversight'::text, 'receive_ils'::text) AS has_permission)));
ALTER POLICY "Admins manage licensing gate configuration" ON public."licensing_gate_configs"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'system_settings'::text, 'edit'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'system_settings'::text, 'edit'::text) AS has_permission)));
ALTER POLICY "Staff can view licensing gate configuration" ON public."licensing_gate_configs"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'system_settings'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "cib_read" ON public."complaint_import_batches"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
ALTER POLICY "fp_sector_decision_rules_write" ON public."fp_sector_decision_rules"
  USING (( SELECT can_manage_fp_config(auth.uid()) AS can_manage_fp_config))
  WITH CHECK (( SELECT can_manage_fp_config(auth.uid()) AS can_manage_fp_config));
ALTER POLICY "sec_crit01_internal_read" ON public."fp_sector_decision_rules"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Read conduct rule versions" ON public."conduct_monitoring_rule_versions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "ccp_own_read" ON public."complaint_contact_preferences"
  USING ((EXISTS ( SELECT 1
   FROM complaints c
  WHERE ((c.id = complaint_contact_preferences.complaint_id) AND (c.complainant_id = ( SELECT auth.uid() AS uid))))));
ALTER POLICY "ccp_staff_all" ON public."complaint_contact_preferences"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'edit'::text) AS has_complaint_perm)));
ALTER POLICY "members and staff read requests" ON public."entity_user_access_requests"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR entity_access_is_member(( SELECT auth.uid() AS uid), entity_id)));
ALTER POLICY "members and staff read request events" ON public."entity_user_access_request_events"
  USING ((EXISTS ( SELECT 1
   FROM entity_user_access_requests r
  WHERE ((r.id = entity_user_access_request_events.request_id) AND (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR entity_access_is_member(( SELECT auth.uid() AS uid), r.entity_id))))));
ALTER POLICY "Settings administrators read email test log" ON public."email_provider_test_log"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) AND ( SELECT has_permission(auth.uid(), 'settings'::text, 'edit'::text) AS has_permission))));
ALTER POLICY "exec snapshots captured by dashboard viewers" ON public."executive_dashboard_snapshots"
  WITH CHECK (((captured_by = ( SELECT auth.uid() AS uid)) AND ( SELECT has_permission(auth.uid(), 'admin_dashboard'::text, 'view'::text) AS has_permission)));
ALTER POLICY "exec snapshots readable by own capture or dashboard viewers" ON public."executive_dashboard_snapshots"
  USING (((captured_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_permission(auth.uid(), 'admin_dashboard'::text, 'view'::text) AS has_permission)));
ALTER POLICY "document_retention_policies_admin_write" ON public."document_retention_policies"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin))
  WITH CHECK (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "sec_crit01_internal_read" ON public."document_retention_policies"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "organizations_read" ON public."organizations"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'view_all_entities'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM licensees e
  WHERE ((e.party_id = organizations.party_id) AND ((e.id IS NOT NULL) AND (( SELECT licensee_read_all(( SELECT auth.uid() AS uid)) AS licensee_read_all) OR (e.id = ANY (( SELECT licensee_readable_ids(( SELECT auth.uid() AS uid)) AS licensee_readable_ids)::uuid[])))))))));
ALTER POLICY "Admins manage decision options" ON public."decision_options"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."decision_options"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "pae_read" ON public."prudential_action_events"
  USING ((prudential_action_staff_can_read(( SELECT auth.uid() AS uid), action_id) OR ((actor_id = ( SELECT auth.uid() AS uid)) AND prudential_action_visible_to_institution_user(( SELECT auth.uid() AS uid), action_id))));
ALTER POLICY "request requirements readable" ON public."regulatory_request_form_requirements"
  USING ((( SELECT has_permission(auth.uid(), 'regulatory_requests'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM regulatory_requests rr
  WHERE ((rr.id = regulatory_request_form_requirements.request_id) AND wb_entity_member(rr.entity_id))))));
ALTER POLICY "Admins manage categories" ON public."categories"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "appeal_panels_manage" ON public."license_appeal_panels"
  USING (( SELECT has_permission(auth.uid(), 'license_appeals'::text, 'manage_config'::text) AS has_permission))
  WITH CHECK (( SELECT has_permission(auth.uid(), 'license_appeals'::text, 'manage_config'::text) AS has_permission));
ALTER POLICY "appeal_panels_select" ON public."license_appeal_panels"
  USING (( SELECT has_permission(auth.uid(), 'license_appeals'::text, 'view'::text) AS has_permission));
ALTER POLICY "license_certificates_write" ON public."license_certificates"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'license_management'::text, 'manage_certificates'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'license_management'::text, 'manage_certificates'::text) AS has_permission)));
ALTER POLICY "Payment receipts are readable by those entitled to the payment" ON public."payment_receipts"
  USING (fee_can_view_payment(( SELECT auth.uid() AS uid), payment_id));
ALTER POLICY "external_payment_receipts_capability_gate" ON public."payment_receipts"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR external_can_access_payment(( SELECT auth.uid() AS uid), payment_id, 'can_view_status'::text) OR external_can_access_payment(( SELECT auth.uid() AS uid), payment_id, 'can_submit'::text)));
ALTER POLICY "Author or admin can delete remarks" ON public."payment_remarks"
  USING (((author_id = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Author or admin can update remarks" ON public."payment_remarks"
  USING (((author_id = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Payment remarks are readable by those entitled to the payment" ON public."payment_remarks"
  USING (fee_can_view_payment(( SELECT auth.uid() AS uid), payment_id));
ALTER POLICY "external_payment_remarks_capability_gate" ON public."payment_remarks"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR external_can_access_payment(( SELECT auth.uid() AS uid), payment_id, 'can_view_status'::text) OR external_can_access_payment(( SELECT auth.uid() AS uid), payment_id, 'can_submit'::text)))
  WITH CHECK ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)));
ALTER POLICY "licensee_channels_write" ON public."licensee_channels"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'manage_products_channels'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'manage_products_channels'::text) AS has_permission)));
ALTER POLICY "lmn_read" ON public."license_matter_notices"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'license_management'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM licenses l
  WHERE ((l.id = license_matter_notices.license_id) AND (l.holder_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "Users view own digest log" ON public."notification_digest_log" TO authenticated
  USING (((( SELECT auth.uid() AS uid) = user_id) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "lmr_read" ON public."license_matter_representations"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'license_management'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM licenses l
  WHERE ((l.id = license_matter_representations.license_id) AND (l.holder_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "entity_registry_failure_policies_read" ON public."entity_registry_failure_policies"
  USING (( SELECT rdm_can_read() AS rdm_can_read));
ALTER POLICY "rdm config readable by permitted staff" ON public."data_concepts"
  USING ((( SELECT has_permission(auth.uid(), 'regulatory_data_model'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'form_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "Users read own digest runs" ON public."notification_digest_runs"
  USING ((user_id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "organization names readable" ON public."organization_names"
  USING ((( SELECT has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM licensees l
  WHERE ((l.party_id = organization_names.party_id) AND wb_entity_member(l.id))))));
ALTER POLICY "Admins manage fee rules" ON public."fee_rules"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "license_renewals_read" ON public."license_renewals"
  USING ((((license_id IS NOT NULL) AND (( SELECT license_read_all(( SELECT auth.uid() AS uid)) AS license_read_all) OR (license_id = ANY (( SELECT license_readable_ids(( SELECT auth.uid() AS uid)) AS license_readable_ids)::uuid[])))) OR (initiated_by = ( SELECT auth.uid() AS uid))));
ALTER POLICY "poe_read" ON public."payment_oversight_events"
  USING (( SELECT can_read_payment_oversight(auth.uid()) AS can_read_payment_oversight));
ALTER POLICY "psi_read" ON public."payment_system_incidents"
  USING (( SELECT can_read_payment_oversight(auth.uid()) AS can_read_payment_oversight));
ALTER POLICY "psi_write" ON public."payment_system_incidents"
  USING (( SELECT can_act_on_payment_oversight(auth.uid(), 'edit'::text) AS can_act_on_payment_oversight))
  WITH CHECK (( SELECT can_act_on_payment_oversight(auth.uid(), 'edit'::text) AS can_act_on_payment_oversight));
ALTER POLICY "ecp_read" ON public."entity_currency_profiles"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'view'::text) AS has_permission) OR entity_membership_capability(( SELECT auth.uid() AS uid), entity_id, 'returns.view'::text)));
ALTER POLICY "Internal staff read all registrations" ON public."registrations"
  USING ((( SELECT is_super_admin(( SELECT auth.uid() AS uid)) AS is_super_admin) OR (( SELECT sec_is_internal_user(( SELECT auth.uid() AS uid)) AS sec_is_internal_user) AND ( SELECT has_permission(( SELECT auth.uid() AS uid), 'registration_management'::text, 'view'::text) AS has_permission))));
ALTER POLICY "Users can read own registrations" ON public."registrations"
  USING ((( SELECT auth.uid() AS uid) = user_id));
ALTER POLICY "migration decisions readable" ON public."rdm_migration_decisions"
  USING ((( SELECT has_permission(auth.uid(), 'regulatory_data_model'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'form_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "pacr_delete" ON public."prudential_assessment_component_ratings"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'delete'::text) AS has_permission)));
ALTER POLICY "pacr_insert" ON public."prudential_assessment_component_ratings"
  WITH CHECK ((( SELECT can_act_on_prudential(auth.uid()) AS can_act_on_prudential) AND (EXISTS ( SELECT 1
   FROM prudential_assessments a
  WHERE ((a.id = prudential_assessment_component_ratings.assessment_id) AND can_read_prudential_entity(( SELECT auth.uid() AS uid), a.entity_id))))));
ALTER POLICY "pacr_read" ON public."prudential_assessment_component_ratings"
  USING ((EXISTS ( SELECT 1
   FROM prudential_assessments a
  WHERE ((a.id = prudential_assessment_component_ratings.assessment_id) AND can_read_prudential_entity(( SELECT auth.uid() AS uid), a.entity_id)))));
ALTER POLICY "pacr_update" ON public."prudential_assessment_component_ratings"
  USING ((( SELECT can_act_on_prudential(auth.uid()) AS can_act_on_prudential) AND (EXISTS ( SELECT 1
   FROM prudential_assessments a
  WHERE ((a.id = prudential_assessment_component_ratings.assessment_id) AND can_read_prudential_entity(( SELECT auth.uid() AS uid), a.entity_id))))))
  WITH CHECK (( SELECT can_act_on_prudential(auth.uid()) AS can_act_on_prudential));
ALTER POLICY "Evidence may only be attached to a payment you may see" ON public."payment_attachments"
  WITH CHECK (((uploaded_by = ( SELECT auth.uid() AS uid)) AND fee_can_view_payment(( SELECT auth.uid() AS uid), payment_id)));
ALTER POLICY "Payment attachments are readable by those entitled to the payme" ON public."payment_attachments"
  USING (fee_can_view_payment(( SELECT auth.uid() AS uid), payment_id));
ALTER POLICY "external_payment_attachments_capability_gate" ON public."payment_attachments"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR external_can_access_payment(( SELECT auth.uid() AS uid), payment_id, 'can_view_status'::text) OR external_can_access_payment(( SELECT auth.uid() AS uid), payment_id, 'can_submit'::text)))
  WITH CHECK (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR ((uploaded_by = ( SELECT auth.uid() AS uid)) AND (external_can_access_payment(( SELECT auth.uid() AS uid), payment_id, 'can_submit'::text) OR external_can_access_payment(( SELECT auth.uid() AS uid), payment_id, 'can_view_status'::text)))));
ALTER POLICY "integration_alert_rules_read" ON public."integration_alert_rules"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'settings'::text, 'view'::text) AS has_permission)));
ALTER POLICY "integration_alert_rules_write" ON public."integration_alert_rules"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'settings'::text, 'edit'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'settings'::text, 'edit'::text) AS has_permission)));
ALTER POLICY "prudential_stress_indicators_write" ON public."prudential_stress_indicators"
  USING (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config))
  WITH CHECK (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config));
ALTER POLICY "sec_crit01_internal_read" ON public."prudential_stress_indicators"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "fp_findings_read" ON public."fp_findings"
  USING ((can_read_fp_individual(( SELECT auth.uid() AS uid), individual_id) OR can_read_fp_assessment(( SELECT auth.uid() AS uid), assessment_id)));
ALTER POLICY "fp_findings_write" ON public."fp_findings"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "eire_audit_read" ON public."entity_identity_resolution_events"
  USING (( SELECT onboarding_can_view_audit(auth.uid()) AS onboarding_can_view_audit));
ALTER POLICY "approval_step_actions_read" ON public."approval_step_actions"
  USING (( SELECT can_read_approval_config(auth.uid()) AS can_read_approval_config));
ALTER POLICY "approval_step_actions_write" ON public."approval_step_actions"
  USING (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config))
  WITH CHECK (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config));
ALTER POLICY "ce_read" ON public."conduct_evidence" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct_investigation'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct_investigation'::text, 'manage_evidence_repository'::text) AS has_permission)));
ALTER POLICY "ce_write" ON public."conduct_evidence" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct_investigation'::text, 'manage_evidence_repository'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct_investigation'::text, 'manage_evidence_repository'::text) AS has_permission)));
ALTER POLICY "ci_read" ON public."conduct_investigations" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT has_scoped_permission(auth.uid(), 'conduct_investigations'::text, 'view'::text, NULL::uuid, NULL::uuid, NULL::uuid, NULL::uuid) AS has_scoped_permission) OR (( SELECT has_permission(auth.uid(), 'conduct_investigations'::text, 'view'::text) AS has_permission) AND has_scoped_permission(( SELECT auth.uid() AS uid), 'conduct_investigations'::text, 'view'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_investigations.licensee_id)), NULL::uuid))) OR (( SELECT has_scoped_permission(auth.uid(), 'market_conduct_investigation'::text, 'view'::text, NULL::uuid, NULL::uuid, NULL::uuid, NULL::uuid) AS has_scoped_permission) OR (( SELECT has_permission(auth.uid(), 'market_conduct_investigation'::text, 'view'::text) AS has_permission) AND has_scoped_permission(( SELECT auth.uid() AS uid), 'market_conduct_investigation'::text, 'view'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_investigations.licensee_id)), NULL::uuid))) OR (( SELECT has_scoped_permission(auth.uid(), 'market_conduct_investigation'::text, 'access_investigation_workspace'::text, NULL::uuid, NULL::uuid, NULL::uuid, NULL::uuid) AS has_scoped_permission) OR (( SELECT has_permission(auth.uid(), 'market_conduct_investigation'::text, 'access_investigation_workspace'::text) AS has_permission) AND has_scoped_permission(( SELECT auth.uid() AS uid), 'market_conduct_investigation'::text, 'access_investigation_workspace'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_investigations.licensee_id)), NULL::uuid)))));
ALTER POLICY "ci_write" ON public."conduct_investigations" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT has_scoped_permission(auth.uid(), 'market_conduct_investigation'::text, 'access_investigation_workspace'::text, NULL::uuid, NULL::uuid, NULL::uuid, NULL::uuid) AS has_scoped_permission) OR (( SELECT has_permission(auth.uid(), 'market_conduct_investigation'::text, 'access_investigation_workspace'::text) AS has_permission) AND has_scoped_permission(( SELECT auth.uid() AS uid), 'market_conduct_investigation'::text, 'access_investigation_workspace'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_investigations.licensee_id)), NULL::uuid)))))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR has_scoped_permission(( SELECT auth.uid() AS uid), 'market_conduct_investigation'::text, 'access_investigation_workspace'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_investigations.licensee_id)), NULL::uuid)));
ALTER POLICY "rfvr_read" ON public."return_filing_validation_results"
  USING ((EXISTS ( SELECT 1
   FROM return_filings f
  WHERE ((f.id = return_filing_validation_results.return_filing_id) AND can_read_entity_returns(( SELECT auth.uid() AS uid), f.entity_id)))));
ALTER POLICY "Staff with settings view can read retry queue" ON public."integration_retry_queue"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'settings'::text, 'view'::text) AS has_permission)));
ALTER POLICY "osm_elevated_read" ON public."onboarding_security_metadata"
  USING (( SELECT onboarding_can_view_security_audit(auth.uid()) AS onboarding_can_view_security_audit));
ALTER POLICY "external users denied supervisory actions" ON public."legacy_supervisory_plan_actions"
  USING ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)))
  WITH CHECK ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)));
ALTER POLICY "supervisory actions admin manage" ON public."legacy_supervisory_plan_actions"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)));
ALTER POLICY "supervisory actions entity read" ON public."legacy_supervisory_plan_actions"
  USING ((EXISTS ( SELECT 1
   FROM (legacy_supervisory_plans p
     JOIN entity_user_access eua ON ((eua.entity_id = p.entity_id)))
  WHERE ((p.id = legacy_supervisory_plan_actions.plan_id) AND (eua.user_id = ( SELECT auth.uid() AS uid)) AND entity_link_current(eua.is_active, eua.start_date, eua.end_date)))));
ALTER POLICY "Admins manage rule sets" ON public."sufficiency_rule_sets"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Internal staff read sufficiency rule sets" ON public."sufficiency_rule_sets"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role)));
ALTER POLICY "Admins manage sufficiency rules" ON public."sufficiency_rules"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Internal staff read sufficiency rules" ON public."sufficiency_rules"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."entity_membership_role_permissions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "sec_crit01_internal_read" ON public."identity_capability_register"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "legal_referrals_insert" ON public."application_legal_referrals"
  WITH CHECK (((referred_by = ( SELECT auth.uid() AS uid)) AND (status = 'referred'::text) AND (returned_at IS NULL) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'edit'::text) AS has_permission))));
ALTER POLICY "legal_referrals_read" ON public."application_legal_referrals"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_legal_access(auth.uid()) AS has_legal_access) OR (referred_to = ( SELECT auth.uid() AS uid)) OR (referred_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "legal_referrals_update" ON public."application_legal_referrals"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_legal_access(auth.uid()) AS has_legal_access) OR (referred_to = ( SELECT auth.uid() AS uid)) OR (referred_by = ( SELECT auth.uid() AS uid))))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_legal_access(auth.uid()) AS has_legal_access) OR (referred_to = ( SELECT auth.uid() AS uid)) OR (referred_by = ( SELECT auth.uid() AS uid))));
ALTER POLICY "staff_responsibility_read" ON public."application_legal_referrals"
  USING (((application_id IS NULL) OR application_within_responsibility(( SELECT auth.uid() AS uid), application_id)));
ALTER POLICY "appeal_panel_snapshots_select" ON public."license_appeal_panel_snapshots"
  USING (can_read_license_appeal(( SELECT auth.uid() AS uid), appeal_id));
ALTER POLICY "ai_governance_instructions_read" ON public."ai_governance_instructions"
  USING (( SELECT ai_gov_can_read(auth.uid()) AS ai_gov_can_read));
ALTER POLICY "sec_crit01_internal_read" ON public."authorization_schemes"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "entity_registry_bindings_read" ON public."entity_registry_bindings"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) AND ( SELECT rdm_can_read() AS rdm_can_read)));
ALTER POLICY "approval_actions_delete" ON public."approval_actions"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "approval_actions_insert" ON public."approval_actions"
  WITH CHECK (((( SELECT auth.uid() AS uid) = actor_id) AND ( SELECT can_act_on_approval(auth.uid()) AS can_act_on_approval)));
ALTER POLICY "approval_actions_read" ON public."approval_actions"
  USING (((( SELECT auth.uid() AS uid) = actor_id) OR ( SELECT can_read_approval_config(auth.uid()) AS can_read_approval_config) OR ( SELECT can_act_on_approval(auth.uid()) AS can_act_on_approval)));
ALTER POLICY "approval_actions_update" ON public."approval_actions"
  USING (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config))
  WITH CHECK (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config));
ALTER POLICY "staff_responsibility_read" ON public."approval_actions"
  USING (((application_id IS NULL) OR application_within_responsibility(( SELECT auth.uid() AS uid), application_id)));
ALTER POLICY "fp_individuals_delete" ON public."fp_individuals"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'delete'::text) AS has_permission)));
ALTER POLICY "fp_individuals_insert" ON public."fp_individuals"
  WITH CHECK (((created_by = ( SELECT auth.uid() AS uid)) AND (( SELECT can_act_on_fp(auth.uid()) AS can_act_on_fp) OR (user_id = ( SELECT auth.uid() AS uid)))));
ALTER POLICY "fp_individuals_read" ON public."fp_individuals"
  USING (can_read_fp_individual(( SELECT auth.uid() AS uid), id));
ALTER POLICY "fp_individuals_update" ON public."fp_individuals"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission) OR (user_id = ( SELECT auth.uid() AS uid))))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission) OR (user_id = ( SELECT auth.uid() AS uid))));
ALTER POLICY "fp_regulator_scope_read" ON public."fp_individuals"
  USING (((user_id = ( SELECT auth.uid() AS uid)) OR fp_row_in_scope(NULL::uuid, id)));
ALTER POLICY "fp_manual_screening_tasks_read" ON public."fp_manual_screening_tasks"
  USING ((can_read_fp_individual(( SELECT auth.uid() AS uid), individual_id) OR can_read_fp_assessment(( SELECT auth.uid() AS uid), assessment_id) OR (assigned_to = ( SELECT auth.uid() AS uid))));
ALTER POLICY "fp_manual_screening_tasks_write" ON public."fp_manual_screening_tasks"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission) OR (assigned_to = ( SELECT auth.uid() AS uid))))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission) OR (assigned_to = ( SELECT auth.uid() AS uid))));
ALTER POLICY "licensee_products_write" ON public."licensee_products"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'manage_products_channels'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'manage_products_channels'::text) AS has_permission)));
ALTER POLICY "rmv_read" ON public."return_metric_values"
  USING (can_read_entity_returns(( SELECT auth.uid() AS uid), entity_id));
ALTER POLICY "Admins manage registration form configs" ON public."registration_form_configs"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_security_admin_read" ON public."identity_governed_tables"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "Internal staff read all registration submissions" ON public."registration_form_submissions" TO authenticated
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role)));
ALTER POLICY "Users can insert own form submissions" ON public."registration_form_submissions"
  WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));
ALTER POLICY "Users can read own form submissions" ON public."registration_form_submissions"
  USING ((( SELECT auth.uid() AS uid) = user_id));
ALTER POLICY "Users can update own form submissions" ON public."registration_form_submissions"
  USING ((( SELECT auth.uid() AS uid) = user_id))
  WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));
ALTER POLICY "rje_read" ON public."registration_journey_events"
  USING (((user_id = ( SELECT auth.uid() AS uid)) OR ( SELECT onboarding_can_view_audit(auth.uid()) AS onboarding_can_view_audit)));
ALTER POLICY "Rule engine viewers read module test history" ON public."module_rule_tests"
  USING (( SELECT can_view_rule_engine(auth.uid()) AS can_view_rule_engine));
ALTER POLICY "Users read own digest items" ON public."notification_digest_items"
  USING ((EXISTS ( SELECT 1
   FROM notification_digest_runs r
  WHERE ((r.id = notification_digest_items.run_id) AND (r.user_id = ( SELECT auth.uid() AS uid))))));
ALTER POLICY "Admins can read all roles" ON public."user_roles"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Only super_admin can delete roles" ON public."user_roles"
  USING (( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role));
ALTER POLICY "Only super_admin can insert roles" ON public."user_roles"
  WITH CHECK (( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role));
ALTER POLICY "Only super_admin can update roles" ON public."user_roles"
  USING (( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role))
  WITH CHECK (( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role));
ALTER POLICY "Users can read own roles" ON public."user_roles"
  USING ((( SELECT auth.uid() AS uid) = user_id));
ALTER POLICY "Users manage own notification prefs" ON public."notification_preferences"
  USING ((( SELECT auth.uid() AS uid) = user_id))
  WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));
ALTER POLICY "Admins read event preferences" ON public."notification_user_event_preferences"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Users manage own event preferences" ON public."notification_user_event_preferences"
  USING ((( SELECT auth.uid() AS uid) = user_id))
  WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));
ALTER POLICY "prudential_data_feed_logs_read" ON public."prudential_data_feed_logs"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) AS has_permission) OR ( SELECT can_act_on_prudential(auth.uid()) AS can_act_on_prudential)));
ALTER POLICY "detection runs readable by supervisors" ON public."prudential_detection_runs"
  USING ((( SELECT (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) AS has_permission))) OR (( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission) AND ((entity_id IS NULL) OR (entity_id IN ( SELECT prudential_scope_entity_ids() AS prudential_scope_entity_ids))))));
ALTER POLICY "Super admins read credential sanitisation log" ON public."sec_credential_sanitisation_log"
  USING (( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role));
ALTER POLICY "appeal_events_insert" ON public."license_appeal_events"
  WITH CHECK (can_read_license_appeal(( SELECT auth.uid() AS uid), appeal_id));
ALTER POLICY "appeal_events_select" ON public."license_appeal_events"
  USING (can_read_license_appeal(( SELECT auth.uid() AS uid), appeal_id));
ALTER POLICY "ccr_read" ON public."complaint_closure_reviews"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
ALTER POLICY "res_inc_read" ON public."resilience_incidents"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'operational_resilience'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission)));
ALTER POLICY "res_inc_write" ON public."resilience_incidents"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'operational_resilience'::text, 'edit'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'operational_resilience'::text, 'edit'::text) AS has_permission)));
ALTER POLICY "return_audit_log_insert" ON public."return_audit_log"
  WITH CHECK (((performed_by = ( SELECT auth.uid() AS uid)) AND can_read_return_filed(( SELECT auth.uid() AS uid), return_id)));
ALTER POLICY "return_audit_log_read" ON public."return_audit_log"
  USING (can_read_return_filed(( SELECT auth.uid() AS uid), return_id));
ALTER POLICY "cah_staff_read" ON public."complaint_allegation_history"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)));
ALTER POLICY "thematic_review_actions_internal_read" ON public."thematic_review_actions"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_actions"
  USING (thematic_review_in_scope(( SELECT auth.uid() AS uid), review_id));
ALTER POLICY "Internal read tre" ON public."thematic_review_entities"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_entities"
  USING (thematic_review_in_scope(( SELECT auth.uid() AS uid), review_id));
ALTER POLICY "Internal read tre_ev" ON public."thematic_review_evidence"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_evidence"
  USING (thematic_review_in_scope(( SELECT auth.uid() AS uid), review_id));
ALTER POLICY "license_terms_read" ON public."license_terms"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'license_management'::text, 'view'::text) AS has_permission) OR ((license_id IS NOT NULL) AND (( SELECT license_read_all(( SELECT auth.uid() AS uid)) AS license_read_all) OR (license_id = ANY (( SELECT license_readable_ids(( SELECT auth.uid() AS uid)) AS license_readable_ids)::uuid[]))))));
ALTER POLICY "thematic_review_findings_internal_read" ON public."thematic_review_findings"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_findings"
  USING (thematic_review_in_scope(( SELECT auth.uid() AS uid), review_id));
ALTER POLICY "thematic_review_letters_internal_read" ON public."thematic_review_letters"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_letters"
  USING (thematic_review_in_scope(( SELECT auth.uid() AS uid), review_id));
ALTER POLICY "Admins manage fee components" ON public."fee_components"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Applicants read own fee components" ON public."fee_components"
  USING (((EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = fee_components.application_id) AND (a.applicant_id = ( SELECT auth.uid() AS uid))))) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role)));
ALTER POLICY "Admins can read all profiles" ON public."profiles"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Admins can update any profile" ON public."profiles"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Internal staff can read profiles for triage" ON public."profiles"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role)));
ALTER POLICY "Users can read own profile" ON public."profiles"
  USING ((( SELECT auth.uid() AS uid) = id));
ALTER POLICY "Users can update own profile" ON public."profiles"
  USING ((( SELECT auth.uid() AS uid) = id))
  WITH CHECK ((( SELECT auth.uid() AS uid) = id));
ALTER POLICY "Admins manage sub_sectors" ON public."sub_sectors"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "application_ai_assessments_read" ON public."application_ai_assessments"
  USING ((can_read_application(( SELECT auth.uid() AS uid), application_id) AND (NOT ( SELECT has_external_role(auth.uid()) AS has_external_role))));
ALTER POLICY "staff_responsibility_read" ON public."application_ai_assessments"
  USING (((application_id IS NULL) OR application_within_responsibility(( SELECT auth.uid() AS uid), application_id)));
ALTER POLICY "Manage alert thresholds" ON public."conduct_alert_thresholds"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Read alert thresholds" ON public."conduct_alert_thresholds"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)));
ALTER POLICY "conduct_cfg_read" ON public."conduct_alert_thresholds" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "conduct_cfg_write" ON public."conduct_alert_thresholds" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission)));
ALTER POLICY "thematic_review_products_internal_read" ON public."thematic_review_products"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_products"
  USING (thematic_review_in_scope(( SELECT auth.uid() AS uid), review_id));
ALTER POLICY "Internal read trr" ON public."thematic_review_reports"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_reports"
  USING (thematic_review_in_scope(( SELECT auth.uid() AS uid), review_id));
ALTER POLICY "thematic_review_status_history_internal_read" ON public."thematic_review_status_history"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_status_history"
  USING (thematic_review_in_scope(( SELECT auth.uid() AS uid), review_id));
ALTER POLICY "Internal read thematic_reviews" ON public."thematic_reviews"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission))));
ALTER POLICY "thematic_scope_read" ON public."thematic_reviews"
  USING (thematic_review_in_scope(( SELECT auth.uid() AS uid), id));
ALTER POLICY "Internal staff read twinpeaks clearances" ON public."twinpeaks_clearances"
  USING ((EXISTS ( SELECT 1
   FROM user_roles ur
  WHERE ((ur.user_id = ( SELECT auth.uid() AS uid)) AND (ur.role = ANY (ARRAY['super_admin'::app_role, 'admin'::app_role, 'licensing_officer'::app_role, 'supervisor'::app_role, 'analyst'::app_role, 'legal_compliance'::app_role]))))));
ALTER POLICY "Internal staff update twinpeaks clearances" ON public."twinpeaks_clearances"
  USING ((EXISTS ( SELECT 1
   FROM user_roles ur
  WHERE ((ur.user_id = ( SELECT auth.uid() AS uid)) AND (ur.role = ANY (ARRAY['super_admin'::app_role, 'admin'::app_role, 'licensing_officer'::app_role, 'supervisor'::app_role, 'analyst'::app_role, 'legal_compliance'::app_role]))))));
ALTER POLICY "Internal staff write twinpeaks clearances" ON public."twinpeaks_clearances"
  WITH CHECK ((EXISTS ( SELECT 1
   FROM user_roles ur
  WHERE ((ur.user_id = ( SELECT auth.uid() AS uid)) AND (ur.role = ANY (ARRAY['super_admin'::app_role, 'admin'::app_role, 'licensing_officer'::app_role, 'supervisor'::app_role, 'analyst'::app_role, 'legal_compliance'::app_role]))))));
ALTER POLICY "Manage conduct actions" ON public."conduct_actions" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'issue_enforcement_action'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'issue_enforcement_action'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text) AS has_permission)));
ALTER POLICY "Read conduct actions" ON public."conduct_actions" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "application requirements readable" ON public."application_form_requirements"
  USING ((( SELECT has_permission(auth.uid(), 'application_management'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = application_form_requirements.application_id) AND ((a.applicant_id = ( SELECT auth.uid() AS uid)) OR wb_entity_member(a.entity_id)))))));
ALTER POLICY "staff_responsibility_read" ON public."application_form_requirements"
  USING (((application_id IS NULL) OR application_within_responsibility(( SELECT auth.uid() AS uid), application_id)));
ALTER POLICY "Admins manage fees" ON public."fee_configurations"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "parties_read" ON public."parties"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'view_all_entities'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM licensees e
  WHERE ((e.party_id = parties.id) AND ((e.id IS NOT NULL) AND (( SELECT licensee_read_all(( SELECT auth.uid() AS uid)) AS licensee_read_all) OR (e.id = ANY (( SELECT licensee_readable_ids(( SELECT auth.uid() AS uid)) AS licensee_readable_ids)::uuid[])))))))));
ALTER POLICY "party identity via appointment context" ON public."parties"
  USING ((( SELECT has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM entity_appointments a
  WHERE ((a.person_party_id = parties.id) AND wb_entity_member(a.entity_id)))) OR (EXISTS ( SELECT 1
   FROM ownership_interests o
  WHERE ((o.owner_party_id = parties.id) AND wb_entity_member(o.owned_entity_id))))));
ALTER POLICY "ai_governance_presentation_aliases_read" ON public."ai_governance_presentation_aliases"
  USING (( SELECT ai_gov_can_read(auth.uid()) AS ai_gov_can_read));
ALTER POLICY "sec_crit01_internal_read" ON public."license_lifecycle_configs"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Admins delete uploads" ON public."file_uploads"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR (uploaded_by = ( SELECT auth.uid() AS uid))));
ALTER POLICY "Admins update uploads" ON public."file_uploads"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR (uploaded_by = ( SELECT auth.uid() AS uid))));
ALTER POLICY "Users insert uploads" ON public."file_uploads"
  WITH CHECK ((( SELECT auth.uid() AS uid) = uploaded_by));
ALTER POLICY "Users read own uploads" ON public."file_uploads" TO authenticated
  USING (((uploaded_by = ( SELECT auth.uid() AS uid)) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "external_file_uploads_select_capability_gate" ON public."file_uploads"
  USING ((external_can_access_document_ref(( SELECT auth.uid() AS uid), entity_type, safe_uuid(entity_id), 'can_view_status'::text) OR external_can_access_document_ref(( SELECT auth.uid() AS uid), entity_type, safe_uuid(entity_id), 'can_submit_returns'::text) OR external_can_access_document_ref(( SELECT auth.uid() AS uid), entity_type, safe_uuid(entity_id), 'can_submit_complaints'::text) OR ((lower(COALESCE(entity_type, ''::text)) = ANY (ARRAY['rfi_response'::text, 'application_rfi_response'::text, 'rfi'::text, 'application_rfi'::text])) AND external_can_upload_document_ref(( SELECT auth.uid() AS uid), entity_type, safe_uuid(entity_id)))));
ALTER POLICY "staff_responsibility_application_read" ON public."file_uploads"
  USING (((entity_type IS NULL) OR (entity_type <> ALL (ARRAY['application'::text, 'pre_application'::text, 'post_application'::text])) OR application_within_responsibility(( SELECT auth.uid() AS uid), safe_uuid(entity_id))));
ALTER POLICY "fgm_read" ON public."financial_group_members"
  USING (can_read_financial_group(( SELECT auth.uid() AS uid), group_id));
ALTER POLICY "fgm_write" ON public."financial_group_members"
  USING (can_manage_financial_group_in_scope(( SELECT auth.uid() AS uid), group_id))
  WITH CHECK (can_manage_financial_group_in_scope(( SELECT auth.uid() AS uid), group_id));
ALTER POLICY "dms_ingest_sessions_read_own" ON public."dms_ingest_sessions"
  USING (((actor_id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT dms_has('bulk_manage'::text) AS dms_has)));
ALTER POLICY "entity_identity_statuses_read" ON public."entity_identity_statuses"
  USING (( SELECT rdm_can_read() AS rdm_can_read));
ALTER POLICY "licensees_delete" ON public."licensees"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'delete'::text) AS has_permission)));
ALTER POLICY "licensees_insert" ON public."licensees"
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "licensees_update" ON public."licensees"
  USING (can_mutate_licensee(( SELECT auth.uid() AS uid), id))
  WITH CHECK (can_mutate_licensee(( SELECT auth.uid() AS uid), id));
ALTER POLICY "eum_manage" ON public."entity_user_memberships"
  USING ((( SELECT sec_is_internal_user(auth.uid()) AS sec_is_internal_user) AND ( SELECT sec_has_permission(auth.uid(), 'entity_membership'::text, 'manage'::text) AS sec_has_permission) AND ((user_id <> ( SELECT auth.uid() AS uid)) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin))))
  WITH CHECK ((( SELECT sec_is_internal_user(auth.uid()) AS sec_is_internal_user) AND ( SELECT sec_has_permission(auth.uid(), 'entity_membership'::text, 'manage'::text) AS sec_has_permission) AND ((user_id <> ( SELECT auth.uid() AS uid)) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin))));
ALTER POLICY "eum_read_own_or_internal" ON public."entity_user_memberships"
  USING (((user_id = ( SELECT auth.uid() AS uid)) OR (( SELECT sec_is_internal_user(auth.uid()) AS sec_is_internal_user) AND ( SELECT sec_has_permission(auth.uid(), 'entity_membership'::text, 'view'::text) AS sec_has_permission))));
ALTER POLICY "oar_internal_read" ON public."onboarding_alert_rules"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)));
ALTER POLICY "ort_owner_read" ON public."onboarding_resolution_tokens"
  USING (((user_id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)));
ALTER POLICY "esc_rules_read" ON public."complaint_escalation_rules"
  USING ((( SELECT has_complaint_perm(auth.uid(), 'triage'::text) AS has_complaint_perm) OR ( SELECT has_complaint_perm(auth.uid(), 'view_all'::text) AS has_complaint_perm)));
ALTER POLICY "esc_rules_write" ON public."complaint_escalation_rules"
  USING (( SELECT has_complaint_perm(auth.uid(), 'escalate'::text) AS has_complaint_perm))
  WITH CHECK (( SELECT has_complaint_perm(auth.uid(), 'escalate'::text) AS has_complaint_perm));
ALTER POLICY "escalation_rules_read" ON public."escalation_rules"
  USING (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff));
ALTER POLICY "escalation_rules_write" ON public."escalation_rules"
  USING (( SELECT has_permission(auth.uid(), 'escalation_management'::text, 'configure'::text) AS has_permission))
  WITH CHECK (( SELECT has_permission(auth.uid(), 'escalation_management'::text, 'configure'::text) AS has_permission));
ALTER POLICY "cirv internal read" ON public."conduct_intelligence_report_versions"
  USING (( SELECT can_view_conduct_intelligence() AS can_view_conduct_intelligence));
ALTER POLICY "cirv write" ON public."conduct_intelligence_report_versions"
  USING (( SELECT can_manage_conduct_intelligence() AS can_manage_conduct_intelligence))
  WITH CHECK (( SELECT can_manage_conduct_intelligence() AS can_manage_conduct_intelligence));
ALTER POLICY "Complaint staff read redress" ON public."complaint_redress"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
ALTER POLICY "Complaint config manages qa policies" ON public."complaint_qa_policies"
  USING (( SELECT has_complaint_perm(auth.uid(), 'configure'::text) AS has_complaint_perm))
  WITH CHECK (( SELECT has_complaint_perm(auth.uid(), 'configure'::text) AS has_complaint_perm));
ALTER POLICY "Complaint staff read qa policies" ON public."complaint_qa_policies"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
ALTER POLICY "decision_authority_observations_read" ON public."decision_authority_observations"
  USING ((( SELECT has_permission(auth.uid(), 'audit_logs'::text, 'view'::text) AS has_permission) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "ero_read" ON public."entity_reporting_obligations"
  USING (can_read_entity_returns(( SELECT auth.uid() AS uid), entity_id));
ALTER POLICY "ere_read" ON public."entity_resolution_events"
  USING (( SELECT sec_has_permission(auth.uid(), 'entity_resolution'::text, 'view'::text) AS sec_has_permission));
ALTER POLICY "sec_roles_read" ON public."sec_roles"
  USING (( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "sec_role_permissions_read" ON public."sec_role_permissions"
  USING (( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "sec_user_roles_read" ON public."sec_user_roles"
  USING (((user_id = ( SELECT auth.uid() AS uid)) OR ( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "Read cmres" ON public."conduct_monitoring_results" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'run_conduct_analytics'::text) AS has_permission)));
ALTER POLICY "Write cmres" ON public."conduct_monitoring_results" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'run_conduct_analytics'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'run_conduct_analytics'::text) AS has_permission)));
ALTER POLICY "Admins manage penalty tiers" ON public."late_fee_penalty_tiers"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "report_status_options admin write" ON public."report_status_options"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "rpt_cfg_read" ON public."report_sources"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT has_permission(auth.uid(), 'report_management'::text, 'view'::text) AS has_permission) AND (NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)))));
ALTER POLICY "rpt_cfg_write" ON public."report_sources" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "fp subject provenance readable by fp and licensing staff" ON public."post_license_fp_subject_links"
  USING ((( SELECT is_fp_staff(auth.uid()) AS is_fp_staff) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "Admins manage regulators" ON public."regulators"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "public intake events readable by staff" ON public."public_intake_events"
  USING (( SELECT sec_is_internal_user(auth.uid()) AS sec_is_internal_user));
ALTER POLICY "Complainant reads own correspondence" ON public."complaint_correspondence"
  USING (((direction <> 'internal_note'::text) AND (EXISTS ( SELECT 1
   FROM complaints c
  WHERE ((c.id = complaint_correspondence.complaint_id) AND (c.complainant_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "Internal read complaint correspondence" ON public."complaint_correspondence"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "cirr internal read" ON public."conduct_intelligence_report_recipients"
  USING (( SELECT can_view_conduct_intelligence() AS can_view_conduct_intelligence));
ALTER POLICY "cirr write" ON public."conduct_intelligence_report_recipients"
  USING (( SELECT can_manage_conduct_intelligence() AS can_manage_conduct_intelligence))
  WITH CHECK (( SELECT can_manage_conduct_intelligence() AS can_manage_conduct_intelligence));
ALTER POLICY "application_rfis_read" ON public."application_rfis"
  USING (can_read_application(( SELECT auth.uid() AS uid), application_id));
ALTER POLICY "application_rfis_write" ON public."application_rfis"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "staff_responsibility_read" ON public."application_rfis"
  USING (((application_id IS NULL) OR application_within_responsibility(( SELECT auth.uid() AS uid), application_id)));
ALTER POLICY "support attachments insertable by requester or staff" ON public."support_ticket_attachments"
  WITH CHECK (((uploaded_by = ( SELECT auth.uid() AS uid)) AND (( SELECT support_is_staff(auth.uid()) AS support_is_staff) OR (EXISTS ( SELECT 1
   FROM support_tickets t
  WHERE ((t.id = support_ticket_attachments.ticket_id) AND (t.requester_id = ( SELECT auth.uid() AS uid))))))));
ALTER POLICY "support attachments readable by requester or staff" ON public."support_ticket_attachments"
  USING ((( SELECT support_is_staff(auth.uid()) AS support_is_staff) OR (EXISTS ( SELECT 1
   FROM support_tickets t
  WHERE ((t.id = support_ticket_attachments.ticket_id) AND (t.requester_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "prudential_ewi_alerts_insert" ON public."prudential_ewi_alerts"
  WITH CHECK ((( SELECT can_act_on_prudential(auth.uid()) AS can_act_on_prudential) AND can_read_prudential_entity(( SELECT auth.uid() AS uid), entity_id)));
ALTER POLICY "prudential_ewi_alerts_read" ON public."prudential_ewi_alerts"
  USING (can_read_prudential_entity(( SELECT auth.uid() AS uid), entity_id));
ALTER POLICY "prudential_ewi_alerts_update" ON public."prudential_ewi_alerts"
  USING ((( SELECT can_act_on_prudential(auth.uid()) AS can_act_on_prudential) AND can_read_prudential_entity(( SELECT auth.uid() AS uid), entity_id)))
  WITH CHECK ((( SELECT can_act_on_prudential(auth.uid()) AS can_act_on_prudential) AND can_read_prudential_entity(( SELECT auth.uid() AS uid), entity_id)));
ALTER POLICY "sec_crit01_internal_read" ON public."permission_dependent_actions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "engine_rules_read" ON public."engine_rules"
  USING (( SELECT can_view_rule_engine() AS can_view_rule_engine));
ALTER POLICY "engine_rules_write" ON public."engine_rules"
  USING (( SELECT can_manage_rule_engine() AS can_manage_rule_engine))
  WITH CHECK (( SELECT can_manage_rule_engine() AS can_manage_rule_engine));
ALTER POLICY "cir_read" ON public."complaint_import_rows"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
