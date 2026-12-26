ALTER POLICY "Admins can manage site_settings" ON public."site_settings"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Admins read all site_settings" ON public."site_settings"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Admins update site settings" ON public."site_settings"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "form field definitions readable" ON public."form_field_definitions"
  USING ((has_permission(auth.uid(), 'form_management'::text, 'view'::text) OR has_permission(auth.uid(), 'regulatory_data_model'::text, 'view'::text)));
ALTER POLICY "staff_portfolios_read" ON public."staff_portfolios"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'security_management'::text, 'view'::text) OR has_permission(auth.uid(), 'role_management'::text, 'view'::text) OR has_permission(auth.uid(), 'user_management'::text, 'view'::text)));
ALTER POLICY "Super administrators read held notices" ON public."scheduled_notice_holds"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "outbox_admin_read" ON public."notification_outbox"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "conduct_priority_runs_read" ON public."conduct_priority_runs"
  USING ((is_super_admin(auth.uid()) OR (has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AND ((computed_by = auth.uid()) OR (sector_id IS NULL) OR regulatory_scope_allows(auth.uid(), 'market_conduct'::text, 'view'::text, regulator_id, sector_id, NULL::uuid, NULL::uuid, auth.uid())))));
ALTER POLICY "document_holds_read_with_document" ON public."document_holds"
  USING (((is_super_admin(auth.uid()) OR is_doc_staff(auth.uid())) AND dms_can_view_document(document_group_id)));
ALTER POLICY "form packages readable" ON public."form_packages"
  USING (has_permission(auth.uid(), 'form_management'::text, 'view'::text));
ALTER POLICY "party relationships readable" ON public."party_relationships"
  USING (((sec_is_internal_user(auth.uid()) AND has_permission(auth.uid(), 'entity_structure'::text, 'view'::text)) OR ((entity_id IS NOT NULL) AND wb_entity_member(entity_id))));
ALTER POLICY "staff_portfolio_scopes_read" ON public."staff_portfolio_scopes"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'security_management'::text, 'view'::text) OR has_permission(auth.uid(), 'role_management'::text, 'view'::text) OR has_permission(auth.uid(), 'user_management'::text, 'view'::text)));
ALTER POLICY "Internal staff read twinpeaks disagreements" ON public."twinpeaks_disagreements"
  USING ((EXISTS ( SELECT 1
   FROM user_roles ur
  WHERE ((ur.user_id = auth.uid()) AND (ur.role = ANY (ARRAY['super_admin'::app_role, 'admin'::app_role, 'licensing_officer'::app_role, 'supervisor'::app_role, 'analyst'::app_role, 'legal_compliance'::app_role]))))));
ALTER POLICY "Internal staff update twinpeaks disagreements" ON public."twinpeaks_disagreements"
  USING ((EXISTS ( SELECT 1
   FROM user_roles ur
  WHERE ((ur.user_id = auth.uid()) AND (ur.role = ANY (ARRAY['super_admin'::app_role, 'admin'::app_role, 'licensing_officer'::app_role, 'supervisor'::app_role, 'analyst'::app_role, 'legal_compliance'::app_role]))))));
ALTER POLICY "Internal staff write twinpeaks disagreements" ON public."twinpeaks_disagreements"
  WITH CHECK ((EXISTS ( SELECT 1
   FROM user_roles ur
  WHERE ((ur.user_id = auth.uid()) AND (ur.role = ANY (ARRAY['super_admin'::app_role, 'admin'::app_role, 'licensing_officer'::app_role, 'supervisor'::app_role, 'analyst'::app_role, 'legal_compliance'::app_role]))))));
ALTER POLICY "Admins manage entity relationships" ON public."entity_relationships"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."entity_relationships"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "cid_own_read" ON public."complaint_intake_details"
  USING ((EXISTS ( SELECT 1
   FROM complaints c
  WHERE ((c.id = complaint_intake_details.complaint_id) AND (c.complainant_id = auth.uid())))));
ALTER POLICY "cid_staff_all" ON public."complaint_intake_details"
  USING ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'edit'::text)));
ALTER POLICY "Users view own dynamic roles" ON public."user_dynamic_roles"
  USING (((user_id = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "document_types_admin_write" ON public."document_types"
  USING (is_super_admin(auth.uid()))
  WITH CHECK (is_super_admin(auth.uid()));
ALTER POLICY "Admins manage countries" ON public."countries"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "cjrsf_read" ON public."complaint_jurisdiction_rule_set_factors"
  USING (has_complaint_perm(auth.uid(), 'view'::text));
ALTER POLICY "pay_cfg_read" ON public."payment_oversight_config"
  USING (can_read_payment_oversight(auth.uid()));
ALTER POLICY "pay_cfg_write" ON public."payment_oversight_config"
  USING (can_act_on_payment_oversight(auth.uid(), 'edit'::text))
  WITH CHECK (can_act_on_payment_oversight(auth.uid(), 'edit'::text));
ALTER POLICY "Super admins manage role_permissions" ON public."role_permissions"
  USING (has_role(auth.uid(), 'super_admin'::app_role))
  WITH CHECK (has_role(auth.uid(), 'super_admin'::app_role));
ALTER POLICY "sec_crit01_internal_read" ON public."role_permissions"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Read own schedules" ON public."report_schedules"
  USING (((created_by = auth.uid()) OR is_super_admin(auth.uid())));
ALTER POLICY "Delete rows for own runs" ON public."report_run_rows"
  USING ((EXISTS ( SELECT 1
   FROM reports r
  WHERE ((r.id = report_run_rows.report_run_id) AND ((r.created_by = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role))))));
ALTER POLICY "Insert rows for own runs" ON public."report_run_rows"
  WITH CHECK ((EXISTS ( SELECT 1
   FROM reports r
  WHERE ((r.id = report_run_rows.report_run_id) AND ((r.created_by = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role))))));
ALTER POLICY "Read rows of accessible runs" ON public."report_run_rows"
  USING ((EXISTS ( SELECT 1
   FROM reports r
  WHERE ((r.id = report_run_rows.report_run_id) AND ((r.created_by = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'analyst'::app_role))))));
ALTER POLICY "cjir_read" ON public."complaint_jurisdiction_info_requests"
  USING (has_complaint_perm(auth.uid(), 'view'::text));
ALTER POLICY "engine_rule_action_results_read" ON public."engine_rule_action_results"
  USING (can_view_rule_engine());
ALTER POLICY "engine_rule_alerts_read" ON public."engine_rule_alerts"
  USING (can_view_rule_engine());
ALTER POLICY "engine_rule_alerts_update" ON public."engine_rule_alerts"
  USING (can_view_rule_engine())
  WITH CHECK (can_view_rule_engine());
ALTER POLICY "return_cutoff_config_write" ON public."return_cutoff_config"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)));
ALTER POLICY "fp_determinations_read" ON public."fp_determinations"
  USING ((can_read_fp_individual(auth.uid(), individual_id) OR can_read_fp_assessment(auth.uid(), assessment_id)));
ALTER POLICY "fp_determinations_write" ON public."fp_determinations"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text)));
ALTER POLICY "Admins manage notification templates" ON public."notification_templates"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."notification_templates"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "return_config_forms_write" ON public."return_config_forms"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)));
ALTER POLICY "sec_crit01_scoped_read" ON public."return_config_forms"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid()) OR sec_external_return_config_visible(return_configuration_id)));
ALTER POLICY "support audit readable by staff" ON public."support_ticket_audit"
  USING (support_is_staff(auth.uid()));
ALTER POLICY "return_configurations_write" ON public."return_configurations"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)));
ALTER POLICY "application_form_versions_read" ON public."application_form_versions"
  USING (can_read_application(auth.uid(), application_id));
ALTER POLICY "staff_responsibility_read" ON public."application_form_versions"
  USING (((application_id IS NULL) OR application_within_responsibility(auth.uid(), application_id)));
ALTER POLICY "external_users_denied_security_event_logs" ON public."security_event_logs"
  USING ((NOT has_external_role(auth.uid())))
  WITH CHECK ((NOT has_external_role(auth.uid())));
ALTER POLICY "fp_committee_recusals_read" ON public."fp_committee_recusals"
  USING ((is_super_admin(auth.uid()) OR ((has_permission(auth.uid(), 'fit_and_proper'::text, 'view_all_entities'::text) OR (EXISTS ( SELECT 1
   FROM fp_committee_members m
  WHERE ((m.committee_id = fp_committee_recusals.committee_id) AND (m.user_id = auth.uid()))))) AND fp_staff_covers_assessment(auth.uid(), assessment_id))));
ALTER POLICY "Admins manage notification event configs" ON public."notification_event_configs"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Admins read notification event configs" ON public."notification_event_configs"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Insert complaints" ON public."complaints"
  WITH CHECK ((auth.uid() = complainant_id));
ALTER POLICY "Internal can insert complaints" ON public."complaints"
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'complaint_management'::text, 'create'::text)));
ALTER POLICY "Read complaints" ON public."complaints"
  USING ((is_super_admin(auth.uid()) OR (auth.uid() = complainant_id) OR ((internal_created_by IS NOT NULL) AND (internal_created_by = auth.uid())) OR ((investigator_id IS NULL) AND is_internal_staff(auth.uid()) AND has_permission(auth.uid(), 'complaint_management'::text, 'assign'::text)) OR has_scoped_permission(auth.uid(), 'complaint_management'::text, 'view'::text, id, license_holder_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = complaints.license_holder_id)), complainant_id)));
ALTER POLICY "Update complaints" ON public."complaints"
  USING ((is_super_admin(auth.uid()) OR (auth.uid() = investigator_id) OR has_scoped_permission(auth.uid(), 'complaint_management'::text, 'edit'::text, id, license_holder_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = complaints.license_holder_id)), complainant_id)));
ALTER POLICY "complaints_select_portfolio_narrowing" ON public."complaints"
  USING ((is_super_admin(auth.uid()) OR (complainant_id = auth.uid()) OR ((internal_created_by IS NOT NULL) AND (internal_created_by = auth.uid())) OR (NOT is_internal_staff(auth.uid())) OR complaint_read_within_portfolio(auth.uid(), regulator_id, licensee_id)));
ALTER POLICY "external_complaints_insert_capability_gate" ON public."complaints"
  WITH CHECK ((is_internal_staff(auth.uid()) OR (NOT has_external_role(auth.uid())) OR external_can_access_complaint_values(auth.uid(), complainant_id, license_holder_id, 'can_submit_complaints'::text)));
ALTER POLICY "external_complaints_select_capability_gate" ON public."complaints"
  USING ((is_internal_staff(auth.uid()) OR (NOT has_external_role(auth.uid())) OR (complainant_id = auth.uid()) OR external_can_access_complaint(auth.uid(), id, 'can_view_status'::text) OR external_can_access_complaint(auth.uid(), id, 'can_submit_complaints'::text)));
ALTER POLICY "external_complaints_update_capability_gate" ON public."complaints"
  USING ((NOT has_external_role(auth.uid())))
  WITH CHECK ((NOT has_external_role(auth.uid())));
ALTER POLICY "Admins manage set items" ON public."sufficiency_rule_set_items"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."sufficiency_rule_set_items"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Admins manage form fields" ON public."form_fields"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "workflow_config_read" ON public."approval_workflows"
  USING (can_read_approval_config(auth.uid()));
ALTER POLICY "workflow_config_write" ON public."approval_workflows"
  USING (can_mutate_approval_config(auth.uid()))
  WITH CHECK (can_mutate_approval_config(auth.uid()));
ALTER POLICY "cte_read" ON public."complaint_triage_evaluations"
  USING (has_complaint_perm(auth.uid(), 'view'::text));
ALTER POLICY "return_configs_write" ON public."return_configs"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)));
ALTER POLICY "sec_crit01_scoped_read" ON public."return_configs"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid()) OR sec_external_return_config_visible(id)));
ALTER POLICY "Staff can read template versions" ON public."notification_template_versions"
  USING (has_permission(auth.uid(), 'notification_management'::text, 'view'::text));
ALTER POLICY "corr_participants_read" ON public."correspondence_thread_participants"
  USING ((correspondence_thread_visible(thread_id, auth.uid()) AND (is_internal_staff(auth.uid()) OR (COALESCE(is_internal, false) = false))));
ALTER POLICY "corr_participants_update" ON public."correspondence_thread_participants"
  USING (correspondence_thread_visible(thread_id, auth.uid()))
  WITH CHECK (correspondence_thread_visible(thread_id, auth.uid()));
ALTER POLICY "corr_participants_write" ON public."correspondence_thread_participants"
  WITH CHECK (correspondence_thread_visible(thread_id, auth.uid()));
ALTER POLICY "eo_insert" ON public."enforcement_obligations"
  WITH CHECK (can_act_on_enforcement(auth.uid(), 'edit'::text));
ALTER POLICY "eo_read" ON public."enforcement_obligations"
  USING ((EXISTS ( SELECT 1
   FROM enforcement_actions ea
  WHERE ((ea.id = enforcement_obligations.case_id) AND can_read_enforcement(auth.uid(), ea.entity_id)))));
ALTER POLICY "eo_update" ON public."enforcement_obligations"
  USING (can_act_on_enforcement(auth.uid(), 'edit'::text));
ALTER POLICY "external users denied supervisory plans" ON public."legacy_supervisory_plans"
  USING ((NOT has_external_role(auth.uid())))
  WITH CHECK ((NOT has_external_role(auth.uid())));
ALTER POLICY "supervisory plans admin manage" ON public."legacy_supervisory_plans"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)));
ALTER POLICY "supervisory plans entity read" ON public."legacy_supervisory_plans"
  USING ((EXISTS ( SELECT 1
   FROM entity_user_access eua
  WHERE ((eua.entity_id = legacy_supervisory_plans.entity_id) AND (eua.user_id = auth.uid()) AND entity_link_current(eua.is_active, eua.start_date, eua.end_date)))));
ALTER POLICY "change sets readable" ON public."entity_change_sets"
  USING (((sec_is_internal_user(auth.uid()) AND has_permission(auth.uid(), 'entity_structure'::text, 'view'::text)) OR wb_entity_member(entity_id)));
ALTER POLICY "doc_action_logs_insert_self" ON public."document_action_logs"
  WITH CHECK (((actor_id = auth.uid()) AND (EXISTS ( SELECT 1
   FROM document_groups g
  WHERE ((g.id = document_action_logs.group_id) AND ((g.owner_id = auth.uid()) OR is_doc_staff(auth.uid())))))));
ALTER POLICY "doc_action_logs_select_via_group" ON public."document_action_logs"
  USING ((EXISTS ( SELECT 1
   FROM document_groups g
  WHERE ((g.id = document_action_logs.group_id) AND ((g.owner_id = auth.uid()) OR ((is_super_admin(auth.uid()) OR is_doc_staff(auth.uid())) AND dms_can_view_document(g.id)))))));
ALTER POLICY "cip_staff_read" ON public."complaint_investigation_plans"
  USING ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)));
ALTER POLICY "em_read" ON public."entity_merges"
  USING (sec_has_permission(auth.uid(), 'entity_resolution'::text, 'view'::text));
ALTER POLICY "conduct_evidence_pack_versions_read" ON public."conduct_evidence_pack_versions"
  USING ((EXISTS ( SELECT 1
   FROM conduct_evidence_packs p
  WHERE ((p.id = conduct_evidence_pack_versions.pack_id) AND (is_super_admin(auth.uid()) OR ((NOT has_external_role(auth.uid())) AND has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AND regulatory_scope_allows(auth.uid(), 'market_conduct'::text, 'view'::text, p.regulator_id, p.sector_id, NULL::uuid, NULL::uuid, auth.uid())))))));
ALTER POLICY "effect ledger readable by staff and the filing entity" ON public."post_license_effects"
  USING ((has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = post_license_effects.application_id) AND ((a.applicant_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM entity_user_memberships m
          WHERE ((m.entity_id = a.entity_id) AND (m.user_id = auth.uid()) AND entity_membership_current(m.status, m.effective_from, m.effective_to))))))))));
ALTER POLICY "ror_read" ON public."reporting_obligation_rules"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'view'::text)));
ALTER POLICY "Admins read certification seed manifest" ON public."certification_seed_manifest"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "crepe_read" ON public."complaint_representation_events"
  USING ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)));
ALTER POLICY "Prudential readers can view breach acknowledgements" ON public."return_threshold_breach_acknowledgements"
  USING ((( SELECT (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text))) OR (( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission) AND ((entity_id IS NULL) OR (entity_id IN ( SELECT prudential_scope_entity_ids() AS prudential_scope_entity_ids))))));
ALTER POLICY "fp_committee_votes_insert" ON public."fp_committee_votes"
  WITH CHECK ((EXISTS ( SELECT 1
   FROM fp_committee_members m
  WHERE ((m.id = fp_committee_votes.member_id) AND (m.user_id = auth.uid()) AND m.is_active AND (m.committee_id = fp_committee_votes.committee_id)))));
ALTER POLICY "fp_committee_votes_read" ON public."fp_committee_votes"
  USING ((is_super_admin(auth.uid()) OR ((has_permission(auth.uid(), 'fit_and_proper'::text, 'view_all_entities'::text) OR (EXISTS ( SELECT 1
   FROM fp_committee_members m
  WHERE ((m.committee_id = fp_committee_votes.committee_id) AND (m.user_id = auth.uid()) AND m.is_active)))) AND fp_staff_covers_assessment(auth.uid(), assessment_id))));
ALTER POLICY "fp_committee_votes_update" ON public."fp_committee_votes"
  USING ((EXISTS ( SELECT 1
   FROM fp_committee_members m
  WHERE ((m.id = fp_committee_votes.member_id) AND (m.user_id = auth.uid()) AND m.is_active))))
  WITH CHECK ((EXISTS ( SELECT 1
   FROM fp_committee_members m
  WHERE ((m.id = fp_committee_votes.member_id) AND (m.user_id = auth.uid()) AND m.is_active))));
ALTER POLICY "applications_delete" ON public."applications"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'delete'::text)));
ALTER POLICY "applications_insert" ON public."applications"
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'create'::text) OR ((applicant_id = auth.uid()) AND ((NOT has_external_role(auth.uid())) OR has_role(auth.uid(), 'applicant'::app_role) OR has_role(auth.uid(), 'pre_licensee'::app_role) OR has_role(auth.uid(), 'licensee_primary'::app_role) OR has_role(auth.uid(), 'licensee_secondary'::app_role)))));
ALTER POLICY "applications_update" ON public."applications"
  USING (can_mutate_application(auth.uid(), id))
  WITH CHECK (can_mutate_application(auth.uid(), id));
ALTER POLICY "prudential_assessments_delete" ON public."prudential_assessments"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'delete'::text)));
ALTER POLICY "prudential_assessments_insert" ON public."prudential_assessments"
  WITH CHECK (((created_by = auth.uid()) AND can_act_on_prudential(auth.uid()) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) OR user_has_entity_assignment(auth.uid(), entity_id, regulatory_function_for_module('prudential_supervision'::text)))));
ALTER POLICY "prudential_assessments_read" ON public."prudential_assessments"
  USING (can_read_prudential_entity(auth.uid(), entity_id));
ALTER POLICY "prudential_assessments_update" ON public."prudential_assessments"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'workflow_action'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'workflow_action'::text)));
ALTER POLICY "lesr_read" ON public."license_expiry_sweep_runs"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'license_management'::text, 'view'::text)));
ALTER POLICY "fp_assessments_delete" ON public."fp_assessments"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'delete'::text)));
ALTER POLICY "fp_assessments_insert" ON public."fp_assessments"
  WITH CHECK (((created_by = auth.uid()) AND can_act_on_fp(auth.uid()) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'view_all_entities'::text) OR user_has_entity_assignment(auth.uid(), licensee_id, regulatory_function_for_module('fit_and_proper'::text)))));
ALTER POLICY "fp_assessments_read" ON public."fp_assessments"
  USING ((can_read_fp_assessment(auth.uid(), id) OR can_read_fp_individual(auth.uid(), individual_id)));
ALTER POLICY "fp_assessments_update" ON public."fp_assessments"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text)));
ALTER POLICY "integration_connections_read" ON public."integration_connections"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'settings'::text, 'view'::text)));
ALTER POLICY "integration_connections_write" ON public."integration_connections"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'settings'::text, 'edit'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'settings'::text, 'edit'::text)));
ALTER POLICY "exam_dr_read" ON public."examination_data_requests"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_data_requests.examination_id) AND (can_read_examination(auth.uid(), e.entity_id) OR ((examination_data_requests.status <> 'draft'::text) AND can_current_user_access_licensee(e.entity_id)))))));
ALTER POLICY "exam_dr_write" ON public."examination_data_requests"
  USING ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)))
  WITH CHECK ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)));
ALTER POLICY "examination_data_requests_scope_delete" ON public."examination_data_requests"
  USING (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_data_requests_scope_insert" ON public."examination_data_requests"
  WITH CHECK (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_data_requests_scope_read" ON public."examination_data_requests"
  USING (examination_child_read_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_data_requests_scope_update" ON public."examination_data_requests"
  USING (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "llm_read" ON public."license_lifecycle_matters"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM licenses l
  WHERE ((l.id = license_lifecycle_matters.license_id) AND (l.holder_id = auth.uid()))))));
ALTER POLICY "case_regulator_boundary" ON public."examinations"
  USING ((( SELECT case_scope_open(auth.uid()) AS case_scope_open) OR (upper(COALESCE(domain_code, 'PRUDENTIAL'::text)) = ANY (ARRAY['AML_CFT'::text, 'AML'::text])) OR (entity_id IS NULL) OR ((upper(COALESCE(domain_code, 'PRUDENTIAL'::text)) = ANY (ARRAY['CONDUCT'::text, 'MARKET_CONDUCT'::text])) AND (entity_id = ANY (( SELECT module_entity_ids(auth.uid(), supervision_modules('CONDUCT'::text)) AS module_entity_ids)::uuid[]))) OR ((upper(COALESCE(domain_code, 'PRUDENTIAL'::text)) <> ALL (ARRAY['CONDUCT'::text, 'MARKET_CONDUCT'::text])) AND (entity_id = ANY (( SELECT module_entity_ids(auth.uid(), supervision_modules('PRUDENTIAL'::text)) AS module_entity_ids)::uuid[])))));
ALTER POLICY "examinations_delete" ON public."examinations"
  USING (can_act_on_examination(auth.uid(), 'delete'::text));
ALTER POLICY "examinations_insert" ON public."examinations"
  WITH CHECK (can_act_on_examination(auth.uid(), 'create'::text));
ALTER POLICY "examinations_read" ON public."examinations"
  USING ((can_read_examination_in_domain(auth.uid(), entity_id, domain_code) OR (has_external_role(auth.uid()) AND can_current_user_access_licensee(entity_id) AND examination_has_issued_report(id))));
ALTER POLICY "examinations_update" ON public."examinations"
  USING ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)))
  WITH CHECK ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)));
