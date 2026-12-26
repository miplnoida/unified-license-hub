-- Speed: checks that do not depend on the record ("is this person a super administrator", "do they
-- hold this permission") are settled once per request instead of once per record. Meaning unchanged:
--  * f(auth.uid(), constants) becomes ( SELECT f(auth.uid(), constants) );
--  * has_scoped_permission(..record..) is preceded by its record-independent answers: "all records", "no permission";
--  * can_read_licensee / can_read_license use the once-per-request lists of 0416, compared there for every account.
-- Generated from the live rules by tools/once_per_request.py; AML/CFT and shared supervisory tables are not touched (freeze).
-- compare_rules.py puts every rule back to its old wording and proves the text is the same.
-- Rules that call checks a signed-out visitor cannot run now say so: for signed-in people only.
ALTER POLICY "Admins can manage site_settings" ON public."site_settings"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Admins read all site_settings" ON public."site_settings"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Admins update site settings" ON public."site_settings"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "form field definitions readable" ON public."form_field_definitions"
  USING ((( SELECT has_permission(auth.uid(), 'form_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'regulatory_data_model'::text, 'view'::text) AS has_permission)));
ALTER POLICY "staff_portfolios_read" ON public."staff_portfolios"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'security_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'user_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "Super administrators read held notices" ON public."scheduled_notice_holds"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "outbox_admin_read" ON public."notification_outbox"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "conduct_priority_runs_read" ON public."conduct_priority_runs"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission) AND ((computed_by = ( SELECT auth.uid() AS uid)) OR (sector_id IS NULL) OR regulatory_scope_allows(( SELECT auth.uid() AS uid), 'market_conduct'::text, 'view'::text, regulator_id, sector_id, NULL::uuid, NULL::uuid, ( SELECT auth.uid() AS uid))))));
ALTER POLICY "document_holds_read_with_document" ON public."document_holds"
  USING (((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_doc_staff(auth.uid()) AS is_doc_staff)) AND dms_can_view_document(document_group_id)));
ALTER POLICY "form packages readable" ON public."form_packages"
  USING (( SELECT has_permission(auth.uid(), 'form_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "party relationships readable" ON public."party_relationships"
  USING (((( SELECT sec_is_internal_user(auth.uid()) AS sec_is_internal_user) AND ( SELECT has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) AS has_permission)) OR ((entity_id IS NOT NULL) AND wb_entity_member(entity_id))));
ALTER POLICY "staff_portfolio_scopes_read" ON public."staff_portfolio_scopes"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'security_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'user_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "Internal staff read twinpeaks disagreements" ON public."twinpeaks_disagreements"
  USING ((EXISTS ( SELECT 1
   FROM user_roles ur
  WHERE ((ur.user_id = ( SELECT auth.uid() AS uid)) AND (ur.role = ANY (ARRAY['super_admin'::app_role, 'admin'::app_role, 'licensing_officer'::app_role, 'supervisor'::app_role, 'analyst'::app_role, 'legal_compliance'::app_role]))))));
ALTER POLICY "Internal staff update twinpeaks disagreements" ON public."twinpeaks_disagreements"
  USING ((EXISTS ( SELECT 1
   FROM user_roles ur
  WHERE ((ur.user_id = ( SELECT auth.uid() AS uid)) AND (ur.role = ANY (ARRAY['super_admin'::app_role, 'admin'::app_role, 'licensing_officer'::app_role, 'supervisor'::app_role, 'analyst'::app_role, 'legal_compliance'::app_role]))))));
ALTER POLICY "Internal staff write twinpeaks disagreements" ON public."twinpeaks_disagreements"
  WITH CHECK ((EXISTS ( SELECT 1
   FROM user_roles ur
  WHERE ((ur.user_id = ( SELECT auth.uid() AS uid)) AND (ur.role = ANY (ARRAY['super_admin'::app_role, 'admin'::app_role, 'licensing_officer'::app_role, 'supervisor'::app_role, 'analyst'::app_role, 'legal_compliance'::app_role]))))));
ALTER POLICY "Admins manage entity relationships" ON public."entity_relationships"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."entity_relationships"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "cid_own_read" ON public."complaint_intake_details"
  USING ((EXISTS ( SELECT 1
   FROM complaints c
  WHERE ((c.id = complaint_intake_details.complaint_id) AND (c.complainant_id = ( SELECT auth.uid() AS uid))))));
ALTER POLICY "cid_staff_all" ON public."complaint_intake_details"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'edit'::text) AS has_complaint_perm)));
ALTER POLICY "Users view own dynamic roles" ON public."user_dynamic_roles"
  USING (((user_id = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "document_types_admin_write" ON public."document_types"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin))
  WITH CHECK (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "Admins manage countries" ON public."countries"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "cjrsf_read" ON public."complaint_jurisdiction_rule_set_factors"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
ALTER POLICY "pay_cfg_read" ON public."payment_oversight_config"
  USING (( SELECT can_read_payment_oversight(auth.uid()) AS can_read_payment_oversight));
ALTER POLICY "pay_cfg_write" ON public."payment_oversight_config"
  USING (( SELECT can_act_on_payment_oversight(auth.uid(), 'edit'::text) AS can_act_on_payment_oversight))
  WITH CHECK (( SELECT can_act_on_payment_oversight(auth.uid(), 'edit'::text) AS can_act_on_payment_oversight));
ALTER POLICY "Super admins manage role_permissions" ON public."role_permissions"
  USING (( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role))
  WITH CHECK (( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role));
ALTER POLICY "sec_crit01_internal_read" ON public."role_permissions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Read own schedules" ON public."report_schedules"
  USING (((created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)));
ALTER POLICY "Delete rows for own runs" ON public."report_run_rows"
  USING ((EXISTS ( SELECT 1
   FROM reports r
  WHERE ((r.id = report_run_rows.report_run_id) AND ((r.created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role))))));
ALTER POLICY "Insert rows for own runs" ON public."report_run_rows"
  WITH CHECK ((EXISTS ( SELECT 1
   FROM reports r
  WHERE ((r.id = report_run_rows.report_run_id) AND ((r.created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role))))));
ALTER POLICY "Read rows of accessible runs" ON public."report_run_rows"
  USING ((EXISTS ( SELECT 1
   FROM reports r
  WHERE ((r.id = report_run_rows.report_run_id) AND ((r.created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role))))));
ALTER POLICY "cjir_read" ON public."complaint_jurisdiction_info_requests"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
ALTER POLICY "engine_rule_action_results_read" ON public."engine_rule_action_results"
  USING (( SELECT can_view_rule_engine() AS can_view_rule_engine));
ALTER POLICY "engine_rule_alerts_read" ON public."engine_rule_alerts"
  USING (( SELECT can_view_rule_engine() AS can_view_rule_engine));
ALTER POLICY "engine_rule_alerts_update" ON public."engine_rule_alerts"
  USING (( SELECT can_view_rule_engine() AS can_view_rule_engine))
  WITH CHECK (( SELECT can_view_rule_engine() AS can_view_rule_engine));
ALTER POLICY "return_cutoff_config_write" ON public."return_cutoff_config"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "fp_determinations_read" ON public."fp_determinations"
  USING ((can_read_fp_individual(( SELECT auth.uid() AS uid), individual_id) OR can_read_fp_assessment(( SELECT auth.uid() AS uid), assessment_id)));
ALTER POLICY "fp_determinations_write" ON public."fp_determinations"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "Admins manage notification templates" ON public."notification_templates"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."notification_templates"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "return_config_forms_write" ON public."return_config_forms"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "sec_crit01_scoped_read" ON public."return_config_forms"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR sec_external_return_config_visible(return_configuration_id)));
ALTER POLICY "support audit readable by staff" ON public."support_ticket_audit"
  USING (( SELECT support_is_staff(auth.uid()) AS support_is_staff));
ALTER POLICY "return_configurations_write" ON public."return_configurations"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "application_form_versions_read" ON public."application_form_versions"
  USING (can_read_application(( SELECT auth.uid() AS uid), application_id));
ALTER POLICY "staff_responsibility_read" ON public."application_form_versions"
  USING (((application_id IS NULL) OR application_within_responsibility(( SELECT auth.uid() AS uid), application_id)));
ALTER POLICY "external_users_denied_security_event_logs" ON public."security_event_logs"
  USING ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)))
  WITH CHECK ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)));
ALTER POLICY "fp_committee_recusals_read" ON public."fp_committee_recusals"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ((( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'view_all_entities'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM fp_committee_members m
  WHERE ((m.committee_id = fp_committee_recusals.committee_id) AND (m.user_id = ( SELECT auth.uid() AS uid)))))) AND fp_staff_covers_assessment(( SELECT auth.uid() AS uid), assessment_id))));
ALTER POLICY "Admins manage notification event configs" ON public."notification_event_configs"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Admins read notification event configs" ON public."notification_event_configs"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Insert complaints" ON public."complaints"
  WITH CHECK ((( SELECT auth.uid() AS uid) = complainant_id));
ALTER POLICY "Internal can insert complaints" ON public."complaints" TO authenticated
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "Read complaints" ON public."complaints" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT auth.uid() AS uid) = complainant_id) OR ((internal_created_by IS NOT NULL) AND (internal_created_by = ( SELECT auth.uid() AS uid))) OR ((investigator_id IS NULL) AND ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) AND ( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'assign'::text) AS has_permission)) OR (( SELECT has_scoped_permission(auth.uid(), 'complaint_management'::text, 'view'::text, NULL::uuid, NULL::uuid, NULL::uuid, NULL::uuid) AS has_scoped_permission) OR (( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'view'::text) AS has_permission) AND has_scoped_permission(( SELECT auth.uid() AS uid), 'complaint_management'::text, 'view'::text, id, license_holder_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = complaints.license_holder_id)), complainant_id)))));
ALTER POLICY "Update complaints" ON public."complaints" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT auth.uid() AS uid) = investigator_id) OR (( SELECT has_scoped_permission(auth.uid(), 'complaint_management'::text, 'edit'::text, NULL::uuid, NULL::uuid, NULL::uuid, NULL::uuid) AS has_scoped_permission) OR (( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'edit'::text) AS has_permission) AND has_scoped_permission(( SELECT auth.uid() AS uid), 'complaint_management'::text, 'edit'::text, id, license_holder_id, ( SELECT l.sector_id
   FROM licensees l
  WHERE (l.id = complaints.license_holder_id)), complainant_id)))));
ALTER POLICY "complaints_select_portfolio_narrowing" ON public."complaints"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (complainant_id = ( SELECT auth.uid() AS uid)) OR ((internal_created_by IS NOT NULL) AND (internal_created_by = ( SELECT auth.uid() AS uid))) OR (NOT ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)) OR complaint_read_within_portfolio(( SELECT auth.uid() AS uid), regulator_id, licensee_id)));
ALTER POLICY "external_complaints_insert_capability_gate" ON public."complaints"
  WITH CHECK ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR (NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR external_can_access_complaint_values(( SELECT auth.uid() AS uid), complainant_id, license_holder_id, 'can_submit_complaints'::text)));
ALTER POLICY "external_complaints_select_capability_gate" ON public."complaints"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR (NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR (complainant_id = ( SELECT auth.uid() AS uid)) OR external_can_access_complaint(( SELECT auth.uid() AS uid), id, 'can_view_status'::text) OR external_can_access_complaint(( SELECT auth.uid() AS uid), id, 'can_submit_complaints'::text)));
ALTER POLICY "external_complaints_update_capability_gate" ON public."complaints"
  USING ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)))
  WITH CHECK ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)));
ALTER POLICY "Admins manage set items" ON public."sufficiency_rule_set_items"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."sufficiency_rule_set_items"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Admins manage form fields" ON public."form_fields"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "workflow_config_read" ON public."approval_workflows"
  USING (( SELECT can_read_approval_config(auth.uid()) AS can_read_approval_config));
ALTER POLICY "workflow_config_write" ON public."approval_workflows"
  USING (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config))
  WITH CHECK (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config));