ALTER POLICY "examination_scoping_read" ON public."examination_scoping"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_scoping.examination_id) AND can_read_examination(auth.uid(), e.entity_id)))));
ALTER POLICY "examination_scoping_scope_delete" ON public."examination_scoping"
  USING (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_scoping_scope_insert" ON public."examination_scoping"
  WITH CHECK (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_scoping_scope_read" ON public."examination_scoping"
  USING (examination_child_read_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_scoping_scope_update" ON public."examination_scoping"
  USING (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_scoping_write" ON public."examination_scoping"
  USING ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)))
  WITH CHECK ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)));
ALTER POLICY "internal staff read sla stage events" ON public."sla_stage_events"
  USING (has_any_internal_role(auth.uid()));
ALTER POLICY "Admins manage rationale templates" ON public."decision_rationale_templates"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."decision_rationale_templates"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "fp_committees_scoped_read" ON public."fp_committees"
  USING (fp_committee_readable(auth.uid(), id));
ALTER POLICY "fp_committees_write" ON public."fp_committees"
  USING (can_manage_fp_config(auth.uid()))
  WITH CHECK (can_manage_fp_config(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."identity_data_remediation_register"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Admins manage permission_module_routes" ON public."permission_module_routes"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."permission_module_routes"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Super admins manage permissions" ON public."permissions"
  USING (has_role(auth.uid(), 'super_admin'::app_role))
  WITH CHECK (has_role(auth.uid(), 'super_admin'::app_role));
ALTER POLICY "sec_crit01_internal_read" ON public."permissions"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "examination_scope_dimension_read" ON public."examination_scope_dimension"
  USING ((is_super_admin(auth.uid()) OR has_any_permission(auth.uid(), ARRAY['supervisory_spine.view'::text, 'prudential_supervision.view'::text, 'aml_supervision.view'::text, 'market_conduct.view'::text, 'inspection_management.view'::text])));
ALTER POLICY "examination_scope_area_read" ON public."examination_scope_area"
  USING ((is_super_admin(auth.uid()) OR has_any_permission(auth.uid(), ARRAY['supervisory_spine.view'::text, 'prudential_supervision.view'::text, 'aml_supervision.view'::text, 'market_conduct.view'::text, 'inspection_management.view'::text])));
ALTER POLICY "Finance staff may read gateway confirmations" ON public."payment_gateway_events"
  USING ((is_internal_staff_user(auth.uid()) AND has_permission(auth.uid(), 'fee_management'::text, 'view'::text)));
ALTER POLICY "review_step_perms_write" ON public."review_step_permissions"
  USING (is_collab_admin(auth.uid()))
  WITH CHECK (is_collab_admin(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."review_step_permissions"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_anon_execute_allowlist"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_legacy_permission_map"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_permissions"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "file_scan_settings_staff_read" ON public."file_scan_settings"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_routes"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Admins or super_admins manage team leads" ON public."sla_process_team_leads"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."sla_process_team_leads"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "rffr_read" ON public."return_filing_form_requirements"
  USING ((EXISTS ( SELECT 1
   FROM (return_filing_versions v
     JOIN return_filings f ON ((f.id = v.return_filing_id)))
  WHERE ((v.id = return_filing_form_requirements.return_filing_version_id) AND can_read_entity_returns(auth.uid(), f.entity_id)))));
ALTER POLICY "eua_admin_write" ON public."entity_user_access"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "eua_select" ON public."entity_user_access"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR (user_id = auth.uid()) OR (entity_id IN ( SELECT profiles.licensee_id
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.licensee_id IS NOT NULL))))));
ALTER POLICY "intake_rules_admin_write" ON public."complaint_intake_rules"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "pso_delete" ON public."payment_system_operators"
  USING (can_act_on_payment_oversight(auth.uid(), 'delete'::text));
ALTER POLICY "pso_insert" ON public."payment_system_operators"
  WITH CHECK (can_act_on_payment_oversight(auth.uid(), 'create'::text));
ALTER POLICY "pso_read" ON public."payment_system_operators"
  USING (can_read_payment_oversight(auth.uid()));
ALTER POLICY "pso_update" ON public."payment_system_operators"
  USING (can_act_on_payment_oversight(auth.uid(), 'edit'::text))
  WITH CHECK (can_act_on_payment_oversight(auth.uid(), 'edit'::text));
ALTER POLICY "return_calculated_ratios_delete" ON public."return_calculated_ratios"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "return_calculated_ratios_read" ON public."return_calculated_ratios"
  USING (can_read_return_filed(auth.uid(), return_id));
ALTER POLICY "return_calculated_ratios_update" ON public."return_calculated_ratios"
  USING (has_permission(auth.uid(), 'returns_management'::text, 'edit'::text))
  WITH CHECK (has_permission(auth.uid(), 'returns_management'::text, 'edit'::text));
ALTER POLICY "return_calculated_ratios_write" ON public."return_calculated_ratios"
  WITH CHECK (has_permission(auth.uid(), 'returns_management'::text, 'edit'::text));
ALTER POLICY "licenses_delete" ON public."licenses"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'license_management'::text, 'delete'::text)));
ALTER POLICY "licenses_insert" ON public."licenses"
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'license_management'::text, 'create'::text)));
ALTER POLICY "licenses_update" ON public."licenses"
  USING (can_mutate_license(auth.uid(), id))
  WITH CHECK (can_mutate_license(auth.uid(), id));
ALTER POLICY "service_provider_members_read" ON public."service_provider_members"
  USING ((is_internal_staff(auth.uid()) OR (user_id = auth.uid()) OR (EXISTS ( SELECT 1
   FROM service_provider_members me
  WHERE ((me.provider_id = service_provider_members.provider_id) AND (me.user_id = auth.uid()) AND (me.status = 'active'::text) AND (me.member_role = 'provider_admin'::text))))));
ALTER POLICY "Admins manage states" ON public."states"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "report_option_sets admin write" ON public."report_option_sets"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "ojs_owner_read" ON public."onboarding_journey_state"
  USING (((user_id = auth.uid()) OR is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "orp_internal_read" ON public."onboarding_retention_policies"
  USING ((is_internal_staff(auth.uid()) OR is_super_admin(auth.uid())));
ALTER POLICY "Legal reviewers insert legal notes" ON public."application_legal_notes"
  WITH CHECK ((has_legal_access(auth.uid()) AND (actor_id = auth.uid())));
ALTER POLICY "Legal reviewers read legal notes" ON public."application_legal_notes"
  USING ((has_legal_access(auth.uid()) OR (actor_id = auth.uid())));
ALTER POLICY "staff_responsibility_read" ON public."application_legal_notes"
  USING (((application_id IS NULL) OR application_within_responsibility(auth.uid(), application_id)));
ALTER POLICY "provider_engagements_read" ON public."provider_engagements"
  USING ((is_internal_staff(auth.uid()) OR (EXISTS ( SELECT 1
   FROM service_provider_members m
  WHERE ((m.provider_id = provider_engagements.provider_id) AND (m.user_id = auth.uid()) AND (m.status = 'active'::text))))));
ALTER POLICY "Staff manage audit export jobs" ON public."audit_export_jobs"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)));
ALTER POLICY "Users log their own exports" ON public."audit_export_jobs"
  WITH CHECK ((requested_by = auth.uid()));
ALTER POLICY "Users see their own exports" ON public."audit_export_jobs"
  USING (((requested_by = auth.uid()) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)));
ALTER POLICY "Admins manage permission_modules" ON public."permission_modules"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."permission_modules"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "fp person links readable" ON public."fp_individual_party_links"
  USING ((is_super_admin(auth.uid()) OR ((has_permission(auth.uid(), 'fit_and_proper'::text, 'view'::text) OR has_permission(auth.uid(), 'entity_structure'::text, 'view'::text)) AND fp_staff_covers_individual(auth.uid(), fp_individual_id))));
ALTER POLICY "fx conversions readable by finance" ON public."fx_conversions"
  USING (fee_can_administer(auth.uid()));
ALTER POLICY "cjrs_read" ON public."complaint_jurisdiction_rule_sets"
  USING (has_complaint_perm(auth.uid(), 'view'::text));
ALTER POLICY "fp_staff_insert_invitations" ON public."declaration_invitations"
  WITH CHECK (fp_invitation_access(auth.uid(), individual_id, assessment_id, 'edit'::text));
ALTER POLICY "fp_staff_read_invitations" ON public."declaration_invitations"
  USING (fp_invitation_access(auth.uid(), individual_id, assessment_id, 'view'::text));
ALTER POLICY "fp_staff_update_invitations" ON public."declaration_invitations"
  USING (fp_invitation_access(auth.uid(), individual_id, assessment_id, 'edit'::text))
  WITH CHECK (fp_invitation_access(auth.uid(), individual_id, assessment_id, 'edit'::text));
ALTER POLICY "exam_wp_read" ON public."examination_workpapers"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_workpapers.examination_id) AND can_read_examination(auth.uid(), e.entity_id)))));
ALTER POLICY "exam_wp_write" ON public."examination_workpapers"
  USING ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)))
  WITH CHECK ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)));
ALTER POLICY "examination_workpapers_scope_delete" ON public."examination_workpapers"
  USING (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_workpapers_scope_insert" ON public."examination_workpapers"
  WITH CHECK (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_workpapers_scope_read" ON public."examination_workpapers"
  USING (examination_child_read_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_workpapers_scope_update" ON public."examination_workpapers"
  USING (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "Internal staff read document extractions" ON public."document_extractions"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'legal_compliance'::app_role)));
ALTER POLICY "Users can insert their own extraction requests" ON public."document_extractions"
  WITH CHECK (((requested_by = auth.uid()) OR (requested_by IS NULL)));
ALTER POLICY "Users can update their own extraction requests" ON public."document_extractions"
  USING ((requested_by = auth.uid()));
ALTER POLICY "Users read own document extractions" ON public."document_extractions"
  USING ((requested_by = auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."authorization_class_activities"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "ins_delete" ON public."inspections"
  USING (can_act_on_inspection(auth.uid(), 'delete'::text));
ALTER POLICY "ins_insert" ON public."inspections"
  WITH CHECK (can_act_on_inspection(auth.uid(), 'create'::text));
ALTER POLICY "ins_select" ON public."inspections"
  USING (can_read_inspection(auth.uid(), entity_id));
ALTER POLICY "ins_update" ON public."inspections"
  USING ((can_act_on_inspection(auth.uid(), 'edit'::text) OR can_act_on_inspection(auth.uid(), 'workflow_action'::text)))
  WITH CHECK ((can_act_on_inspection(auth.uid(), 'edit'::text) OR can_act_on_inspection(auth.uid(), 'workflow_action'::text)));
ALTER POLICY "Admins manage permission_actions" ON public."permission_actions"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."permission_actions"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "return_threshold_breaches_delete" ON public."return_threshold_breaches"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "return_threshold_breaches_insert" ON public."return_threshold_breaches"
  WITH CHECK (has_permission(auth.uid(), 'returns_management'::text, 'edit'::text));
ALTER POLICY "return_threshold_breaches_read" ON public."return_threshold_breaches"
  USING (can_read_return_filed(auth.uid(), return_id));
ALTER POLICY "return_threshold_breaches_read_canonical" ON public."return_threshold_breaches"
  USING ((( SELECT (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text))) OR (( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission) AND ((entity_id IS NULL) OR (entity_id IN ( SELECT prudential_scope_entity_ids() AS prudential_scope_entity_ids))))));
ALTER POLICY "return_threshold_breaches_update" ON public."return_threshold_breaches"
  USING ((has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) OR has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text)))
  WITH CHECK ((has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) OR has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text)));
ALTER POLICY "entity facts readable" ON public."entity_facts"
  USING (((sec_is_internal_user(auth.uid()) AND (has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) OR has_permission(auth.uid(), 'licensee_management'::text, 'view'::text))) OR wb_entity_member(entity_id)));
ALTER POLICY "conduct_evidence_pack_exports_read" ON public."conduct_evidence_pack_exports"
  USING ((EXISTS ( SELECT 1
   FROM conduct_evidence_packs p
  WHERE ((p.id = conduct_evidence_pack_exports.pack_id) AND (is_super_admin(auth.uid()) OR ((NOT has_external_role(auth.uid())) AND has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AND regulatory_scope_allows(auth.uid(), 'market_conduct'::text, 'view'::text, p.regulator_id, p.sector_id, NULL::uuid, NULL::uuid, auth.uid())))))));
ALTER POLICY "Internal read complaint tasks" ON public."complaint_investigation_tasks"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'complaint_management'::text, 'view'::text)));
ALTER POLICY "Users read own OTP records" ON public."otp_verifications"
  USING ((user_email = (( SELECT users.email
   FROM auth.users
  WHERE (users.id = auth.uid())))::text));
ALTER POLICY "Admins or super_admins manage" ON public."business_calendar_profiles"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "cja_staff_all" ON public."complaint_jurisdiction_assessments"
  USING ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'edit'::text)));
ALTER POLICY "cjf_read" ON public."complaint_jurisdiction_factors"
  USING (has_complaint_perm(auth.uid(), 'view'::text));
ALTER POLICY "internal market conduct staff read adopted narratives" ON public."conduct_reporting_adopted_narratives"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "enf_appeal_read" ON public."enforcement_appeals"
  USING ((EXISTS ( SELECT 1
   FROM enforcement_actions ea
  WHERE ((ea.id = enforcement_appeals.case_id) AND can_read_enforcement(auth.uid(), ea.entity_id)))));
ALTER POLICY "internal staff read sla stage instances" ON public."sla_stage_instances"
  USING (has_any_internal_role(auth.uid()));
ALTER POLICY "Manage form templates" ON public."form_templates"
  USING ((is_super_admin(auth.uid()) OR has_scoped_permission(auth.uid(), 'form_management'::text, 'edit'::text, NULL::uuid, sector_id, created_by)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_scoped_permission(auth.uid(), 'form_management'::text, 'edit'::text, NULL::uuid, sector_id, created_by)));
ALTER POLICY "Read form templates" ON public."form_templates"
  USING ((is_super_admin(auth.uid()) OR has_scoped_permission(auth.uid(), 'form_management'::text, 'view'::text, NULL::uuid, sector_id, created_by)));
ALTER POLICY "sec_seed_reports_read" ON public."sec_seed_reports"
  USING (sec_has_permission(auth.uid(), 'role_management'::text, 'view'::text));
ALTER POLICY "complaint_referrals_read" ON public."complaint_referrals"
  USING (has_complaint_perm(auth.uid(), 'view'::text));
ALTER POLICY "enf_pay_read" ON public."enforcement_penalty_payments"
  USING ((EXISTS ( SELECT 1
   FROM enforcement_actions ea
  WHERE ((ea.id = enforcement_penalty_payments.case_id) AND can_read_enforcement(auth.uid(), ea.entity_id)))));
ALTER POLICY "enf_rep_read" ON public."enforcement_representations"
  USING ((EXISTS ( SELECT 1
   FROM enforcement_actions ea
  WHERE ((ea.id = enforcement_representations.case_id) AND can_read_enforcement(auth.uid(), ea.entity_id)))));
ALTER POLICY "return_upload_attempts_delete" ON public."return_upload_attempts"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "return_upload_attempts_insert" ON public."return_upload_attempts"
  WITH CHECK (((uploaded_by = auth.uid()) AND ((return_id IS NULL) OR can_mutate_return_filed(auth.uid(), return_id) OR has_permission(auth.uid(), 'returns_management'::text, 'edit'::text))));
ALTER POLICY "return_upload_attempts_read" ON public."return_upload_attempts"
  USING (((uploaded_by = auth.uid()) OR ((return_id IS NOT NULL) AND can_read_return_filed(auth.uid(), return_id)) OR has_permission(auth.uid(), 'returns_management'::text, 'view_all_entities'::text) OR is_super_admin(auth.uid())));
ALTER POLICY "return_upload_attempts_update" ON public."return_upload_attempts"
  USING (((uploaded_by = auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) OR is_super_admin(auth.uid())))
  WITH CHECK (((uploaded_by = auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) OR is_super_admin(auth.uid())));
ALTER POLICY "return_upload_imports_delete" ON public."return_upload_imports"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "return_upload_imports_insert" ON public."return_upload_imports"
  WITH CHECK (((EXISTS ( SELECT 1
   FROM return_upload_attempts a
  WHERE ((a.id = return_upload_imports.upload_id) AND (a.uploaded_by = auth.uid())))) OR has_permission(auth.uid(), 'returns_management'::text, 'edit'::text)));
ALTER POLICY "return_upload_imports_read" ON public."return_upload_imports"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'view_all_entities'::text) OR has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) OR (EXISTS ( SELECT 1
   FROM return_upload_attempts a
  WHERE ((a.id = return_upload_imports.upload_id) AND ((a.uploaded_by = auth.uid()) OR ((a.return_id IS NOT NULL) AND can_read_return_filed(auth.uid(), a.return_id))))))));
ALTER POLICY "rjt_internal_read" ON public."registration_journey_types"
  USING ((is_internal_staff(auth.uid()) OR is_super_admin(auth.uid())));
ALTER POLICY "return_filing_evidence_read" ON public."return_filing_evidence"
  USING ((is_super_admin(auth.uid()) OR returns_can_view_filing_scope(entity_id)));
ALTER POLICY "Complainant insert own complaint evidence" ON public."complaint_evidence"
  WITH CHECK (((uploaded_by = auth.uid()) AND (EXISTS ( SELECT 1
   FROM complaints c
  WHERE ((c.id = complaint_evidence.complaint_id) AND (c.complainant_id = auth.uid()))))));
ALTER POLICY "Complainant read own complaint evidence" ON public."complaint_evidence"
  USING ((EXISTS ( SELECT 1
   FROM complaints c
  WHERE ((c.id = complaint_evidence.complaint_id) AND (c.complainant_id = auth.uid())))));
ALTER POLICY "Internal read complaint evidence" ON public."complaint_evidence"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'complaint_management'::text, 'view'::text)));
ALTER POLICY "addresses_read" ON public."addresses"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'entity_structure'::text, 'view'::text)));
ALTER POLICY "address_usages_read" ON public."address_usages"
  USING (address_usage_visible(auth.uid(), subject_kind, subject_id));
ALTER POLICY "Staff view api key usage" ON public."api_key_usage"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)));
ALTER POLICY "pfmi_appl_read" ON public."pfmi_principle_applicability"
  USING (can_read_payment_oversight(auth.uid()));
ALTER POLICY "pfmi_appl_write" ON public."pfmi_principle_applicability"
  USING (can_act_on_payment_oversight(auth.uid(), 'edit'::text))
  WITH CHECK (can_act_on_payment_oversight(auth.uid(), 'edit'::text));
ALTER POLICY "Admins manage fee types" ON public."fee_types"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Admins manage field dependencies" ON public."form_field_dependencies"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "rfvr_manage_staff" ON public."return_form_validation_rules"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "sec_crit01_scoped_read" ON public."return_form_validation_rules"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid()) OR sec_external_return_form_visible(form_template_id)));
ALTER POLICY "Internal read complaint rfis" ON public."complaint_rfis"
  USING (((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)) AND ((approval_state = 'dispatched'::text) OR (raised_by = auth.uid()) OR (approver_id = auth.uid()) OR can_approve_complaint_rfi(auth.uid()))));
ALTER POLICY "engine_rule_executions_read" ON public."engine_rule_executions"
  USING (can_view_rule_engine());
ALTER POLICY "rule lifecycle events readable by rule engine viewers" ON public."engine_rule_lifecycle_events"
  USING (can_view_rule_engine(auth.uid()));
ALTER POLICY "return_validation_run_log_delete" ON public."return_validation_run_log"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "return_validation_run_log_read" ON public."return_validation_run_log"
  USING (can_read_return_filed(auth.uid(), return_id));
ALTER POLICY "return_validation_run_log_write" ON public."return_validation_run_log"
  WITH CHECK (has_permission(auth.uid(), 'returns_management'::text, 'edit'::text));
ALTER POLICY "rlm_read" ON public."returns_legacy_mappings"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)));
ALTER POLICY "engine_rule_suppressions_read" ON public."engine_rule_suppressions"
  USING (can_view_rule_engine());
ALTER POLICY "review_comments_delete" ON public."review_comments"
  USING (((auth.uid() = author_user_id) OR is_collab_admin(auth.uid())));
ALTER POLICY "review_comments_insert" ON public."review_comments"
  WITH CHECK (((auth.uid() = author_user_id) AND can_access_review_entity(auth.uid(), entity_type, entity_id)));
ALTER POLICY "review_comments_select" ON public."review_comments"
  USING (can_access_review_entity(auth.uid(), entity_type, entity_id));
ALTER POLICY "review_comments_update" ON public."review_comments"
  USING (((auth.uid() = author_user_id) OR is_collab_admin(auth.uid())))
  WITH CHECK (((auth.uid() = author_user_id) OR is_collab_admin(auth.uid())));
ALTER POLICY "neq_governed_read" ON public."notification_event_queue"
  USING (((NOT has_external_role(auth.uid())) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'notification_management'::text, 'view'::text) OR has_permission(auth.uid(), 'compliance_management'::text, 'view_audit_logs'::text))));
ALTER POLICY "prudential_assessment_components_read" ON public."prudential_assessment_components"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) OR can_act_on_prudential(auth.uid()) OR can_manage_prudential_config(auth.uid())));
ALTER POLICY "Staff can monitor licensing provisioning" ON public."licensing_provisioning_outbox"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'view'::text)));
ALTER POLICY "staff_responsibility_read" ON public."licensing_provisioning_outbox"
  USING (((application_id IS NULL) OR application_within_responsibility(auth.uid(), application_id)));
ALTER POLICY "person identity via appointment context" ON public."persons"
  USING ((has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM entity_appointments a
  WHERE ((a.person_party_id = persons.party_id) AND wb_entity_member(a.entity_id))))));
ALTER POLICY "persons_read" ON public."persons"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'licensee_management'::text, 'view_all_entities'::text)));
ALTER POLICY "review_suggestions_delete" ON public."review_suggestions"
  USING (((auth.uid() = author_user_id) OR is_collab_admin(auth.uid())));
ALTER POLICY "review_suggestions_insert" ON public."review_suggestions"
  WITH CHECK (((auth.uid() = author_user_id) AND can_access_review_entity(auth.uid(), entity_type, entity_id)));
ALTER POLICY "review_suggestions_select" ON public."review_suggestions"
  USING (can_access_review_entity(auth.uid(), entity_type, entity_id));
ALTER POLICY "review_suggestions_update" ON public."review_suggestions"
  USING (((auth.uid() = author_user_id) OR is_collab_admin(auth.uid())))
  WITH CHECK (((auth.uid() = author_user_id) OR is_collab_admin(auth.uid())));
ALTER POLICY "Admins manage risk ratings" ON public."risk_ratings"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)));
ALTER POLICY "external_users_denied_risk_ratings" ON public."risk_ratings"
  USING ((NOT has_external_role(auth.uid())))
  WITH CHECK ((NOT has_external_role(auth.uid())));
ALTER POLICY "sec_crit01_internal_read" ON public."risk_ratings"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "role_migration_log_super_admin_read" ON public."role_migration_log"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "role_migration_log_super_admin_write" ON public."role_migration_log"
  WITH CHECK (is_super_admin(auth.uid()));
ALTER POLICY "Admins and supervisors can read rule overrides" ON public."rule_overrides"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)));
ALTER POLICY "Users can insert their own rule overrides" ON public."rule_overrides"
  WITH CHECK ((user_id = auth.uid()));
ALTER POLICY "external_users_denied_rule_overrides" ON public."rule_overrides"
  USING ((NOT has_external_role(auth.uid())))
  WITH CHECK ((NOT has_external_role(auth.uid())));
ALTER POLICY "ctrv_read" ON public."conduct_triage_rule_versions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) OR has_complaint_perm(auth.uid(), 'view'::text)));
ALTER POLICY "Internal read submitted complaint rfi responses" ON public."complaint_rfi_responses"
  USING (((is_draft = false) AND (is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text))));
ALTER POLICY "ece_delete" ON public."enforcement_case_events"
  USING (can_act_on_enforcement(auth.uid(), 'delete'::text));
ALTER POLICY "ece_insert" ON public."enforcement_case_events"
  WITH CHECK ((can_act_on_enforcement(auth.uid(), 'workflow_action'::text) AND ((actor_id IS NULL) OR (actor_id = auth.uid()))));
ALTER POLICY "ece_select" ON public."enforcement_case_events"
  USING ((EXISTS ( SELECT 1
   FROM enforcement_actions ea
  WHERE ((ea.id = enforcement_case_events.case_id) AND can_read_enforcement(auth.uid(), ea.entity_id)))));
ALTER POLICY "ece_update" ON public."enforcement_case_events"
  USING (can_act_on_enforcement(auth.uid(), 'edit'::text))
  WITH CHECK (can_act_on_enforcement(auth.uid(), 'edit'::text));
ALTER POLICY "effect bindings readable by internal staff" ON public."post_license_effect_service_bindings"
  USING (has_permission(auth.uid(), 'license_management'::text, 'view'::text));
ALTER POLICY "return_data_revisions_delete" ON public."return_data_revisions"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "return_data_revisions_insert" ON public."return_data_revisions"
  WITH CHECK ((can_mutate_return_filed(auth.uid(), return_id) AND ((created_by IS NULL) OR (created_by = auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'edit'::text))));
ALTER POLICY "return_data_revisions_read" ON public."return_data_revisions"
  USING (can_read_return_filed(auth.uid(), return_id));
ALTER POLICY "cea_staff_read" ON public."complaint_evidence_allegations"
  USING ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)));
ALTER POLICY "rm_read" ON public."regulatory_metrics"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid()) OR (sensitivity = 'PUBLIC'::text)));
ALTER POLICY "mcr_read" ON public."metric_calculation_rules"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "crep_staff_read" ON public."complaint_representations"
  USING ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)));
ALTER POLICY "Super admins manage roles" ON public."roles"
  USING (has_role(auth.uid(), 'super_admin'::app_role))
  WITH CHECK (has_role(auth.uid(), 'super_admin'::app_role));
ALTER POLICY "sec_crit01_roles_read" ON public."roles"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid()) OR (id IN ( SELECT sec_own_role_ids() AS sec_own_role_ids))));
ALTER POLICY "esa_read" ON public."entity_supervision_assignments"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) OR has_permission(auth.uid(), 'licensee_management'::text, 'view'::text)));
ALTER POLICY "crepa_read" ON public."complaint_representation_allegations"
  USING ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)));
ALTER POLICY "fg_delete" ON public."financial_groups"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "fg_insert" ON public."financial_groups"
  WITH CHECK (can_manage_financial_group(auth.uid()));
ALTER POLICY "fg_read" ON public."financial_groups"
  USING (can_read_financial_group(auth.uid(), id));
ALTER POLICY "fg_update" ON public."financial_groups"
  USING (can_manage_financial_group_in_scope(auth.uid(), id))
  WITH CHECK (can_manage_financial_group(auth.uid()));
ALTER POLICY "crfia_read" ON public."complaint_rfi_allegations"
  USING ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)));
ALTER POLICY "Recipients read their own dispatches" ON public."correspondence_dispatches"
  USING ((recipient_user_id = auth.uid()));
ALTER POLICY "Staff read dispatches" ON public."correspondence_dispatches"
  USING (is_internal_staff(auth.uid()));
ALTER POLICY "fp_appeals_read" ON public."fp_appeals"
  USING (can_read_fp_individual(auth.uid(), individual_id));
ALTER POLICY "fp_appeals_write" ON public."fp_appeals"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text)));
ALTER POLICY "fp_snapshots_read" ON public."fp_committee_decision_snapshots"
  USING ((has_permission(auth.uid(), 'fit_and_proper'::text, 'view'::text) AND can_read_fp_assessment(auth.uid(), assessment_id)));
ALTER POLICY "ruf_internal_read" ON public."registration_upload_files"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "rf_read" ON public."return_filings"
  USING (can_read_entity_returns(auth.uid(), entity_id));
ALTER POLICY "dup_pairs_read" ON public."complaint_duplicate_pairs"
  USING ((has_complaint_perm(auth.uid(), 'triage'::text) OR has_complaint_perm(auth.uid(), 'view_all'::text)));
ALTER POLICY "prudential_thresholds_read" ON public."prudential_thresholds"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid()) OR (EXISTS ( SELECT 1
   FROM returns_filed rf
  WHERE ((rf.return_configuration_id = prudential_thresholds.return_config_id) AND can_read_return_filed(auth.uid(), rf.id))))));
ALTER POLICY "prudential_thresholds_write" ON public."prudential_thresholds"
  USING (can_manage_prudential_config(auth.uid()))
  WITH CHECK (can_manage_prudential_config(auth.uid()));
ALTER POLICY "prudential_ratios_write" ON public."prudential_ratios"
  USING (can_manage_prudential_config(auth.uid()))
  WITH CHECK (can_manage_prudential_config(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."prudential_ratios"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "fp_conditions_read" ON public."fp_conditions"
  USING (can_read_fp_individual(auth.uid(), individual_id));
ALTER POLICY "fp_conditions_write" ON public."fp_conditions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text)));
ALTER POLICY "oas_audit_read" ON public."onboarding_alert_signals"
  USING (onboarding_can_view_audit(auth.uid()));
ALTER POLICY "conduct_findings_internal_read" ON public."conduct_findings"
  USING (has_permission(auth.uid(), 'market_conduct'::text, 'view'::text));
ALTER POLICY "inf_delete" ON public."inspection_findings"
  USING (can_act_on_inspection(auth.uid(), 'delete'::text));
ALTER POLICY "inf_insert" ON public."inspection_findings"
  WITH CHECK ((can_act_on_inspection(auth.uid(), 'create'::text) AND ((created_by IS NULL) OR (created_by = auth.uid()))));
ALTER POLICY "inf_select" ON public."inspection_findings"
  USING ((EXISTS ( SELECT 1
   FROM inspections i
  WHERE ((i.id = inspection_findings.inspection_id) AND can_read_inspection(auth.uid(), i.entity_id)))));
ALTER POLICY "inf_update" ON public."inspection_findings"
  USING ((can_act_on_inspection(auth.uid(), 'edit'::text) OR can_act_on_inspection(auth.uid(), 'workflow_action'::text)))
  WITH CHECK ((can_act_on_inspection(auth.uid(), 'edit'::text) OR can_act_on_inspection(auth.uid(), 'workflow_action'::text)));
ALTER POLICY "appeal_panel_scopes_manage" ON public."appeal_panel_scopes"
  USING (has_permission(auth.uid(), 'license_appeals'::text, 'manage_config'::text))
  WITH CHECK (has_permission(auth.uid(), 'license_appeals'::text, 'manage_config'::text));
ALTER POLICY "sec_crit01_internal_read" ON public."appeal_panel_scopes"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Admins or super_admins manage" ON public."business_calendar_process_assignments"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."business_calendar_process_assignments"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "sec_crit01_internal_read" ON public."rbac_module_scopes"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "sec_crit01_internal_read" ON public."regulatory_profiles"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "review_role_display_write" ON public."review_role_display_settings"
  USING (is_collab_admin(auth.uid()))
  WITH CHECK (is_collab_admin(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."review_role_display_settings"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "sec_crit01_internal_read" ON public."subject_forms"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "delegation_rules_read" ON public."delegation_rules"
  USING (can_read_approval_config(auth.uid()));
ALTER POLICY "delegation_rules_write" ON public."delegation_rules"
  USING (can_mutate_approval_config(auth.uid()))
  WITH CHECK (can_mutate_approval_config(auth.uid()));
ALTER POLICY "fp_committee_members_scoped_read" ON public."fp_committee_members"
  USING (fp_committee_readable(auth.uid(), committee_id));
ALTER POLICY "fp_committee_members_write" ON public."fp_committee_members"
  USING (can_manage_fp_config(auth.uid()))
  WITH CHECK (can_manage_fp_config(auth.uid()));
ALTER POLICY "Admins manage forms" ON public."forms"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "case_regulator_boundary" ON public."enforcement_actions"
  USING ((( SELECT case_scope_open(auth.uid()) AS case_scope_open) OR (entity_id IS NULL) OR (entity_id = ANY (( SELECT module_entity_ids(auth.uid(), ARRAY['enforcement_management'::text]) AS module_entity_ids)::uuid[])) OR (((auth.uid() = referred_by) OR (auth.uid() = opened_by)) OR (auth.uid() = assigned_to))));
ALTER POLICY "ea_delete" ON public."enforcement_actions"
  USING (can_act_on_enforcement(auth.uid(), 'delete'::text));
ALTER POLICY "ea_insert" ON public."enforcement_actions"
  WITH CHECK ((can_act_on_enforcement(auth.uid(), 'create'::text) AND ((opened_by IS NULL) OR (opened_by = auth.uid()))));
ALTER POLICY "ea_select" ON public."enforcement_actions"
  USING (can_read_enforcement(auth.uid(), entity_id));
ALTER POLICY "ea_update" ON public."enforcement_actions"
  USING ((can_act_on_enforcement(auth.uid(), 'edit'::text) OR can_act_on_enforcement(auth.uid(), 'workflow_action'::text)))
  WITH CHECK ((can_act_on_enforcement(auth.uid(), 'edit'::text) OR can_act_on_enforcement(auth.uid(), 'workflow_action'::text)));
ALTER POLICY "approval_step_entry_notif_read" ON public."approval_step_entry_notifications"
  USING (can_read_approval_config(auth.uid()));
ALTER POLICY "approval_step_entry_notif_write" ON public."approval_step_entry_notifications"
  USING (can_mutate_approval_config(auth.uid()))
  WITH CHECK (can_mutate_approval_config(auth.uid()));
ALTER POLICY "returns_filed_delete" ON public."returns_filed"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'delete'::text)));
ALTER POLICY "returns_filed_insert" ON public."returns_filed"
  WITH CHECK (((auth.uid() = created_by) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'create'::text) OR has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) OR (EXISTS ( SELECT 1
   FROM profiles pr
  WHERE ((pr.id = auth.uid()) AND (pr.licensee_id IS NOT NULL) AND ((pr.licensee_id = returns_filed.entity_id) OR (pr.licensee_id = returns_filed.on_behalf_of_licensee_id))))) OR (EXISTS ( SELECT 1
   FROM ppoc_mapped_licensee_ids(auth.uid()) m(licensee_id)
  WHERE ((m.licensee_id = returns_filed.entity_id) OR (m.licensee_id = returns_filed.on_behalf_of_licensee_id)))) OR (has_external_role(auth.uid()) AND external_can_access_return_filed_values(auth.uid(), entity_id, on_behalf_of_licensee_id, created_by, 'can_submit_returns'::text)))));
ALTER POLICY "returns_filed_read" ON public."returns_filed"
  USING (can_read_return_filed_row(auth.uid(), entity_id, on_behalf_of_licensee_id, created_by, id));
ALTER POLICY "returns_filed_update" ON public."returns_filed"
  USING (can_mutate_return_filed(auth.uid(), id))
  WITH CHECK (can_mutate_return_filed(auth.uid(), id));
ALTER POLICY "review_narrative_write" ON public."review_narrative_fields"
  USING ((is_collab_admin(auth.uid()) OR can_mutate_approval_config(auth.uid())))
  WITH CHECK ((is_collab_admin(auth.uid()) OR can_mutate_approval_config(auth.uid())));
ALTER POLICY "sec_crit01_internal_read" ON public."review_narrative_fields"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Complaint staff read outcomes" ON public."complaint_outcomes"
  USING (has_complaint_perm(auth.uid(), 'view'::text));
ALTER POLICY "work_allocation_policies_read" ON public."work_allocation_policies"
  USING (is_internal_staff(auth.uid()));
ALTER POLICY "sec_crit01_security_admin_read" ON public."app_environment_config"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "Complaint config manages redress types" ON public."complaint_redress_types"
  USING (has_complaint_perm(auth.uid(), 'configure'::text))
  WITH CHECK (has_complaint_perm(auth.uid(), 'configure'::text));
ALTER POLICY "Complaint staff read redress types" ON public."complaint_redress_types"
  USING (has_complaint_perm(auth.uid(), 'view'::text));
ALTER POLICY "regulatory_team_members_read" ON public."regulatory_team_members"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'security_management'::text, 'view'::text) OR has_permission(auth.uid(), 'role_management'::text, 'view'::text) OR has_permission(auth.uid(), 'user_management'::text, 'view'::text)));
ALTER POLICY "regulatory_team_mandates_read" ON public."regulatory_team_mandates"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'security_management'::text, 'view'::text) OR has_permission(auth.uid(), 'role_management'::text, 'view'::text) OR has_permission(auth.uid(), 'user_management'::text, 'view'::text)));
ALTER POLICY "appeals_insert" ON public."license_appeals"
  WITH CHECK (((filed_by = auth.uid()) AND ((EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = license_appeals.application_id) AND (a.applicant_id = auth.uid())))) OR has_permission(auth.uid(), 'license_appeals'::text, 'create'::text))));
ALTER POLICY "appeals_select" ON public."license_appeals"
  USING (((filed_by = auth.uid()) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = license_appeals.application_id) AND (a.applicant_id = auth.uid())))) OR has_permission(auth.uid(), 'license_appeals'::text, 'view'::text)));
ALTER POLICY "appeals_select_panel_member" ON public."license_appeals"
  USING (is_appeal_panel_member(auth.uid(), id));
ALTER POLICY "appeals_update_internal" ON public."license_appeals"
  USING (has_permission(auth.uid(), 'license_appeals'::text, 'edit'::text))
  WITH CHECK (has_permission(auth.uid(), 'license_appeals'::text, 'edit'::text));
ALTER POLICY "appeals_update_owner_withdraw" ON public."license_appeals"
  USING (((filed_by = auth.uid()) AND (status = ANY (ARRAY['submitted'::text, 'under_review'::text]))))
  WITH CHECK (((filed_by = auth.uid()) AND (status = ANY (ARRAY['submitted'::text, 'withdrawn'::text, 'under_review'::text]))));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_modules"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Read conduct signals" ON public."conduct_signals"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "regulatory_service_tasks_read" ON public."regulatory_service_tasks"
  USING (is_internal_staff(auth.uid()));
ALTER POLICY "prv_read" ON public."payment_retail_volumes"
  USING (can_read_payment_oversight(auth.uid()));
ALTER POLICY "prv_write" ON public."payment_retail_volumes"
  USING (can_act_on_payment_oversight(auth.uid(), 'edit'::text))
  WITH CHECK (can_act_on_payment_oversight(auth.uid(), 'edit'::text));
ALTER POLICY "regulator_mandate_enforcement_read" ON public."regulator_mandate_enforcement"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'security_management'::text, 'view'::text) OR has_permission(auth.uid(), 'role_management'::text, 'view'::text) OR has_permission(auth.uid(), 'user_management'::text, 'view'::text)));
ALTER POLICY "Read conduct signal sources" ON public."conduct_signal_sources"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "Staff with settings view can read dead letter" ON public."integration_dead_letter"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'settings'::text, 'view'::text)));
ALTER POLICY "Staff with integration view can read fallback events" ON public."integration_fallback_events"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'settings'::text, 'view'::text)));
ALTER POLICY "ldec_read" ON public."license_decisions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM licenses l
  WHERE ((l.id = license_decisions.license_id) AND (l.holder_id = auth.uid()))))));
ALTER POLICY "regulatory_functions_read" ON public."regulatory_functions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'security_management'::text, 'view'::text) OR has_permission(auth.uid(), 'role_management'::text, 'view'::text) OR has_permission(auth.uid(), 'user_management'::text, 'view'::text)));
ALTER POLICY "rp_read" ON public."reporting_periods"
  USING ((EXISTS ( SELECT 1
   FROM entity_reporting_obligations o
  WHERE ((o.id = reporting_periods.entity_reporting_obligation_id) AND can_read_entity_returns(auth.uid(), o.entity_id)))));
ALTER POLICY "regulatory_teams_read" ON public."regulatory_teams"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'security_management'::text, 'view'::text) OR has_permission(auth.uid(), 'role_management'::text, 'view'::text) OR has_permission(auth.uid(), 'user_management'::text, 'view'::text)));
ALTER POLICY "regulator_mandates_read" ON public."regulator_mandates"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'security_management'::text, 'view'::text) OR has_permission(auth.uid(), 'role_management'::text, 'view'::text) OR has_permission(auth.uid(), 'user_management'::text, 'view'::text)));
ALTER POLICY "conduct_priority_scores_read" ON public."conduct_priority_scores"
  USING (((EXISTS ( SELECT 1
   FROM conduct_priority_runs r
  WHERE (r.id = conduct_priority_scores.run_id))) AND (is_super_admin(auth.uid()) OR (sector_id IS NULL) OR regulatory_scope_allows(auth.uid(), 'market_conduct'::text, 'view'::text, NULL::uuid, sector_id, NULL::uuid, NULL::uuid, auth.uid()))));
ALTER POLICY "sec_rts_read" ON public."sec_role_template_scopes"
  USING ((sec_has_permission(auth.uid(), 'role_management'::text, 'view_catalog'::text) OR sec_has_permission(auth.uid(), 'role_management'::text, 'view'::text)));
ALTER POLICY "sec_rtsv_read" ON public."sec_role_template_scope_values"
  USING ((sec_has_permission(auth.uid(), 'role_management'::text, 'view_catalog'::text) OR sec_has_permission(auth.uid(), 'role_management'::text, 'view'::text)));
ALTER POLICY "ece_insert" ON public."enforcement_compliance_evidence"
  WITH CHECK (can_act_on_enforcement(auth.uid(), 'edit'::text));
ALTER POLICY "ece_read" ON public."enforcement_compliance_evidence"
  USING ((EXISTS ( SELECT 1
   FROM enforcement_actions ea
  WHERE ((ea.id = enforcement_compliance_evidence.case_id) AND can_read_enforcement(auth.uid(), ea.entity_id)))));
ALTER POLICY "ece_update" ON public."enforcement_compliance_evidence"
  USING (can_act_on_enforcement(auth.uid(), 'edit'::text));
ALTER POLICY "application_rfi_items_read" ON public."application_rfi_items"
  USING ((EXISTS ( SELECT 1
   FROM application_rfis r
  WHERE ((r.id = application_rfi_items.rfi_id) AND can_read_application(auth.uid(), r.application_id)))));
ALTER POLICY "application_rfi_items_write" ON public."application_rfi_items"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'edit'::text) OR has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'edit'::text) OR has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text)));
ALTER POLICY "exam_exit_read" ON public."examination_exit_meetings"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_exit_meetings.examination_id) AND can_read_examination(auth.uid(), e.entity_id)))));
ALTER POLICY "exam_exit_write" ON public."examination_exit_meetings"
  USING ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)))
  WITH CHECK ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)));
ALTER POLICY "examination_exit_meetings_scope_delete" ON public."examination_exit_meetings"
  USING (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_exit_meetings_scope_insert" ON public."examination_exit_meetings"
  WITH CHECK (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_exit_meetings_scope_read" ON public."examination_exit_meetings"
  USING (examination_child_read_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_exit_meetings_scope_update" ON public."examination_exit_meetings"
  USING (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "exam_reports_read" ON public."examination_reports"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_reports.examination_id) AND (can_read_examination(auth.uid(), e.entity_id) OR ((examination_reports.issued_at IS NOT NULL) AND can_current_user_access_licensee(e.entity_id)))))));
ALTER POLICY "exam_reports_write" ON public."examination_reports"
  USING ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)))
  WITH CHECK ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)));