ALTER POLICY "cte_read" ON public."complaint_triage_evaluations"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
ALTER POLICY "return_configs_write" ON public."return_configs"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "sec_crit01_scoped_read" ON public."return_configs"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR sec_external_return_config_visible(id)));
ALTER POLICY "Staff can read template versions" ON public."notification_template_versions"
  USING (( SELECT has_permission(auth.uid(), 'notification_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "corr_participants_read" ON public."correspondence_thread_participants" TO authenticated
  USING ((correspondence_thread_visible(thread_id, ( SELECT auth.uid() AS uid)) AND (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR (COALESCE(is_internal, false) = false))));
ALTER POLICY "corr_participants_update" ON public."correspondence_thread_participants"
  USING (correspondence_thread_visible(thread_id, ( SELECT auth.uid() AS uid)))
  WITH CHECK (correspondence_thread_visible(thread_id, ( SELECT auth.uid() AS uid)));
ALTER POLICY "corr_participants_write" ON public."correspondence_thread_participants"
  WITH CHECK (correspondence_thread_visible(thread_id, ( SELECT auth.uid() AS uid)));
ALTER POLICY "eo_insert" ON public."enforcement_obligations"
  WITH CHECK (( SELECT can_act_on_enforcement(auth.uid(), 'edit'::text) AS can_act_on_enforcement));
ALTER POLICY "eo_read" ON public."enforcement_obligations"
  USING ((EXISTS ( SELECT 1
   FROM enforcement_actions ea
  WHERE ((ea.id = enforcement_obligations.case_id) AND can_read_enforcement(( SELECT auth.uid() AS uid), ea.entity_id)))));
ALTER POLICY "eo_update" ON public."enforcement_obligations"
  USING (( SELECT can_act_on_enforcement(auth.uid(), 'edit'::text) AS can_act_on_enforcement));
ALTER POLICY "external users denied supervisory plans" ON public."legacy_supervisory_plans"
  USING ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)))
  WITH CHECK ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)));
ALTER POLICY "supervisory plans admin manage" ON public."legacy_supervisory_plans"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)));
ALTER POLICY "supervisory plans entity read" ON public."legacy_supervisory_plans"
  USING ((EXISTS ( SELECT 1
   FROM entity_user_access eua
  WHERE ((eua.entity_id = legacy_supervisory_plans.entity_id) AND (eua.user_id = ( SELECT auth.uid() AS uid)) AND entity_link_current(eua.is_active, eua.start_date, eua.end_date)))));
ALTER POLICY "change sets readable" ON public."entity_change_sets"
  USING (((( SELECT sec_is_internal_user(auth.uid()) AS sec_is_internal_user) AND ( SELECT has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) AS has_permission)) OR wb_entity_member(entity_id)));
ALTER POLICY "doc_action_logs_insert_self" ON public."document_action_logs"
  WITH CHECK (((actor_id = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM document_groups g
  WHERE ((g.id = document_action_logs.group_id) AND ((g.owner_id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_doc_staff(auth.uid()) AS is_doc_staff)))))));
ALTER POLICY "doc_action_logs_select_via_group" ON public."document_action_logs"
  USING ((EXISTS ( SELECT 1
   FROM document_groups g
  WHERE ((g.id = document_action_logs.group_id) AND ((g.owner_id = ( SELECT auth.uid() AS uid)) OR ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_doc_staff(auth.uid()) AS is_doc_staff)) AND dms_can_view_document(g.id)))))));
ALTER POLICY "cip_staff_read" ON public."complaint_investigation_plans"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)));
ALTER POLICY "em_read" ON public."entity_merges"
  USING (( SELECT sec_has_permission(auth.uid(), 'entity_resolution'::text, 'view'::text) AS sec_has_permission));
ALTER POLICY "conduct_evidence_pack_versions_read" ON public."conduct_evidence_pack_versions"
  USING ((EXISTS ( SELECT 1
   FROM conduct_evidence_packs p
  WHERE ((p.id = conduct_evidence_pack_versions.pack_id) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission) AND regulatory_scope_allows(( SELECT auth.uid() AS uid), 'market_conduct'::text, 'view'::text, p.regulator_id, p.sector_id, NULL::uuid, NULL::uuid, ( SELECT auth.uid() AS uid))))))));
ALTER POLICY "effect ledger readable by staff and the filing entity" ON public."post_license_effects"
  USING ((( SELECT has_permission(auth.uid(), 'license_management'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = post_license_effects.application_id) AND ((a.applicant_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
           FROM entity_user_memberships m
          WHERE ((m.entity_id = a.entity_id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND entity_membership_current(m.status, m.effective_from, m.effective_to))))))))));
ALTER POLICY "ror_read" ON public."reporting_obligation_rules"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "crepe_read" ON public."complaint_representation_events"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)));
ALTER POLICY "Prudential readers can view breach acknowledgements" ON public."return_threshold_breach_acknowledgements"
  USING ((( SELECT (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) AS has_permission))) OR (( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission) AND ((entity_id IS NULL) OR (entity_id IN ( SELECT prudential_scope_entity_ids() AS prudential_scope_entity_ids))))));
ALTER POLICY "fp_committee_votes_insert" ON public."fp_committee_votes"
  WITH CHECK ((EXISTS ( SELECT 1
   FROM fp_committee_members m
  WHERE ((m.id = fp_committee_votes.member_id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND m.is_active AND (m.committee_id = fp_committee_votes.committee_id)))));
ALTER POLICY "fp_committee_votes_read" ON public."fp_committee_votes"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ((( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'view_all_entities'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM fp_committee_members m
  WHERE ((m.committee_id = fp_committee_votes.committee_id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND m.is_active)))) AND fp_staff_covers_assessment(( SELECT auth.uid() AS uid), assessment_id))));
ALTER POLICY "fp_committee_votes_update" ON public."fp_committee_votes"
  USING ((EXISTS ( SELECT 1
   FROM fp_committee_members m
  WHERE ((m.id = fp_committee_votes.member_id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND m.is_active))))
  WITH CHECK ((EXISTS ( SELECT 1
   FROM fp_committee_members m
  WHERE ((m.id = fp_committee_votes.member_id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND m.is_active))));
ALTER POLICY "applications_delete" ON public."applications"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'delete'::text) AS has_permission)));
ALTER POLICY "applications_insert" ON public."applications"
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'create'::text) AS has_permission) OR ((applicant_id = ( SELECT auth.uid() AS uid)) AND ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR ( SELECT has_role(auth.uid(), 'applicant'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'pre_licensee'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensee_primary'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensee_secondary'::app_role) AS has_role)))));
ALTER POLICY "applications_update" ON public."applications"
  USING (can_mutate_application(( SELECT auth.uid() AS uid), id))
  WITH CHECK (can_mutate_application(( SELECT auth.uid() AS uid), id));
ALTER POLICY "prudential_assessments_delete" ON public."prudential_assessments"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'delete'::text) AS has_permission)));
ALTER POLICY "prudential_assessments_insert" ON public."prudential_assessments"
  WITH CHECK (((created_by = ( SELECT auth.uid() AS uid)) AND ( SELECT can_act_on_prudential(auth.uid()) AS can_act_on_prudential) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) AS has_permission) OR user_has_entity_assignment(( SELECT auth.uid() AS uid), entity_id, ( SELECT regulatory_function_for_module('prudential_supervision'::text) AS regulatory_function_for_module)))));
ALTER POLICY "prudential_assessments_read" ON public."prudential_assessments"
  USING (can_read_prudential_entity(( SELECT auth.uid() AS uid), entity_id));
ALTER POLICY "prudential_assessments_update" ON public."prudential_assessments"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'workflow_action'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "lesr_read" ON public."license_expiry_sweep_runs"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'license_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "fp_assessments_delete" ON public."fp_assessments"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'delete'::text) AS has_permission)));
ALTER POLICY "fp_assessments_insert" ON public."fp_assessments"
  WITH CHECK (((created_by = ( SELECT auth.uid() AS uid)) AND ( SELECT can_act_on_fp(auth.uid()) AS can_act_on_fp) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'view_all_entities'::text) AS has_permission) OR user_has_entity_assignment(( SELECT auth.uid() AS uid), licensee_id, ( SELECT regulatory_function_for_module('fit_and_proper'::text) AS regulatory_function_for_module)))));
ALTER POLICY "fp_assessments_read" ON public."fp_assessments"
  USING ((can_read_fp_assessment(( SELECT auth.uid() AS uid), id) OR can_read_fp_individual(( SELECT auth.uid() AS uid), individual_id)));
ALTER POLICY "fp_assessments_update" ON public."fp_assessments"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "integration_connections_read" ON public."integration_connections"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'settings'::text, 'view'::text) AS has_permission)));
ALTER POLICY "integration_connections_write" ON public."integration_connections"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'settings'::text, 'edit'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'settings'::text, 'edit'::text) AS has_permission)));
ALTER POLICY "exam_dr_read" ON public."examination_data_requests"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_data_requests.examination_id) AND (can_read_examination(( SELECT auth.uid() AS uid), e.entity_id) OR ((examination_data_requests.status <> 'draft'::text) AND can_current_user_access_licensee(e.entity_id)))))));
ALTER POLICY "exam_dr_write" ON public."examination_data_requests"
  USING ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)))
  WITH CHECK ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)));
ALTER POLICY "examination_data_requests_scope_delete" ON public."examination_data_requests"
  USING (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_data_requests_scope_insert" ON public."examination_data_requests"
  WITH CHECK (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_data_requests_scope_read" ON public."examination_data_requests"
  USING (examination_child_read_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_data_requests_scope_update" ON public."examination_data_requests"
  USING (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "llm_read" ON public."license_lifecycle_matters"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'license_management'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM licenses l
  WHERE ((l.id = license_lifecycle_matters.license_id) AND (l.holder_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "case_regulator_boundary" ON public."examinations"
  USING ((( SELECT case_scope_open(auth.uid()) AS case_scope_open) OR (upper(COALESCE(domain_code, 'PRUDENTIAL'::text)) = ANY (ARRAY['AML_CFT'::text, 'AML'::text])) OR (entity_id IS NULL) OR ((upper(COALESCE(domain_code, 'PRUDENTIAL'::text)) = ANY (ARRAY['CONDUCT'::text, 'MARKET_CONDUCT'::text])) AND (entity_id = ANY (( SELECT module_entity_ids(( SELECT auth.uid() AS uid), (( SELECT supervision_modules('CONDUCT'::text) AS supervision_modules))::text[]) AS module_entity_ids)::uuid[]))) OR ((upper(COALESCE(domain_code, 'PRUDENTIAL'::text)) <> ALL (ARRAY['CONDUCT'::text, 'MARKET_CONDUCT'::text])) AND (entity_id = ANY (( SELECT module_entity_ids(( SELECT auth.uid() AS uid), (( SELECT supervision_modules('PRUDENTIAL'::text) AS supervision_modules))::text[]) AS module_entity_ids)::uuid[])))));
ALTER POLICY "examinations_delete" ON public."examinations"
  USING (( SELECT can_act_on_examination(auth.uid(), 'delete'::text) AS can_act_on_examination));
ALTER POLICY "examinations_insert" ON public."examinations"
  WITH CHECK (( SELECT can_act_on_examination(auth.uid(), 'create'::text) AS can_act_on_examination));
ALTER POLICY "examinations_read" ON public."examinations" TO authenticated
  USING ((can_read_examination_in_domain(( SELECT auth.uid() AS uid), entity_id, domain_code) OR (( SELECT has_external_role(auth.uid()) AS has_external_role) AND can_current_user_access_licensee(entity_id) AND examination_has_issued_report(id))));
ALTER POLICY "examinations_update" ON public."examinations"
  USING ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)))
  WITH CHECK ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)));
ALTER POLICY "examination_scoping_read" ON public."examination_scoping"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_scoping.examination_id) AND can_read_examination(( SELECT auth.uid() AS uid), e.entity_id)))));
ALTER POLICY "examination_scoping_scope_delete" ON public."examination_scoping"
  USING (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_scoping_scope_insert" ON public."examination_scoping"
  WITH CHECK (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_scoping_scope_read" ON public."examination_scoping"
  USING (examination_child_read_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_scoping_scope_update" ON public."examination_scoping"
  USING (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_scoping_write" ON public."examination_scoping"
  USING ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)))
  WITH CHECK ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)));
ALTER POLICY "internal staff read sla stage events" ON public."sla_stage_events"
  USING (( SELECT has_any_internal_role(auth.uid()) AS has_any_internal_role));
ALTER POLICY "Admins manage rationale templates" ON public."decision_rationale_templates"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."decision_rationale_templates"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "fp_committees_scoped_read" ON public."fp_committees"
  USING (fp_committee_readable(( SELECT auth.uid() AS uid), id));
ALTER POLICY "fp_committees_write" ON public."fp_committees"
  USING (( SELECT can_manage_fp_config(auth.uid()) AS can_manage_fp_config))
  WITH CHECK (( SELECT can_manage_fp_config(auth.uid()) AS can_manage_fp_config));
ALTER POLICY "sec_crit01_internal_read" ON public."identity_data_remediation_register"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Admins manage permission_module_routes" ON public."permission_module_routes"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."permission_module_routes"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Super admins manage permissions" ON public."permissions"
  USING (( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role))
  WITH CHECK (( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role));
ALTER POLICY "sec_crit01_internal_read" ON public."permissions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "examination_scope_dimension_read" ON public."examination_scope_dimension"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_any_permission(auth.uid(), ARRAY['supervisory_spine.view'::text, 'prudential_supervision.view'::text, 'aml_supervision.view'::text, 'market_conduct.view'::text, 'inspection_management.view'::text]) AS has_any_permission)));
ALTER POLICY "examination_scope_area_read" ON public."examination_scope_area"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_any_permission(auth.uid(), ARRAY['supervisory_spine.view'::text, 'prudential_supervision.view'::text, 'aml_supervision.view'::text, 'market_conduct.view'::text, 'inspection_management.view'::text]) AS has_any_permission)));
ALTER POLICY "Finance staff may read gateway confirmations" ON public."payment_gateway_events"
  USING ((( SELECT is_internal_staff_user(auth.uid()) AS is_internal_staff_user) AND ( SELECT has_permission(auth.uid(), 'fee_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "review_step_perms_write" ON public."review_step_permissions"
  USING (( SELECT is_collab_admin(auth.uid()) AS is_collab_admin))
  WITH CHECK (( SELECT is_collab_admin(auth.uid()) AS is_collab_admin));
ALTER POLICY "sec_crit01_internal_read" ON public."review_step_permissions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_anon_execute_allowlist"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_legacy_permission_map"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_permissions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "file_scan_settings_staff_read" ON public."file_scan_settings"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_routes"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Admins or super_admins manage team leads" ON public."sla_process_team_leads"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."sla_process_team_leads"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "rffr_read" ON public."return_filing_form_requirements"
  USING ((EXISTS ( SELECT 1
   FROM (return_filing_versions v
     JOIN return_filings f ON ((f.id = v.return_filing_id)))
  WHERE ((v.id = return_filing_form_requirements.return_filing_version_id) AND can_read_entity_returns(( SELECT auth.uid() AS uid), f.entity_id)))));
ALTER POLICY "eua_admin_write" ON public."entity_user_access" TO authenticated
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "eua_select" ON public."entity_user_access" TO authenticated
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR (user_id = ( SELECT auth.uid() AS uid)) OR (entity_id IN ( SELECT profiles.licensee_id
   FROM profiles
  WHERE ((profiles.id = ( SELECT auth.uid() AS uid)) AND (profiles.licensee_id IS NOT NULL))))));
ALTER POLICY "intake_rules_admin_write" ON public."complaint_intake_rules"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "pso_delete" ON public."payment_system_operators"
  USING (( SELECT can_act_on_payment_oversight(auth.uid(), 'delete'::text) AS can_act_on_payment_oversight));
ALTER POLICY "pso_insert" ON public."payment_system_operators"
  WITH CHECK (( SELECT can_act_on_payment_oversight(auth.uid(), 'create'::text) AS can_act_on_payment_oversight));
ALTER POLICY "pso_read" ON public."payment_system_operators"
  USING (( SELECT can_read_payment_oversight(auth.uid()) AS can_read_payment_oversight));
ALTER POLICY "pso_update" ON public."payment_system_operators"
  USING (( SELECT can_act_on_payment_oversight(auth.uid(), 'edit'::text) AS can_act_on_payment_oversight))
  WITH CHECK (( SELECT can_act_on_payment_oversight(auth.uid(), 'edit'::text) AS can_act_on_payment_oversight));
ALTER POLICY "return_calculated_ratios_delete" ON public."return_calculated_ratios"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "return_calculated_ratios_read" ON public."return_calculated_ratios"
  USING (can_read_return_filed(( SELECT auth.uid() AS uid), return_id));
ALTER POLICY "return_calculated_ratios_update" ON public."return_calculated_ratios"
  USING (( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission))
  WITH CHECK (( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission));
ALTER POLICY "return_calculated_ratios_write" ON public."return_calculated_ratios"
  WITH CHECK (( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission));
ALTER POLICY "licenses_delete" ON public."licenses"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'license_management'::text, 'delete'::text) AS has_permission)));
ALTER POLICY "licenses_insert" ON public."licenses"
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'license_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "licenses_update" ON public."licenses"
  USING (can_mutate_license(( SELECT auth.uid() AS uid), id))
  WITH CHECK (can_mutate_license(( SELECT auth.uid() AS uid), id));
ALTER POLICY "service_provider_members_read" ON public."service_provider_members"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR (user_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
   FROM service_provider_members me
  WHERE ((me.provider_id = service_provider_members.provider_id) AND (me.user_id = ( SELECT auth.uid() AS uid)) AND (me.status = 'active'::text) AND (me.member_role = 'provider_admin'::text))))));
ALTER POLICY "Admins manage states" ON public."states"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "report_option_sets admin write" ON public."report_option_sets"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "ojs_owner_read" ON public."onboarding_journey_state"
  USING (((user_id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "orp_internal_read" ON public."onboarding_retention_policies"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)));
ALTER POLICY "Legal reviewers insert legal notes" ON public."application_legal_notes"
  WITH CHECK ((( SELECT has_legal_access(auth.uid()) AS has_legal_access) AND (actor_id = ( SELECT auth.uid() AS uid))));
ALTER POLICY "Legal reviewers read legal notes" ON public."application_legal_notes"
  USING ((( SELECT has_legal_access(auth.uid()) AS has_legal_access) OR (actor_id = ( SELECT auth.uid() AS uid))));
ALTER POLICY "staff_responsibility_read" ON public."application_legal_notes"
  USING (((application_id IS NULL) OR application_within_responsibility(( SELECT auth.uid() AS uid), application_id)));
ALTER POLICY "provider_engagements_read" ON public."provider_engagements"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR (EXISTS ( SELECT 1
   FROM service_provider_members m
  WHERE ((m.provider_id = provider_engagements.provider_id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND (m.status = 'active'::text))))));
ALTER POLICY "Staff manage audit export jobs" ON public."audit_export_jobs"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)));
ALTER POLICY "Users log their own exports" ON public."audit_export_jobs"
  WITH CHECK ((requested_by = ( SELECT auth.uid() AS uid)));
ALTER POLICY "Users see their own exports" ON public."audit_export_jobs"
  USING (((requested_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)));
ALTER POLICY "Admins manage permission_modules" ON public."permission_modules"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."permission_modules"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "fp person links readable" ON public."fp_individual_party_links"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ((( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) AS has_permission)) AND fp_staff_covers_individual(( SELECT auth.uid() AS uid), fp_individual_id))));
ALTER POLICY "fx conversions readable by finance" ON public."fx_conversions"
  USING (( SELECT fee_can_administer(auth.uid()) AS fee_can_administer));
ALTER POLICY "cjrs_read" ON public."complaint_jurisdiction_rule_sets"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
ALTER POLICY "fp_staff_insert_invitations" ON public."declaration_invitations"
  WITH CHECK (fp_invitation_access(( SELECT auth.uid() AS uid), individual_id, assessment_id, 'edit'::text));
ALTER POLICY "fp_staff_read_invitations" ON public."declaration_invitations"
  USING (fp_invitation_access(( SELECT auth.uid() AS uid), individual_id, assessment_id, 'view'::text));
ALTER POLICY "fp_staff_update_invitations" ON public."declaration_invitations"
  USING (fp_invitation_access(( SELECT auth.uid() AS uid), individual_id, assessment_id, 'edit'::text))
  WITH CHECK (fp_invitation_access(( SELECT auth.uid() AS uid), individual_id, assessment_id, 'edit'::text));
ALTER POLICY "exam_wp_read" ON public."examination_workpapers"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_workpapers.examination_id) AND can_read_examination(( SELECT auth.uid() AS uid), e.entity_id)))));
ALTER POLICY "exam_wp_write" ON public."examination_workpapers"
  USING ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)))
  WITH CHECK ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)));
ALTER POLICY "examination_workpapers_scope_delete" ON public."examination_workpapers"
  USING (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_workpapers_scope_insert" ON public."examination_workpapers"
  WITH CHECK (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_workpapers_scope_read" ON public."examination_workpapers"
  USING (examination_child_read_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_workpapers_scope_update" ON public."examination_workpapers"
  USING (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "Internal staff read document extractions" ON public."document_extractions"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role)));
ALTER POLICY "Users can insert their own extraction requests" ON public."document_extractions"
  WITH CHECK (((requested_by = ( SELECT auth.uid() AS uid)) OR (requested_by IS NULL)));
ALTER POLICY "Users can update their own extraction requests" ON public."document_extractions"
  USING ((requested_by = ( SELECT auth.uid() AS uid)));
ALTER POLICY "Users read own document extractions" ON public."document_extractions"
  USING ((requested_by = ( SELECT auth.uid() AS uid)));
ALTER POLICY "sec_crit01_internal_read" ON public."authorization_class_activities"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "ins_delete" ON public."inspections"
  USING (( SELECT can_act_on_inspection(auth.uid(), 'delete'::text) AS can_act_on_inspection));
ALTER POLICY "ins_insert" ON public."inspections"
  WITH CHECK (( SELECT can_act_on_inspection(auth.uid(), 'create'::text) AS can_act_on_inspection));
ALTER POLICY "ins_select" ON public."inspections"
  USING (can_read_inspection(( SELECT auth.uid() AS uid), entity_id));
ALTER POLICY "ins_update" ON public."inspections"
  USING ((( SELECT can_act_on_inspection(auth.uid(), 'edit'::text) AS can_act_on_inspection) OR ( SELECT can_act_on_inspection(auth.uid(), 'workflow_action'::text) AS can_act_on_inspection)))
  WITH CHECK ((( SELECT can_act_on_inspection(auth.uid(), 'edit'::text) AS can_act_on_inspection) OR ( SELECT can_act_on_inspection(auth.uid(), 'workflow_action'::text) AS can_act_on_inspection)));
ALTER POLICY "Admins manage permission_actions" ON public."permission_actions"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."permission_actions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "return_threshold_breaches_delete" ON public."return_threshold_breaches"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "return_threshold_breaches_insert" ON public."return_threshold_breaches"
  WITH CHECK (( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission));
ALTER POLICY "return_threshold_breaches_read" ON public."return_threshold_breaches"
  USING (can_read_return_filed(( SELECT auth.uid() AS uid), return_id));
ALTER POLICY "return_threshold_breaches_read_canonical" ON public."return_threshold_breaches"
  USING ((( SELECT (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) AS has_permission))) OR (( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission) AND ((entity_id IS NULL) OR (entity_id IN ( SELECT prudential_scope_entity_ids() AS prudential_scope_entity_ids))))));
ALTER POLICY "return_threshold_breaches_update" ON public."return_threshold_breaches"
  USING ((( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) AS has_permission)))
  WITH CHECK ((( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "entity facts readable" ON public."entity_facts"
  USING (((( SELECT sec_is_internal_user(auth.uid()) AS sec_is_internal_user) AND (( SELECT has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'view'::text) AS has_permission))) OR wb_entity_member(entity_id)));
ALTER POLICY "conduct_evidence_pack_exports_read" ON public."conduct_evidence_pack_exports"
  USING ((EXISTS ( SELECT 1
   FROM conduct_evidence_packs p
  WHERE ((p.id = conduct_evidence_pack_exports.pack_id) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission) AND regulatory_scope_allows(( SELECT auth.uid() AS uid), 'market_conduct'::text, 'view'::text, p.regulator_id, p.sector_id, NULL::uuid, NULL::uuid, ( SELECT auth.uid() AS uid))))))));
ALTER POLICY "Internal read complaint tasks" ON public."complaint_investigation_tasks"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "Users read own OTP records" ON public."otp_verifications"
  USING ((user_email = (( SELECT users.email
   FROM auth.users
  WHERE (users.id = ( SELECT auth.uid() AS uid))))::text));