ALTER POLICY "examination_reports_scope_delete" ON public."examination_reports"
  USING (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_reports_scope_insert" ON public."examination_reports"
  WITH CHECK (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_reports_scope_read" ON public."examination_reports"
  USING (examination_child_read_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_reports_scope_update" ON public."examination_reports"
  USING (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_reports_staff_direct_read" ON public."examination_reports"
  USING ((is_internal_staff(auth.uid()) OR is_super_admin(auth.uid())));
ALTER POLICY "cit read" ON public."conduct_intelligence_templates"
  USING ((can_view_conduct_intelligence() OR is_active));
ALTER POLICY "cit write" ON public."conduct_intelligence_templates"
  USING (can_manage_conduct_intelligence())
  WITH CHECK (can_manage_conduct_intelligence());
ALTER POLICY "Creator or owner can delete flag" ON public."coordination_flags"
  USING (((created_by = auth.uid()) OR (EXISTS ( SELECT 1
   FROM coordination_cases c
  WHERE ((c.id = coordination_flags.case_id) AND (c.owner_user_id = auth.uid())))) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Participants can create flags" ON public."coordination_flags"
  WITH CHECK (((created_by = auth.uid()) AND is_coordination_participant(case_id, auth.uid())));
ALTER POLICY "Participants can update flags" ON public."coordination_flags"
  USING ((is_coordination_participant(case_id, auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Participants can view flags" ON public."coordination_flags"
  USING ((is_coordination_participant(case_id, auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "cjfc_read" ON public."complaint_jurisdiction_factor_catalogue"
  USING (has_complaint_perm(auth.uid(), 'view'::text));
ALTER POLICY "Settings readers may see gateway set-ups" ON public."payment_gateway_configs"
  USING (has_permission(auth.uid(), 'settings'::text, 'view'::text));
ALTER POLICY "Admins manage services" ON public."services"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "ai_governance_events_read" ON public."ai_governance_events"
  USING (ai_gov_can_read(auth.uid()));
ALTER POLICY "return_documents_delete" ON public."return_documents"
  USING ((is_super_admin(auth.uid()) OR (can_mutate_return_filed(auth.uid(), return_id) AND ((uploaded_by = auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'edit'::text)))));
ALTER POLICY "return_documents_insert" ON public."return_documents"
  WITH CHECK ((can_mutate_return_filed(auth.uid(), return_id) AND ((uploaded_by IS NULL) OR (uploaded_by = auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'edit'::text))));
ALTER POLICY "return_documents_read" ON public."return_documents"
  USING (can_read_return_filed(auth.uid(), return_id));
ALTER POLICY "return_documents_update" ON public."return_documents"
  USING (can_mutate_return_filed(auth.uid(), return_id))
  WITH CHECK (can_mutate_return_filed(auth.uid(), return_id));
ALTER POLICY "Read conduct signal history" ON public."conduct_signal_history"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "return_consolidated_analysis_delete" ON public."return_consolidated_analysis"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "return_consolidated_analysis_read" ON public."return_consolidated_analysis"
  USING ((can_read_return_filed(auth.uid(), return_id) OR has_permission(auth.uid(), 'report_management'::text, 'view'::text)));
ALTER POLICY "return_consolidated_analysis_update" ON public."return_consolidated_analysis"
  USING (has_permission(auth.uid(), 'returns_management'::text, 'edit'::text))
  WITH CHECK (has_permission(auth.uid(), 'returns_management'::text, 'edit'::text));
ALTER POLICY "return_consolidated_analysis_write" ON public."return_consolidated_analysis"
  WITH CHECK (has_permission(auth.uid(), 'returns_management'::text, 'edit'::text));
ALTER POLICY "return_template_downloads_insert" ON public."return_template_downloads"
  WITH CHECK ((auth.uid() = downloaded_by));
ALTER POLICY "return_template_downloads_read" ON public."return_template_downloads"
  USING (((auth.uid() = downloaded_by) OR is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'view_all_entities'::text) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)));
ALTER POLICY "ai_gov_kill_read" ON public."ai_governance_kill_switches"
  USING (ai_gov_can_read(auth.uid()));
ALTER POLICY "regulator_operating_scopes_read" ON public."regulator_operating_scopes"
  USING (is_internal_staff(auth.uid()));
ALTER POLICY "service_providers_read" ON public."service_providers"
  USING ((is_internal_staff(auth.uid()) OR (EXISTS ( SELECT 1
   FROM service_provider_members m
  WHERE ((m.provider_id = service_providers.id) AND (m.user_id = auth.uid()) AND (m.status = 'active'::text))))));
ALTER POLICY "Read conduct clusters" ON public."conduct_clusters"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "Read conduct cluster members" ON public."conduct_cluster_members"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "Read conduct cluster metrics" ON public."conduct_cluster_metrics"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "Read conduct cluster history" ON public."conduct_cluster_history"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "application_rfi_responses_read" ON public."application_rfi_responses"
  USING ((EXISTS ( SELECT 1
   FROM (application_rfi_items it
     JOIN application_rfis r ON ((r.id = it.rfi_id)))
  WHERE ((it.id = application_rfi_responses.rfi_item_id) AND can_read_application(auth.uid(), r.application_id)))));
ALTER POLICY "application_rfi_responses_write" ON public."application_rfi_responses"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'edit'::text) OR has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text)))
  WITH CHECK (((submitted_by = auth.uid()) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'edit'::text) OR has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text))));
ALTER POLICY "service_config_expectations_read" ON public."service_config_expectations"
  USING (is_internal_staff(auth.uid()));
ALTER POLICY "rfar_read" ON public."regulatory_function_assignment_requirements"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'security_management'::text, 'view'::text) OR has_permission(auth.uid(), 'role_management'::text, 'view'::text) OR has_permission(auth.uid(), 'user_management'::text, 'view'::text) OR has_permission(auth.uid(), 'licensee_management'::text, 'view'::text)));
ALTER POLICY "ai_assurance_reviews_read" ON public."ai_assurance_reviews"
  USING (ai_gov_can_read(auth.uid()));
ALTER POLICY "ai_assurance_criteria_assessments_read" ON public."ai_assurance_criteria_assessments"
  USING (ai_gov_can_read(auth.uid()));
ALTER POLICY "establishment events readable by staff and owning entity" ON public."regulated_establishment_events"
  USING ((EXISTS ( SELECT 1
   FROM regulated_establishments e
  WHERE ((e.id = regulated_establishment_events.establishment_id) AND (has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
           FROM entity_user_memberships m
          WHERE ((m.entity_id = e.entity_id) AND (m.user_id = auth.uid()) AND entity_membership_current(m.status, m.effective_from, m.effective_to)))))))));
ALTER POLICY "config_change_log_read" ON public."config_change_log"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'settings'::text, 'view'::text) OR has_permission(auth.uid(), 'fee_management'::text, 'view'::text) OR has_permission(auth.uid(), 'workflow_management'::text, 'view'::text) OR has_permission(auth.uid(), 'role_management'::text, 'view'::text)));
ALTER POLICY "fee_assessment_lines_read" ON public."fee_assessment_lines"
  USING ((is_internal_staff_user(auth.uid()) OR (EXISTS ( SELECT 1
   FROM (fee_assessments fa
     JOIN applications a ON ((a.id = fa.application_id)))
  WHERE ((fa.id = fee_assessment_lines.assessment_id) AND (a.applicant_id = auth.uid()))))));
ALTER POLICY "ai_governance_thresholds_read" ON public."ai_governance_thresholds"
  USING (ai_gov_can_read(auth.uid()));
ALTER POLICY "ai_prohibited_actions_read" ON public."ai_prohibited_actions"
  USING (ai_gov_can_read(auth.uid()));
ALTER POLICY "establishments readable by staff and owning entity" ON public."regulated_establishments"
  USING ((has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM entity_user_memberships m
  WHERE ((m.entity_id = regulated_establishments.entity_id) AND (m.user_id = auth.uid()) AND entity_membership_current(m.status, m.effective_from, m.effective_to))))));
ALTER POLICY "fee_ledger_read" ON public."fee_ledger_entries"
  USING ((is_internal_staff_user(auth.uid()) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = fee_ledger_entries.application_id) AND (a.applicant_id = auth.uid()))))));
ALTER POLICY "Internal staff read audit risk profiles" ON public."licensing_audit_risk_profiles"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'legal_compliance'::app_role)));
ALTER POLICY "Licensing staff write audit risk profiles" ON public."licensing_audit_risk_profiles"
  WITH CHECK (((generated_by = auth.uid()) AND (has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role))));
ALTER POLICY "fee_payment_allocations_read" ON public."fee_payment_allocations"
  USING ((is_internal_staff_user(auth.uid()) OR (EXISTS ( SELECT 1
   FROM payments p
  WHERE ((p.id = fee_payment_allocations.payment_id) AND (p.user_id = auth.uid()))))));
ALTER POLICY "rlh_read" ON public."registration_licensing_handoffs"
  USING ((is_internal_staff(auth.uid()) OR (EXISTS ( SELECT 1
   FROM registrations r
  WHERE ((r.id = registration_licensing_handoffs.registration_id) AND (r.user_id = auth.uid()))))));
ALTER POLICY "Admins update dispatch log" ON public."notification_dispatch_log"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Delivery history readable with permission" ON public."notification_dispatch_log"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_permission(auth.uid(), 'notification_management'::text, 'view_delivery_history'::text)));
ALTER POLICY "escalations_read" ON public."escalations"
  USING ((is_internal_staff(auth.uid()) AND (has_permission(auth.uid(), 'escalation_management'::text, 'view'::text) OR (assigned_user_id = auth.uid()) OR (created_by = auth.uid()) OR has_module_access_for_escalation(auth.uid(), source_module))));
ALTER POLICY "Internal staff insert notifications" ON public."notifications"
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)));
ALTER POLICY "Users read own notifications" ON public."notifications"
  USING ((auth.uid() = user_id));
ALTER POLICY "Users update own notifications" ON public."notifications"
  USING ((auth.uid() = user_id))
  WITH CHECK ((auth.uid() = user_id));
ALTER POLICY "Read conduct AI review history" ON public."conduct_ai_review_events"
  USING (ai_gov_can_read(auth.uid()));
ALTER POLICY "config_governed_tables_read" ON public."config_governed_tables"
  USING (is_internal_staff(auth.uid()));
ALTER POLICY "Read conduct signal alert links" ON public."conduct_signal_alert_links"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "provider_work_packages_read" ON public."provider_work_packages"
  USING ((is_internal_staff(auth.uid()) OR provider_can_access_work_package(auth.uid(), id)));
ALTER POLICY "provider_work_package_events_read" ON public."provider_work_package_events"
  USING ((is_internal_staff(auth.uid()) OR provider_can_access_work_package(auth.uid(), work_package_id)));
ALTER POLICY "form_purposes_read" ON public."form_purposes"
  USING (rdm_can_read());
ALTER POLICY "sec_crit01_internal_read" ON public."sec_module_scopes"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_permission_dependencies"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "prudential_sla_config_read" ON public."prudential_process_sla_config"
  USING (sup_can_read_domain(auth.uid(), 'prudential'::text));
ALTER POLICY "prudential_sla_config_write" ON public."prudential_process_sla_config"
  USING (can_manage_prudential_config(auth.uid()))
  WITH CHECK (can_manage_prudential_config(auth.uid()));
ALTER POLICY "entity_resolution_policies_read" ON public."entity_resolution_policies"
  USING (rdm_can_read());
ALTER POLICY "form_trigger_types_read" ON public."form_trigger_types"
  USING (rdm_can_read());
ALTER POLICY "data_domains_read" ON public."data_domains"
  USING (rdm_can_read());
ALTER POLICY "corr_rules_manage" ON public."correspondence_routing_rules"
  USING ((is_internal_staff(auth.uid()) AND has_permission(auth.uid(), 'settings'::text, 'edit'::text)))
  WITH CHECK ((is_internal_staff(auth.uid()) AND has_permission(auth.uid(), 'settings'::text, 'edit'::text)));
ALTER POLICY "corr_rules_read" ON public."correspondence_routing_rules"
  USING (is_internal_staff(auth.uid()));
ALTER POLICY "Internal can create coordination cases" ON public."coordination_cases"
  WITH CHECK ((auth.uid() = owner_user_id));
ALTER POLICY "Owner can delete coordination case" ON public."coordination_cases"
  USING (((owner_user_id = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Owner can update coordination case" ON public."coordination_cases"
  USING (((owner_user_id = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Participants can view coordination cases" ON public."coordination_cases"
  USING ((is_coordination_participant(id, auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Export downloads visible to owner or audit admin" ON public."audit_export_downloads"
  USING (((downloaded_by = auth.uid()) OR can_view_lineage(auth.uid())));
ALTER POLICY "Internal read complaint rfi settings" ON public."complaint_rfi_settings"
  USING (is_internal_staff(auth.uid()));
ALTER POLICY "workflow_templates_read" ON public."workflow_templates"
  USING (can_read_approval_config(auth.uid()));
ALTER POLICY "workflow_templates_write" ON public."workflow_templates"
  USING (can_mutate_approval_config(auth.uid()))
  WITH CHECK (can_mutate_approval_config(auth.uid()));
ALTER POLICY "return_templates_write" ON public."return_templates"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)));
ALTER POLICY "prudential_ewi_rules_read" ON public."prudential_ewi_rules"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) OR can_manage_prudential_config(auth.uid())));
ALTER POLICY "prudential_ewi_rules_write" ON public."prudential_ewi_rules"
  USING (can_manage_prudential_config(auth.uid()))
  WITH CHECK (can_manage_prudential_config(auth.uid()));
ALTER POLICY "csa internal read" ON public."conduct_supervision_annotations"
  USING (can_view_conduct_intelligence());
ALTER POLICY "csa manage" ON public."conduct_supervision_annotations"
  USING (can_manage_conduct_intelligence())
  WITH CHECK (can_manage_conduct_intelligence());
ALTER POLICY "approval_action_notif_read" ON public."approval_action_notifications"
  USING (can_read_approval_config(auth.uid()));
ALTER POLICY "approval_action_notif_write" ON public."approval_action_notifications"
  USING (can_mutate_approval_config(auth.uid()))
  WITH CHECK (can_mutate_approval_config(auth.uid()));
ALTER POLICY "Admins manage form versions" ON public."form_versions"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Settings readers may see gateway set-up versions" ON public."payment_gateway_config_versions"
  USING (has_permission(auth.uid(), 'settings'::text, 'view'::text));
ALTER POLICY "rpt_cfg_read" ON public."report_dashboard_layouts"
  USING ((is_super_admin(auth.uid()) OR (has_permission(auth.uid(), 'report_management'::text, 'view'::text) AND (NOT has_external_role(auth.uid())))));
ALTER POLICY "rpt_cfg_write" ON public."report_dashboard_layouts"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)));
ALTER POLICY "document_disposal_requests_read_with_document" ON public."document_disposal_requests"
  USING (((is_super_admin(auth.uid()) OR is_doc_staff(auth.uid())) AND dms_can_view_document(document_group_id)));
ALTER POLICY "return_overdue_events_read" ON public."return_overdue_events"
  USING ((is_super_admin(auth.uid()) OR returns_can_view_filing_scope(entity_id)));
ALTER POLICY "returns_job_state_read" ON public."returns_job_state"
  USING ((is_super_admin(( SELECT auth.uid() AS uid)) OR (sec_is_internal_user(( SELECT auth.uid() AS uid)) AND (NOT has_external_role(( SELECT auth.uid() AS uid))) AND has_permission(( SELECT auth.uid() AS uid), 'returns_management'::text, 'view'::text))));
ALTER POLICY "prudential_escalations_delete" ON public."prudential_escalations"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'delete'::text)));
ALTER POLICY "prudential_escalations_insert" ON public."prudential_escalations"
  WITH CHECK (((created_by = auth.uid()) AND can_act_on_prudential(auth.uid()) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) OR user_has_entity_assignment(auth.uid(), entity_id, regulatory_function_for_module('prudential_supervision'::text)))));
ALTER POLICY "prudential_escalations_read" ON public."prudential_escalations"
  USING (can_read_prudential_entity(auth.uid(), entity_id));
ALTER POLICY "prudential_escalations_update" ON public."prudential_escalations"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'workflow_action'::text) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'workflow_action'::text) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text)));
ALTER POLICY "prudential_stress_events_read" ON public."prudential_stress_events"
  USING (can_read_prudential_entity(auth.uid(), entity_id));
ALTER POLICY "prudential_stress_events_write" ON public."prudential_stress_events"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'manage_config'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'manage_config'::text)));
ALTER POLICY "prudential_risk_of_record_read" ON public."prudential_risk_of_record"
  USING (prudential_risk_of_record_can_read(auth.uid(), entity_id));
ALTER POLICY "gcr_read" ON public."group_consolidation_runs"
  USING (can_read_financial_group(auth.uid(), group_id));
ALTER POLICY "pfmi_ap_read" ON public."pfmi_assessment_principles"
  USING (can_read_payment_oversight(auth.uid()));
ALTER POLICY "pfmi_assess_read" ON public."pfmi_assessments"
  USING (can_read_payment_oversight(auth.uid()));
ALTER POLICY "prudential_actions_delete" ON public."prudential_actions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'delete'::text)));
ALTER POLICY "prudential_actions_insert" ON public."prudential_actions"
  WITH CHECK (((created_by = auth.uid()) AND can_act_on_prudential(auth.uid()) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) OR user_has_entity_assignment(auth.uid(), entity_id, regulatory_function_for_module('prudential_supervision'::text)))));
ALTER POLICY "prudential_actions_read" ON public."prudential_actions"
  USING ((can_read_prudential_entity(auth.uid(), entity_id) OR can_read_examination_linked_action(auth.uid(), source_type, source_id)));
ALTER POLICY "prudential_actions_update" ON public."prudential_actions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'workflow_action'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'workflow_action'::text)));
ALTER POLICY "Admins update payments" ON public."payments"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Users read own payments" ON public."payments"
  USING (((auth.uid() = user_id) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "external_payments_insert_capability_gate" ON public."payments"
  WITH CHECK (((NOT has_external_role(auth.uid())) OR external_can_access_payment_values(auth.uid(), user_id, application_id, 'can_submit'::text) OR external_can_access_payment_values(auth.uid(), user_id, application_id, 'can_view_status'::text)));
ALTER POLICY "external_payments_select_capability_gate" ON public."payments"
  USING (((NOT has_external_role(auth.uid())) OR external_can_access_payment(auth.uid(), id, 'can_view_status'::text) OR external_can_access_payment(auth.uid(), id, 'can_submit'::text)));
ALTER POLICY "external_payments_update_capability_gate" ON public."payments"
  USING (((NOT has_external_role(auth.uid())) OR external_can_access_payment(auth.uid(), id, 'can_submit'::text) OR external_can_access_payment(auth.uid(), id, 'can_view_status'::text)))
  WITH CHECK (((NOT has_external_role(auth.uid())) OR external_can_access_payment_values(auth.uid(), user_id, application_id, 'can_submit'::text) OR external_can_access_payment_values(auth.uid(), user_id, application_id, 'can_view_status'::text)));
ALTER POLICY "pss_read" ON public."prudential_stress_scenarios"
  USING (prudential_stress_scenario_can_read(auth.uid()));
ALTER POLICY "psss_read" ON public."prudential_stress_scenario_shocks"
  USING (prudential_stress_scenario_can_read(auth.uid()));
ALTER POLICY "pssc_read" ON public."prudential_stress_scenario_contributors"
  USING (prudential_stress_scenario_can_read(auth.uid()));
ALTER POLICY "pssr_read" ON public."prudential_stress_scenario_runs"
  USING (prudential_stress_run_can_read(auth.uid(), entity_id));
ALTER POLICY "admins read deadletter" ON public."complaint_storage_cleanup_deadletter"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "conduct_mi_definitions_read" ON public."conduct_mi_definitions"
  USING ((is_super_admin(auth.uid()) OR ((NOT has_external_role(auth.uid())) AND has_permission(auth.uid(), 'market_conduct'::text, 'view'::text))));
ALTER POLICY "Owners delete own conduct saved views" ON public."conduct_saved_views"
  USING (((owner_id = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Owners insert own conduct saved views" ON public."conduct_saved_views"
  WITH CHECK ((owner_id = auth.uid()));
ALTER POLICY "Owners read own conduct saved views" ON public."conduct_saved_views"
  USING (((owner_id = auth.uid()) OR is_shared OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Owners update own conduct saved views" ON public."conduct_saved_views"
  USING (((owner_id = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK (((owner_id = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "dup_rules_read" ON public."complaint_duplicate_rules"
  USING ((has_complaint_perm(auth.uid(), 'triage'::text) OR has_complaint_perm(auth.uid(), 'view_all'::text)));
ALTER POLICY "dup_rules_write" ON public."complaint_duplicate_rules"
  USING (has_complaint_perm(auth.uid(), 'triage'::text))
  WITH CHECK (has_complaint_perm(auth.uid(), 'triage'::text));
ALTER POLICY "Delete own templates" ON public."report_templates"
  USING (((created_by = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Insert own templates" ON public."report_templates"
  WITH CHECK ((created_by = auth.uid()));
ALTER POLICY "Read own or shared templates" ON public."report_templates"
  USING (((created_by = auth.uid()) OR (visibility = 'shared'::text) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Update own templates" ON public."report_templates"
  USING (((created_by = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role)))
  WITH CHECK (((created_by = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "conduct_cfg_read" ON public."conduct_triage_rules"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "conduct_cfg_write" ON public."conduct_triage_rules"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text)));
ALTER POLICY "conduct_evidence_packs_read" ON public."conduct_evidence_packs"
  USING ((is_super_admin(auth.uid()) OR ((NOT has_external_role(auth.uid())) AND has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AND regulatory_scope_allows(auth.uid(), 'market_conduct'::text, 'view'::text, regulator_id, sector_id, NULL::uuid, NULL::uuid, auth.uid()))));
ALTER POLICY "corr_attachments_insert" ON public."correspondence_attachments"
  WITH CHECK (correspondence_thread_visible(thread_id, auth.uid()));
ALTER POLICY "corr_attachments_read" ON public."correspondence_attachments"
  USING (correspondence_thread_visible(thread_id, auth.uid()));
ALTER POLICY "decision_artifacts_internal_read" ON public."decision_artifacts"
  USING ((NOT has_external_role(auth.uid())));
ALTER POLICY "staff_responsibility_read" ON public."decision_artifacts"
  USING (((application_id IS NULL) OR application_within_responsibility(auth.uid(), application_id)));
ALTER POLICY "release_debt_register_read" ON public."release_debt_register"
  USING ((is_super_admin(auth.uid()) OR ((NOT has_external_role(auth.uid())) AND (has_permission(auth.uid(), 'audit'::text, 'view'::text) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)))));
ALTER POLICY "corr_messages_insert" ON public."correspondence_messages"
  WITH CHECK ((correspondence_thread_visible(thread_id, auth.uid()) AND ((is_internal_note = false) OR is_internal_staff(auth.uid()))));
ALTER POLICY "corr_messages_read" ON public."correspondence_messages"
  USING ((correspondence_thread_visible(thread_id, auth.uid()) AND ((is_internal_note = false) OR is_internal_staff(auth.uid())) AND ((is_draft = false) OR (author_id = auth.uid()) OR is_internal_staff(auth.uid()))));
ALTER POLICY "Read documents" ON public."documents"
  USING (((auth.uid() = uploaded_by) OR is_internal_staff(auth.uid())));
ALTER POLICY "Upload documents" ON public."documents"
  WITH CHECK ((auth.uid() = uploaded_by));
ALTER POLICY "external_documents_insert_capability_gate" ON public."documents"
  WITH CHECK (((NOT has_external_role(auth.uid())) OR ((uploaded_by = auth.uid()) AND external_can_upload_document_ref(auth.uid(), entity_type, entity_id))));
ALTER POLICY "external_documents_select_capability_gate" ON public."documents"
  USING (((NOT has_external_role(auth.uid())) OR external_can_access_document_ref(auth.uid(), entity_type, entity_id, 'can_view_status'::text) OR external_can_access_document_ref(auth.uid(), entity_type, entity_id, 'can_submit_returns'::text) OR external_can_access_document_ref(auth.uid(), entity_type, entity_id, 'can_submit_complaints'::text)));
ALTER POLICY "staff_responsibility_application_read" ON public."documents"
  USING (((entity_type IS NULL) OR (entity_type <> ALL (ARRAY['application'::text, 'pre_application'::text, 'post_application'::text])) OR application_within_responsibility(auth.uid(), safe_uuid((entity_id)::text))));
ALTER POLICY "emc_read" ON public."entity_match_candidates"
  USING (sec_has_permission(auth.uid(), 'entity_resolution'::text, 'view'::text));
ALTER POLICY "application requirement migration status readable" ON public."application_requirement_migration_status"
  USING ((has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR has_permission(auth.uid(), 'form_management'::text, 'view'::text) OR has_permission(auth.uid(), 'regulatory_data_model'::text, 'view'::text)));
ALTER POLICY "entity_registry_sync_states_read" ON public."entity_registry_sync_states"
  USING (is_internal_staff(auth.uid()));
ALTER POLICY "sec_role_scopes_read" ON public."sec_role_scopes"
  USING (has_permission(auth.uid(), 'role_management'::text, 'view'::text));
ALTER POLICY "license_action_form_configs_write" ON public."license_action_form_configs"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'manage_config'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'manage_config'::text)));
ALTER POLICY "sec_crit01_internal_read" ON public."license_action_form_configs"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "sec_role_scope_values_read" ON public."sec_role_scope_values"
  USING (has_permission(auth.uid(), 'role_management'::text, 'view'::text));
ALTER POLICY "sec_role_templates_read" ON public."sec_role_templates"
  USING (has_permission(auth.uid(), 'role_management'::text, 'view'::text));
ALTER POLICY "sec_role_template_permissions_read" ON public."sec_role_template_permissions"
  USING (has_permission(auth.uid(), 'role_management'::text, 'view'::text));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_navigation_items"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_scope_types"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "rd_read" ON public."return_definitions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM entity_reporting_obligations o
  WHERE ((o.return_definition_id = return_definitions.id) AND entity_membership_capability(auth.uid(), o.entity_id, 'returns.view'::text))))));
ALTER POLICY "rdf_read" ON public."return_definition_forms"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'view'::text)));
ALTER POLICY "compliance_returns_delete" ON public."compliance_returns"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'compliance_management'::text, 'delete'::text)));
ALTER POLICY "compliance_returns_insert" ON public."compliance_returns"
  WITH CHECK (((submitter_id = auth.uid()) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'compliance_management'::text, 'create'::text) OR ((on_behalf_of_licensee_id IS NOT NULL) AND (on_behalf_of_licensee_id IN ( SELECT ppoc_mapped_licensee_ids(auth.uid()) AS ppoc_mapped_licensee_ids)) AND ((license_id IS NULL) OR (license_id IN ( SELECT ppoc_accessible_license_ids(auth.uid()) AS ppoc_accessible_license_ids)))) OR (has_external_role(auth.uid()) AND external_can_access_compliance_return_values(auth.uid(), license_id, on_behalf_of_licensee_id, submitter_id, 'can_submit_returns'::text)))));
ALTER POLICY "compliance_returns_read" ON public."compliance_returns"
  USING (can_read_compliance_return(auth.uid(), id));
ALTER POLICY "compliance_returns_update" ON public."compliance_returns"
  USING (can_mutate_compliance_return(auth.uid(), id))
  WITH CHECK ((can_mutate_compliance_return(auth.uid(), id) AND ((NOT has_external_role(auth.uid())) OR external_can_access_compliance_return_values(auth.uid(), license_id, on_behalf_of_licensee_id, submitter_id, 'can_submit_returns'::text))));
ALTER POLICY "ai_gov_surfaces_read" ON public."ai_governance_surfaces"
  USING (ai_gov_can_read(auth.uid()));
ALTER POLICY "Admins manage refunds" ON public."refunds"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Users request refunds" ON public."refunds"
  WITH CHECK ((auth.uid() = requested_by));
ALTER POLICY "erc_read" ON public."entity_resolution_cases"
  USING (sec_has_permission(auth.uid(), 'entity_resolution'::text, 'view'::text));
ALTER POLICY "rfreq_read" ON public."return_filing_requests"
  USING ((EXISTS ( SELECT 1
   FROM return_filings f
  WHERE ((f.id = return_filing_requests.return_filing_id) AND can_read_entity_returns(auth.uid(), f.entity_id)))));
ALTER POLICY "return_notifications_log_read" ON public."return_notifications_log"
  USING (can_read_return_filed(auth.uid(), return_id));
ALTER POLICY "fee_assessments_read" ON public."fee_assessments"
  USING ((is_internal_staff_user(auth.uid()) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = fee_assessments.application_id) AND (a.applicant_id = auth.uid()))))));