ALTER POLICY "Admins or super_admins manage" ON public."business_calendar_profiles"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "cja_staff_all" ON public."complaint_jurisdiction_assessments"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'edit'::text) AS has_complaint_perm)));
ALTER POLICY "cjf_read" ON public."complaint_jurisdiction_factors"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
ALTER POLICY "internal market conduct staff read adopted narratives" ON public."conduct_reporting_adopted_narratives"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "enf_appeal_read" ON public."enforcement_appeals"
  USING ((EXISTS ( SELECT 1
   FROM enforcement_actions ea
  WHERE ((ea.id = enforcement_appeals.case_id) AND can_read_enforcement(( SELECT auth.uid() AS uid), ea.entity_id)))));
ALTER POLICY "internal staff read sla stage instances" ON public."sla_stage_instances"
  USING (( SELECT has_any_internal_role(auth.uid()) AS has_any_internal_role));
ALTER POLICY "Manage form templates" ON public."form_templates"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT has_scoped_permission(auth.uid(), 'form_management'::text, 'edit'::text, NULL::uuid, NULL::uuid, NULL::uuid) AS has_scoped_permission) OR (( SELECT has_permission(auth.uid(), 'form_management'::text, 'edit'::text) AS has_permission) AND has_scoped_permission(( SELECT auth.uid() AS uid), 'form_management'::text, 'edit'::text, NULL::uuid, sector_id, created_by)))))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR has_scoped_permission(( SELECT auth.uid() AS uid), 'form_management'::text, 'edit'::text, NULL::uuid, sector_id, created_by)));
ALTER POLICY "Read form templates" ON public."form_templates"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT has_scoped_permission(auth.uid(), 'form_management'::text, 'view'::text, NULL::uuid, NULL::uuid, NULL::uuid) AS has_scoped_permission) OR (( SELECT has_permission(auth.uid(), 'form_management'::text, 'view'::text) AS has_permission) AND has_scoped_permission(( SELECT auth.uid() AS uid), 'form_management'::text, 'view'::text, NULL::uuid, sector_id, created_by)))));
ALTER POLICY "sec_seed_reports_read" ON public."sec_seed_reports"
  USING (( SELECT sec_has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS sec_has_permission));
ALTER POLICY "complaint_referrals_read" ON public."complaint_referrals"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
ALTER POLICY "enf_pay_read" ON public."enforcement_penalty_payments"
  USING ((EXISTS ( SELECT 1
   FROM enforcement_actions ea
  WHERE ((ea.id = enforcement_penalty_payments.case_id) AND can_read_enforcement(( SELECT auth.uid() AS uid), ea.entity_id)))));
ALTER POLICY "enf_rep_read" ON public."enforcement_representations"
  USING ((EXISTS ( SELECT 1
   FROM enforcement_actions ea
  WHERE ((ea.id = enforcement_representations.case_id) AND can_read_enforcement(( SELECT auth.uid() AS uid), ea.entity_id)))));
ALTER POLICY "return_upload_attempts_delete" ON public."return_upload_attempts"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "return_upload_attempts_insert" ON public."return_upload_attempts"
  WITH CHECK (((uploaded_by = ( SELECT auth.uid() AS uid)) AND ((return_id IS NULL) OR can_mutate_return_filed(( SELECT auth.uid() AS uid), return_id) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission))));
ALTER POLICY "return_upload_attempts_read" ON public."return_upload_attempts"
  USING (((uploaded_by = ( SELECT auth.uid() AS uid)) OR ((return_id IS NOT NULL) AND can_read_return_filed(( SELECT auth.uid() AS uid), return_id)) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'view_all_entities'::text) AS has_permission) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)));
ALTER POLICY "return_upload_attempts_update" ON public."return_upload_attempts"
  USING (((uploaded_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)))
  WITH CHECK (((uploaded_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)));
ALTER POLICY "return_upload_imports_delete" ON public."return_upload_imports"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "return_upload_imports_insert" ON public."return_upload_imports"
  WITH CHECK (((EXISTS ( SELECT 1
   FROM return_upload_attempts a
  WHERE ((a.id = return_upload_imports.upload_id) AND (a.uploaded_by = ( SELECT auth.uid() AS uid))))) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission)));
ALTER POLICY "return_upload_imports_read" ON public."return_upload_imports"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'view_all_entities'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM return_upload_attempts a
  WHERE ((a.id = return_upload_imports.upload_id) AND ((a.uploaded_by = ( SELECT auth.uid() AS uid)) OR ((a.return_id IS NOT NULL) AND can_read_return_filed(( SELECT auth.uid() AS uid), a.return_id))))))));
ALTER POLICY "rjt_internal_read" ON public."registration_journey_types"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)));
ALTER POLICY "return_filing_evidence_read" ON public."return_filing_evidence"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR returns_can_view_filing_scope(entity_id)));
ALTER POLICY "Complainant insert own complaint evidence" ON public."complaint_evidence"
  WITH CHECK (((uploaded_by = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM complaints c
  WHERE ((c.id = complaint_evidence.complaint_id) AND (c.complainant_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "Complainant read own complaint evidence" ON public."complaint_evidence"
  USING ((EXISTS ( SELECT 1
   FROM complaints c
  WHERE ((c.id = complaint_evidence.complaint_id) AND (c.complainant_id = ( SELECT auth.uid() AS uid))))));
ALTER POLICY "Internal read complaint evidence" ON public."complaint_evidence"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'complaint_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "addresses_read" ON public."addresses"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) AS has_permission)));
ALTER POLICY "address_usages_read" ON public."address_usages"
  USING (address_usage_visible(( SELECT auth.uid() AS uid), subject_kind, subject_id));
ALTER POLICY "Staff view api key usage" ON public."api_key_usage"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)));
ALTER POLICY "pfmi_appl_read" ON public."pfmi_principle_applicability"
  USING (( SELECT can_read_payment_oversight(auth.uid()) AS can_read_payment_oversight));
ALTER POLICY "pfmi_appl_write" ON public."pfmi_principle_applicability"
  USING (( SELECT can_act_on_payment_oversight(auth.uid(), 'edit'::text) AS can_act_on_payment_oversight))
  WITH CHECK (( SELECT can_act_on_payment_oversight(auth.uid(), 'edit'::text) AS can_act_on_payment_oversight));
ALTER POLICY "Admins manage fee types" ON public."fee_types"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Admins manage field dependencies" ON public."form_field_dependencies"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "rfvr_manage_staff" ON public."return_form_validation_rules"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_scoped_read" ON public."return_form_validation_rules"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR sec_external_return_form_visible(form_template_id)));
ALTER POLICY "Internal read complaint rfis" ON public."complaint_rfis"
  USING (((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)) AND ((approval_state = 'dispatched'::text) OR (raised_by = ( SELECT auth.uid() AS uid)) OR (approver_id = ( SELECT auth.uid() AS uid)) OR ( SELECT can_approve_complaint_rfi(auth.uid()) AS can_approve_complaint_rfi))));
ALTER POLICY "engine_rule_executions_read" ON public."engine_rule_executions"
  USING (( SELECT can_view_rule_engine() AS can_view_rule_engine));
ALTER POLICY "rule lifecycle events readable by rule engine viewers" ON public."engine_rule_lifecycle_events"
  USING (( SELECT can_view_rule_engine(auth.uid()) AS can_view_rule_engine));
ALTER POLICY "return_validation_run_log_delete" ON public."return_validation_run_log"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "return_validation_run_log_read" ON public."return_validation_run_log"
  USING (can_read_return_filed(( SELECT auth.uid() AS uid), return_id));
ALTER POLICY "return_validation_run_log_write" ON public."return_validation_run_log"
  WITH CHECK (( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission));
ALTER POLICY "rlm_read" ON public."returns_legacy_mappings"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "engine_rule_suppressions_read" ON public."engine_rule_suppressions"
  USING (( SELECT can_view_rule_engine() AS can_view_rule_engine));
ALTER POLICY "review_comments_delete" ON public."review_comments"
  USING (((( SELECT auth.uid() AS uid) = author_user_id) OR ( SELECT is_collab_admin(auth.uid()) AS is_collab_admin)));
ALTER POLICY "review_comments_insert" ON public."review_comments"
  WITH CHECK (((( SELECT auth.uid() AS uid) = author_user_id) AND can_access_review_entity(( SELECT auth.uid() AS uid), entity_type, entity_id)));
ALTER POLICY "review_comments_select" ON public."review_comments"
  USING (can_access_review_entity(( SELECT auth.uid() AS uid), entity_type, entity_id));
ALTER POLICY "review_comments_update" ON public."review_comments"
  USING (((( SELECT auth.uid() AS uid) = author_user_id) OR ( SELECT is_collab_admin(auth.uid()) AS is_collab_admin)))
  WITH CHECK (((( SELECT auth.uid() AS uid) = author_user_id) OR ( SELECT is_collab_admin(auth.uid()) AS is_collab_admin)));
ALTER POLICY "neq_governed_read" ON public."notification_event_queue"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'notification_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'compliance_management'::text, 'view_audit_logs'::text) AS has_permission))));
ALTER POLICY "prudential_assessment_components_read" ON public."prudential_assessment_components"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) AS has_permission) OR ( SELECT can_act_on_prudential(auth.uid()) AS can_act_on_prudential) OR ( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config)));
ALTER POLICY "Staff can monitor licensing provisioning" ON public."licensing_provisioning_outbox"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "staff_responsibility_read" ON public."licensing_provisioning_outbox"
  USING (((application_id IS NULL) OR application_within_responsibility(( SELECT auth.uid() AS uid), application_id)));
ALTER POLICY "person identity via appointment context" ON public."persons"
  USING ((( SELECT has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM entity_appointments a
  WHERE ((a.person_party_id = persons.party_id) AND wb_entity_member(a.entity_id))))));
ALTER POLICY "persons_read" ON public."persons"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'view_all_entities'::text) AS has_permission)));
ALTER POLICY "review_suggestions_delete" ON public."review_suggestions"
  USING (((( SELECT auth.uid() AS uid) = author_user_id) OR ( SELECT is_collab_admin(auth.uid()) AS is_collab_admin)));
ALTER POLICY "review_suggestions_insert" ON public."review_suggestions"
  WITH CHECK (((( SELECT auth.uid() AS uid) = author_user_id) AND can_access_review_entity(( SELECT auth.uid() AS uid), entity_type, entity_id)));
ALTER POLICY "review_suggestions_select" ON public."review_suggestions"
  USING (can_access_review_entity(( SELECT auth.uid() AS uid), entity_type, entity_id));
ALTER POLICY "review_suggestions_update" ON public."review_suggestions"
  USING (((( SELECT auth.uid() AS uid) = author_user_id) OR ( SELECT is_collab_admin(auth.uid()) AS is_collab_admin)))
  WITH CHECK (((( SELECT auth.uid() AS uid) = author_user_id) OR ( SELECT is_collab_admin(auth.uid()) AS is_collab_admin)));
ALTER POLICY "Admins manage risk ratings" ON public."risk_ratings"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)));
ALTER POLICY "external_users_denied_risk_ratings" ON public."risk_ratings"
  USING ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)))
  WITH CHECK ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."risk_ratings"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "role_migration_log_super_admin_read" ON public."role_migration_log"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "role_migration_log_super_admin_write" ON public."role_migration_log"
  WITH CHECK (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "Admins and supervisors can read rule overrides" ON public."rule_overrides"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)));
ALTER POLICY "Users can insert their own rule overrides" ON public."rule_overrides"
  WITH CHECK ((user_id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "external_users_denied_rule_overrides" ON public."rule_overrides"
  USING ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)))
  WITH CHECK ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)));
ALTER POLICY "ctrv_read" ON public."conduct_triage_rule_versions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)));
ALTER POLICY "Internal read submitted complaint rfi responses" ON public."complaint_rfi_responses"
  USING (((is_draft = false) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm))));
ALTER POLICY "ece_delete" ON public."enforcement_case_events"
  USING (( SELECT can_act_on_enforcement(auth.uid(), 'delete'::text) AS can_act_on_enforcement));
ALTER POLICY "ece_insert" ON public."enforcement_case_events"
  WITH CHECK ((( SELECT can_act_on_enforcement(auth.uid(), 'workflow_action'::text) AS can_act_on_enforcement) AND ((actor_id IS NULL) OR (actor_id = ( SELECT auth.uid() AS uid)))));
ALTER POLICY "ece_select" ON public."enforcement_case_events"
  USING ((EXISTS ( SELECT 1
   FROM enforcement_actions ea
  WHERE ((ea.id = enforcement_case_events.case_id) AND can_read_enforcement(( SELECT auth.uid() AS uid), ea.entity_id)))));