ALTER POLICY "conduct_emerging_risks_read" ON public."conduct_emerging_risks"
  USING ((is_super_admin(auth.uid()) OR (has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AND regulatory_scope_allows(auth.uid(), 'market_conduct'::text, 'view'::text, regulator_id, sector_id, NULL::uuid, NULL::uuid, auth.uid()))));
ALTER POLICY "workflow_versions_read" ON public."approval_workflow_versions"
  USING (can_read_approval_config(auth.uid()));
ALTER POLICY "engine_rule_versions_read" ON public."engine_rule_versions"
  USING (can_view_rule_engine());
ALTER POLICY "engine_rule_versions_write" ON public."engine_rule_versions"
  WITH CHECK (can_manage_rule_engine());
ALTER POLICY "entity_sync_conflicts_read" ON public."entity_sync_conflicts"
  USING (is_internal_staff(auth.uid()));
ALTER POLICY "pfmi_principles_read" ON public."pfmi_principles"
  USING (can_read_payment_oversight(auth.uid()));
ALTER POLICY "exam_events_read" ON public."examination_events"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_events.examination_id) AND can_read_examination(auth.uid(), e.entity_id)))));
ALTER POLICY "classification_schemes_read" ON public."classification_schemes"
  USING (rdm_can_read());
ALTER POLICY "classification_values_read" ON public."classification_values"
  USING (rdm_can_read());
ALTER POLICY "lifecycle_stages_read" ON public."lifecycle_stages"
  USING (rdm_can_read());
ALTER POLICY "return_types_write" ON public."return_types"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)));
ALTER POLICY "Internal read complaint rfi items" ON public."complaint_rfi_items"
  USING ((EXISTS ( SELECT 1
   FROM complaint_rfis r
  WHERE ((r.id = complaint_rfi_items.rfi_id) AND (is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)) AND ((r.approval_state = 'dispatched'::text) OR (r.raised_by = auth.uid()) OR (r.approver_id = auth.uid()) OR can_approve_complaint_rfi(auth.uid()))))));
ALTER POLICY "conduct_cfg_read" ON public."conduct_channels"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text) OR has_permission(auth.uid(), 'complaint_management'::text, 'view'::text) OR has_permission(auth.uid(), 'complaint_management'::text, 'create'::text)));
ALTER POLICY "conduct_cfg_write" ON public."conduct_channels"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text)));
ALTER POLICY "aip_read" ON public."appeal_independence_policies"
  USING ((has_permission(auth.uid(), 'license_appeals'::text, 'view'::text) OR is_super_admin(auth.uid())));
ALTER POLICY "Read cmr" ON public."conduct_monitoring_rules"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "Write cmr" ON public."conduct_monitoring_rules"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text)));
ALTER POLICY "workflow_types_read" ON public."approval_workflow_types"
  USING (can_read_approval_config(auth.uid()));
ALTER POLICY "workflow_types_write" ON public."approval_workflow_types"
  USING (can_mutate_approval_config(auth.uid()))
  WITH CHECK (can_mutate_approval_config(auth.uid()));
ALTER POLICY "Staff manage api keys" ON public."api_keys"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)));
ALTER POLICY "cresp_own_read" ON public."complaint_respondents"
  USING ((EXISTS ( SELECT 1
   FROM complaints c
  WHERE ((c.id = complaint_respondents.complaint_id) AND (c.complainant_id = auth.uid())))));
ALTER POLICY "cresp_staff_all" ON public."complaint_respondents"
  USING ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'edit'::text)));
ALTER POLICY "Admins manage master data types" ON public."master_data_types"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Admin deletes escalations" ON public."coordination_escalations"
  USING (has_role(auth.uid(), 'super_admin'::app_role));
ALTER POLICY "Participants raise escalations" ON public."coordination_escalations"
  WITH CHECK (((raised_by = auth.uid()) AND (is_coordination_participant(case_id, auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role))));
ALTER POLICY "Participants read escalations" ON public."coordination_escalations"
  USING ((is_coordination_participant(case_id, auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Raiser assignee owner or admin update" ON public."coordination_escalations"
  USING (((raised_by = auth.uid()) OR (assigned_to = auth.uid()) OR (EXISTS ( SELECT 1
   FROM coordination_cases c
  WHERE ((c.id = coordination_escalations.case_id) AND (c.owner_user_id = auth.uid())))) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Admins manage field conditions" ON public."field_conditions"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "return_validation_rule_versions_write" ON public."return_validation_rule_versions"
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)));
ALTER POLICY "sec_crit01_internal_read" ON public."return_validation_rule_versions"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Admins delete sectors" ON public."sectors"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Admins insert sectors" ON public."sectors"
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Admins update sectors" ON public."sectors"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "corr_events_read" ON public."correspondence_events"
  USING ((correspondence_thread_visible(thread_id, auth.uid()) AND ((visible_to_licensee = true) OR is_internal_staff(auth.uid()))));
ALTER POLICY "corr_threads_insert" ON public."correspondence_threads"
  WITH CHECK ((is_internal_staff(auth.uid()) OR ((licensee_id IS NOT NULL) AND (licensee_id = user_licensee_id(auth.uid())))));
ALTER POLICY "corr_threads_read" ON public."correspondence_threads"
  USING ((is_internal_staff(auth.uid()) OR ((is_entity_facing = true) AND ((EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = correspondence_threads.source_id) AND (correspondence_threads.source_type = 'application'::text) AND (a.applicant_id = auth.uid())))) OR ((NOT (EXISTS ( SELECT 1
   FROM pre_license_users u
  WHERE ((u.id = auth.uid()) AND (user_licensee_id(auth.uid()) IS NULL))))) AND (((licensee_id IS NOT NULL) AND (licensee_id = user_licensee_id(auth.uid()))) OR (created_by = auth.uid())))))));
ALTER POLICY "corr_threads_staff_write" ON public."correspondence_threads"
  USING (is_internal_staff(auth.uid()))
  WITH CHECK (is_internal_staff(auth.uid()));
ALTER POLICY "correspondence_follows_institution" ON public."correspondence_threads"
  USING ((( SELECT ((NOT is_internal_staff(( SELECT auth.uid() AS uid))) OR is_super_admin(( SELECT auth.uid() AS uid)))) OR (id = ANY (( SELECT correspondence_staff_thread_ids(( SELECT auth.uid() AS uid)) AS correspondence_staff_thread_ids)::uuid[]))));
ALTER POLICY "staff_responsibility_application_read" ON public."correspondence_threads"
  USING (((source_type IS DISTINCT FROM 'application'::text) OR application_within_responsibility(auth.uid(), source_id)));
ALTER POLICY "form lifecycle readable" ON public."form_lifecycle_applicability"
  USING (has_permission(auth.uid(), 'form_management'::text, 'view'::text));
ALTER POLICY "form package items readable" ON public."form_package_items"
  USING (has_permission(auth.uid(), 'form_management'::text, 'view'::text));
ALTER POLICY "staff_responsibility_application_read" ON public."form_responses"
  USING (((entity_type IS NULL) OR (entity_type <> ALL (ARRAY['application'::text, 'pre_application'::text, 'post_application'::text])) OR application_within_responsibility(auth.uid(), safe_uuid((entity_id)::text))));
ALTER POLICY "exam_team_read" ON public."examination_team_members"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_team_members.examination_id) AND can_read_examination(auth.uid(), e.entity_id)))));
ALTER POLICY "exam_team_write" ON public."examination_team_members"
  USING ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)))
  WITH CHECK ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)));
ALTER POLICY "examination_team_members_scope_delete" ON public."examination_team_members"
  USING (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_team_members_scope_insert" ON public."examination_team_members"
  WITH CHECK (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_team_members_scope_read" ON public."examination_team_members"
  USING (examination_child_read_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_team_members_scope_update" ON public."examination_team_members"
  USING (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "submission values readable by staff" ON public."form_submission_values"
  USING ((has_permission(auth.uid(), 'form_management'::text, 'view'::text) OR has_permission(auth.uid(), 'application_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM form_responses r
  WHERE ((r.id = form_submission_values.response_id) AND (r.user_id = auth.uid()))))));
ALTER POLICY "fp_condition_events_read" ON public."fp_condition_events"
  USING ((has_permission(auth.uid(), 'fit_and_proper'::text, 'view'::text) AND (((individual_id IS NULL) AND fp_regulator_visible(regulator_id)) OR can_read_fp_individual(auth.uid(), individual_id))));
ALTER POLICY "fp_condition_evidence_read" ON public."fp_condition_evidence"
  USING ((((individual_id IS NULL) AND has_permission(auth.uid(), 'fit_and_proper'::text, 'view'::text) AND fp_regulator_visible(regulator_id)) OR can_read_fp_individual(auth.uid(), individual_id)));
ALTER POLICY "fp_condition_evidence_review" ON public."fp_condition_evidence"
  USING ((has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AND (((individual_id IS NULL) AND fp_regulator_visible(regulator_id)) OR can_read_fp_individual(auth.uid(), individual_id))))
  WITH CHECK ((has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AND (((individual_id IS NULL) AND fp_regulator_visible(regulator_id)) OR can_read_fp_individual(auth.uid(), individual_id))));
ALTER POLICY "fp_condition_evidence_write" ON public."fp_condition_evidence"
  WITH CHECK ((has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AND (((individual_id IS NULL) AND fp_regulator_visible(regulator_id)) OR can_read_fp_individual(auth.uid(), individual_id))));
ALTER POLICY "fp_individual_roles_delete" ON public."fp_individual_roles"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'delete'::text)));
ALTER POLICY "fp_individual_roles_insert" ON public."fp_individual_roles"
  WITH CHECK (((created_by = auth.uid()) AND can_act_on_fp(auth.uid()) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'view_all_entities'::text) OR user_has_entity_assignment(auth.uid(), licensee_id, regulatory_function_for_module('fit_and_proper'::text)))));
ALTER POLICY "fp_individual_roles_read" ON public."fp_individual_roles"
  USING ((can_read_fp_licensee(auth.uid(), licensee_id) OR can_read_fp_individual(auth.uid(), individual_id)));
ALTER POLICY "fp_individual_roles_update" ON public."fp_individual_roles"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text)));
ALTER POLICY "exam_findings_read" ON public."examination_findings"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_findings.examination_id) AND can_read_examination_in_domain(auth.uid(), e.entity_id, e.domain_code)))));
ALTER POLICY "exam_findings_write" ON public."examination_findings"
  USING ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)))
  WITH CHECK ((can_act_on_examination(auth.uid(), 'edit'::text) OR can_act_on_examination(auth.uid(), 'workflow_action'::text)));
ALTER POLICY "examination_findings_scope_delete" ON public."examination_findings"
  USING (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_findings_scope_insert" ON public."examination_findings"
  WITH CHECK (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_findings_scope_read" ON public."examination_findings"
  USING (examination_child_read_allowed(auth.uid(), examination_id));
ALTER POLICY "examination_findings_scope_update" ON public."examination_findings"
  USING (examination_child_write_allowed(auth.uid(), examination_id));
ALTER POLICY "fp_monitoring_events_read" ON public."fp_monitoring_events"
  USING (can_read_fp_individual(auth.uid(), individual_id));
ALTER POLICY "fp_monitoring_events_write" ON public."fp_monitoring_events"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text)));
ALTER POLICY "fp_screening_runs_read" ON public."fp_screening_runs"
  USING ((can_read_fp_individual(auth.uid(), individual_id) OR can_read_fp_assessment(auth.uid(), assessment_id)));
ALTER POLICY "fp_screening_runs_write" ON public."fp_screening_runs"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text)));
ALTER POLICY "fp_task_evidence_read" ON public."fp_task_evidence"
  USING ((EXISTS ( SELECT 1
   FROM fp_manual_screening_tasks t
  WHERE ((t.id = fp_task_evidence.task_id) AND (can_read_fp_individual(auth.uid(), t.individual_id) OR (t.assigned_to = auth.uid()))))));
ALTER POLICY "fp_task_evidence_write" ON public."fp_task_evidence"
  USING (((uploaded_by = auth.uid()) OR is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text)))
  WITH CHECK (((uploaded_by = auth.uid()) AND (EXISTS ( SELECT 1
   FROM fp_manual_screening_tasks t
  WHERE ((t.id = fp_task_evidence.task_id) AND ((t.assigned_to = auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR is_super_admin(auth.uid())))))));
ALTER POLICY "fp_training_attestations_insert" ON public."fp_training_attestations"
  WITH CHECK ((user_id = auth.uid()));
ALTER POLICY "fp_training_attestations_read" ON public."fp_training_attestations"
  USING (((user_id = auth.uid()) OR is_super_admin(auth.uid()) OR is_fp_staff(auth.uid())));
ALTER POLICY "gcm_read" ON public."group_consolidation_methods"
  USING (can_read_financial_group(auth.uid(), group_id));
ALTER POLICY "gcm_write" ON public."group_consolidation_methods"
  USING (can_manage_financial_group_in_scope(auth.uid(), group_id))
  WITH CHECK (can_manage_financial_group_in_scope(auth.uid(), group_id));
ALTER POLICY "gea_delete" ON public."group_ewi_alerts"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "gea_insert" ON public."group_ewi_alerts"
  WITH CHECK (can_manage_financial_group(auth.uid()));
ALTER POLICY "gea_read" ON public."group_ewi_alerts"
  USING (can_read_financial_group(auth.uid(), group_id));
ALTER POLICY "gea_update" ON public."group_ewi_alerts"
  USING (can_manage_financial_group(auth.uid()))
  WITH CHECK (can_manage_financial_group(auth.uid()));
ALTER POLICY "grs_read" ON public."group_risk_scores"
  USING (can_read_financial_group(auth.uid(), group_id));
ALTER POLICY "lap_read" ON public."license_appeal_participation"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'license_appeals'::text, 'view'::text) OR (user_id = auth.uid())));
ALTER POLICY "ige_read" ON public."intragroup_exposures"
  USING (can_read_financial_group(auth.uid(), group_id));
ALTER POLICY "ige_write" ON public."intragroup_exposures"
  USING (can_manage_financial_group_in_scope(auth.uid(), group_id))
  WITH CHECK (can_manage_financial_group_in_scope(auth.uid(), group_id));
ALTER POLICY "Admins insert queue" ON public."job_queue"
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Admins read queue" ON public."job_queue"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "return_validation_rules_write" ON public."return_validation_rules"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)));
ALTER POLICY "sec_crit01_internal_read" ON public."return_validation_rules"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "application_rfi_auto_rules_read" ON public."application_rfi_auto_rules"
  USING ((NOT has_external_role(auth.uid())));
ALTER POLICY "application_rfi_auto_rules_write" ON public."application_rfi_auto_rules"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'manage_config'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'manage_config'::text)));
ALTER POLICY "Internal staff read UBO policy" ON public."ubo_policies"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'entity_structure'::text, 'view'::text)));
ALTER POLICY "return_notification_templates_write" ON public."return_notification_templates"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)));
ALTER POLICY "Admins or super_admins manage" ON public."business_calendar_holidays"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "entity_identifier_types_read" ON public."entity_identifier_types"
  USING (rdm_can_read());
ALTER POLICY "esc_cases_read" ON public."complaint_escalation_cases"
  USING ((has_complaint_perm(auth.uid(), 'triage'::text) OR has_complaint_perm(auth.uid(), 'view_all'::text) OR has_complaint_perm(auth.uid(), 'escalate'::text)));
ALTER POLICY "esc_log_read" ON public."complaint_escalation_log"
  USING ((has_complaint_perm(auth.uid(), 'triage'::text) OR has_complaint_perm(auth.uid(), 'view_all'::text)));
ALTER POLICY "Admins manage ppoc mapping sectors" ON public."ppoc_mapping_sectors"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "PPOC views own mapping sectors" ON public."ppoc_mapping_sectors"
  USING ((EXISTS ( SELECT 1
   FROM ppoc_entity_mappings m
  WHERE ((m.id = ppoc_mapping_sectors.mapping_id) AND (m.ppoc_user_id = auth.uid())))));
ALTER POLICY "ai_governance_models_read" ON public."ai_governance_models"
  USING (ai_gov_can_read(auth.uid()));
ALTER POLICY "gcs_read" ON public."group_consolidated_snapshots"
  USING (can_read_financial_group(auth.uid(), group_id));
ALTER POLICY "return_due_dates_write" ON public."return_due_dates"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)));
ALTER POLICY "sec_crit01_internal_read" ON public."return_due_dates"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "return_form_data_delete" ON public."return_form_data"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'delete'::text)));
ALTER POLICY "return_form_data_insert" ON public."return_form_data"
  WITH CHECK (can_mutate_return_filed(auth.uid(), return_id));
ALTER POLICY "return_form_data_read" ON public."return_form_data"
  USING (can_read_return_filed(auth.uid(), return_id));
ALTER POLICY "return_form_data_update" ON public."return_form_data"
  USING (can_mutate_return_filed(auth.uid(), return_id))
  WITH CHECK (can_mutate_return_filed(auth.uid(), return_id));
ALTER POLICY "return_comments_delete" ON public."return_comments"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'delete'::text)));
ALTER POLICY "return_comments_insert" ON public."return_comments"
  WITH CHECK ((can_read_return_filed(auth.uid(), return_id) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) OR has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) OR can_mutate_return_filed(auth.uid(), return_id))));
ALTER POLICY "return_comments_read" ON public."return_comments"
  USING (can_read_return_filed(auth.uid(), return_id));
ALTER POLICY "return_comments_update" ON public."return_comments"
  USING (can_mutate_return_filed(auth.uid(), return_id))
  WITH CHECK (can_mutate_return_filed(auth.uid(), return_id));
ALTER POLICY "sla escalation dispatches admin read" ON public."sla_escalation_dispatches"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "return_requests_delete" ON public."return_requests"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "return_requests_insert" ON public."return_requests"
  WITH CHECK ((has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) OR can_mutate_return_filed(auth.uid(), return_id)));
ALTER POLICY "return_requests_read" ON public."return_requests"
  USING ((can_read_return_filed(auth.uid(), return_id) OR has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text)));
ALTER POLICY "return_requests_update" ON public."return_requests"
  USING ((has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) OR is_super_admin(auth.uid())))
  WITH CHECK ((has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) OR is_super_admin(auth.uid())));
ALTER POLICY "appointments readable" ON public."entity_appointments"
  USING (((sec_is_internal_user(auth.uid()) AND (has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'view'::text))) OR wb_entity_member(entity_id)));
ALTER POLICY "ownership readable" ON public."ownership_interests"
  USING (((sec_is_internal_user(auth.uid()) AND has_permission(auth.uid(), 'entity_structure'::text, 'view'::text)) OR wb_entity_member(owned_entity_id)));
ALTER POLICY "ai_governance_activity_attempts_read" ON public."ai_governance_activity_attempts"
  USING (ai_gov_can_read(auth.uid()));
ALTER POLICY "rfv_read" ON public."return_filing_versions"
  USING ((EXISTS ( SELECT 1
   FROM return_filings f
  WHERE ((f.id = return_filing_versions.return_filing_id) AND can_read_entity_returns(auth.uid(), f.entity_id)))));
ALTER POLICY "doc_versions_insert_via_group" ON public."document_versions"
  WITH CHECK (((uploaded_by = auth.uid()) AND (EXISTS ( SELECT 1
   FROM document_groups g
  WHERE ((g.id = document_versions.group_id) AND ((g.owner_id = auth.uid()) OR is_doc_staff(auth.uid())))))));