ALTER POLICY "ece_update" ON public."enforcement_case_events"
  USING (( SELECT can_act_on_enforcement(auth.uid(), 'edit'::text) AS can_act_on_enforcement))
  WITH CHECK (( SELECT can_act_on_enforcement(auth.uid(), 'edit'::text) AS can_act_on_enforcement));
ALTER POLICY "effect bindings readable by internal staff" ON public."post_license_effect_service_bindings"
  USING (( SELECT has_permission(auth.uid(), 'license_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "return_data_revisions_delete" ON public."return_data_revisions"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "return_data_revisions_insert" ON public."return_data_revisions"
  WITH CHECK ((can_mutate_return_filed(( SELECT auth.uid() AS uid), return_id) AND ((created_by IS NULL) OR (created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission))));
ALTER POLICY "return_data_revisions_read" ON public."return_data_revisions"
  USING (can_read_return_filed(( SELECT auth.uid() AS uid), return_id));
ALTER POLICY "cea_staff_read" ON public."complaint_evidence_allegations"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)));
ALTER POLICY "rm_read" ON public."regulatory_metrics"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR (sensitivity = 'PUBLIC'::text)));
ALTER POLICY "mcr_read" ON public."metric_calculation_rules"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "crep_staff_read" ON public."complaint_representations"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)));
ALTER POLICY "Super admins manage roles" ON public."roles"
  USING (( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role))
  WITH CHECK (( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role));
ALTER POLICY "sec_crit01_roles_read" ON public."roles"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR (id IN ( SELECT sec_own_role_ids() AS sec_own_role_ids))));
ALTER POLICY "esa_read" ON public."entity_supervision_assignments"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "crepa_read" ON public."complaint_representation_allegations"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)));
ALTER POLICY "fg_delete" ON public."financial_groups"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "fg_insert" ON public."financial_groups"
  WITH CHECK (( SELECT can_manage_financial_group(auth.uid()) AS can_manage_financial_group));
ALTER POLICY "fg_read" ON public."financial_groups"
  USING (can_read_financial_group(( SELECT auth.uid() AS uid), id));
ALTER POLICY "fg_update" ON public."financial_groups"
  USING (can_manage_financial_group_in_scope(( SELECT auth.uid() AS uid), id))
  WITH CHECK (( SELECT can_manage_financial_group(auth.uid()) AS can_manage_financial_group));
ALTER POLICY "crfia_read" ON public."complaint_rfi_allegations"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm)));
ALTER POLICY "Recipients read their own dispatches" ON public."correspondence_dispatches"
  USING ((recipient_user_id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "Staff read dispatches" ON public."correspondence_dispatches"
  USING (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff));
ALTER POLICY "fp_appeals_read" ON public."fp_appeals"
  USING (can_read_fp_individual(( SELECT auth.uid() AS uid), individual_id));
ALTER POLICY "fp_appeals_write" ON public."fp_appeals"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "fp_snapshots_read" ON public."fp_committee_decision_snapshots"
  USING ((( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'view'::text) AS has_permission) AND can_read_fp_assessment(( SELECT auth.uid() AS uid), assessment_id)));
ALTER POLICY "ruf_internal_read" ON public."registration_upload_files"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "rf_read" ON public."return_filings"
  USING (can_read_entity_returns(( SELECT auth.uid() AS uid), entity_id));
ALTER POLICY "dup_pairs_read" ON public."complaint_duplicate_pairs"
  USING ((( SELECT has_complaint_perm(auth.uid(), 'triage'::text) AS has_complaint_perm) OR ( SELECT has_complaint_perm(auth.uid(), 'view_all'::text) AS has_complaint_perm)));
ALTER POLICY "prudential_thresholds_read" ON public."prudential_thresholds"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR (EXISTS ( SELECT 1
   FROM returns_filed rf
  WHERE ((rf.return_configuration_id = prudential_thresholds.return_config_id) AND can_read_return_filed(( SELECT auth.uid() AS uid), rf.id))))));
ALTER POLICY "prudential_thresholds_write" ON public."prudential_thresholds"
  USING (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config))
  WITH CHECK (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config));
ALTER POLICY "prudential_ratios_write" ON public."prudential_ratios"
  USING (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config))
  WITH CHECK (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config));
ALTER POLICY "sec_crit01_internal_read" ON public."prudential_ratios"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "fp_conditions_read" ON public."fp_conditions"
  USING (can_read_fp_individual(( SELECT auth.uid() AS uid), individual_id));
ALTER POLICY "fp_conditions_write" ON public."fp_conditions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fit_and_proper'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "oas_audit_read" ON public."onboarding_alert_signals"
  USING (( SELECT onboarding_can_view_audit(auth.uid()) AS onboarding_can_view_audit));
ALTER POLICY "conduct_findings_internal_read" ON public."conduct_findings"
  USING (( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission));
ALTER POLICY "inf_delete" ON public."inspection_findings"
  USING (( SELECT can_act_on_inspection(auth.uid(), 'delete'::text) AS can_act_on_inspection));
ALTER POLICY "inf_insert" ON public."inspection_findings"
  WITH CHECK ((( SELECT can_act_on_inspection(auth.uid(), 'create'::text) AS can_act_on_inspection) AND ((created_by IS NULL) OR (created_by = ( SELECT auth.uid() AS uid)))));
ALTER POLICY "inf_select" ON public."inspection_findings"
  USING ((EXISTS ( SELECT 1
   FROM inspections i
  WHERE ((i.id = inspection_findings.inspection_id) AND can_read_inspection(( SELECT auth.uid() AS uid), i.entity_id)))));
ALTER POLICY "inf_update" ON public."inspection_findings"
  USING ((( SELECT can_act_on_inspection(auth.uid(), 'edit'::text) AS can_act_on_inspection) OR ( SELECT can_act_on_inspection(auth.uid(), 'workflow_action'::text) AS can_act_on_inspection)))
  WITH CHECK ((( SELECT can_act_on_inspection(auth.uid(), 'edit'::text) AS can_act_on_inspection) OR ( SELECT can_act_on_inspection(auth.uid(), 'workflow_action'::text) AS can_act_on_inspection)));
ALTER POLICY "appeal_panel_scopes_manage" ON public."appeal_panel_scopes"
  USING (( SELECT has_permission(auth.uid(), 'license_appeals'::text, 'manage_config'::text) AS has_permission))
  WITH CHECK (( SELECT has_permission(auth.uid(), 'license_appeals'::text, 'manage_config'::text) AS has_permission));
ALTER POLICY "sec_crit01_internal_read" ON public."appeal_panel_scopes"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Admins or super_admins manage" ON public."business_calendar_process_assignments"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "sec_crit01_internal_read" ON public."business_calendar_process_assignments"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "sec_crit01_internal_read" ON public."rbac_module_scopes"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "sec_crit01_internal_read" ON public."regulatory_profiles"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "review_role_display_write" ON public."review_role_display_settings"
  USING (( SELECT is_collab_admin(auth.uid()) AS is_collab_admin))
  WITH CHECK (( SELECT is_collab_admin(auth.uid()) AS is_collab_admin));
ALTER POLICY "sec_crit01_internal_read" ON public."review_role_display_settings"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "sec_crit01_internal_read" ON public."subject_forms"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "delegation_rules_read" ON public."delegation_rules"
  USING (( SELECT can_read_approval_config(auth.uid()) AS can_read_approval_config));
ALTER POLICY "delegation_rules_write" ON public."delegation_rules"
  USING (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config))
  WITH CHECK (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config));
ALTER POLICY "fp_committee_members_scoped_read" ON public."fp_committee_members"
  USING (fp_committee_readable(( SELECT auth.uid() AS uid), committee_id));
ALTER POLICY "fp_committee_members_write" ON public."fp_committee_members"
  USING (( SELECT can_manage_fp_config(auth.uid()) AS can_manage_fp_config))
  WITH CHECK (( SELECT can_manage_fp_config(auth.uid()) AS can_manage_fp_config));
ALTER POLICY "Admins manage forms" ON public."forms"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "case_regulator_boundary" ON public."enforcement_actions"
  USING ((( SELECT case_scope_open(auth.uid()) AS case_scope_open) OR (entity_id IS NULL) OR (entity_id = ANY (( SELECT module_entity_ids(auth.uid(), ARRAY['enforcement_management'::text]) AS module_entity_ids)::uuid[])) OR (((( SELECT auth.uid() AS uid) = referred_by) OR (( SELECT auth.uid() AS uid) = opened_by)) OR (( SELECT auth.uid() AS uid) = assigned_to))));
ALTER POLICY "ea_delete" ON public."enforcement_actions"
  USING (( SELECT can_act_on_enforcement(auth.uid(), 'delete'::text) AS can_act_on_enforcement));
ALTER POLICY "ea_insert" ON public."enforcement_actions"
  WITH CHECK ((( SELECT can_act_on_enforcement(auth.uid(), 'create'::text) AS can_act_on_enforcement) AND ((opened_by IS NULL) OR (opened_by = ( SELECT auth.uid() AS uid)))));
ALTER POLICY "ea_select" ON public."enforcement_actions"
  USING (can_read_enforcement(( SELECT auth.uid() AS uid), entity_id));
ALTER POLICY "ea_update" ON public."enforcement_actions"
  USING ((( SELECT can_act_on_enforcement(auth.uid(), 'edit'::text) AS can_act_on_enforcement) OR ( SELECT can_act_on_enforcement(auth.uid(), 'workflow_action'::text) AS can_act_on_enforcement)))
  WITH CHECK ((( SELECT can_act_on_enforcement(auth.uid(), 'edit'::text) AS can_act_on_enforcement) OR ( SELECT can_act_on_enforcement(auth.uid(), 'workflow_action'::text) AS can_act_on_enforcement)));
ALTER POLICY "approval_step_entry_notif_read" ON public."approval_step_entry_notifications"
  USING (( SELECT can_read_approval_config(auth.uid()) AS can_read_approval_config));
ALTER POLICY "approval_step_entry_notif_write" ON public."approval_step_entry_notifications"
  USING (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config))
  WITH CHECK (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config));
ALTER POLICY "returns_filed_delete" ON public."returns_filed"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'delete'::text) AS has_permission)));
ALTER POLICY "returns_filed_insert" ON public."returns_filed"
  WITH CHECK (((( SELECT auth.uid() AS uid) = created_by) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'create'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM profiles pr
  WHERE ((pr.id = ( SELECT auth.uid() AS uid)) AND (pr.licensee_id IS NOT NULL) AND ((pr.licensee_id = returns_filed.entity_id) OR (pr.licensee_id = returns_filed.on_behalf_of_licensee_id))))) OR (EXISTS ( SELECT 1
   FROM ppoc_mapped_licensee_ids(( SELECT auth.uid() AS uid)) m(licensee_id)
  WHERE ((m.licensee_id = returns_filed.entity_id) OR (m.licensee_id = returns_filed.on_behalf_of_licensee_id)))) OR (( SELECT has_external_role(auth.uid()) AS has_external_role) AND external_can_access_return_filed_values(( SELECT auth.uid() AS uid), entity_id, on_behalf_of_licensee_id, created_by, 'can_submit_returns'::text)))));
ALTER POLICY "returns_filed_read" ON public."returns_filed"
  USING (can_read_return_filed_row(( SELECT auth.uid() AS uid), entity_id, on_behalf_of_licensee_id, created_by, id));
ALTER POLICY "returns_filed_update" ON public."returns_filed"
  USING (can_mutate_return_filed(( SELECT auth.uid() AS uid), id))
  WITH CHECK (can_mutate_return_filed(( SELECT auth.uid() AS uid), id));
ALTER POLICY "review_narrative_write" ON public."review_narrative_fields"
  USING ((( SELECT is_collab_admin(auth.uid()) AS is_collab_admin) OR ( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config)))
  WITH CHECK ((( SELECT is_collab_admin(auth.uid()) AS is_collab_admin) OR ( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config)));
ALTER POLICY "sec_crit01_internal_read" ON public."review_narrative_fields"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Complaint staff read outcomes" ON public."complaint_outcomes"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
ALTER POLICY "work_allocation_policies_read" ON public."work_allocation_policies"
  USING (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff));
ALTER POLICY "sec_crit01_security_admin_read" ON public."app_environment_config"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "Complaint config manages redress types" ON public."complaint_redress_types"
  USING (( SELECT has_complaint_perm(auth.uid(), 'configure'::text) AS has_complaint_perm))
  WITH CHECK (( SELECT has_complaint_perm(auth.uid(), 'configure'::text) AS has_complaint_perm));
ALTER POLICY "Complaint staff read redress types" ON public."complaint_redress_types"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
ALTER POLICY "regulatory_team_members_read" ON public."regulatory_team_members"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'security_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'user_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "regulatory_team_mandates_read" ON public."regulatory_team_mandates"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'security_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'user_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "appeals_insert" ON public."license_appeals"
  WITH CHECK (((filed_by = ( SELECT auth.uid() AS uid)) AND ((EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = license_appeals.application_id) AND (a.applicant_id = ( SELECT auth.uid() AS uid))))) OR ( SELECT has_permission(auth.uid(), 'license_appeals'::text, 'create'::text) AS has_permission))));
ALTER POLICY "appeals_select" ON public."license_appeals"
  USING (((filed_by = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = license_appeals.application_id) AND (a.applicant_id = ( SELECT auth.uid() AS uid))))) OR ( SELECT has_permission(auth.uid(), 'license_appeals'::text, 'view'::text) AS has_permission)));
ALTER POLICY "appeals_select_panel_member" ON public."license_appeals"
  USING (is_appeal_panel_member(( SELECT auth.uid() AS uid), id));
ALTER POLICY "appeals_update_internal" ON public."license_appeals"
  USING (( SELECT has_permission(auth.uid(), 'license_appeals'::text, 'edit'::text) AS has_permission))
  WITH CHECK (( SELECT has_permission(auth.uid(), 'license_appeals'::text, 'edit'::text) AS has_permission));
ALTER POLICY "appeals_update_owner_withdraw" ON public."license_appeals"
  USING (((filed_by = ( SELECT auth.uid() AS uid)) AND (status = ANY (ARRAY['submitted'::text, 'under_review'::text]))))
  WITH CHECK (((filed_by = ( SELECT auth.uid() AS uid)) AND (status = ANY (ARRAY['submitted'::text, 'withdrawn'::text, 'under_review'::text]))));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_modules"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Read conduct signals" ON public."conduct_signals"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "regulatory_service_tasks_read" ON public."regulatory_service_tasks"
  USING (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff));
ALTER POLICY "prv_read" ON public."payment_retail_volumes"
  USING (( SELECT can_read_payment_oversight(auth.uid()) AS can_read_payment_oversight));
ALTER POLICY "prv_write" ON public."payment_retail_volumes"
  USING (( SELECT can_act_on_payment_oversight(auth.uid(), 'edit'::text) AS can_act_on_payment_oversight))
  WITH CHECK (( SELECT can_act_on_payment_oversight(auth.uid(), 'edit'::text) AS can_act_on_payment_oversight));
ALTER POLICY "regulator_mandate_enforcement_read" ON public."regulator_mandate_enforcement"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'security_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'user_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "Read conduct signal sources" ON public."conduct_signal_sources"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "Staff with settings view can read dead letter" ON public."integration_dead_letter"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'settings'::text, 'view'::text) AS has_permission)));
ALTER POLICY "Staff with integration view can read fallback events" ON public."integration_fallback_events"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'settings'::text, 'view'::text) AS has_permission)));
ALTER POLICY "ldec_read" ON public."license_decisions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'license_management'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM licenses l
  WHERE ((l.id = license_decisions.license_id) AND (l.holder_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "regulatory_functions_read" ON public."regulatory_functions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'security_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'user_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "rp_read" ON public."reporting_periods"
  USING ((EXISTS ( SELECT 1
   FROM entity_reporting_obligations o
  WHERE ((o.id = reporting_periods.entity_reporting_obligation_id) AND can_read_entity_returns(( SELECT auth.uid() AS uid), o.entity_id)))));
ALTER POLICY "regulatory_teams_read" ON public."regulatory_teams"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'security_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'user_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "regulator_mandates_read" ON public."regulator_mandates"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'security_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'user_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "conduct_priority_scores_read" ON public."conduct_priority_scores"
  USING (((EXISTS ( SELECT 1
   FROM conduct_priority_runs r
  WHERE (r.id = conduct_priority_scores.run_id))) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (sector_id IS NULL) OR regulatory_scope_allows(( SELECT auth.uid() AS uid), 'market_conduct'::text, 'view'::text, NULL::uuid, sector_id, NULL::uuid, NULL::uuid, ( SELECT auth.uid() AS uid)))));
ALTER POLICY "sec_rts_read" ON public."sec_role_template_scopes"
  USING ((( SELECT sec_has_permission(auth.uid(), 'role_management'::text, 'view_catalog'::text) AS sec_has_permission) OR ( SELECT sec_has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS sec_has_permission)));
ALTER POLICY "sec_rtsv_read" ON public."sec_role_template_scope_values"
  USING ((( SELECT sec_has_permission(auth.uid(), 'role_management'::text, 'view_catalog'::text) AS sec_has_permission) OR ( SELECT sec_has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS sec_has_permission)));
ALTER POLICY "ece_insert" ON public."enforcement_compliance_evidence"
  WITH CHECK (( SELECT can_act_on_enforcement(auth.uid(), 'edit'::text) AS can_act_on_enforcement));
ALTER POLICY "ece_read" ON public."enforcement_compliance_evidence"
  USING ((EXISTS ( SELECT 1
   FROM enforcement_actions ea
  WHERE ((ea.id = enforcement_compliance_evidence.case_id) AND can_read_enforcement(( SELECT auth.uid() AS uid), ea.entity_id)))));
ALTER POLICY "ece_update" ON public."enforcement_compliance_evidence"
  USING (( SELECT can_act_on_enforcement(auth.uid(), 'edit'::text) AS can_act_on_enforcement));
ALTER POLICY "application_rfi_items_read" ON public."application_rfi_items"
  USING ((EXISTS ( SELECT 1
   FROM application_rfis r
  WHERE ((r.id = application_rfi_items.rfi_id) AND can_read_application(( SELECT auth.uid() AS uid), r.application_id)))));
ALTER POLICY "application_rfi_items_write" ON public."application_rfi_items"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "exam_exit_read" ON public."examination_exit_meetings"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_exit_meetings.examination_id) AND can_read_examination(( SELECT auth.uid() AS uid), e.entity_id)))));
ALTER POLICY "exam_exit_write" ON public."examination_exit_meetings"
  USING ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)))
  WITH CHECK ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)));