ALTER POLICY "doc_versions_select_via_group" ON public."document_versions"
  USING ((EXISTS ( SELECT 1
   FROM document_groups g
  WHERE ((g.id = document_versions.group_id) AND ((g.owner_id = auth.uid()) OR is_doc_staff(auth.uid()))))));
ALTER POLICY "effect map readable by internal staff" ON public."post_license_effect_map"
  USING (has_permission(auth.uid(), 'license_management'::text, 'view'::text));
ALTER POLICY "report_runtime_config admin write" ON public."report_runtime_config"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."report_runtime_config"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "examination_origin_read" ON public."examination_origin"
  USING ((is_super_admin(auth.uid()) OR has_any_permission(auth.uid(), ARRAY['supervisory_spine.view'::text, 'prudential_supervision.view'::text, 'market_conduct.run_conduct_analytics'::text, 'aml_supervision.view'::text])));
ALTER POLICY "examination_origin_write" ON public."examination_origin"
  WITH CHECK ((is_super_admin(auth.uid()) OR has_any_permission(auth.uid(), ARRAY['supervisory_spine.create'::text, 'supervisory_spine.edit'::text, 'prudential_supervision.record_camels_assessment'::text, 'market_conduct.run_conduct_analytics'::text])));
ALTER POLICY "Author can delete own message" ON public."coordination_messages"
  USING (((author_id = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Participants can post messages" ON public."coordination_messages"
  WITH CHECK (((author_id = auth.uid()) AND is_coordination_participant(case_id, auth.uid())));
ALTER POLICY "Participants can read messages" ON public."coordination_messages"
  USING ((is_coordination_participant(case_id, auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "prudential_risk_taxonomy_write" ON public."prudential_risk_taxonomy"
  USING (can_manage_prudential_config(auth.uid()))
  WITH CHECK (can_manage_prudential_config(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."prudential_risk_taxonomy"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Owner can add participants" ON public."coordination_participants"
  WITH CHECK (((EXISTS ( SELECT 1
   FROM coordination_cases c
  WHERE ((c.id = coordination_participants.case_id) AND (c.owner_user_id = auth.uid())))) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Owner can remove participants" ON public."coordination_participants"
  USING (((EXISTS ( SELECT 1
   FROM coordination_cases c
  WHERE ((c.id = coordination_participants.case_id) AND (c.owner_user_id = auth.uid())))) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Participants can view participant list" ON public."coordination_participants"
  USING ((is_coordination_participant(case_id, auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Self or owner can update clearance" ON public."coordination_participants"
  USING (((user_id = auth.uid()) OR (EXISTS ( SELECT 1
   FROM coordination_cases c
  WHERE ((c.id = coordination_participants.case_id) AND (c.owner_user_id = auth.uid())))) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "appeal_panel_members_manage" ON public."license_appeal_panel_members"
  USING (has_permission(auth.uid(), 'license_appeals'::text, 'manage_config'::text))
  WITH CHECK (has_permission(auth.uid(), 'license_appeals'::text, 'manage_config'::text));
ALTER POLICY "appeal_panel_members_select" ON public."license_appeal_panel_members"
  USING (has_permission(auth.uid(), 'license_appeals'::text, 'view'::text));
ALTER POLICY "Internal staff can read the public config allowlist" ON public."config_public_read_allowlist"
  USING (is_internal_staff(auth.uid()));
ALTER POLICY "encc_read" ON public."enforcement_case_number_counters"
  USING (can_act_on_enforcement(auth.uid(), 'view'::text));
ALTER POLICY "conduct_priority_configs_read" ON public."conduct_priority_configs"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "acknowledgements readable by staff and the filing entity" ON public."post_license_acknowledgements"
  USING ((has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = post_license_acknowledgements.application_id) AND ((a.applicant_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM entity_user_memberships m
          WHERE ((m.entity_id = a.entity_id) AND (m.user_id = auth.uid()) AND entity_membership_current(m.status, m.effective_from, m.effective_to))))))))));
ALTER POLICY "return_form_versions_read" ON public."return_form_versions"
  USING (can_read_return_filed(auth.uid(), return_id));
ALTER POLICY "return_form_versions_write" ON public."return_form_versions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text)));
ALTER POLICY "Manage report definitions" ON public."report_definitions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)));
ALTER POLICY "Read report definitions" ON public."report_definitions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'view'::text)));
ALTER POLICY "external_users_denied_report_definitions" ON public."report_definitions"
  USING ((NOT has_external_role(auth.uid())))
  WITH CHECK ((NOT has_external_role(auth.uid())));
ALTER POLICY "share classes readable" ON public."share_classes"
  USING ((has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) OR ((entity_id IS NOT NULL) AND wb_entity_member(entity_id))));
ALTER POLICY "cva_staff_all" ON public."complaint_vulnerability_assessments"
  USING ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'edit'::text)));
ALTER POLICY "dup_clusters_read" ON public."complaint_duplicate_clusters"
  USING ((has_complaint_perm(auth.uid(), 'triage'::text) OR has_complaint_perm(auth.uid(), 'view_all'::text)));
ALTER POLICY "dup_clusters_write" ON public."complaint_duplicate_clusters"
  USING (has_complaint_perm(auth.uid(), 'triage'::text))
  WITH CHECK (has_complaint_perm(auth.uid(), 'triage'::text));
ALTER POLICY "Staff can read event channel templates" ON public."notification_event_channel_templates"
  USING (has_permission(auth.uid(), 'notification_management'::text, 'view'::text));
ALTER POLICY "rpt_cfg_read" ON public."report_dashboard_widgets"
  USING ((is_super_admin(auth.uid()) OR (has_permission(auth.uid(), 'report_management'::text, 'view'::text) AND (NOT has_external_role(auth.uid())))));
ALTER POLICY "rpt_cfg_write" ON public."report_dashboard_widgets"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)));
ALTER POLICY "Admins can manage ppoc mappings" ON public."ppoc_entity_mappings"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Users can view own ppoc mappings" ON public."ppoc_entity_mappings"
  USING ((ppoc_user_id = auth.uid()));
ALTER POLICY "pre_license_users_admin_write" ON public."pre_license_users"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'licensee_management'::text, 'manage_pre_license'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'licensee_management'::text, 'manage_pre_license'::text)));
ALTER POLICY "pre_license_users_insert_self" ON public."pre_license_users"
  WITH CHECK ((id = auth.uid()));
ALTER POLICY "pre_license_users_read" ON public."pre_license_users"
  USING (((id = auth.uid()) OR is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'licensee_management'::text, 'manage_pre_license'::text) OR has_permission(auth.uid(), 'licensee_management'::text, 'view_all_entities'::text)));
ALTER POLICY "pre_license_users_update_self" ON public."pre_license_users"
  USING ((id = auth.uid()))
  WITH CHECK ((id = auth.uid()));
ALTER POLICY "reb_read" ON public."registration_entity_bindings"
  USING ((is_internal_staff(auth.uid()) OR is_super_admin(auth.uid()) OR (EXISTS ( SELECT 1
   FROM registrations r
  WHERE ((r.id = registration_entity_bindings.registration_id) AND (r.user_id = auth.uid()))))));
ALTER POLICY "Read conduct signal events" ON public."conduct_signal_events"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "scan events readable by owner or internal staff" ON public."file_upload_scan_events"
  USING ((is_internal_staff(auth.uid()) OR (EXISTS ( SELECT 1
   FROM file_uploads fu
  WHERE ((fu.id = file_upload_scan_events.file_upload_id) AND (fu.uploaded_by = auth.uid()))))));
ALTER POLICY "engine_rule_tests_read" ON public."engine_rule_tests"
  USING (can_view_rule_engine());
ALTER POLICY "engine_rule_tests_write" ON public."engine_rule_tests"
  WITH CHECK (can_manage_rule_engine());
ALTER POLICY "Internal staff insert results" ON public."sufficiency_evaluation_results"
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role)));
ALTER POLICY "Read own or internal results" ON public."sufficiency_evaluation_results"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role) OR has_role(auth.uid(), 'legal_compliance'::app_role) OR (evaluation_id IN ( SELECT se.id
   FROM (sufficiency_evaluations se
     JOIN applications a ON ((a.id = se.application_id)))
  WHERE (a.applicant_id = auth.uid())))));
ALTER POLICY "form domains readable" ON public."form_data_domains"
  USING (has_permission(auth.uid(), 'form_management'::text, 'view'::text));
ALTER POLICY "Super admin reads package history" ON public."system_subscription_package_history"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "Internal staff insert evaluations" ON public."sufficiency_evaluations"
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role)));
ALTER POLICY "Read own or internal evaluations" ON public."sufficiency_evaluations"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role) OR has_role(auth.uid(), 'legal_compliance'::app_role) OR (application_id IN ( SELECT applications.id
   FROM applications
  WHERE (applications.applicant_id = auth.uid())))));
ALTER POLICY "staff_responsibility_read" ON public."sufficiency_evaluations"
  USING (((application_id IS NULL) OR application_within_responsibility(auth.uid(), application_id)));
ALTER POLICY "Internal insert overrides" ON public."sufficiency_overrides"
  WITH CHECK ((auth.uid() = overridden_by));
ALTER POLICY "Internal staff read sufficiency overrides" ON public."sufficiency_overrides"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'legal_compliance'::app_role)));
ALTER POLICY "form applicability readable" ON public."form_applicability_rules"
  USING (has_permission(auth.uid(), 'form_management'::text, 'view'::text));
ALTER POLICY "Admins manage complaint types" ON public."complaint_types"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "role_types_read" ON public."role_types"
  USING (rdm_can_read());
ALTER POLICY "relationship_types_read" ON public."relationship_types"
  USING (rdm_can_read());
ALTER POLICY "Complaint staff read reconsiderations" ON public."complaint_reconsiderations"
  USING (has_complaint_perm(auth.uid(), 'view'::text));
ALTER POLICY "Read conduct AI use cases" ON public."conduct_ai_use_cases"
  USING (ai_gov_can_read(auth.uid()));
ALTER POLICY "Read conduct AI insights" ON public."conduct_ai_insights"
  USING (ai_gov_can_read(auth.uid()));
ALTER POLICY "ews_read" ON public."enforcement_workflow_stages"
  USING ((can_act_on_enforcement(auth.uid(), 'view'::text) OR can_read_enforcement(auth.uid(), NULL::uuid)));
ALTER POLICY "ewt_read" ON public."enforcement_workflow_transitions"
  USING ((can_act_on_enforcement(auth.uid(), 'view'::text) OR can_read_enforcement(auth.uid(), NULL::uuid)));
ALTER POLICY "par_read" ON public."prudential_action_responses"
  USING ((prudential_action_staff_can_read(auth.uid(), action_id) OR prudential_action_visible_to_institution_user(auth.uid(), action_id)));
ALTER POLICY "Manage conduct alerts" ON public."conduct_alerts"
  USING ((is_super_admin(auth.uid()) OR has_scoped_permission(auth.uid(), 'conduct_alerts'::text, 'edit'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_alerts.licensee_id)), NULL::uuid) OR has_scoped_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text, NULL::uuid, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_alerts.licensee_id)), NULL::uuid)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_scoped_permission(auth.uid(), 'conduct_alerts'::text, 'edit'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_alerts.licensee_id)), NULL::uuid) OR has_scoped_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text, NULL::uuid, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_alerts.licensee_id)), NULL::uuid)));
ALTER POLICY "Read conduct alerts" ON public."conduct_alerts"
  USING ((is_super_admin(auth.uid()) OR has_scoped_permission(auth.uid(), 'conduct_alerts'::text, 'view'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_alerts.licensee_id)), NULL::uuid) OR has_scoped_permission(auth.uid(), 'market_conduct'::text, 'view'::text, NULL::uuid, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_alerts.licensee_id)), NULL::uuid)));
ALTER POLICY "sec_crit01_internal_read" ON public."classification_change_log"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "staff_responsibility_read" ON public."sufficiency_determinations"
  USING (((application_id IS NULL) OR application_within_responsibility(auth.uid(), application_id)));
ALTER POLICY "sufficiency_determinations_read" ON public."sufficiency_determinations"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'view'::text) OR has_role(auth.uid(), 'legal_compliance'::app_role)));
ALTER POLICY "engine_rule_tasks_read" ON public."engine_rule_tasks"
  USING (can_view_rule_engine());
ALTER POLICY "engine_rule_tasks_update" ON public."engine_rule_tasks"
  USING (can_view_rule_engine())
  WITH CHECK (can_view_rule_engine());
ALTER POLICY "Admins manage captcha configurations" ON public."captcha_configurations"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "ai_insights_feedback_update" ON public."ai_insights"
  USING (((module = 'prudential'::text) AND has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text)))
  WITH CHECK (((module = 'prudential'::text) AND has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text)));
ALTER POLICY "ai_insights_insert" ON public."ai_insights"
  WITH CHECK (((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)) AND (review_status = 'pending'::text) AND (reviewer_id IS NULL) AND (reviewed_at IS NULL)));
ALTER POLICY "ai_insights_insert_prudential" ON public."ai_insights"
  WITH CHECK (((module = 'prudential'::text) AND has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AND (review_status = 'pending'::text) AND (reviewer_id IS NULL) AND (reviewed_at IS NULL)));
ALTER POLICY "ai_insights_read" ON public."ai_insights"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'view'::text) OR has_permission(auth.uid(), 'executive_oversight'::text, 'receive_ils'::text)));
ALTER POLICY "ai_insights_read_prudential" ON public."ai_insights"
  USING (((module = 'prudential'::text) AND has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text)));
ALTER POLICY "decision_authority_rules_read" ON public."decision_authority_rules"
  USING (is_internal_staff(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."authorization_classes"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Admins manage master data items" ON public."master_data_items"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "regulatory requests readable" ON public."regulatory_requests"
  USING (((sec_is_internal_user(auth.uid()) AND has_permission(auth.uid(), 'regulatory_requests'::text, 'view'::text)) OR wb_entity_member(entity_id)));
ALTER POLICY "Admins manage reinsurance contracts" ON public."reinsurance_contracts"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Entity users read own reinsurance contracts" ON public."reinsurance_contracts"
  USING ((EXISTS ( SELECT 1
   FROM entity_user_access eua
  WHERE ((eua.user_id = auth.uid()) AND (eua.entity_id = reinsurance_contracts.entity_id) AND (eua.is_active = true) AND ((eua.end_date IS NULL) OR (eua.end_date > now()))))));
ALTER POLICY "Internal staff read reinsurance contracts" ON public."reinsurance_contracts"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'legal_compliance'::app_role)));
ALTER POLICY "Delete own favorites" ON public."report_favorites"
  USING ((user_id = auth.uid()));
ALTER POLICY "Insert own favorites" ON public."report_favorites"
  WITH CHECK ((user_id = auth.uid()));
ALTER POLICY "Read own favorites" ON public."report_favorites"
  USING ((user_id = auth.uid()));
ALTER POLICY "Create report filters" ON public."report_filters"
  WITH CHECK ((auth.uid() = created_by));
ALTER POLICY "Delete own filters" ON public."report_filters"
  USING (((created_by = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Read report filters" ON public."report_filters"
  USING (((is_global = true) OR (created_by = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Update own filters" ON public."report_filters"
  USING (((created_by = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Insert own report logs" ON public."report_logs"
  WITH CHECK ((executed_by = auth.uid()));
ALTER POLICY "Insert report logs" ON public."report_logs"
  WITH CHECK ((auth.uid() = executed_by));
ALTER POLICY "Read report logs" ON public."report_logs"
  USING ((is_super_admin(auth.uid()) OR (executed_by = auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'report_management.view'::text)));
ALTER POLICY "Insert files for own runs" ON public."report_run_files"
  WITH CHECK ((EXISTS ( SELECT 1
   FROM reports r
  WHERE ((r.id = report_run_files.report_run_id) AND ((r.created_by = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role))))));
ALTER POLICY "Read files of accessible runs" ON public."report_run_files"
  USING ((EXISTS ( SELECT 1
   FROM reports r
  WHERE ((r.id = report_run_files.report_run_id) AND ((r.created_by = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'analyst'::app_role))))));
ALTER POLICY "document_categories_admin_write" ON public."document_categories"
  USING (is_super_admin(auth.uid()))
  WITH CHECK (is_super_admin(auth.uid()));
ALTER POLICY "Admins delete reports" ON public."reports"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)));
ALTER POLICY "Internal users create reports" ON public."reports"
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)));
ALTER POLICY "Internal users read reports" ON public."reports"
  USING ((is_super_admin(auth.uid()) OR ((created_by = auth.uid()) AND has_permission(auth.uid(), 'report_management'::text, 'view'::text))));
ALTER POLICY "Owners update reports" ON public."reports"
  USING ((is_super_admin(auth.uid()) OR (created_by = auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR (created_by = auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)));
ALTER POLICY "external_users_denied_reports" ON public."reports"
  USING ((NOT has_external_role(auth.uid())))
  WITH CHECK ((NOT has_external_role(auth.uid())));
ALTER POLICY "res_arr_read" ON public."resilience_arrangements"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'operational_resilience'::text, 'view'::text) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text)));
ALTER POLICY "res_arr_write" ON public."resilience_arrangements"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'operational_resilience'::text, 'edit'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'operational_resilience'::text, 'edit'::text)));
ALTER POLICY "ceal_ins" ON public."conduct_evidence_access_log"
  WITH CHECK ((actor_id = auth.uid()));
ALTER POLICY "ceal_read" ON public."conduct_evidence_access_log"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "cir internal read" ON public."conduct_intelligence_reports"
  USING (can_view_conduct_intelligence());
ALTER POLICY "cir write" ON public."conduct_intelligence_reports"
  USING (can_manage_conduct_intelligence())
  WITH CHECK (can_manage_conduct_intelligence());
ALTER POLICY "lce_read" ON public."license_condition_evidence"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM licenses l
  WHERE ((l.id = license_condition_evidence.license_id) AND (l.holder_id = auth.uid()))))));
ALTER POLICY "return_edit_requests_delete" ON public."return_edit_requests"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "return_edit_requests_insert" ON public."return_edit_requests"
  WITH CHECK ((can_read_return_filed(auth.uid(), return_id) OR has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text)));
ALTER POLICY "return_edit_requests_read" ON public."return_edit_requests"
  USING ((can_read_return_filed(auth.uid(), return_id) OR has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text)));
ALTER POLICY "return_edit_requests_update" ON public."return_edit_requests"
  USING ((has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) OR is_super_admin(auth.uid())))
  WITH CHECK ((has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) OR is_super_admin(auth.uid())));
ALTER POLICY "change items readable" ON public."entity_change_items"
  USING ((EXISTS ( SELECT 1
   FROM entity_change_sets cs
  WHERE ((cs.id = entity_change_items.change_set_id) AND ((sec_is_internal_user(auth.uid()) AND has_permission(auth.uid(), 'entity_structure'::text, 'view'::text)) OR wb_entity_member(cs.entity_id))))));
ALTER POLICY "Add conduct signal evidence" ON public."conduct_signal_evidence"
  WITH CHECK (((added_by = auth.uid()) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'run_conduct_analytics'::text) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text))));
ALTER POLICY "Read conduct signal evidence" ON public."conduct_signal_evidence"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "Requesters reply on own tickets" ON public."support_ticket_messages"
  WITH CHECK (((author_id = auth.uid()) AND (is_internal = false) AND (EXISTS ( SELECT 1
   FROM support_tickets t
  WHERE ((t.id = support_ticket_messages.ticket_id) AND (t.requester_id = auth.uid()))))));
ALTER POLICY "Requesters view own ticket messages" ON public."support_ticket_messages"
  USING (((is_internal = false) AND (EXISTS ( SELECT 1
   FROM support_tickets t
  WHERE ((t.id = support_ticket_messages.ticket_id) AND (t.requester_id = auth.uid()))))));
ALTER POLICY "Support staff reply on tickets" ON public."support_ticket_messages"
  WITH CHECK (((author_id = auth.uid()) AND support_is_staff(auth.uid())));
ALTER POLICY "Support staff view all ticket messages" ON public."support_ticket_messages"
  USING (support_is_staff(auth.uid()));
ALTER POLICY "Admins manage late fees" ON public."late_fee_structures"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "license_conditions_write" ON public."license_conditions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'license_management'::text, 'manage_conditions'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'license_management'::text, 'manage_conditions'::text)));
ALTER POLICY "fp links readable by licensing and applicant" ON public."application_fp_links"
  USING ((has_permission(auth.uid(), 'application_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = application_fp_links.application_id) AND ((a.applicant_id = auth.uid()) OR wb_entity_member(a.entity_id)))))));
ALTER POLICY "Staff read triage audit" ON public."conduct_triage_audit_events"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'legal_compliance'::app_role)));
ALTER POLICY "Internal staff read audit determinations" ON public."licensing_audit_determinations"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'legal_compliance'::app_role)));
ALTER POLICY "Licensing staff update audit determinations" ON public."licensing_audit_determinations"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role)));
ALTER POLICY "Licensing staff write audit determinations" ON public."licensing_audit_determinations"
  WITH CHECK (((issued_by = auth.uid()) AND (has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role))));
ALTER POLICY "Requesters create own tickets" ON public."support_tickets"
  WITH CHECK ((requester_id = auth.uid()));
ALTER POLICY "Requesters view own tickets" ON public."support_tickets"
  USING ((requester_id = auth.uid()));
ALTER POLICY "Support staff update tickets" ON public."support_tickets"
  USING (support_is_staff(auth.uid()))
  WITH CHECK (support_is_staff(auth.uid()));
ALTER POLICY "Support staff view all tickets" ON public."support_tickets"
  USING (support_is_staff(auth.uid()));
ALTER POLICY "doc_groups_delete_own_or_staff" ON public."document_groups"
  USING (((owner_id = auth.uid()) OR is_super_admin(auth.uid())));
ALTER POLICY "doc_groups_insert_own" ON public."document_groups"
  WITH CHECK ((owner_id = auth.uid()));
ALTER POLICY "doc_groups_select_own_or_staff" ON public."document_groups"
  USING (
CASE
    WHEN (disposition_status = 'disposed'::text) THEN (is_super_admin(auth.uid()) OR dms_has('manage_retention'::text))
    ELSE ((owner_id = auth.uid()) OR dms_staff_reads_source(auth.uid(), entity_type) OR dms_can_view_document(id))
END);
ALTER POLICY "document_relationships_select_via_group" ON public."document_relationships"
  USING ((EXISTS ( SELECT 1
   FROM document_groups g
  WHERE ((g.id = document_relationships.document_group_id) AND ((g.owner_id = auth.uid()) OR is_doc_staff(auth.uid()))))));
ALTER POLICY "document_relationships_staff_write" ON public."document_relationships"
  USING (is_doc_staff(auth.uid()))
  WITH CHECK (is_doc_staff(auth.uid()));