ALTER POLICY "examination_exit_meetings_scope_delete" ON public."examination_exit_meetings"
  USING (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_exit_meetings_scope_insert" ON public."examination_exit_meetings"
  WITH CHECK (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_exit_meetings_scope_read" ON public."examination_exit_meetings"
  USING (examination_child_read_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_exit_meetings_scope_update" ON public."examination_exit_meetings"
  USING (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "exam_reports_read" ON public."examination_reports"
  USING ((EXISTS ( SELECT 1
   FROM examinations e
  WHERE ((e.id = examination_reports.examination_id) AND (can_read_examination(( SELECT auth.uid() AS uid), e.entity_id) OR ((examination_reports.issued_at IS NOT NULL) AND can_current_user_access_licensee(e.entity_id)))))));
ALTER POLICY "exam_reports_write" ON public."examination_reports"
  USING ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)))
  WITH CHECK ((( SELECT can_act_on_examination(auth.uid(), 'edit'::text) AS can_act_on_examination) OR ( SELECT can_act_on_examination(auth.uid(), 'workflow_action'::text) AS can_act_on_examination)));
ALTER POLICY "examination_reports_scope_delete" ON public."examination_reports"
  USING (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_reports_scope_insert" ON public."examination_reports"
  WITH CHECK (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_reports_scope_read" ON public."examination_reports"
  USING (examination_child_read_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_reports_scope_update" ON public."examination_reports"
  USING (examination_child_write_allowed(( SELECT auth.uid() AS uid), examination_id));
ALTER POLICY "examination_reports_staff_direct_read" ON public."examination_reports"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin)));
ALTER POLICY "cit read" ON public."conduct_intelligence_templates"
  USING ((( SELECT can_view_conduct_intelligence() AS can_view_conduct_intelligence) OR is_active));
ALTER POLICY "cit write" ON public."conduct_intelligence_templates"
  USING (( SELECT can_manage_conduct_intelligence() AS can_manage_conduct_intelligence))
  WITH CHECK (( SELECT can_manage_conduct_intelligence() AS can_manage_conduct_intelligence));
ALTER POLICY "Creator or owner can delete flag" ON public."coordination_flags"
  USING (((created_by = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
   FROM coordination_cases c
  WHERE ((c.id = coordination_flags.case_id) AND (c.owner_user_id = ( SELECT auth.uid() AS uid))))) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Participants can create flags" ON public."coordination_flags"
  WITH CHECK (((created_by = ( SELECT auth.uid() AS uid)) AND is_coordination_participant(case_id, ( SELECT auth.uid() AS uid))));
ALTER POLICY "Participants can update flags" ON public."coordination_flags"
  USING ((is_coordination_participant(case_id, ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Participants can view flags" ON public."coordination_flags"
  USING ((is_coordination_participant(case_id, ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "cjfc_read" ON public."complaint_jurisdiction_factor_catalogue"
  USING (( SELECT has_complaint_perm(auth.uid(), 'view'::text) AS has_complaint_perm));
ALTER POLICY "Settings readers may see gateway set-ups" ON public."payment_gateway_configs"
  USING (( SELECT has_permission(auth.uid(), 'settings'::text, 'view'::text) AS has_permission));
ALTER POLICY "Admins manage services" ON public."services"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "ai_governance_events_read" ON public."ai_governance_events"
  USING (( SELECT ai_gov_can_read(auth.uid()) AS ai_gov_can_read));
ALTER POLICY "return_documents_delete" ON public."return_documents"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (can_mutate_return_filed(( SELECT auth.uid() AS uid), return_id) AND ((uploaded_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission)))));
ALTER POLICY "return_documents_insert" ON public."return_documents"
  WITH CHECK ((can_mutate_return_filed(( SELECT auth.uid() AS uid), return_id) AND ((uploaded_by IS NULL) OR (uploaded_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission))));
ALTER POLICY "return_documents_read" ON public."return_documents"
  USING (can_read_return_filed(( SELECT auth.uid() AS uid), return_id));
ALTER POLICY "return_documents_update" ON public."return_documents"
  USING (can_mutate_return_filed(( SELECT auth.uid() AS uid), return_id))
  WITH CHECK (can_mutate_return_filed(( SELECT auth.uid() AS uid), return_id));
ALTER POLICY "Read conduct signal history" ON public."conduct_signal_history"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "return_consolidated_analysis_delete" ON public."return_consolidated_analysis"
  USING (( SELECT is_super_admin(auth.uid()) AS is_super_admin));
ALTER POLICY "return_consolidated_analysis_read" ON public."return_consolidated_analysis"
  USING ((can_read_return_filed(( SELECT auth.uid() AS uid), return_id) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "return_consolidated_analysis_update" ON public."return_consolidated_analysis"
  USING (( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission))
  WITH CHECK (( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission));
ALTER POLICY "return_consolidated_analysis_write" ON public."return_consolidated_analysis"
  WITH CHECK (( SELECT has_permission(auth.uid(), 'returns_management'::text, 'edit'::text) AS has_permission));
ALTER POLICY "return_template_downloads_insert" ON public."return_template_downloads"
  WITH CHECK ((( SELECT auth.uid() AS uid) = downloaded_by));
ALTER POLICY "return_template_downloads_read" ON public."return_template_downloads"
  USING (((( SELECT auth.uid() AS uid) = downloaded_by) OR ( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'view_all_entities'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "ai_gov_kill_read" ON public."ai_governance_kill_switches"
  USING (( SELECT ai_gov_can_read(auth.uid()) AS ai_gov_can_read));
ALTER POLICY "regulator_operating_scopes_read" ON public."regulator_operating_scopes"
  USING (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff));
ALTER POLICY "service_providers_read" ON public."service_providers"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR (EXISTS ( SELECT 1
   FROM service_provider_members m
  WHERE ((m.provider_id = service_providers.id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND (m.status = 'active'::text))))));
ALTER POLICY "Read conduct clusters" ON public."conduct_clusters"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "Read conduct cluster members" ON public."conduct_cluster_members"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "Read conduct cluster metrics" ON public."conduct_cluster_metrics"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "Read conduct cluster history" ON public."conduct_cluster_history"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "application_rfi_responses_read" ON public."application_rfi_responses"
  USING ((EXISTS ( SELECT 1
   FROM (application_rfi_items it
     JOIN application_rfis r ON ((r.id = it.rfi_id)))
  WHERE ((it.id = application_rfi_responses.rfi_item_id) AND can_read_application(( SELECT auth.uid() AS uid), r.application_id)))));
ALTER POLICY "application_rfi_responses_write" ON public."application_rfi_responses"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text) AS has_permission)))
  WITH CHECK (((submitted_by = ( SELECT auth.uid() AS uid)) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'workflow_action'::text) AS has_permission))));
ALTER POLICY "service_config_expectations_read" ON public."service_config_expectations"
  USING (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff));
ALTER POLICY "rfar_read" ON public."regulatory_function_assignment_requirements"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'security_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'user_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'licensee_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "ai_assurance_reviews_read" ON public."ai_assurance_reviews"
  USING (( SELECT ai_gov_can_read(auth.uid()) AS ai_gov_can_read));
ALTER POLICY "ai_assurance_criteria_assessments_read" ON public."ai_assurance_criteria_assessments"
  USING (( SELECT ai_gov_can_read(auth.uid()) AS ai_gov_can_read));
ALTER POLICY "establishment events readable by staff and owning entity" ON public."regulated_establishment_events"
  USING ((EXISTS ( SELECT 1
   FROM regulated_establishments e
  WHERE ((e.id = regulated_establishment_events.establishment_id) AND (( SELECT has_permission(auth.uid(), 'license_management'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
           FROM entity_user_memberships m
          WHERE ((m.entity_id = e.entity_id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND entity_membership_current(m.status, m.effective_from, m.effective_to)))))))));
ALTER POLICY "config_change_log_read" ON public."config_change_log"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'settings'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'fee_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'workflow_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "fee_assessment_lines_read" ON public."fee_assessment_lines"
  USING ((( SELECT is_internal_staff_user(auth.uid()) AS is_internal_staff_user) OR (EXISTS ( SELECT 1
   FROM (fee_assessments fa
     JOIN applications a ON ((a.id = fa.application_id)))
  WHERE ((fa.id = fee_assessment_lines.assessment_id) AND (a.applicant_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "ai_governance_thresholds_read" ON public."ai_governance_thresholds"
  USING (( SELECT ai_gov_can_read(auth.uid()) AS ai_gov_can_read));
ALTER POLICY "ai_prohibited_actions_read" ON public."ai_prohibited_actions"
  USING (( SELECT ai_gov_can_read(auth.uid()) AS ai_gov_can_read));
ALTER POLICY "establishments readable by staff and owning entity" ON public."regulated_establishments"
  USING ((( SELECT has_permission(auth.uid(), 'license_management'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM entity_user_memberships m
  WHERE ((m.entity_id = regulated_establishments.entity_id) AND (m.user_id = ( SELECT auth.uid() AS uid)) AND entity_membership_current(m.status, m.effective_from, m.effective_to))))));
ALTER POLICY "fee_ledger_read" ON public."fee_ledger_entries"
  USING ((( SELECT is_internal_staff_user(auth.uid()) AS is_internal_staff_user) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = fee_ledger_entries.application_id) AND (a.applicant_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "Internal staff read audit risk profiles" ON public."licensing_audit_risk_profiles"
  USING ((( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'analyst'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'legal_compliance'::app_role) AS has_role)));
ALTER POLICY "Licensing staff write audit risk profiles" ON public."licensing_audit_risk_profiles"
  WITH CHECK (((generated_by = ( SELECT auth.uid() AS uid)) AND (( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'licensing_officer'::app_role) AS has_role))));
ALTER POLICY "fee_payment_allocations_read" ON public."fee_payment_allocations"
  USING ((( SELECT is_internal_staff_user(auth.uid()) AS is_internal_staff_user) OR (EXISTS ( SELECT 1
   FROM payments p
  WHERE ((p.id = fee_payment_allocations.payment_id) AND (p.user_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "rlh_read" ON public."registration_licensing_handoffs"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR (EXISTS ( SELECT 1
   FROM registrations r
  WHERE ((r.id = registration_licensing_handoffs.registration_id) AND (r.user_id = ( SELECT auth.uid() AS uid)))))));
ALTER POLICY "Admins update dispatch log" ON public."notification_dispatch_log"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Delivery history readable with permission" ON public."notification_dispatch_log"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_permission(auth.uid(), 'notification_management'::text, 'view_delivery_history'::text) AS has_permission)));
ALTER POLICY "escalations_read" ON public."escalations"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) AND (( SELECT has_permission(auth.uid(), 'escalation_management'::text, 'view'::text) AS has_permission) OR (assigned_user_id = ( SELECT auth.uid() AS uid)) OR (created_by = ( SELECT auth.uid() AS uid)) OR has_module_access_for_escalation(( SELECT auth.uid() AS uid), source_module))));
ALTER POLICY "Internal staff insert notifications" ON public."notifications"
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'supervisor'::app_role) AS has_role)));
ALTER POLICY "Users read own notifications" ON public."notifications"
  USING ((( SELECT auth.uid() AS uid) = user_id));
ALTER POLICY "Users update own notifications" ON public."notifications"
  USING ((( SELECT auth.uid() AS uid) = user_id))
  WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));
ALTER POLICY "Read conduct AI review history" ON public."conduct_ai_review_events"
  USING (( SELECT ai_gov_can_read(auth.uid()) AS ai_gov_can_read));
ALTER POLICY "config_governed_tables_read" ON public."config_governed_tables"
  USING (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff));
ALTER POLICY "Read conduct signal alert links" ON public."conduct_signal_alert_links"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "provider_work_packages_read" ON public."provider_work_packages"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR provider_can_access_work_package(( SELECT auth.uid() AS uid), id)));
ALTER POLICY "provider_work_package_events_read" ON public."provider_work_package_events"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR provider_can_access_work_package(( SELECT auth.uid() AS uid), work_package_id)));
ALTER POLICY "form_purposes_read" ON public."form_purposes"
  USING (( SELECT rdm_can_read() AS rdm_can_read));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_module_scopes"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_permission_dependencies"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "prudential_sla_config_read" ON public."prudential_process_sla_config"
  USING (( SELECT sup_can_read_domain(auth.uid(), 'prudential'::text) AS sup_can_read_domain));
ALTER POLICY "prudential_sla_config_write" ON public."prudential_process_sla_config"
  USING (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config))
  WITH CHECK (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config));
ALTER POLICY "entity_resolution_policies_read" ON public."entity_resolution_policies"
  USING (( SELECT rdm_can_read() AS rdm_can_read));
ALTER POLICY "form_trigger_types_read" ON public."form_trigger_types"
  USING (( SELECT rdm_can_read() AS rdm_can_read));
ALTER POLICY "data_domains_read" ON public."data_domains"
  USING (( SELECT rdm_can_read() AS rdm_can_read));
ALTER POLICY "corr_rules_manage" ON public."correspondence_routing_rules"
  USING ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) AND ( SELECT has_permission(auth.uid(), 'settings'::text, 'edit'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) AND ( SELECT has_permission(auth.uid(), 'settings'::text, 'edit'::text) AS has_permission)));
ALTER POLICY "corr_rules_read" ON public."correspondence_routing_rules"
  USING (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff));
ALTER POLICY "Internal can create coordination cases" ON public."coordination_cases"
  WITH CHECK ((( SELECT auth.uid() AS uid) = owner_user_id));
ALTER POLICY "Owner can delete coordination case" ON public."coordination_cases"
  USING (((owner_user_id = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Owner can update coordination case" ON public."coordination_cases"
  USING (((owner_user_id = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Participants can view coordination cases" ON public."coordination_cases"
  USING ((is_coordination_participant(id, ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Export downloads visible to owner or audit admin" ON public."audit_export_downloads"
  USING (((downloaded_by = ( SELECT auth.uid() AS uid)) OR ( SELECT can_view_lineage(auth.uid()) AS can_view_lineage)));
ALTER POLICY "Internal read complaint rfi settings" ON public."complaint_rfi_settings"
  USING (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff));
ALTER POLICY "workflow_templates_read" ON public."workflow_templates"
  USING (( SELECT can_read_approval_config(auth.uid()) AS can_read_approval_config));
ALTER POLICY "workflow_templates_write" ON public."workflow_templates"
  USING (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config))
  WITH CHECK (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config));
ALTER POLICY "return_templates_write" ON public."return_templates"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "prudential_ewi_rules_read" ON public."prudential_ewi_rules"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) AS has_permission) OR ( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config)));
ALTER POLICY "prudential_ewi_rules_write" ON public."prudential_ewi_rules"
  USING (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config))
  WITH CHECK (( SELECT can_manage_prudential_config(auth.uid()) AS can_manage_prudential_config));
ALTER POLICY "csa internal read" ON public."conduct_supervision_annotations"
  USING (( SELECT can_view_conduct_intelligence() AS can_view_conduct_intelligence));
ALTER POLICY "csa manage" ON public."conduct_supervision_annotations"
  USING (( SELECT can_manage_conduct_intelligence() AS can_manage_conduct_intelligence))
  WITH CHECK (( SELECT can_manage_conduct_intelligence() AS can_manage_conduct_intelligence));
ALTER POLICY "approval_action_notif_read" ON public."approval_action_notifications"
  USING (( SELECT can_read_approval_config(auth.uid()) AS can_read_approval_config));
ALTER POLICY "approval_action_notif_write" ON public."approval_action_notifications"
  USING (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config))
  WITH CHECK (( SELECT can_mutate_approval_config(auth.uid()) AS can_mutate_approval_config));
ALTER POLICY "Admins manage form versions" ON public."form_versions"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Settings readers may see gateway set-up versions" ON public."payment_gateway_config_versions"
  USING (( SELECT has_permission(auth.uid(), 'settings'::text, 'view'::text) AS has_permission));
ALTER POLICY "rpt_cfg_read" ON public."report_dashboard_layouts"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (( SELECT has_permission(auth.uid(), 'report_management'::text, 'view'::text) AS has_permission) AND (NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)))));
ALTER POLICY "rpt_cfg_write" ON public."report_dashboard_layouts" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'report_management'::text, 'create'::text) AS has_permission)));
ALTER POLICY "document_disposal_requests_read_with_document" ON public."document_disposal_requests"
  USING (((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_doc_staff(auth.uid()) AS is_doc_staff)) AND dms_can_view_document(document_group_id)));
ALTER POLICY "return_overdue_events_read" ON public."return_overdue_events"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR returns_can_view_filing_scope(entity_id)));
ALTER POLICY "returns_job_state_read" ON public."returns_job_state"
  USING ((( SELECT is_super_admin(( SELECT auth.uid() AS uid)) AS is_super_admin) OR (( SELECT sec_is_internal_user(( SELECT auth.uid() AS uid)) AS sec_is_internal_user) AND (NOT ( SELECT has_external_role(( SELECT auth.uid() AS uid)) AS has_external_role)) AND ( SELECT has_permission(( SELECT auth.uid() AS uid), 'returns_management'::text, 'view'::text) AS has_permission))));
ALTER POLICY "prudential_escalations_delete" ON public."prudential_escalations"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'delete'::text) AS has_permission)));
ALTER POLICY "prudential_escalations_insert" ON public."prudential_escalations"
  WITH CHECK (((created_by = ( SELECT auth.uid() AS uid)) AND ( SELECT can_act_on_prudential(auth.uid()) AS can_act_on_prudential) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) AS has_permission) OR user_has_entity_assignment(( SELECT auth.uid() AS uid), entity_id, ( SELECT regulatory_function_for_module('prudential_supervision'::text) AS regulatory_function_for_module)))));
ALTER POLICY "prudential_escalations_read" ON public."prudential_escalations"
  USING (can_read_prudential_entity(( SELECT auth.uid() AS uid), entity_id));
ALTER POLICY "prudential_escalations_update" ON public."prudential_escalations"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'workflow_action'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'workflow_action'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text) AS has_permission)));
ALTER POLICY "prudential_stress_events_read" ON public."prudential_stress_events"
  USING (can_read_prudential_entity(( SELECT auth.uid() AS uid), entity_id));