ALTER POLICY "ca_staff_read" ON public."complaint_allegations"
  USING ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)));
ALTER POLICY "entity_data_authority_rules_read" ON public."entity_data_authority_rules"
  USING ((is_internal_staff(auth.uid()) AND rdm_can_read()));
ALTER POLICY "conduct_cfg_read" ON public."conduct_products"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text) OR has_permission(auth.uid(), 'complaint_management'::text, 'view'::text) OR has_permission(auth.uid(), 'complaint_management'::text, 'create'::text)));
ALTER POLICY "conduct_cfg_write" ON public."conduct_products"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text)));
ALTER POLICY "fp_screening_configs_write" ON public."fp_screening_configs"
  USING (can_manage_fp_config(auth.uid()))
  WITH CHECK (can_manage_fp_config(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."fp_screening_configs"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Admins or super_admins manage" ON public."sla_configurations"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."sla_configurations"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "cmrr_read" ON public."conduct_monitoring_rule_runs"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "cmrr_write" ON public."conduct_monitoring_rule_runs"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) OR has_permission(auth.uid(), 'market_conduct'::text, 'run_conduct_analytics'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) OR has_permission(auth.uid(), 'market_conduct'::text, 'run_conduct_analytics'::text)));
ALTER POLICY "Internal staff manage correspondence templates" ON public."correspondence_templates"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'legal_compliance'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'legal_compliance'::app_role)));
ALTER POLICY "Admins manage status catalogue" ON public."complaint_status_catalogue"
  USING (has_role(auth.uid(), 'admin'::app_role))
  WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
ALTER POLICY "rpt_cfg_read" ON public."report_source_filters"
  USING ((is_super_admin(auth.uid()) OR (has_permission(auth.uid(), 'report_management'::text, 'view'::text) AND (NOT has_external_role(auth.uid())))));
ALTER POLICY "rpt_cfg_write" ON public."report_source_filters"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)));
ALTER POLICY "ger_write" ON public."group_ewi_rules"
  USING (can_manage_financial_group(auth.uid()))
  WITH CHECK (can_manage_financial_group(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."group_ewi_rules"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "prudential_ratio_versions_write" ON public."prudential_ratio_versions"
  USING (can_manage_prudential_config(auth.uid()))
  WITH CHECK (can_manage_prudential_config(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."prudential_ratio_versions"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "return_filing_extensions_read" ON public."return_filing_extensions"
  USING ((is_super_admin(auth.uid()) OR returns_can_view_filing_scope(entity_id)));
ALTER POLICY "Admins or super_admins manage" ON public."sla_escalation_tiers"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."sla_escalation_tiers"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "acknowledgements_read" ON public."application_acknowledgements"
  USING (can_read_application(auth.uid(), application_id));
ALTER POLICY "staff_responsibility_read" ON public."application_acknowledgements"
  USING (((application_id IS NULL) OR application_within_responsibility(auth.uid(), application_id)));
ALTER POLICY "prudential_threshold_versions_write" ON public."prudential_threshold_versions"
  USING (can_manage_prudential_config(auth.uid()))
  WITH CHECK (can_manage_prudential_config(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."prudential_threshold_versions"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "admins manage scoring config" ON public."complaint_duplicate_scoring_config"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "fp_screening_execution_rules_write" ON public."fp_screening_execution_rules"
  USING (can_manage_fp_config(auth.uid()))
  WITH CHECK (can_manage_fp_config(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."fp_screening_execution_rules"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Admins manage weights" ON public."risk_score_weights"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Internal read weights" ON public."risk_score_weights"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'legal_compliance'::app_role)));
ALTER POLICY "conduct_cfg_read" ON public."conduct_risk_categories"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text) OR has_permission(auth.uid(), 'complaint_management'::text, 'view'::text) OR has_permission(auth.uid(), 'complaint_management'::text, 'create'::text)));
ALTER POLICY "conduct_cfg_write" ON public."conduct_risk_categories"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text)));
ALTER POLICY "rpt_cfg_read" ON public."report_source_columns"
  USING ((is_super_admin(auth.uid()) OR (has_permission(auth.uid(), 'report_management'::text, 'view'::text) AND (NOT has_external_role(auth.uid())))));
ALTER POLICY "rpt_cfg_write" ON public."report_source_columns"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)));
ALTER POLICY "cpic_admin_write" ON public."complaint_public_intake_config"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'complaint_management'::text, 'edit'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'complaint_management'::text, 'edit'::text)));
ALTER POLICY "cparties_own_read" ON public."complaint_parties"
  USING ((EXISTS ( SELECT 1
   FROM complaints c
  WHERE ((c.id = complaint_parties.complaint_id) AND (c.complainant_id = auth.uid())))));
ALTER POLICY "cparties_staff_all" ON public."complaint_parties"
  USING ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'edit'::text)));
ALTER POLICY "aia_read" ON public."ai_insight_actions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'view'::text) OR has_permission(auth.uid(), 'executive_oversight'::text, 'receive_ils'::text)));
ALTER POLICY "Admins manage licensing gate configuration" ON public."licensing_gate_configs"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'system_settings'::text, 'edit'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'system_settings'::text, 'edit'::text)));
ALTER POLICY "Staff can view licensing gate configuration" ON public."licensing_gate_configs"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'system_settings'::text, 'view'::text) OR has_permission(auth.uid(), 'application_management'::text, 'view'::text)));
ALTER POLICY "cib_read" ON public."complaint_import_batches"
  USING (has_complaint_perm(auth.uid(), 'view'::text));
ALTER POLICY "fp_sector_decision_rules_write" ON public."fp_sector_decision_rules"
  USING (can_manage_fp_config(auth.uid()))
  WITH CHECK (can_manage_fp_config(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."fp_sector_decision_rules"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Read conduct rule versions" ON public."conduct_monitoring_rule_versions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "ccp_own_read" ON public."complaint_contact_preferences"
  USING ((EXISTS ( SELECT 1
   FROM complaints c
  WHERE ((c.id = complaint_contact_preferences.complaint_id) AND (c.complainant_id = auth.uid())))));
ALTER POLICY "ccp_staff_all" ON public."complaint_contact_preferences"
  USING ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'edit'::text)));
ALTER POLICY "members and staff read requests" ON public."entity_user_access_requests"
  USING ((is_internal_staff(auth.uid()) OR is_super_admin(auth.uid()) OR entity_access_is_member(auth.uid(), entity_id)));
ALTER POLICY "members and staff read request events" ON public."entity_user_access_request_events"
  USING ((EXISTS ( SELECT 1
   FROM entity_user_access_requests r
  WHERE ((r.id = entity_user_access_request_events.request_id) AND (is_internal_staff(auth.uid()) OR is_super_admin(auth.uid()) OR entity_access_is_member(auth.uid(), r.entity_id))))));
ALTER POLICY "Settings administrators read email test log" ON public."email_provider_test_log"
  USING ((is_super_admin(auth.uid()) OR (is_internal_staff(auth.uid()) AND has_permission(auth.uid(), 'settings'::text, 'edit'::text))));
ALTER POLICY "exec snapshots captured by dashboard viewers" ON public."executive_dashboard_snapshots"
  WITH CHECK (((captured_by = auth.uid()) AND has_permission(auth.uid(), 'admin_dashboard'::text, 'view'::text)));
ALTER POLICY "exec snapshots readable by own capture or dashboard viewers" ON public."executive_dashboard_snapshots"
  USING (((captured_by = auth.uid()) OR has_permission(auth.uid(), 'admin_dashboard'::text, 'view'::text)));
ALTER POLICY "document_retention_policies_admin_write" ON public."document_retention_policies"
  USING (is_super_admin(auth.uid()))
  WITH CHECK (is_super_admin(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."document_retention_policies"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "organizations_read" ON public."organizations"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'licensee_management'::text, 'view_all_entities'::text) OR (EXISTS ( SELECT 1
   FROM licensees e
  WHERE ((e.party_id = organizations.party_id) AND can_read_licensee(auth.uid(), e.id))))));
ALTER POLICY "Admins manage decision options" ON public."decision_options"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."decision_options"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "pae_read" ON public."prudential_action_events"
  USING ((prudential_action_staff_can_read(auth.uid(), action_id) OR ((actor_id = auth.uid()) AND prudential_action_visible_to_institution_user(auth.uid(), action_id))));
ALTER POLICY "request requirements readable" ON public."regulatory_request_form_requirements"
  USING ((has_permission(auth.uid(), 'regulatory_requests'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM regulatory_requests rr
  WHERE ((rr.id = regulatory_request_form_requirements.request_id) AND wb_entity_member(rr.entity_id))))));
ALTER POLICY "Admins manage categories" ON public."categories"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "appeal_panels_manage" ON public."license_appeal_panels"
  USING (has_permission(auth.uid(), 'license_appeals'::text, 'manage_config'::text))
  WITH CHECK (has_permission(auth.uid(), 'license_appeals'::text, 'manage_config'::text));
ALTER POLICY "appeal_panels_select" ON public."license_appeal_panels"
  USING (has_permission(auth.uid(), 'license_appeals'::text, 'view'::text));
ALTER POLICY "license_certificates_write" ON public."license_certificates"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'license_management'::text, 'manage_certificates'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'license_management'::text, 'manage_certificates'::text)));
ALTER POLICY "Payment receipts are readable by those entitled to the payment" ON public."payment_receipts"
  USING (fee_can_view_payment(auth.uid(), payment_id));
ALTER POLICY "external_payment_receipts_capability_gate" ON public."payment_receipts"
  USING (((NOT has_external_role(auth.uid())) OR external_can_access_payment(auth.uid(), payment_id, 'can_view_status'::text) OR external_can_access_payment(auth.uid(), payment_id, 'can_submit'::text)));
ALTER POLICY "Author or admin can delete remarks" ON public."payment_remarks"
  USING (((author_id = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Author or admin can update remarks" ON public."payment_remarks"
  USING (((author_id = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Payment remarks are readable by those entitled to the payment" ON public."payment_remarks"
  USING (fee_can_view_payment(auth.uid(), payment_id));
ALTER POLICY "external_payment_remarks_capability_gate" ON public."payment_remarks"
  USING (((NOT has_external_role(auth.uid())) OR external_can_access_payment(auth.uid(), payment_id, 'can_view_status'::text) OR external_can_access_payment(auth.uid(), payment_id, 'can_submit'::text)))
  WITH CHECK ((NOT has_external_role(auth.uid())));
ALTER POLICY "licensee_channels_write" ON public."licensee_channels"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'licensee_management'::text, 'manage_products_channels'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'licensee_management'::text, 'manage_products_channels'::text)));
ALTER POLICY "lmn_read" ON public."license_matter_notices"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM licenses l
  WHERE ((l.id = license_matter_notices.license_id) AND (l.holder_id = auth.uid()))))));
ALTER POLICY "Users view own digest log" ON public."notification_digest_log"
  USING (((auth.uid() = user_id) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "lmr_read" ON public."license_matter_representations"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM licenses l
  WHERE ((l.id = license_matter_representations.license_id) AND (l.holder_id = auth.uid()))))));
ALTER POLICY "entity_registry_failure_policies_read" ON public."entity_registry_failure_policies"
  USING (rdm_can_read());
ALTER POLICY "rdm config readable by permitted staff" ON public."data_concepts"
  USING ((has_permission(auth.uid(), 'regulatory_data_model'::text, 'view'::text) OR has_permission(auth.uid(), 'form_management'::text, 'view'::text)));
ALTER POLICY "Users read own digest runs" ON public."notification_digest_runs"
  USING ((user_id = auth.uid()));
ALTER POLICY "organization names readable" ON public."organization_names"
  USING ((has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) OR has_permission(auth.uid(), 'licensee_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM licensees l
  WHERE ((l.party_id = organization_names.party_id) AND wb_entity_member(l.id))))));
ALTER POLICY "Admins manage fee rules" ON public."fee_rules"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "license_renewals_read" ON public."license_renewals"
  USING ((can_read_license(auth.uid(), license_id) OR (initiated_by = auth.uid())));
ALTER POLICY "poe_read" ON public."payment_oversight_events"
  USING (can_read_payment_oversight(auth.uid()));
ALTER POLICY "psi_read" ON public."payment_system_incidents"
  USING (can_read_payment_oversight(auth.uid()));
ALTER POLICY "psi_write" ON public."payment_system_incidents"
  USING (can_act_on_payment_oversight(auth.uid(), 'edit'::text))
  WITH CHECK (can_act_on_payment_oversight(auth.uid(), 'edit'::text));
ALTER POLICY "ecp_read" ON public."entity_currency_profiles"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'licensee_management'::text, 'view'::text) OR has_permission(auth.uid(), 'returns_management'::text, 'view'::text) OR entity_membership_capability(auth.uid(), entity_id, 'returns.view'::text)));
ALTER POLICY "Internal staff read all registrations" ON public."registrations"
  USING ((is_super_admin(( SELECT auth.uid() AS uid)) OR (sec_is_internal_user(( SELECT auth.uid() AS uid)) AND has_permission(( SELECT auth.uid() AS uid), 'registration_management'::text, 'view'::text))));
ALTER POLICY "Users can read own registrations" ON public."registrations"
  USING ((auth.uid() = user_id));
ALTER POLICY "migration decisions readable" ON public."rdm_migration_decisions"
  USING ((has_permission(auth.uid(), 'regulatory_data_model'::text, 'view'::text) OR has_permission(auth.uid(), 'form_management'::text, 'view'::text)));
ALTER POLICY "pacr_delete" ON public."prudential_assessment_component_ratings"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'delete'::text)));
ALTER POLICY "pacr_insert" ON public."prudential_assessment_component_ratings"
  WITH CHECK ((can_act_on_prudential(auth.uid()) AND (EXISTS ( SELECT 1
   FROM prudential_assessments a
  WHERE ((a.id = prudential_assessment_component_ratings.assessment_id) AND can_read_prudential_entity(auth.uid(), a.entity_id))))));
ALTER POLICY "pacr_read" ON public."prudential_assessment_component_ratings"
  USING ((EXISTS ( SELECT 1
   FROM prudential_assessments a
  WHERE ((a.id = prudential_assessment_component_ratings.assessment_id) AND can_read_prudential_entity(auth.uid(), a.entity_id)))));
ALTER POLICY "pacr_update" ON public."prudential_assessment_component_ratings"
  USING ((can_act_on_prudential(auth.uid()) AND (EXISTS ( SELECT 1
   FROM prudential_assessments a
  WHERE ((a.id = prudential_assessment_component_ratings.assessment_id) AND can_read_prudential_entity(auth.uid(), a.entity_id))))))
  WITH CHECK (can_act_on_prudential(auth.uid()));
ALTER POLICY "Evidence may only be attached to a payment you may see" ON public."payment_attachments"
  WITH CHECK (((uploaded_by = auth.uid()) AND fee_can_view_payment(auth.uid(), payment_id)));
ALTER POLICY "Payment attachments are readable by those entitled to the payme" ON public."payment_attachments"
  USING (fee_can_view_payment(auth.uid(), payment_id));
ALTER POLICY "external_payment_attachments_capability_gate" ON public."payment_attachments"
  USING (((NOT has_external_role(auth.uid())) OR external_can_access_payment(auth.uid(), payment_id, 'can_view_status'::text) OR external_can_access_payment(auth.uid(), payment_id, 'can_submit'::text)))
  WITH CHECK (((NOT has_external_role(auth.uid())) OR ((uploaded_by = auth.uid()) AND (external_can_access_payment(auth.uid(), payment_id, 'can_submit'::text) OR external_can_access_payment(auth.uid(), payment_id, 'can_view_status'::text)))));
ALTER POLICY "integration_alert_rules_read" ON public."integration_alert_rules"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'settings'::text, 'view'::text)));
ALTER POLICY "integration_alert_rules_write" ON public."integration_alert_rules"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'settings'::text, 'edit'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'settings'::text, 'edit'::text)));
ALTER POLICY "prudential_stress_indicators_write" ON public."prudential_stress_indicators"
  USING (can_manage_prudential_config(auth.uid()))
  WITH CHECK (can_manage_prudential_config(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."prudential_stress_indicators"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "fp_findings_read" ON public."fp_findings"
  USING ((can_read_fp_individual(auth.uid(), individual_id) OR can_read_fp_assessment(auth.uid(), assessment_id)));
ALTER POLICY "fp_findings_write" ON public."fp_findings"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text)));
ALTER POLICY "eire_audit_read" ON public."entity_identity_resolution_events"
  USING (onboarding_can_view_audit(auth.uid()));
ALTER POLICY "approval_step_actions_read" ON public."approval_step_actions"
  USING (can_read_approval_config(auth.uid()));
ALTER POLICY "approval_step_actions_write" ON public."approval_step_actions"
  USING (can_mutate_approval_config(auth.uid()))
  WITH CHECK (can_mutate_approval_config(auth.uid()));
ALTER POLICY "ce_read" ON public."conduct_evidence"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct_investigation'::text, 'view'::text) OR has_permission(auth.uid(), 'market_conduct_investigation'::text, 'manage_evidence_repository'::text)));
ALTER POLICY "ce_write" ON public."conduct_evidence"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct_investigation'::text, 'manage_evidence_repository'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct_investigation'::text, 'manage_evidence_repository'::text)));
ALTER POLICY "ci_read" ON public."conduct_investigations"
  USING ((is_super_admin(auth.uid()) OR has_scoped_permission(auth.uid(), 'conduct_investigations'::text, 'view'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_investigations.licensee_id)), NULL::uuid) OR has_scoped_permission(auth.uid(), 'market_conduct_investigation'::text, 'view'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_investigations.licensee_id)), NULL::uuid) OR has_scoped_permission(auth.uid(), 'market_conduct_investigation'::text, 'access_investigation_workspace'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_investigations.licensee_id)), NULL::uuid)));
ALTER POLICY "ci_write" ON public."conduct_investigations"
  USING ((is_super_admin(auth.uid()) OR has_scoped_permission(auth.uid(), 'market_conduct_investigation'::text, 'access_investigation_workspace'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_investigations.licensee_id)), NULL::uuid)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_scoped_permission(auth.uid(), 'market_conduct_investigation'::text, 'access_investigation_workspace'::text, id, licensee_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = conduct_investigations.licensee_id)), NULL::uuid)));
ALTER POLICY "rfvr_read" ON public."return_filing_validation_results"
  USING ((EXISTS ( SELECT 1
   FROM return_filings f
  WHERE ((f.id = return_filing_validation_results.return_filing_id) AND can_read_entity_returns(auth.uid(), f.entity_id)))));
ALTER POLICY "Staff with settings view can read retry queue" ON public."integration_retry_queue"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'settings'::text, 'view'::text)));
ALTER POLICY "osm_elevated_read" ON public."onboarding_security_metadata"
  USING (onboarding_can_view_security_audit(auth.uid()));
ALTER POLICY "external users denied supervisory actions" ON public."legacy_supervisory_plan_actions"
  USING ((NOT has_external_role(auth.uid())))
  WITH CHECK ((NOT has_external_role(auth.uid())));
ALTER POLICY "supervisory actions admin manage" ON public."legacy_supervisory_plan_actions"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)));
ALTER POLICY "supervisory actions entity read" ON public."legacy_supervisory_plan_actions"
  USING ((EXISTS ( SELECT 1
   FROM (legacy_supervisory_plans p
     JOIN entity_user_access eua ON ((eua.entity_id = p.entity_id)))
  WHERE ((p.id = legacy_supervisory_plan_actions.plan_id) AND (eua.user_id = auth.uid()) AND entity_link_current(eua.is_active, eua.start_date, eua.end_date)))));
ALTER POLICY "Admins manage rule sets" ON public."sufficiency_rule_sets"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Internal staff read sufficiency rule sets" ON public."sufficiency_rule_sets"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'legal_compliance'::app_role)));
ALTER POLICY "Admins manage sufficiency rules" ON public."sufficiency_rules"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Internal staff read sufficiency rules" ON public."sufficiency_rules"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'legal_compliance'::app_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."entity_membership_role_permissions"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "sec_crit01_internal_read" ON public."identity_capability_register"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "legal_referrals_insert" ON public."application_legal_referrals"
  WITH CHECK (((referred_by = auth.uid()) AND (status = 'referred'::text) AND (returned_at IS NULL) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text) OR has_permission(auth.uid(), 'application_management'::text, 'edit'::text))));
ALTER POLICY "legal_referrals_read" ON public."application_legal_referrals"
  USING ((is_super_admin(auth.uid()) OR has_legal_access(auth.uid()) OR (referred_to = auth.uid()) OR (referred_by = auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text)));
ALTER POLICY "legal_referrals_update" ON public."application_legal_referrals"
  USING ((is_super_admin(auth.uid()) OR has_legal_access(auth.uid()) OR (referred_to = auth.uid()) OR (referred_by = auth.uid())))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_legal_access(auth.uid()) OR (referred_to = auth.uid()) OR (referred_by = auth.uid())));
ALTER POLICY "staff_responsibility_read" ON public."application_legal_referrals"
  USING (((application_id IS NULL) OR application_within_responsibility(auth.uid(), application_id)));
ALTER POLICY "appeal_panel_snapshots_select" ON public."license_appeal_panel_snapshots"
  USING (can_read_license_appeal(auth.uid(), appeal_id));
ALTER POLICY "ai_governance_instructions_read" ON public."ai_governance_instructions"
  USING (ai_gov_can_read(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."authorization_schemes"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "entity_registry_bindings_read" ON public."entity_registry_bindings"
  USING ((is_internal_staff(auth.uid()) AND rdm_can_read()));
ALTER POLICY "approval_actions_delete" ON public."approval_actions"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "approval_actions_insert" ON public."approval_actions"
  WITH CHECK (((auth.uid() = actor_id) AND can_act_on_approval(auth.uid())));
ALTER POLICY "approval_actions_read" ON public."approval_actions"
  USING (((auth.uid() = actor_id) OR can_read_approval_config(auth.uid()) OR can_act_on_approval(auth.uid())));
ALTER POLICY "approval_actions_update" ON public."approval_actions"
  USING (can_mutate_approval_config(auth.uid()))
  WITH CHECK (can_mutate_approval_config(auth.uid()));
ALTER POLICY "staff_responsibility_read" ON public."approval_actions"
  USING (((application_id IS NULL) OR application_within_responsibility(auth.uid(), application_id)));
ALTER POLICY "fp_individuals_delete" ON public."fp_individuals"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'delete'::text)));
ALTER POLICY "fp_individuals_insert" ON public."fp_individuals"
  WITH CHECK (((created_by = auth.uid()) AND (can_act_on_fp(auth.uid()) OR (user_id = auth.uid()))));
ALTER POLICY "fp_individuals_read" ON public."fp_individuals"
  USING (can_read_fp_individual(auth.uid(), id));
ALTER POLICY "fp_individuals_update" ON public."fp_individuals"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) OR (user_id = auth.uid())))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) OR (user_id = auth.uid())));
ALTER POLICY "fp_regulator_scope_read" ON public."fp_individuals"
  USING (((user_id = auth.uid()) OR fp_row_in_scope(NULL::uuid, id)));
ALTER POLICY "fp_manual_screening_tasks_read" ON public."fp_manual_screening_tasks"
  USING ((can_read_fp_individual(auth.uid(), individual_id) OR can_read_fp_assessment(auth.uid(), assessment_id) OR (assigned_to = auth.uid())));
ALTER POLICY "fp_manual_screening_tasks_write" ON public."fp_manual_screening_tasks"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) OR (assigned_to = auth.uid())))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) OR has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) OR (assigned_to = auth.uid())));
ALTER POLICY "licensee_products_write" ON public."licensee_products"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'licensee_management'::text, 'manage_products_channels'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'licensee_management'::text, 'manage_products_channels'::text)));
ALTER POLICY "rmv_read" ON public."return_metric_values"
  USING (can_read_entity_returns(auth.uid(), entity_id));
ALTER POLICY "Admins manage registration form configs" ON public."registration_form_configs"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "sec_crit01_security_admin_read" ON public."identity_governed_tables"
  USING (is_super_admin(auth.uid()));
ALTER POLICY "Internal staff read all registration submissions" ON public."registration_form_submissions"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role) OR has_role(auth.uid(), 'analyst'::app_role)));
ALTER POLICY "Users can insert own form submissions" ON public."registration_form_submissions"
  WITH CHECK ((auth.uid() = user_id));
ALTER POLICY "Users can read own form submissions" ON public."registration_form_submissions"
  USING ((auth.uid() = user_id));
ALTER POLICY "Users can update own form submissions" ON public."registration_form_submissions"
  USING ((auth.uid() = user_id))
  WITH CHECK ((auth.uid() = user_id));
ALTER POLICY "rje_read" ON public."registration_journey_events"
  USING (((user_id = auth.uid()) OR onboarding_can_view_audit(auth.uid())));
ALTER POLICY "Rule engine viewers read module test history" ON public."module_rule_tests"
  USING (can_view_rule_engine(auth.uid()));
ALTER POLICY "Users read own digest items" ON public."notification_digest_items"
  USING ((EXISTS ( SELECT 1
   FROM notification_digest_runs r
  WHERE ((r.id = notification_digest_items.run_id) AND (r.user_id = auth.uid())))));
ALTER POLICY "Admins can read all roles" ON public."user_roles"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Only super_admin can delete roles" ON public."user_roles"
  USING (has_role(auth.uid(), 'super_admin'::app_role));
ALTER POLICY "Only super_admin can insert roles" ON public."user_roles"
  WITH CHECK (has_role(auth.uid(), 'super_admin'::app_role));
ALTER POLICY "Only super_admin can update roles" ON public."user_roles"
  USING (has_role(auth.uid(), 'super_admin'::app_role))
  WITH CHECK (has_role(auth.uid(), 'super_admin'::app_role));
ALTER POLICY "Users can read own roles" ON public."user_roles"
  USING ((auth.uid() = user_id));
ALTER POLICY "Users manage own notification prefs" ON public."notification_preferences"
  USING ((auth.uid() = user_id))
  WITH CHECK ((auth.uid() = user_id));
ALTER POLICY "Admins read event preferences" ON public."notification_user_event_preferences"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Users manage own event preferences" ON public."notification_user_event_preferences"
  USING ((auth.uid() = user_id))
  WITH CHECK ((auth.uid() = user_id));
ALTER POLICY "prudential_data_feed_logs_read" ON public."prudential_data_feed_logs"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) OR can_act_on_prudential(auth.uid())));
ALTER POLICY "detection runs readable by supervisors" ON public."prudential_detection_runs"
  USING ((( SELECT (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text))) OR (( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission) AND ((entity_id IS NULL) OR (entity_id IN ( SELECT prudential_scope_entity_ids() AS prudential_scope_entity_ids))))));
ALTER POLICY "Super admins read credential sanitisation log" ON public."sec_credential_sanitisation_log"
  USING (has_role(auth.uid(), 'super_admin'::app_role));
ALTER POLICY "appeal_events_insert" ON public."license_appeal_events"
  WITH CHECK (can_read_license_appeal(auth.uid(), appeal_id));
ALTER POLICY "appeal_events_select" ON public."license_appeal_events"
  USING (can_read_license_appeal(auth.uid(), appeal_id));
ALTER POLICY "ccr_read" ON public."complaint_closure_reviews"
  USING (has_complaint_perm(auth.uid(), 'view'::text));
ALTER POLICY "res_inc_read" ON public."resilience_incidents"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'operational_resilience'::text, 'view'::text) OR has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text)));
ALTER POLICY "res_inc_write" ON public."resilience_incidents"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'operational_resilience'::text, 'edit'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'operational_resilience'::text, 'edit'::text)));
ALTER POLICY "return_audit_log_insert" ON public."return_audit_log"
  WITH CHECK (((performed_by = auth.uid()) AND can_read_return_filed(auth.uid(), return_id)));
ALTER POLICY "return_audit_log_read" ON public."return_audit_log"
  USING (can_read_return_filed(auth.uid(), return_id));
ALTER POLICY "cah_staff_read" ON public."complaint_allegation_history"
  USING ((is_super_admin(auth.uid()) OR has_complaint_perm(auth.uid(), 'view'::text)));
ALTER POLICY "thematic_review_actions_internal_read" ON public."thematic_review_actions"
  USING (((NOT has_external_role(auth.uid())) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_actions"
  USING (thematic_review_in_scope(auth.uid(), review_id));
ALTER POLICY "Internal read tre" ON public."thematic_review_entities"
  USING (((NOT has_external_role(auth.uid())) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_entities"
  USING (thematic_review_in_scope(auth.uid(), review_id));
ALTER POLICY "Internal read tre_ev" ON public."thematic_review_evidence"
  USING (((NOT has_external_role(auth.uid())) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_evidence"
  USING (thematic_review_in_scope(auth.uid(), review_id));
ALTER POLICY "license_terms_read" ON public."license_terms"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR can_read_license(auth.uid(), license_id)));
ALTER POLICY "thematic_review_findings_internal_read" ON public."thematic_review_findings"
  USING (((NOT has_external_role(auth.uid())) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_findings"
  USING (thematic_review_in_scope(auth.uid(), review_id));
ALTER POLICY "thematic_review_letters_internal_read" ON public."thematic_review_letters"
  USING (((NOT has_external_role(auth.uid())) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_letters"
  USING (thematic_review_in_scope(auth.uid(), review_id));
ALTER POLICY "Admins manage fee components" ON public."fee_components"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Applicants read own fee components" ON public."fee_components"
  USING (((EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = fee_components.application_id) AND (a.applicant_id = auth.uid())))) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role)));
ALTER POLICY "Admins can read all profiles" ON public."profiles"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Admins can update any profile" ON public."profiles"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "Internal staff can read profiles for triage" ON public."profiles"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role) OR has_role(auth.uid(), 'analyst'::app_role) OR has_role(auth.uid(), 'legal_compliance'::app_role)));
ALTER POLICY "Users can read own profile" ON public."profiles"
  USING ((auth.uid() = id));
ALTER POLICY "Users can update own profile" ON public."profiles"
  USING ((auth.uid() = id))
  WITH CHECK ((auth.uid() = id));
ALTER POLICY "Admins manage sub_sectors" ON public."sub_sectors"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "application_ai_assessments_read" ON public."application_ai_assessments"
  USING ((can_read_application(auth.uid(), application_id) AND (NOT has_external_role(auth.uid()))));
ALTER POLICY "staff_responsibility_read" ON public."application_ai_assessments"
  USING (((application_id IS NULL) OR application_within_responsibility(auth.uid(), application_id)));
ALTER POLICY "Manage alert thresholds" ON public."conduct_alert_thresholds"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "Read alert thresholds" ON public."conduct_alert_thresholds"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)));
ALTER POLICY "conduct_cfg_read" ON public."conduct_alert_thresholds"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "conduct_cfg_write" ON public."conduct_alert_thresholds"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text)));
ALTER POLICY "thematic_review_products_internal_read" ON public."thematic_review_products"
  USING (((NOT has_external_role(auth.uid())) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_products"
  USING (thematic_review_in_scope(auth.uid(), review_id));
ALTER POLICY "Internal read trr" ON public."thematic_review_reports"
  USING (((NOT has_external_role(auth.uid())) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_reports"
  USING (thematic_review_in_scope(auth.uid(), review_id));
ALTER POLICY "thematic_review_status_history_internal_read" ON public."thematic_review_status_history"
  USING (((NOT has_external_role(auth.uid())) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text))));
ALTER POLICY "thematic_scope_read" ON public."thematic_review_status_history"
  USING (thematic_review_in_scope(auth.uid(), review_id));
ALTER POLICY "Internal read thematic_reviews" ON public."thematic_reviews"
  USING (((NOT has_external_role(auth.uid())) AND (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text))));
ALTER POLICY "thematic_scope_read" ON public."thematic_reviews"
  USING (thematic_review_in_scope(auth.uid(), id));
ALTER POLICY "Internal staff read twinpeaks clearances" ON public."twinpeaks_clearances"
  USING ((EXISTS ( SELECT 1
   FROM user_roles ur
  WHERE ((ur.user_id = auth.uid()) AND (ur.role = ANY (ARRAY['super_admin'::app_role, 'admin'::app_role, 'licensing_officer'::app_role, 'supervisor'::app_role, 'analyst'::app_role, 'legal_compliance'::app_role]))))));
ALTER POLICY "Internal staff update twinpeaks clearances" ON public."twinpeaks_clearances"
  USING ((EXISTS ( SELECT 1
   FROM user_roles ur
  WHERE ((ur.user_id = auth.uid()) AND (ur.role = ANY (ARRAY['super_admin'::app_role, 'admin'::app_role, 'licensing_officer'::app_role, 'supervisor'::app_role, 'analyst'::app_role, 'legal_compliance'::app_role]))))));
ALTER POLICY "Internal staff write twinpeaks clearances" ON public."twinpeaks_clearances"
  WITH CHECK ((EXISTS ( SELECT 1
   FROM user_roles ur
  WHERE ((ur.user_id = auth.uid()) AND (ur.role = ANY (ARRAY['super_admin'::app_role, 'admin'::app_role, 'licensing_officer'::app_role, 'supervisor'::app_role, 'analyst'::app_role, 'legal_compliance'::app_role]))))));
ALTER POLICY "Manage conduct actions" ON public."conduct_actions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'issue_enforcement_action'::text) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'issue_enforcement_action'::text) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_complaints'::text)));
ALTER POLICY "Read conduct actions" ON public."conduct_actions"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)));
ALTER POLICY "application requirements readable" ON public."application_form_requirements"
  USING ((has_permission(auth.uid(), 'application_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = application_form_requirements.application_id) AND ((a.applicant_id = auth.uid()) OR wb_entity_member(a.entity_id)))))));
ALTER POLICY "staff_responsibility_read" ON public."application_form_requirements"
  USING (((application_id IS NULL) OR application_within_responsibility(auth.uid(), application_id)));
ALTER POLICY "Admins manage fees" ON public."fee_configurations"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "parties_read" ON public."parties"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'licensee_management'::text, 'view_all_entities'::text) OR (EXISTS ( SELECT 1
   FROM licensees e
  WHERE ((e.party_id = parties.id) AND can_read_licensee(auth.uid(), e.id))))));
ALTER POLICY "party identity via appointment context" ON public."parties"
  USING ((has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM entity_appointments a
  WHERE ((a.person_party_id = parties.id) AND wb_entity_member(a.entity_id)))) OR (EXISTS ( SELECT 1
   FROM ownership_interests o
  WHERE ((o.owner_party_id = parties.id) AND wb_entity_member(o.owned_entity_id))))));
ALTER POLICY "ai_governance_presentation_aliases_read" ON public."ai_governance_presentation_aliases"
  USING (ai_gov_can_read(auth.uid()));
ALTER POLICY "sec_crit01_internal_read" ON public."license_lifecycle_configs"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "Admins delete uploads" ON public."file_uploads"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR (uploaded_by = auth.uid())));
ALTER POLICY "Admins update uploads" ON public."file_uploads"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR (uploaded_by = auth.uid())));
ALTER POLICY "Users insert uploads" ON public."file_uploads"
  WITH CHECK ((auth.uid() = uploaded_by));
ALTER POLICY "Users read own uploads" ON public."file_uploads"
  USING (((uploaded_by = auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "external_file_uploads_select_capability_gate" ON public."file_uploads"
  USING ((external_can_access_document_ref(auth.uid(), entity_type, safe_uuid(entity_id), 'can_view_status'::text) OR external_can_access_document_ref(auth.uid(), entity_type, safe_uuid(entity_id), 'can_submit_returns'::text) OR external_can_access_document_ref(auth.uid(), entity_type, safe_uuid(entity_id), 'can_submit_complaints'::text) OR ((lower(COALESCE(entity_type, ''::text)) = ANY (ARRAY['rfi_response'::text, 'application_rfi_response'::text, 'rfi'::text, 'application_rfi'::text])) AND external_can_upload_document_ref(auth.uid(), entity_type, safe_uuid(entity_id)))));
ALTER POLICY "staff_responsibility_application_read" ON public."file_uploads"
  USING (((entity_type IS NULL) OR (entity_type <> ALL (ARRAY['application'::text, 'pre_application'::text, 'post_application'::text])) OR application_within_responsibility(auth.uid(), safe_uuid(entity_id))));
ALTER POLICY "fgm_read" ON public."financial_group_members"
  USING (can_read_financial_group(auth.uid(), group_id));
ALTER POLICY "fgm_write" ON public."financial_group_members"
  USING (can_manage_financial_group_in_scope(auth.uid(), group_id))
  WITH CHECK (can_manage_financial_group_in_scope(auth.uid(), group_id));
ALTER POLICY "dms_ingest_sessions_read_own" ON public."dms_ingest_sessions"
  USING (((actor_id = auth.uid()) OR is_super_admin(auth.uid()) OR dms_has('bulk_manage'::text)));
ALTER POLICY "entity_identity_statuses_read" ON public."entity_identity_statuses"
  USING (rdm_can_read());
ALTER POLICY "licensees_delete" ON public."licensees"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'licensee_management'::text, 'delete'::text)));
ALTER POLICY "licensees_insert" ON public."licensees"
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'licensee_management'::text, 'create'::text)));
ALTER POLICY "licensees_update" ON public."licensees"
  USING (can_mutate_licensee(auth.uid(), id))
  WITH CHECK (can_mutate_licensee(auth.uid(), id));
ALTER POLICY "eum_manage" ON public."entity_user_memberships"
  USING ((sec_is_internal_user(auth.uid()) AND sec_has_permission(auth.uid(), 'entity_membership'::text, 'manage'::text) AND ((user_id <> auth.uid()) OR is_super_admin(auth.uid()))))
  WITH CHECK ((sec_is_internal_user(auth.uid()) AND sec_has_permission(auth.uid(), 'entity_membership'::text, 'manage'::text) AND ((user_id <> auth.uid()) OR is_super_admin(auth.uid()))));
ALTER POLICY "eum_read_own_or_internal" ON public."entity_user_memberships"
  USING (((user_id = auth.uid()) OR (sec_is_internal_user(auth.uid()) AND sec_has_permission(auth.uid(), 'entity_membership'::text, 'view'::text))));
ALTER POLICY "oar_internal_read" ON public."onboarding_alert_rules"
  USING ((is_internal_staff(auth.uid()) OR is_super_admin(auth.uid())));
ALTER POLICY "ort_owner_read" ON public."onboarding_resolution_tokens"
  USING (((user_id = auth.uid()) OR is_super_admin(auth.uid())));
ALTER POLICY "esc_rules_read" ON public."complaint_escalation_rules"
  USING ((has_complaint_perm(auth.uid(), 'triage'::text) OR has_complaint_perm(auth.uid(), 'view_all'::text)));
ALTER POLICY "esc_rules_write" ON public."complaint_escalation_rules"
  USING (has_complaint_perm(auth.uid(), 'escalate'::text))
  WITH CHECK (has_complaint_perm(auth.uid(), 'escalate'::text));
ALTER POLICY "escalation_rules_read" ON public."escalation_rules"
  USING (is_internal_staff(auth.uid()));
ALTER POLICY "escalation_rules_write" ON public."escalation_rules"
  USING (has_permission(auth.uid(), 'escalation_management'::text, 'configure'::text))
  WITH CHECK (has_permission(auth.uid(), 'escalation_management'::text, 'configure'::text));
ALTER POLICY "cirv internal read" ON public."conduct_intelligence_report_versions"
  USING (can_view_conduct_intelligence());
ALTER POLICY "cirv write" ON public."conduct_intelligence_report_versions"
  USING (can_manage_conduct_intelligence())
  WITH CHECK (can_manage_conduct_intelligence());
ALTER POLICY "Complaint staff read redress" ON public."complaint_redress"
  USING (has_complaint_perm(auth.uid(), 'view'::text));
ALTER POLICY "Complaint config manages qa policies" ON public."complaint_qa_policies"
  USING (has_complaint_perm(auth.uid(), 'configure'::text))
  WITH CHECK (has_complaint_perm(auth.uid(), 'configure'::text));
ALTER POLICY "Complaint staff read qa policies" ON public."complaint_qa_policies"
  USING (has_complaint_perm(auth.uid(), 'view'::text));
ALTER POLICY "decision_authority_observations_read" ON public."decision_authority_observations"
  USING ((has_permission(auth.uid(), 'audit_logs'::text, 'view'::text) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "ero_read" ON public."entity_reporting_obligations"
  USING (can_read_entity_returns(auth.uid(), entity_id));
ALTER POLICY "ere_read" ON public."entity_resolution_events"
  USING (sec_has_permission(auth.uid(), 'entity_resolution'::text, 'view'::text));
ALTER POLICY "sec_roles_read" ON public."sec_roles"
  USING (has_permission(auth.uid(), 'role_management'::text, 'view'::text));
ALTER POLICY "sec_role_permissions_read" ON public."sec_role_permissions"
  USING (has_permission(auth.uid(), 'role_management'::text, 'view'::text));
ALTER POLICY "sec_user_roles_read" ON public."sec_user_roles"
  USING (((user_id = auth.uid()) OR has_permission(auth.uid(), 'role_management'::text, 'view'::text)));
ALTER POLICY "Read cmres" ON public."conduct_monitoring_results"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) OR has_permission(auth.uid(), 'market_conduct'::text, 'run_conduct_analytics'::text)));
ALTER POLICY "Write cmres" ON public."conduct_monitoring_results"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) OR has_permission(auth.uid(), 'market_conduct'::text, 'run_conduct_analytics'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) OR has_permission(auth.uid(), 'market_conduct'::text, 'run_conduct_analytics'::text)));
ALTER POLICY "Admins manage penalty tiers" ON public."late_fee_penalty_tiers"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "report_status_options admin write" ON public."report_status_options"
  USING ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'super_admin'::app_role)));
ALTER POLICY "rpt_cfg_read" ON public."report_sources"
  USING ((is_super_admin(auth.uid()) OR (has_permission(auth.uid(), 'report_management'::text, 'view'::text) AND (NOT has_external_role(auth.uid())))));
ALTER POLICY "rpt_cfg_write" ON public."report_sources"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'create'::text)));
ALTER POLICY "fp subject provenance readable by fp and licensing staff" ON public."post_license_fp_subject_links"
  USING ((is_fp_staff(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'view'::text)));
ALTER POLICY "Admins manage regulators" ON public."regulators"
  USING ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)))
  WITH CHECK ((has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)));
ALTER POLICY "public intake events readable by staff" ON public."public_intake_events"
  USING (sec_is_internal_user(auth.uid()));
ALTER POLICY "Complainant reads own correspondence" ON public."complaint_correspondence"
  USING (((direction <> 'internal_note'::text) AND (EXISTS ( SELECT 1
   FROM complaints c
  WHERE ((c.id = complaint_correspondence.complaint_id) AND (c.complainant_id = auth.uid()))))));
ALTER POLICY "Internal read complaint correspondence" ON public."complaint_correspondence"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'complaint_management'::text, 'view'::text)));
ALTER POLICY "cirr internal read" ON public."conduct_intelligence_report_recipients"
  USING (can_view_conduct_intelligence());
ALTER POLICY "cirr write" ON public."conduct_intelligence_report_recipients"
  USING (can_manage_conduct_intelligence())
  WITH CHECK (can_manage_conduct_intelligence());
ALTER POLICY "application_rfis_read" ON public."application_rfis"
  USING (can_read_application(auth.uid(), application_id));
ALTER POLICY "application_rfis_write" ON public."application_rfis"
  USING ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'edit'::text) OR has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text)))
  WITH CHECK ((is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'application_management'::text, 'edit'::text) OR has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text)));
ALTER POLICY "staff_responsibility_read" ON public."application_rfis"
  USING (((application_id IS NULL) OR application_within_responsibility(auth.uid(), application_id)));
ALTER POLICY "support attachments insertable by requester or staff" ON public."support_ticket_attachments"
  WITH CHECK (((uploaded_by = auth.uid()) AND (support_is_staff(auth.uid()) OR (EXISTS ( SELECT 1
   FROM support_tickets t
  WHERE ((t.id = support_ticket_attachments.ticket_id) AND (t.requester_id = auth.uid())))))));
ALTER POLICY "support attachments readable by requester or staff" ON public."support_ticket_attachments"
  USING ((support_is_staff(auth.uid()) OR (EXISTS ( SELECT 1
   FROM support_tickets t
  WHERE ((t.id = support_ticket_attachments.ticket_id) AND (t.requester_id = auth.uid()))))));
ALTER POLICY "prudential_ewi_alerts_insert" ON public."prudential_ewi_alerts"
  WITH CHECK ((can_act_on_prudential(auth.uid()) AND can_read_prudential_entity(auth.uid(), entity_id)));
ALTER POLICY "prudential_ewi_alerts_read" ON public."prudential_ewi_alerts"
  USING (can_read_prudential_entity(auth.uid(), entity_id));
ALTER POLICY "prudential_ewi_alerts_update" ON public."prudential_ewi_alerts"
  USING ((can_act_on_prudential(auth.uid()) AND can_read_prudential_entity(auth.uid(), entity_id)))
  WITH CHECK ((can_act_on_prudential(auth.uid()) AND can_read_prudential_entity(auth.uid(), entity_id)));
ALTER POLICY "sec_crit01_internal_read" ON public."permission_dependent_actions"
  USING ((is_super_admin(auth.uid()) OR is_internal_staff(auth.uid())));
ALTER POLICY "engine_rules_read" ON public."engine_rules"
  USING (can_view_rule_engine());
ALTER POLICY "engine_rules_write" ON public."engine_rules"
  USING (can_manage_rule_engine())
  WITH CHECK (can_manage_rule_engine());
ALTER POLICY "cir_read" ON public."complaint_import_rows"
  USING (has_complaint_perm(auth.uid(), 'view'::text));