ALTER POLICY "prudential_stress_events_write" ON public."prudential_stress_events"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'manage_config'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "prudential_risk_of_record_read" ON public."prudential_risk_of_record"
  USING (prudential_risk_of_record_can_read(( SELECT auth.uid() AS uid), entity_id));
ALTER POLICY "gcr_read" ON public."group_consolidation_runs"
  USING (can_read_financial_group(( SELECT auth.uid() AS uid), group_id));
ALTER POLICY "pfmi_ap_read" ON public."pfmi_assessment_principles"
  USING (( SELECT can_read_payment_oversight(auth.uid()) AS can_read_payment_oversight));
ALTER POLICY "pfmi_assess_read" ON public."pfmi_assessments"
  USING (( SELECT can_read_payment_oversight(auth.uid()) AS can_read_payment_oversight));
ALTER POLICY "prudential_actions_delete" ON public."prudential_actions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'delete'::text) AS has_permission)));
ALTER POLICY "prudential_actions_insert" ON public."prudential_actions"
  WITH CHECK (((created_by = ( SELECT auth.uid() AS uid)) AND ( SELECT can_act_on_prudential(auth.uid()) AS can_act_on_prudential) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'view_all_entities'::text) AS has_permission) OR user_has_entity_assignment(( SELECT auth.uid() AS uid), entity_id, ( SELECT regulatory_function_for_module('prudential_supervision'::text) AS regulatory_function_for_module)))));
ALTER POLICY "prudential_actions_read" ON public."prudential_actions"
  USING ((can_read_prudential_entity(( SELECT auth.uid() AS uid), entity_id) OR can_read_examination_linked_action(( SELECT auth.uid() AS uid), source_type, source_id)));
ALTER POLICY "prudential_actions_update" ON public."prudential_actions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'workflow_action'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'edit'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'prudential_supervision'::text, 'workflow_action'::text) AS has_permission)));
ALTER POLICY "Admins update payments" ON public."payments"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Users read own payments" ON public."payments"
  USING (((( SELECT auth.uid() AS uid) = user_id) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "external_payments_insert_capability_gate" ON public."payments"
  WITH CHECK (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR external_can_access_payment_values(( SELECT auth.uid() AS uid), user_id, application_id, 'can_submit'::text) OR external_can_access_payment_values(( SELECT auth.uid() AS uid), user_id, application_id, 'can_view_status'::text)));
ALTER POLICY "external_payments_select_capability_gate" ON public."payments"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR external_can_access_payment(( SELECT auth.uid() AS uid), id, 'can_view_status'::text) OR external_can_access_payment(( SELECT auth.uid() AS uid), id, 'can_submit'::text)));
ALTER POLICY "external_payments_update_capability_gate" ON public."payments"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR external_can_access_payment(( SELECT auth.uid() AS uid), id, 'can_submit'::text) OR external_can_access_payment(( SELECT auth.uid() AS uid), id, 'can_view_status'::text)))
  WITH CHECK (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR external_can_access_payment_values(( SELECT auth.uid() AS uid), user_id, application_id, 'can_submit'::text) OR external_can_access_payment_values(( SELECT auth.uid() AS uid), user_id, application_id, 'can_view_status'::text)));
ALTER POLICY "pss_read" ON public."prudential_stress_scenarios"
  USING (( SELECT prudential_stress_scenario_can_read(auth.uid()) AS prudential_stress_scenario_can_read));
ALTER POLICY "psss_read" ON public."prudential_stress_scenario_shocks"
  USING (( SELECT prudential_stress_scenario_can_read(auth.uid()) AS prudential_stress_scenario_can_read));
ALTER POLICY "pssc_read" ON public."prudential_stress_scenario_contributors"
  USING (( SELECT prudential_stress_scenario_can_read(auth.uid()) AS prudential_stress_scenario_can_read));
ALTER POLICY "pssr_read" ON public."prudential_stress_scenario_runs"
  USING (prudential_stress_run_can_read(( SELECT auth.uid() AS uid), entity_id));
ALTER POLICY "admins read deadletter" ON public."complaint_storage_cleanup_deadletter"
  USING ((( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "conduct_mi_definitions_read" ON public."conduct_mi_definitions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission))));
ALTER POLICY "Owners delete own conduct saved views" ON public."conduct_saved_views"
  USING (((owner_id = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Owners insert own conduct saved views" ON public."conduct_saved_views"
  WITH CHECK ((owner_id = ( SELECT auth.uid() AS uid)));
ALTER POLICY "Owners read own conduct saved views" ON public."conduct_saved_views"
  USING (((owner_id = ( SELECT auth.uid() AS uid)) OR is_shared OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Owners update own conduct saved views" ON public."conduct_saved_views"
  USING (((owner_id = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)))
  WITH CHECK (((owner_id = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "dup_rules_read" ON public."complaint_duplicate_rules"
  USING ((( SELECT has_complaint_perm(auth.uid(), 'triage'::text) AS has_complaint_perm) OR ( SELECT has_complaint_perm(auth.uid(), 'view_all'::text) AS has_complaint_perm)));
ALTER POLICY "dup_rules_write" ON public."complaint_duplicate_rules"
  USING (( SELECT has_complaint_perm(auth.uid(), 'triage'::text) AS has_complaint_perm))
  WITH CHECK (( SELECT has_complaint_perm(auth.uid(), 'triage'::text) AS has_complaint_perm));
ALTER POLICY "Delete own templates" ON public."report_templates"
  USING (((created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "Insert own templates" ON public."report_templates"
  WITH CHECK ((created_by = ( SELECT auth.uid() AS uid)));
ALTER POLICY "Read own or shared templates" ON public."report_templates"
  USING (((created_by = ( SELECT auth.uid() AS uid)) OR (visibility = 'shared'::text) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role) OR ( SELECT has_role(auth.uid(), 'admin'::app_role) AS has_role)));
ALTER POLICY "Update own templates" ON public."report_templates"
  USING (((created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)))
  WITH CHECK (((created_by = ( SELECT auth.uid() AS uid)) OR ( SELECT has_role(auth.uid(), 'super_admin'::app_role) AS has_role)));
ALTER POLICY "conduct_cfg_read" ON public."conduct_triage_rules" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)));
ALTER POLICY "conduct_cfg_write" ON public."conduct_triage_rules" TO authenticated
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'manage_monitoring_rules'::text) AS has_permission)));
ALTER POLICY "conduct_evidence_packs_read" ON public."conduct_evidence_packs"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission) AND regulatory_scope_allows(( SELECT auth.uid() AS uid), 'market_conduct'::text, 'view'::text, regulator_id, sector_id, NULL::uuid, NULL::uuid, ( SELECT auth.uid() AS uid)))));
ALTER POLICY "corr_attachments_insert" ON public."correspondence_attachments"
  WITH CHECK (correspondence_thread_visible(thread_id, ( SELECT auth.uid() AS uid)));
ALTER POLICY "corr_attachments_read" ON public."correspondence_attachments"
  USING (correspondence_thread_visible(thread_id, ( SELECT auth.uid() AS uid)));
ALTER POLICY "decision_artifacts_internal_read" ON public."decision_artifacts"
  USING ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)));
ALTER POLICY "staff_responsibility_read" ON public."decision_artifacts"
  USING (((application_id IS NULL) OR application_within_responsibility(( SELECT auth.uid() AS uid), application_id)));
ALTER POLICY "release_debt_register_read" ON public."release_debt_register"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) AND (( SELECT has_permission(auth.uid(), 'audit'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'market_conduct'::text, 'view'::text) AS has_permission)))));
ALTER POLICY "corr_messages_insert" ON public."correspondence_messages"
  WITH CHECK ((correspondence_thread_visible(thread_id, ( SELECT auth.uid() AS uid)) AND ((is_internal_note = false) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff))));
ALTER POLICY "corr_messages_read" ON public."correspondence_messages"
  USING ((correspondence_thread_visible(thread_id, ( SELECT auth.uid() AS uid)) AND ((is_internal_note = false) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)) AND ((is_draft = false) OR (author_id = ( SELECT auth.uid() AS uid)) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff))));
ALTER POLICY "Read documents" ON public."documents" TO authenticated
  USING (((( SELECT auth.uid() AS uid) = uploaded_by) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "Upload documents" ON public."documents"
  WITH CHECK ((( SELECT auth.uid() AS uid) = uploaded_by));
ALTER POLICY "external_documents_insert_capability_gate" ON public."documents"
  WITH CHECK (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR ((uploaded_by = ( SELECT auth.uid() AS uid)) AND external_can_upload_document_ref(( SELECT auth.uid() AS uid), entity_type, entity_id))));
ALTER POLICY "external_documents_select_capability_gate" ON public."documents"
  USING (((NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR external_can_access_document_ref(( SELECT auth.uid() AS uid), entity_type, entity_id, 'can_view_status'::text) OR external_can_access_document_ref(( SELECT auth.uid() AS uid), entity_type, entity_id, 'can_submit_returns'::text) OR external_can_access_document_ref(( SELECT auth.uid() AS uid), entity_type, entity_id, 'can_submit_complaints'::text)));
ALTER POLICY "staff_responsibility_application_read" ON public."documents"
  USING (((entity_type IS NULL) OR (entity_type <> ALL (ARRAY['application'::text, 'pre_application'::text, 'post_application'::text])) OR application_within_responsibility(( SELECT auth.uid() AS uid), safe_uuid((entity_id)::text))));
ALTER POLICY "emc_read" ON public."entity_match_candidates"
  USING (( SELECT sec_has_permission(auth.uid(), 'entity_resolution'::text, 'view'::text) AS sec_has_permission));
ALTER POLICY "application requirement migration status readable" ON public."application_requirement_migration_status"
  USING ((( SELECT has_permission(auth.uid(), 'license_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'form_management'::text, 'view'::text) AS has_permission) OR ( SELECT has_permission(auth.uid(), 'regulatory_data_model'::text, 'view'::text) AS has_permission)));
ALTER POLICY "entity_registry_sync_states_read" ON public."entity_registry_sync_states"
  USING (( SELECT is_internal_staff(auth.uid()) AS is_internal_staff));
ALTER POLICY "sec_role_scopes_read" ON public."sec_role_scopes"
  USING (( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "license_action_form_configs_write" ON public."license_action_form_configs"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'manage_config'::text) AS has_permission)))
  WITH CHECK ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'application_management'::text, 'manage_config'::text) AS has_permission)));
ALTER POLICY "sec_crit01_internal_read" ON public."license_action_form_configs"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "sec_role_scope_values_read" ON public."sec_role_scope_values"
  USING (( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "sec_role_templates_read" ON public."sec_role_templates"
  USING (( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "sec_role_template_permissions_read" ON public."sec_role_template_permissions"
  USING (( SELECT has_permission(auth.uid(), 'role_management'::text, 'view'::text) AS has_permission));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_navigation_items"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "sec_crit01_internal_read" ON public."sec_scope_types"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff)));
ALTER POLICY "rd_read" ON public."return_definitions"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'view'::text) AS has_permission) OR (EXISTS ( SELECT 1
   FROM entity_reporting_obligations o
  WHERE ((o.return_definition_id = return_definitions.id) AND entity_membership_capability(( SELECT auth.uid() AS uid), o.entity_id, 'returns.view'::text))))));
ALTER POLICY "rdf_read" ON public."return_definition_forms"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'returns_management'::text, 'view'::text) AS has_permission)));
ALTER POLICY "compliance_returns_delete" ON public."compliance_returns"
  USING ((( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'compliance_management'::text, 'delete'::text) AS has_permission)));
ALTER POLICY "compliance_returns_insert" ON public."compliance_returns"
  WITH CHECK (((submitter_id = ( SELECT auth.uid() AS uid)) AND (( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR ( SELECT has_permission(auth.uid(), 'compliance_management'::text, 'create'::text) AS has_permission) OR ((on_behalf_of_licensee_id IS NOT NULL) AND (on_behalf_of_licensee_id IN ( SELECT ppoc_mapped_licensee_ids(( SELECT auth.uid() AS uid)) AS ppoc_mapped_licensee_ids)) AND ((license_id IS NULL) OR (license_id IN ( SELECT ppoc_accessible_license_ids(( SELECT auth.uid() AS uid)) AS ppoc_accessible_license_ids)))) OR (( SELECT has_external_role(auth.uid()) AS has_external_role) AND external_can_access_compliance_return_values(( SELECT auth.uid() AS uid), license_id, on_behalf_of_licensee_id, submitter_id, 'can_submit_returns'::text)))));
