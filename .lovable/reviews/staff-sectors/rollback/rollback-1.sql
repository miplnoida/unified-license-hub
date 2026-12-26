-- Rollback of the staff-sector draft (0331-0395) to the app at 0330. Generated from the live definitions, 24 Dec 2026.
-- Added routines, one table and five fields stay in place, unused: nothing recorded is lost.
SET LOCAL check_function_bodies = off;
-- rules, triggers and views
DROP POLICY "staff_responsibility_read" ON "public"."application_acknowledgements";
DROP POLICY "portal_users_own_records" ON "public"."application_ai_assessments";
DROP POLICY "staff_responsibility_read" ON "public"."application_ai_assessments";
DROP POLICY "portal_users_own_records" ON "public"."application_form_requirements";
DROP POLICY "staff_responsibility_read" ON "public"."application_form_requirements";
DROP POLICY "staff_responsibility_read" ON "public"."application_form_versions";
DROP POLICY "portal_users_own_records" ON "public"."application_fp_links";
DROP POLICY "staff_responsibility_read" ON "public"."application_fp_links";
DROP POLICY "staff_responsibility_read" ON "public"."application_legal_notes";
DROP POLICY "staff_responsibility_read" ON "public"."application_legal_referrals";
DROP POLICY "staff_responsibility_read" ON "public"."application_requirement_migration_status";
DROP POLICY "portal_users_no_delete" ON "public"."application_rfi_items";
DROP POLICY "portal_users_no_insert" ON "public"."application_rfi_items";
DROP POLICY "portal_users_no_update" ON "public"."application_rfi_items";
DROP POLICY "portal_users_no_delete" ON "public"."application_rfi_responses";
DROP POLICY "portal_users_no_insert" ON "public"."application_rfi_responses";
DROP POLICY "portal_users_no_update" ON "public"."application_rfi_responses";
DROP POLICY "portal_users_no_delete" ON "public"."application_rfis";
DROP POLICY "portal_users_no_insert" ON "public"."application_rfis";
DROP POLICY "portal_users_no_update" ON "public"."application_rfis";
DROP POLICY "staff_responsibility_read" ON "public"."application_rfis";
DROP POLICY "staff_responsibility_read" ON "public"."approval_actions";
DROP POLICY "case_regulator_boundary" ON "public"."audit_logs";
DROP POLICY "staff_function_open" ON "public"."complaint_correspondence";
DROP POLICY "staff_function_open" ON "public"."complaint_evidence";
DROP POLICY "staff_function_open" ON "public"."complaint_investigation_tasks";
DROP POLICY "staff_function_open" ON "public"."complaints";
DROP POLICY "return_follows_institution" ON "public"."compliance_returns";
DROP POLICY "return_follows_institution_delete" ON "public"."compliance_returns";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_actions";
DROP POLICY "staff_function_open" ON "public"."conduct_actions";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_ai_insights";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_alerts";
DROP POLICY "staff_function_open" ON "public"."conduct_alerts";
DROP POLICY "staff_function_open" ON "public"."conduct_closure_breaches";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_cluster_history";
DROP POLICY "staff_function_open" ON "public"."conduct_cluster_history";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_cluster_members";
DROP POLICY "staff_function_open" ON "public"."conduct_cluster_members";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_cluster_metrics";
DROP POLICY "staff_function_open" ON "public"."conduct_cluster_metrics";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_clusters";
DROP POLICY "staff_function_open" ON "public"."conduct_clusters";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_emerging_risk_records";
DROP POLICY "staff_function_open" ON "public"."conduct_emerging_risks";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_evidence";
DROP POLICY "staff_function_open" ON "public"."conduct_evidence";
DROP POLICY "staff_function_open" ON "public"."conduct_evidence_pack_exports";
DROP POLICY "staff_function_open" ON "public"."conduct_evidence_pack_versions";
DROP POLICY "staff_function_open" ON "public"."conduct_evidence_packs";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_findings";
DROP POLICY "staff_function_open" ON "public"."conduct_findings";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_intelligence_reports";
DROP POLICY "staff_function_open" ON "public"."conduct_interview_attachments";
DROP POLICY "staff_function_open" ON "public"."conduct_interview_participants";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_interviews";
DROP POLICY "staff_function_open" ON "public"."conduct_interviews";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_investigation_closures";
DROP POLICY "staff_function_open" ON "public"."conduct_investigation_closures";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_investigations";
DROP POLICY "staff_function_open" ON "public"."conduct_investigations";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_monitoring_results";
DROP POLICY "staff_function_open" ON "public"."conduct_monitoring_results";
DROP POLICY "staff_function_open" ON "public"."conduct_monitoring_reviews";
DROP POLICY "staff_function_open" ON "public"."conduct_monitoring_rule_runs";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_post_closure_monitoring";
DROP POLICY "staff_function_open" ON "public"."conduct_post_closure_monitoring";
DROP POLICY "staff_function_open" ON "public"."conduct_priority_runs";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_priority_scores";
DROP POLICY "staff_function_open" ON "public"."conduct_priority_scores";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_reporting_adopted_narratives";
DROP POLICY "staff_function_open" ON "public"."conduct_reporting_adopted_narratives";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_signal_alert_links";
DROP POLICY "staff_function_open" ON "public"."conduct_signal_alert_links";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_signal_events";
DROP POLICY "staff_function_open" ON "public"."conduct_signal_events";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_signal_evidence";
DROP POLICY "staff_function_open" ON "public"."conduct_signal_evidence";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_signal_history";
DROP POLICY "staff_function_open" ON "public"."conduct_signal_history";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_signal_sources";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_signals";
DROP POLICY "staff_function_open" ON "public"."conduct_signals";
DROP POLICY "case_regulator_boundary" ON "public"."conduct_supervision_annotations";
DROP POLICY "correspondence_dispatch_follows_record" ON "public"."correspondence_dispatches";
DROP POLICY "correspondence_follows_institution" ON "public"."correspondence_threads";
DROP POLICY "staff_responsibility_application_read" ON "public"."correspondence_threads";
DROP POLICY "staff_responsibility_read" ON "public"."decision_artifacts";
DROP POLICY "document_follows_record" ON "public"."document_groups";
DROP POLICY "document_follows_record" ON "public"."documents";
DROP POLICY "staff_responsibility_application_read" ON "public"."documents";
DROP POLICY "case_regulator_boundary" ON "public"."enforcement_actions";
DROP POLICY "staff_function_open" ON "public"."enforcement_actions";
DROP POLICY "staff_function_open" ON "public"."enforcement_appeals";
DROP POLICY "staff_function_open" ON "public"."enforcement_case_events";
DROP POLICY "staff_function_open" ON "public"."enforcement_compliance_evidence";
DROP POLICY "staff_function_open" ON "public"."enforcement_obligations";
DROP POLICY "staff_function_open" ON "public"."enforcement_penalty_payments";
DROP POLICY "staff_function_open" ON "public"."enforcement_representations";
DROP POLICY "staff_regulator_scope" ON "public"."entity_appointments";
DROP POLICY "staff_regulator_scope" ON "public"."entity_change_items";
DROP POLICY "staff_regulator_scope" ON "public"."entity_change_sets";
DROP POLICY "portal_users_own_records" ON "public"."entity_currency_profiles";
DROP POLICY "staff_function_open" ON "public"."entity_identity_resolution_events";
DROP POLICY "staff_regulator_scope" ON "public"."entity_relationships";
DROP POLICY "staff_function_open" ON "public"."entity_reporting_obligations";
DROP POLICY "case_regulator_boundary" ON "public"."entity_risk_state";
DROP POLICY "staff_function_open" ON "public"."entity_risk_state";
DROP POLICY "case_regulator_boundary" ON "public"."entity_risk_state_movement";
DROP POLICY "staff_function_open" ON "public"."entity_risk_state_movement";
DROP POLICY "staff_regulator_scope" ON "public"."entity_supervision_assignments";
DROP POLICY "staff_regulator_scope" ON "public"."entity_user_access";
DROP POLICY "staff_regulator_scope" ON "public"."entity_user_access_request_events";
DROP POLICY "staff_regulator_scope" ON "public"."entity_user_access_requests";
DROP POLICY "staff_regulator_scope" ON "public"."entity_user_memberships";
DROP POLICY "staff_function_open" ON "public"."examination_data_requests";
DROP POLICY "staff_function_open" ON "public"."examination_events";
DROP POLICY "staff_function_open" ON "public"."examination_exit_meetings";
DROP POLICY "staff_function_open" ON "public"."examination_findings";
DROP POLICY "staff_function_open" ON "public"."examination_origin";
DROP POLICY "staff_function_open" ON "public"."examination_reports";
DROP POLICY "staff_function_open" ON "public"."examination_scope_area";
DROP POLICY "staff_function_open" ON "public"."examination_scope_dimension";
DROP POLICY "staff_function_open" ON "public"."examination_scoping";
DROP POLICY "staff_function_open" ON "public"."examination_team_members";
DROP POLICY "staff_function_open" ON "public"."examination_workpapers";
DROP POLICY "case_regulator_boundary" ON "public"."examinations";
DROP POLICY "staff_function_open" ON "public"."examinations";
DROP POLICY "staff_responsibility_read" ON "public"."fee_assessment_lines";
DROP POLICY "staff_responsibility_read" ON "public"."fee_assessments";
DROP POLICY "staff_responsibility_read" ON "public"."fee_components";
DROP POLICY "staff_responsibility_read" ON "public"."fee_ledger_entries";
DROP POLICY "staff_responsibility_read" ON "public"."fee_payment_allocations";
DROP POLICY "document_follows_record" ON "public"."file_uploads";
DROP POLICY "staff_responsibility_application_read" ON "public"."file_uploads";
DROP POLICY "staff_function_open" ON "public"."financial_group_members";
DROP POLICY "staff_function_open" ON "public"."financial_groups";
DROP POLICY "staff_responsibility_application_read" ON "public"."form_responses";
DROP POLICY "portal_users_own_records" ON "public"."form_submission_values";
DROP POLICY "staff_function_open" ON "public"."fp_appeals";
DROP POLICY "staff_function_open" ON "public"."fp_assessments";
DROP POLICY "staff_function_open" ON "public"."fp_committee_decision_snapshots";
DROP POLICY "staff_function_open" ON "public"."fp_committee_members";
DROP POLICY "staff_function_open" ON "public"."fp_committee_recusals";
DROP POLICY "staff_function_open" ON "public"."fp_committee_votes";
DROP POLICY "staff_function_open" ON "public"."fp_committees";
DROP POLICY "staff_function_open" ON "public"."fp_condition_events";
DROP POLICY "staff_function_open" ON "public"."fp_condition_evidence";
DROP POLICY "staff_function_open" ON "public"."fp_conditions";
DROP POLICY "staff_function_open" ON "public"."fp_determinations";
DROP POLICY "staff_function_open" ON "public"."fp_findings";
DROP POLICY "staff_function_open" ON "public"."fp_individual_roles";
DROP POLICY "staff_function_open" ON "public"."fp_individuals";
DROP POLICY "staff_function_open" ON "public"."fp_manual_screening_tasks";
DROP POLICY "staff_function_open" ON "public"."fp_monitoring_events";
DROP POLICY "staff_function_open" ON "public"."fp_screening_runs";
DROP POLICY "staff_function_open" ON "public"."fp_task_evidence";
DROP POLICY "staff_function_open" ON "public"."group_consolidated_snapshots";
DROP POLICY "staff_function_open" ON "public"."group_consolidation_runs";
DROP POLICY "staff_function_open" ON "public"."group_ewi_alerts";
DROP POLICY "staff_function_open" ON "public"."group_risk_scores";
DROP POLICY "staff_function_open" ON "public"."inspection_findings";
DROP POLICY "case_regulator_boundary" ON "public"."inspections";
DROP POLICY "staff_function_open" ON "public"."inspections";
DROP POLICY "staff_function_open" ON "public"."intragroup_exposures";
DROP POLICY "staff_regulator_scope" ON "public"."license_actions";
DROP POLICY "portal_users_own_records" ON "public"."license_appeal_participation";
DROP POLICY "portal_users_own_records" ON "public"."license_appeals";
DROP POLICY "staff_responsibility_read" ON "public"."license_appeals";
DROP POLICY "staff_function_open" ON "public"."license_condition_evidence";
DROP POLICY "staff_regulator_scope" ON "public"."license_condition_evidence";
DROP POLICY "staff_regulator_scope" ON "public"."license_conditions";
DROP POLICY "staff_regulator_scope" ON "public"."license_decision_appeals";
DROP POLICY "staff_function_open" ON "public"."license_decisions";
DROP POLICY "staff_regulator_scope" ON "public"."license_decisions";
DROP POLICY "portal_users_own_records" ON "public"."license_expiry_sweep_runs";
DROP POLICY "staff_function_open" ON "public"."license_expiry_sweep_runs";
DROP POLICY "staff_regulator_scope" ON "public"."license_fee_assessments";
DROP POLICY "staff_function_open" ON "public"."license_lifecycle_matters";
DROP POLICY "staff_regulator_scope" ON "public"."license_lifecycle_matters";
DROP POLICY "staff_function_open" ON "public"."license_matter_notices";
DROP POLICY "staff_regulator_scope" ON "public"."license_matter_notices";
DROP POLICY "staff_function_open" ON "public"."license_matter_representations";
DROP POLICY "staff_regulator_scope" ON "public"."license_matter_representations";
DROP POLICY "staff_regulator_scope" ON "public"."license_renewals";
DROP POLICY "staff_regulator_scope" ON "public"."license_terms";
DROP POLICY "staff_regulator_scope" ON "public"."license_variation_items";
DROP POLICY "staff_regulator_scope" ON "public"."license_variations";
DROP POLICY "staff_regulator_scope" ON "public"."license_verification_cases";
DROP POLICY "staff_regulator_scope" ON "public"."license_verification_items";
DROP POLICY "portal_users_own_records" ON "public"."licensing_provisioning_outbox";
DROP POLICY "staff_responsibility_read" ON "public"."licensing_provisioning_outbox";
DROP POLICY "staff_function_open" ON "public"."onboarding_alert_signals";
DROP POLICY "staff_function_open" ON "public"."payment_oversight_events";
DROP POLICY "staff_function_open" ON "public"."payment_retail_volumes";
DROP POLICY "staff_function_open" ON "public"."payment_system_incidents";
DROP POLICY "staff_function_open" ON "public"."payment_system_operators";
DROP POLICY "staff_responsibility_read" ON "public"."payments";
DROP POLICY "staff_function_open" ON "public"."pfmi_assessments";
DROP POLICY "portal_users_own_records" ON "public"."post_license_acknowledgements";
DROP POLICY "staff_function_open" ON "public"."post_license_acknowledgements";
DROP POLICY "staff_responsibility_read" ON "public"."post_license_acknowledgements";
DROP POLICY "portal_users_own_records" ON "public"."post_license_effects";
DROP POLICY "staff_function_open" ON "public"."post_license_effects";
DROP POLICY "staff_responsibility_read" ON "public"."post_license_effects";
DROP POLICY "portal_users_own_records" ON "public"."post_license_fp_subject_links";
DROP POLICY "staff_responsibility_read" ON "public"."post_license_fp_subject_links";
DROP POLICY "case_regulator_boundary" ON "public"."prudential_action_events";
DROP POLICY "staff_function_open" ON "public"."prudential_action_events";
DROP POLICY "case_regulator_boundary" ON "public"."prudential_action_reminders";
DROP POLICY "case_regulator_boundary" ON "public"."prudential_action_responses";
DROP POLICY "staff_function_open" ON "public"."prudential_action_responses";
DROP POLICY "case_regulator_boundary" ON "public"."prudential_actions";
DROP POLICY "staff_function_open" ON "public"."prudential_actions";
DROP POLICY "case_regulator_boundary" ON "public"."prudential_assessment_component_ratings";
DROP POLICY "staff_function_open" ON "public"."prudential_assessment_component_ratings";
DROP POLICY "staff_function_open" ON "public"."prudential_assessment_components";
DROP POLICY "case_regulator_boundary" ON "public"."prudential_assessment_contributors";
DROP POLICY "case_regulator_boundary" ON "public"."prudential_assessments";
DROP POLICY "staff_function_open" ON "public"."prudential_assessments";
DROP POLICY "case_regulator_boundary" ON "public"."prudential_detection_runs";
DROP POLICY "staff_function_open" ON "public"."prudential_detection_runs";
DROP POLICY "case_regulator_boundary" ON "public"."prudential_escalations";
DROP POLICY "staff_function_open" ON "public"."prudential_escalations";
DROP POLICY "case_regulator_boundary" ON "public"."prudential_ewi_alerts";
DROP POLICY "staff_function_open" ON "public"."prudential_ewi_alerts";
DROP POLICY "case_regulator_boundary" ON "public"."prudential_risk_of_record";
DROP POLICY "staff_function_open" ON "public"."prudential_risk_of_record";
DROP POLICY "case_regulator_boundary" ON "public"."prudential_stress_events";
DROP POLICY "staff_function_open" ON "public"."prudential_stress_events";
DROP POLICY "staff_function_open" ON "public"."prudential_stress_scenario_contributors";
DROP POLICY "case_regulator_boundary" ON "public"."prudential_stress_scenario_runs";
DROP POLICY "staff_function_open" ON "public"."prudential_stress_scenario_runs";
DROP POLICY "staff_function_open" ON "public"."registration_journey_events";
DROP POLICY "staff_responsibility_read" ON "public"."registration_licensing_handoffs";
DROP POLICY "staff_function_open" ON "public"."registrations";
DROP POLICY "portal_users_own_records" ON "public"."regulated_establishment_events";
DROP POLICY "staff_function_open" ON "public"."regulated_establishment_events";
DROP POLICY "portal_users_own_records" ON "public"."regulated_establishments";
DROP POLICY "staff_function_open" ON "public"."regulated_establishments";
DROP POLICY "portal_users_own_records" ON "public"."regulatory_request_form_requirements";
DROP POLICY "portal_users_own_records" ON "public"."regulatory_team_members";
DROP POLICY "staff_function_open" ON "public"."reporting_periods";
DROP POLICY "case_regulator_boundary" ON "public"."resilience_arrangements";
DROP POLICY "case_regulator_boundary" ON "public"."resilience_incidents";
DROP POLICY "return_follows_institution" ON "public"."return_audit_log";
DROP POLICY "staff_function_open" ON "public"."return_audit_log";
DROP POLICY "return_follows_institution" ON "public"."return_calculated_ratios";
DROP POLICY "return_follows_institution" ON "public"."return_comments";
DROP POLICY "staff_function_open" ON "public"."return_comments";
DROP POLICY "return_follows_institution" ON "public"."return_consolidated_analysis";
DROP POLICY "staff_function_open" ON "public"."return_consolidated_analysis";
DROP POLICY "return_follows_institution" ON "public"."return_data_revisions";
DROP POLICY "staff_function_open" ON "public"."return_data_revisions";
DROP POLICY "return_follows_institution" ON "public"."return_documents";
DROP POLICY "staff_function_open" ON "public"."return_documents";
DROP POLICY "staff_function_open" ON "public"."return_due_dates";
DROP POLICY "return_follows_institution" ON "public"."return_edit_requests";
DROP POLICY "staff_function_open" ON "public"."return_edit_requests";
DROP POLICY "staff_function_open" ON "public"."return_filing_evidence";
DROP POLICY "staff_function_open" ON "public"."return_filing_extensions";
DROP POLICY "staff_function_open" ON "public"."return_filing_form_requirements";
DROP POLICY "staff_function_open" ON "public"."return_filing_requests";
DROP POLICY "staff_function_open" ON "public"."return_filing_validation_results";
DROP POLICY "staff_function_open" ON "public"."return_filing_versions";
DROP POLICY "staff_function_open" ON "public"."return_filings";
DROP POLICY "return_follows_institution" ON "public"."return_form_data";
DROP POLICY "staff_function_open" ON "public"."return_form_data";
DROP POLICY "staff_function_open" ON "public"."return_metric_values";
DROP POLICY "staff_function_open" ON "public"."return_notifications_log";
DROP POLICY "staff_function_open" ON "public"."return_overdue_events";
DROP POLICY "return_follows_institution" ON "public"."return_requests";
DROP POLICY "staff_function_open" ON "public"."return_requests";
DROP POLICY "staff_function_open" ON "public"."return_template_downloads";
DROP POLICY "case_regulator_boundary" ON "public"."return_threshold_breach_acknowledgements";
DROP POLICY "staff_function_open" ON "public"."return_threshold_breach_acknowledgements";
DROP POLICY "case_regulator_boundary" ON "public"."return_threshold_breaches";
DROP POLICY "return_follows_institution" ON "public"."return_threshold_breaches";
DROP POLICY "staff_function_open" ON "public"."return_threshold_breaches";
DROP POLICY "return_follows_institution" ON "public"."return_upload_attempts";
DROP POLICY "staff_function_open" ON "public"."return_upload_attempts";
DROP POLICY "portal_users_own_records" ON "public"."return_upload_imports";
DROP POLICY "return_follows_institution" ON "public"."return_upload_imports";
DROP POLICY "staff_function_open" ON "public"."return_upload_imports";
DROP POLICY "return_follows_institution" ON "public"."return_validation_run_log";
DROP POLICY "staff_function_open" ON "public"."return_validation_run_log";
DROP POLICY "return_follows_institution" ON "public"."returns_filed";
DROP POLICY "staff_function_open" ON "public"."returns_filed";
DROP POLICY "staff_responsibility_read" ON "public"."sla_stage_instances";
DROP POLICY "portal_users_own_records" ON "public"."staff_portfolio_scopes";
DROP POLICY "portal_users_own_records" ON "public"."staff_portfolios";
DROP POLICY "portal_users_own_records" ON "public"."sufficiency_determinations";
DROP POLICY "staff_responsibility_read" ON "public"."sufficiency_determinations";
DROP POLICY "staff_responsibility_read" ON "public"."sufficiency_evaluation_results";
DROP POLICY "staff_responsibility_read" ON "public"."sufficiency_evaluations";
DROP POLICY "staff_responsibility_read" ON "public"."sufficiency_overrides";
DROP POLICY "case_regulator_boundary" ON "public"."supervisory_assessment";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_approval_decision";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_assignment";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_calculation";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_calculation_history";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_calculation_override";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_calculation_run";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_dimension";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_dimension_evidence";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_event";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_evidence_basis";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_evidence_exception";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_fact";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_question_evidence";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_question_plan";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_question_plan_override";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_question_response";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_review_challenge";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_review_round";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_risk_publication";
DROP POLICY "staff_function_open" ON "public"."supervisory_assessment_signal";
DROP POLICY "case_regulator_boundary" ON "public"."supervisory_attention";
DROP POLICY "staff_function_open" ON "public"."supervisory_attention";
DROP POLICY "case_regulator_boundary" ON "public"."supervisory_attention_origin";
DROP POLICY "staff_function_open" ON "public"."supervisory_attention_origin";
DROP POLICY "staff_function_open" ON "public"."supervisory_calculation_event";
DROP POLICY "case_regulator_boundary" ON "public"."supervisory_consequence_decision";
DROP POLICY "staff_function_open" ON "public"."supervisory_consequence_decision";
DROP POLICY "staff_function_open" ON "public"."supervisory_detector_run";
DROP POLICY "staff_function_open" ON "public"."supervisory_domain_perimeter";
DROP POLICY "case_regulator_boundary" ON "public"."supervisory_finding";
DROP POLICY "staff_function_open" ON "public"."supervisory_finding";
DROP POLICY "staff_function_open" ON "public"."supervisory_finding_event";
DROP POLICY "case_regulator_boundary" ON "public"."supervisory_intervention";
DROP POLICY "staff_function_open" ON "public"."supervisory_intervention";
DROP POLICY "case_regulator_boundary" ON "public"."supervisory_outcome_evaluation";
DROP POLICY "case_regulator_boundary" ON "public"."supervisory_plan";
DROP POLICY "staff_function_open" ON "public"."supervisory_plan";
DROP POLICY "case_regulator_boundary" ON "public"."supervisory_plan_assessment";
DROP POLICY "staff_function_open" ON "public"."supervisory_plan_assessment";
DROP POLICY "case_regulator_boundary" ON "public"."supervisory_reassessment_requirement";
DROP POLICY "staff_function_open" ON "public"."supervisory_reassessment_requirement";
DROP POLICY "case_regulator_boundary" ON "public"."supervisory_remediation_action";
DROP POLICY "staff_function_open" ON "public"."supervisory_remediation_action";
DROP POLICY "staff_function_open" ON "public"."supervisory_remediation_event";
DROP POLICY "staff_function_open" ON "public"."supervisory_remediation_validation";
DROP POLICY "staff_function_open" ON "public"."supervisory_residual_acceptance";
DROP POLICY "staff_function_open" ON "public"."supervisory_risk_monitoring_decision";
DROP POLICY "case_regulator_boundary" ON "public"."supervisory_signal";
DROP POLICY "staff_function_open" ON "public"."supervisory_signal";
DROP POLICY "case_regulator_boundary" ON "public"."supervisory_signal_review";
DROP POLICY "staff_function_open" ON "public"."thematic_review_actions";
DROP POLICY "staff_function_open" ON "public"."thematic_review_entities";
DROP POLICY "staff_function_open" ON "public"."thematic_review_evidence";
DROP POLICY "staff_function_open" ON "public"."thematic_review_findings";
DROP POLICY "staff_function_open" ON "public"."thematic_review_letters";
DROP POLICY "staff_function_open" ON "public"."thematic_review_reports";
DROP POLICY "staff_function_open" ON "public"."thematic_review_status_history";
DROP POLICY "staff_function_open" ON "public"."thematic_reviews";
DROP POLICY "staff_responsibility_read" ON "public"."twinpeaks_clearances";
DROP POLICY "staff_responsibility_read" ON "public"."twinpeaks_disagreements";
DROP POLICY "staff_responsibility_scope" ON "public"."workflow_instances";
DROP POLICY "correspondence_file_delete_scope" ON "storage"."objects";
DROP POLICY "staff_regulator_scope_access_letters" ON "storage"."objects";
DROP POLICY "staff_regulator_scope_certificates" ON "storage"."objects";
DROP POLICY "staff_regulator_scope_change_evidence" ON "storage"."objects";
DROP POLICY "staff_responsibility_correspondence" ON "storage"."objects";
DROP POLICY "staff_responsibility_payment_documents" ON "storage"."objects";
DROP POLICY "applications_read" ON "public"."applications";
DROP POLICY "approval_steps_read" ON "public"."approval_steps";
DROP POLICY "approval_steps_write" ON "public"."approval_steps";
DROP POLICY "doc_groups_update_own_or_staff" ON "public"."document_groups";
DROP POLICY "doc_versions_update_via_group" ON "public"."document_versions";
DROP POLICY "external_file_uploads_select_capability_gate" ON "public"."file_uploads";
DROP POLICY "licensees_read" ON "public"."licensees";
DROP POLICY "licenses_read" ON "public"."licenses";
DROP POLICY "workflow_instances_read" ON "public"."workflow_instances";
DROP POLICY "workflow_instances_write" ON "public"."workflow_instances";
DROP POLICY "return_uploads_read" ON "storage"."objects";
DROP TRIGGER "aa_staff_responsibility_guard" ON "public"."application_ai_assessments";
DROP TRIGGER "aa_staff_responsibility_guard" ON "public"."application_form_requirements";
DROP TRIGGER "aa_staff_responsibility_guard" ON "public"."application_fp_links";
DROP TRIGGER "aa_staff_responsibility_guard" ON "public"."application_legal_notes";
DROP TRIGGER "aa_staff_responsibility_guard" ON "public"."application_legal_referrals";
DROP TRIGGER "aa_staff_responsibility_guard" ON "public"."application_rfis";
DROP TRIGGER "aa_staff_responsibility_guard" ON "public"."applications";
DROP TRIGGER "aa_staff_responsibility_guard" ON "public"."approval_actions";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_allegations";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_closure_reviews";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_contact_preferences";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_correspondence";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_escalation_cases";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_escalation_log";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_evidence";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_intake_details";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_investigation_plans";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_investigation_tasks";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_jurisdiction_assessments";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_jurisdiction_factors";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_jurisdiction_info_requests";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_outcomes";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_parties";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_reconsiderations";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_redress";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_referrals";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_representations";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_respondents";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_rfis";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_triage_evaluations";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaint_vulnerability_assessments";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."complaints";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_actions";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_alerts";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_cluster_members";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_clusters";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_emerging_risk_records";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_evidence";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_findings";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_intelligence_reports";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_interviews";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_investigation_closures";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_investigations";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_monitoring_results";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_post_closure_monitoring";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_signal_alert_links";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_signal_events";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_signal_evidence";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_signal_sources";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_signals";
DROP TRIGGER "aa_conduct_record_write_guard" ON "public"."conduct_supervision_annotations";
DROP TRIGGER "trg_correspondence_attachment_work_guard" ON "public"."correspondence_attachments";
DROP TRIGGER "trg_correspondence_message_work_guard" ON "public"."correspondence_messages";
DROP TRIGGER "trg_correspondence_scope_guard" ON "public"."correspondence_threads";
DROP TRIGGER "trg_supervision_write_guard" ON "public"."enforcement_actions";
DROP TRIGGER "institution_regulator_guard" ON "public"."entity_change_sets";
DROP TRIGGER "institution_regulator_guard" ON "public"."entity_identifiers";
DROP TRIGGER "trg_supervision_write_guard" ON "public"."examinations";
DROP TRIGGER "license_regulator_guard" ON "public"."license_conditions";
DROP TRIGGER "license_regulator_guard" ON "public"."license_decision_appeals";
DROP TRIGGER "license_regulator_guard" ON "public"."license_decisions";
DROP TRIGGER "license_regulator_guard" ON "public"."license_fee_assessments";
DROP TRIGGER "license_regulator_guard" ON "public"."license_lifecycle_matters";
DROP TRIGGER "license_regulator_guard" ON "public"."license_matter_notices";
DROP TRIGGER "license_regulator_guard" ON "public"."license_matter_representations";
DROP TRIGGER "license_regulator_guard" ON "public"."license_renewals";
DROP TRIGGER "trg_license_renewal_second_officer" ON "public"."license_renewals";
DROP TRIGGER "license_regulator_guard" ON "public"."license_variations";
DROP TRIGGER "license_regulator_guard" ON "public"."license_verification_cases";
DROP TRIGGER "institution_regulator_guard" ON "public"."licensees";
DROP TRIGGER "license_regulator_guard" ON "public"."licenses";
DROP TRIGGER "trg_supervision_write_guard" ON "public"."prudential_actions";
DROP TRIGGER "trg_prudential_assessment_period" ON "public"."prudential_assessments";
DROP TRIGGER "trg_supervision_write_guard" ON "public"."prudential_assessments";
DROP TRIGGER "trg_supervision_write_guard" ON "public"."prudential_escalations";
DROP TRIGGER "staff_scope_continuity" ON "public"."staff_portfolio_scopes";
DROP TRIGGER "trg_staff_scope_serial" ON "public"."staff_portfolio_scopes";
DROP TRIGGER "staff_portfolio_continuity" ON "public"."staff_portfolios";
DROP TRIGGER "trg_staff_portfolio_existing_guard" ON "public"."staff_portfolios";
DROP TRIGGER "trg_staff_responsibility_serial" ON "public"."staff_portfolios";
DROP TRIGGER "aa_staff_responsibility_guard" ON "public"."sufficiency_determinations";
DROP TRIGGER "trg_supervision_write_guard" ON "public"."supervisory_attention";
DROP TRIGGER "trg_supervision_write_guard" ON "public"."supervisory_finding";
DROP TRIGGER "trg_supervision_write_guard" ON "public"."supervisory_intervention";
DROP TRIGGER "trg_supervision_write_guard" ON "public"."supervisory_plan";
DROP TRIGGER "trg_supervision_write_guard" ON "public"."supervisory_plan_assessment";
DROP TRIGGER "trg_supervision_write_guard" ON "public"."supervisory_plan_change";
DROP TRIGGER "trg_supervision_write_guard" ON "public"."supervisory_plan_item";
DROP TRIGGER "trg_supervision_write_guard" ON "public"."supervisory_remediation_action";
CREATE OR REPLACE VIEW public.supervisory_work_item WITH (security_invoker=true) AS
 SELECT ((s.work_type || ':'::text) || (s.source_id)::text) AS work_key,
    s.work_type,
    wt.label AS work_type_label,
    wt.decision_point,
    s.source_object,
    s.source_id,
    s.reference,
    s.title,
    s.domain_code,
    s.entity_id,
    l.name AS entity_name,
    s.source_status,
    s.work_state,
    s.opened_at,
    s.due_date,
    ((s.due_date IS NOT NULL) AND (s.due_date < CURRENT_DATE)) AS is_overdue,
    ((s.due_date IS NOT NULL) AND (s.due_date >= CURRENT_DATE) AND (s.due_date <= (CURRENT_DATE + '7 days'::interval))) AS is_due_soon,
        CASE upper(COALESCE(s.raw_priority, ''::text))
            WHEN 'CRITICAL'::text THEN 'CRITICAL'::text
            WHEN 'SEVERE'::text THEN 'CRITICAL'::text
            WHEN 'URGENT'::text THEN 'CRITICAL'::text
            WHEN 'HIGH'::text THEN 'HIGH'::text
            WHEN 'MEDIUM'::text THEN 'MEDIUM'::text
            WHEN 'MODERATE'::text THEN 'MEDIUM'::text
            WHEN 'NORMAL'::text THEN 'MEDIUM'::text
            WHEN 'LOW'::text THEN 'LOW'::text
            WHEN 'ROUTINE'::text THEN 'ROUTINE'::text
            ELSE 'MEDIUM'::text
        END AS priority,
    s.maker_id,
    s.owner_id AS record_owner_id,
    s.team_id AS record_team_id,
    COALESCE(asg.assigned_to, s.owner_id) AS effective_owner_id,
    COALESCE(asg.assigned_team, s.team_id) AS effective_team_id,
    ((COALESCE(asg.assigned_to, s.owner_id) IS NULL) AND (COALESCE(asg.assigned_team, s.team_id) IS NULL)) AS is_unassigned,
    asg.assigned_to AS overlay_assigned_to,
    asg.assigned_team AS overlay_assigned_team,
    asg.note AS assignment_note,
        CASE s.work_type
            WHEN 'ASSESSMENT_DRAFTING'::text THEN
            CASE
                WHEN (s.domain_code = 'AML_CFT'::text) THEN ('/supervision/aml/assessments/'::text || (s.source_id)::text)
                ELSE ('/prudential/assessments/'::text || (s.source_id)::text)
            END
            WHEN 'ASSESSMENT_APPROVAL'::text THEN
            CASE
                WHEN (s.domain_code = 'AML_CFT'::text) THEN ('/supervision/aml/assessments/'::text || (s.source_id)::text)
                ELSE ('/prudential/assessments/'::text || (s.source_id)::text)
            END
            WHEN 'ATTENTION_PRIORITY_CONFIRMATION'::text THEN ('/conduct/attention/'::text || (s.source_id)::text)
            WHEN 'ATTENTION_DISPOSITION'::text THEN ('/conduct/attention/'::text || (s.source_id)::text)
            WHEN 'PLAN_APPROVAL'::text THEN ('/conduct/plans/'::text || (s.source_id)::text)
            WHEN 'PLAN_ITEM_DELIVERY'::text THEN ('/conduct/plans/'::text || (s.source_id)::text)
            WHEN 'INTERVENTION_DECISION'::text THEN ('/conduct/interventions/'::text || (s.source_id)::text)
            WHEN 'INTERVENTION_DELIVERY'::text THEN ('/conduct/interventions/'::text || (s.source_id)::text)
            WHEN 'EXAMINATION_STAGE_DECISION'::text THEN ('/supervision/examinations/'::text || (s.source_id)::text)
            WHEN 'EXAMINATION_DATA_REQUEST'::text THEN ('/supervision/examinations/'::text || (s.source_id)::text)
            WHEN 'FINDING_ISSUANCE'::text THEN ('/supervision/findings/'::text || (s.source_id)::text)
            WHEN 'FINDING_RESPONSE_REVIEW'::text THEN ('/supervision/findings/'::text || (s.source_id)::text)
            WHEN 'REMEDIATION_DECISION'::text THEN COALESCE(((('/supervision/findings/'::text || (ra.finding_id)::text) || '?action='::text) || (s.source_id)::text), '/my-work'::text)
            WHEN 'REMEDIATION_DELIVERY'::text THEN COALESCE(((('/supervision/findings/'::text || (ra.finding_id)::text) || '?action='::text) || (s.source_id)::text), '/my-work'::text)
            WHEN 'REASSESSMENT_FULFILMENT'::text THEN
            CASE
                WHEN (s.entity_id IS NOT NULL) THEN ('/entities/'::text || (s.entity_id)::text)
                ELSE '/my-work'::text
            END
            WHEN 'ESCALATION_RESPONSE'::text THEN '/admin/escalations'::text
            WHEN 'ENFORCEMENT_REFERRAL_REVIEW'::text THEN ('/enforcement/'::text || (s.source_id)::text)
            WHEN 'APPLICATION_ASSESSMENT'::text THEN ('/licensing/applications/'::text || (s.source_id)::text)
            WHEN 'COMPLAINT_HANDLING'::text THEN ('/complaints/'::text || (s.source_id)::text)
            WHEN 'COMPLAINT_INVESTIGATION_TASK'::text THEN '/complaints'::text
            WHEN 'PROVIDER_SUBMISSION_ACCEPTANCE'::text THEN ('/admin/people-access?provider_package='::text || (s.source_id)::text)
            ELSE '/my-work'::text
        END AS route,
    wt.sort_order
   FROM ((((supervisory_work_item_source s
     JOIN supervisory_work_type wt ON (((wt.code = s.work_type) AND wt.is_active)))
     LEFT JOIN supervisory_work_assignment asg ON ((asg.work_key = ((s.work_type || ':'::text) || (s.source_id)::text))))
     LEFT JOIN licensees l ON ((l.id = s.entity_id)))
     LEFT JOIN supervisory_remediation_action ra ON (((s.work_type = ANY (ARRAY['REMEDIATION_DECISION'::text, 'REMEDIATION_DELIVERY'::text])) AND (ra.id = s.source_id))));
CREATE OR REPLACE VIEW public.v_application_case_state WITH (security_invoker=true) AS
 WITH base AS (
         SELECT a.id,
            a.application_number,
            a.applicant_id,
            a.entity_id,
            a.license_type,
            a.status,
            a.regulator_id,
            a.submitted_at,
            a.created_at,
            a.updated_at,
            a.priority,
            a.priority_reason,
            a.priority_set_at,
            a.priority_set_by,
            a.assigned_to,
            a.sufficiency_status,
            a.approved_at,
            a.rejected_at,
            a.cancelled_at,
            a.data,
            wi.id AS workflow_instance_id,
            wi.workflow_id,
            wi.started_at AS workflow_started_at,
            wi.paused_at,
            wi.resumed_at,
            wi.total_pause_seconds,
            wi.assigned_role,
            wi.status AS workflow_status,
            st.id AS current_step_id,
            st.name AS current_step_name,
            st.step_order AS current_step_order,
            st.is_terminal AS current_step_is_terminal,
            st.sla_hours AS current_step_sla_hours,
            st.sla_warning_threshold_percent,
            application_open_rfi_count(a.id) AS open_rfi_count,
            application_rfi_pauses_sla(a.id) AS rfi_pauses_sla,
            ( SELECT (count(*))::integer AS count
                   FROM licenses l
                  WHERE (l.application_id = a.id)) AS license_count,
            ( SELECT l.id
                   FROM licenses l
                  WHERE (l.application_id = a.id)
                 LIMIT 1) AS license_id
           FROM ((applications a
             LEFT JOIN workflow_instances wi ON (((wi.entity_type = 'application'::text) AND (wi.entity_id = a.id) AND (wi.status = ANY (ARRAY['active'::text, 'paused'::text])))))
             LEFT JOIN approval_steps st ON ((st.id = wi.current_step_id)))
        ), derived AS (
         SELECT b.id,
            b.application_number,
            b.applicant_id,
            b.entity_id,
            b.license_type,
            b.status,
            b.regulator_id,
            b.submitted_at,
            b.created_at,
            b.updated_at,
            b.priority,
            b.priority_reason,
            b.priority_set_at,
            b.priority_set_by,
            b.assigned_to,
            b.sufficiency_status,
            b.approved_at,
            b.rejected_at,
            b.cancelled_at,
            b.data,
            b.workflow_instance_id,
            b.workflow_id,
            b.workflow_started_at,
            b.paused_at,
            b.resumed_at,
            b.total_pause_seconds,
            b.assigned_role,
            b.workflow_status,
            b.current_step_id,
            b.current_step_name,
            b.current_step_order,
            b.current_step_is_terminal,
            b.current_step_sla_hours,
            b.sla_warning_threshold_percent,
            b.open_rfi_count,
            b.rfi_pauses_sla,
            b.license_count,
            b.license_id,
            COALESCE(app_actor_display_name(b.applicant_id), 'Unknown'::text) AS applicant_name,
            app_applicant_org_name(b.applicant_id) AS applicant_org,
            app_actor_display_name(b.assigned_to) AS owner_name,
            ( SELECT lic.name
                   FROM licensees lic
                  WHERE (lic.id = b.entity_id)) AS entity_name,
                CASE
                    WHEN ((COALESCE((b.data ->> 'application_category'::text), ''::text) = 'post_license'::text) OR (b.data ? 'licensee_id'::text)) THEN 'POST_LICENCE'::text
                    ELSE 'PRE_LICENCE'::text
                END AS application_category,
            COALESCE((b.current_step_sla_hours)::numeric, licensing_default_sla_hours()) AS sla_hours,
            COALESCE(b.workflow_started_at, b.submitted_at) AS sla_started_at,
            (b.status = ANY (ARRAY['approved'::text, 'rejected'::text, 'withdrawn'::text, 'cancelled'::text])) AS is_terminal
           FROM base b
        ), timed AS (
         SELECT d.id,
            d.application_number,
            d.applicant_id,
            d.entity_id,
            d.license_type,
            d.status,
            d.regulator_id,
            d.submitted_at,
            d.created_at,
            d.updated_at,
            d.priority,
            d.priority_reason,
            d.priority_set_at,
            d.priority_set_by,
            d.assigned_to,
            d.sufficiency_status,
            d.approved_at,
            d.rejected_at,
            d.cancelled_at,
            d.data,
            d.workflow_instance_id,
            d.workflow_id,
            d.workflow_started_at,
            d.paused_at,
            d.resumed_at,
            d.total_pause_seconds,
            d.assigned_role,
            d.workflow_status,
            d.current_step_id,
            d.current_step_name,
            d.current_step_order,
            d.current_step_is_terminal,
            d.current_step_sla_hours,
            d.sla_warning_threshold_percent,
            d.open_rfi_count,
            d.rfi_pauses_sla,
            d.license_count,
            d.license_id,
            d.applicant_name,
            d.applicant_org,
            d.owner_name,
            d.entity_name,
            d.application_category,
            d.sla_hours,
            d.sla_started_at,
            d.is_terminal,
                CASE
                    WHEN ((d.sla_started_at IS NOT NULL) AND (d.sla_hours IS NOT NULL) AND (d.sla_hours > (0)::numeric)) THEN ((d.sla_started_at + ((d.sla_hours)::double precision * '01:00:00'::interval)) + ((COALESCE(d.total_pause_seconds, 0))::double precision * '00:00:01'::interval))
                    ELSE NULL::timestamp with time zone
                END AS sla_due_at,
            (((d.paused_at IS NOT NULL) AND (d.resumed_at IS NULL)) OR COALESCE(d.rfi_pauses_sla, false)) AS sla_paused
           FROM derived d
        ), staged AS (
         SELECT t.id,
            t.application_number,
            t.applicant_id,
            t.entity_id,
            t.license_type,
            t.status,
            t.regulator_id,
            t.submitted_at,
            t.created_at,
            t.updated_at,
            t.priority,
            t.priority_reason,
            t.priority_set_at,
            t.priority_set_by,
            t.assigned_to,
            t.sufficiency_status,
            t.approved_at,
            t.rejected_at,
            t.cancelled_at,
            t.data,
            t.workflow_instance_id,
            t.workflow_id,
            t.workflow_started_at,
            t.paused_at,
            t.resumed_at,
            t.total_pause_seconds,
            t.assigned_role,
            t.workflow_status,
            t.current_step_id,
            t.current_step_name,
            t.current_step_order,
            t.current_step_is_terminal,
            t.current_step_sla_hours,
            t.sla_warning_threshold_percent,
            t.open_rfi_count,
            t.rfi_pauses_sla,
            t.license_count,
            t.license_id,
            t.applicant_name,
            t.applicant_org,
            t.owner_name,
            t.entity_name,
            t.application_category,
            t.sla_hours,
            t.sla_started_at,
            t.is_terminal,
            t.sla_due_at,
            t.sla_paused,
                CASE
                    WHEN (t.status = 'draft'::text) THEN 'PREPARATION'::text
                    WHEN ((t.status = 'approved'::text) AND (t.license_count > 0)) THEN 'CLOSED'::text
                    WHEN (t.status = 'approved'::text) THEN 'AUTHORISATION'::text
                    WHEN (t.status = ANY (ARRAY['rejected'::text, 'withdrawn'::text, 'cancelled'::text])) THEN 'CLOSED'::text
                    WHEN ((t.open_rfi_count > 0) OR (t.status = ANY (ARRAY['query_raised'::text, 'resubmission_requested'::text, 'info_requested'::text, 'returned_for_correction'::text, 'awaiting_applicant'::text]))) THEN 'AWAITING_APPLICANT'::text
                    WHEN COALESCE(t.current_step_is_terminal, false) THEN 'DECISION'::text
                    WHEN ((t.status = 'submitted'::text) AND (t.sufficiency_status IS NULL)) THEN 'SUBMITTED_INTAKE'::text
                    WHEN (COALESCE(t.sufficiency_status, 'pending'::text) = ANY (ARRAY['pending'::text, 'in_progress'::text])) THEN 'SUFFICIENCY_REVIEW'::text
                    ELSE 'REGULATORY_REVIEW'::text
                END AS stage,
                CASE
                    WHEN t.is_terminal THEN NULL::text
                    WHEN (t.status = 'draft'::text) THEN 'applicant'::text
                    WHEN ((t.open_rfi_count > 0) OR (t.status = ANY (ARRAY['query_raised'::text, 'resubmission_requested'::text, 'info_requested'::text, 'returned_for_correction'::text, 'awaiting_applicant'::text]))) THEN 'applicant'::text
                    ELSE 'regulator'::text
                END AS waiting_on,
                CASE
                    WHEN (t.is_terminal OR (t.sla_due_at IS NULL)) THEN 'unknown'::text
                    WHEN t.sla_paused THEN 'paused'::text
                    WHEN (now() > t.sla_due_at) THEN 'breached'::text
                    WHEN (now() > (t.sla_due_at - ((((t.sla_hours * ((100 - COALESCE(t.sla_warning_threshold_percent, 80)))::numeric) / 100.0))::double precision * '01:00:00'::interval))) THEN 'due_soon'::text
                    ELSE 'on_track'::text
                END AS sla_state
           FROM timed t
        )
 SELECT id,
    application_number,
    applicant_id,
    applicant_name,
    applicant_org,
    entity_id,
    entity_name,
    application_category,
    license_type,
    regulator_id,
    stage,
    replace(initcap(replace(stage, '_'::text, ' '::text)), 'Rfi'::text, 'RFI'::text) AS stage_label,
    status,
    initcap(replace(status, '_'::text, ' '::text)) AS status_label,
    assigned_to AS owner_user_id,
    owner_name,
    assigned_role AS team,
        CASE
            WHEN ((priority_set_at IS NOT NULL) OR (NULLIF(btrim(COALESCE(priority_reason, ''::text)), ''::text) IS NOT NULL)) THEN
            CASE priority
                WHEN 1 THEN 'critical'::text
                WHEN 2 THEN 'high'::text
                WHEN 4 THEN 'low'::text
                WHEN 5 THEN 'deferred'::text
                ELSE 'medium'::text
            END
            WHEN (sla_state = 'breached'::text) THEN 'critical'::text
            WHEN (sla_state = 'due_soon'::text) THEN 'high'::text
            WHEN (waiting_on = 'applicant'::text) THEN 'low'::text
            ELSE 'medium'::text
        END AS priority,
        CASE
            WHEN ((priority_set_at IS NOT NULL) OR (NULLIF(btrim(COALESCE(priority_reason, ''::text)), ''::text) IS NOT NULL)) THEN COALESCE(NULLIF(btrim(COALESCE(priority_reason, ''::text)), ''::text), 'Set by officer'::text)
            WHEN (sla_state = 'breached'::text) THEN 'Service level breached'::text
            WHEN (sla_state = 'due_soon'::text) THEN 'Service level due soon'::text
            WHEN (waiting_on = 'applicant'::text) THEN 'Waiting on applicant'::text
            ELSE 'Normal'::text
        END AS priority_reason,
        CASE
            WHEN ((priority_set_at IS NOT NULL) OR (NULLIF(btrim(COALESCE(priority_reason, ''::text)), ''::text) IS NOT NULL)) THEN 'MANUAL_OVERRIDE'::text
            WHEN (sla_state = ANY (ARRAY['breached'::text, 'due_soon'::text])) THEN 'SLA'::text
            WHEN (waiting_on = 'applicant'::text) THEN 'WORKFLOW'::text
            ELSE 'NORMAL'::text
        END AS priority_source,
    priority AS manual_priority,
    sla_due_at,
    sla_state,
    sla_hours,
    waiting_on,
    sufficiency_status,
    open_rfi_count,
    workflow_instance_id,
    workflow_id,
    current_step_id,
    current_step_name,
    current_step_order,
    current_step_is_terminal,
    license_id,
    license_count,
    is_terminal,
    submitted_at,
    created_at,
    GREATEST(updated_at, COALESCE(submitted_at, created_at)) AS last_activity_at,
    ('/applications/'::text || id) AS canonical_href
   FROM staged s;
CREATE POLICY "doc_groups_update_own_or_staff" ON "public"."document_groups" AS PERMISSIVE FOR UPDATE TO authenticated USING (((owner_id = auth.uid()) OR is_doc_staff(auth.uid()))) WITH CHECK (((owner_id = auth.uid()) OR is_doc_staff(auth.uid())));
CREATE POLICY "doc_versions_update_via_group" ON "public"."document_versions" AS PERMISSIVE FOR UPDATE TO authenticated USING ((EXISTS ( SELECT 1
   FROM document_groups g
  WHERE ((g.id = document_versions.group_id) AND ((g.owner_id = auth.uid()) OR is_doc_staff(auth.uid())))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM document_groups g
  WHERE ((g.id = document_versions.group_id) AND ((g.owner_id = auth.uid()) OR is_doc_staff(auth.uid()))))));
CREATE POLICY "approval_steps_read" ON "public"."approval_steps" AS PERMISSIVE FOR SELECT TO authenticated USING (can_read_approval_config(auth.uid()));
CREATE POLICY "approval_steps_write" ON "public"."approval_steps" AS PERMISSIVE FOR ALL TO authenticated USING (can_mutate_approval_config(auth.uid())) WITH CHECK (can_mutate_approval_config(auth.uid()));
CREATE POLICY "workflow_instances_read" ON "public"."workflow_instances" AS PERMISSIVE FOR SELECT TO authenticated USING (can_read_workflow_instance(auth.uid(), entity_id));
CREATE POLICY "workflow_instances_write" ON "public"."workflow_instances" AS PERMISSIVE FOR ALL TO authenticated USING ((can_act_on_approval(auth.uid()) OR can_mutate_approval_config(auth.uid()))) WITH CHECK ((can_act_on_approval(auth.uid()) OR can_mutate_approval_config(auth.uid())));
CREATE POLICY "external_file_uploads_select_capability_gate" ON "public"."file_uploads" AS PERMISSIVE FOR SELECT TO authenticated USING (((NOT has_external_role(auth.uid())) OR external_can_access_document_ref(auth.uid(), entity_type, safe_uuid(entity_id), 'can_view_status'::text) OR external_can_access_document_ref(auth.uid(), entity_type, safe_uuid(entity_id), 'can_submit_returns'::text) OR external_can_access_document_ref(auth.uid(), entity_type, safe_uuid(entity_id), 'can_submit_complaints'::text) OR ((lower(COALESCE(entity_type, ''::text)) = ANY (ARRAY['rfi_response'::text, 'application_rfi_response'::text, 'rfi'::text, 'application_rfi'::text])) AND external_can_upload_document_ref(auth.uid(), entity_type, safe_uuid(entity_id)))));
CREATE POLICY "return_uploads_read" ON "storage"."objects" AS PERMISSIVE FOR SELECT TO authenticated USING (((bucket_id = 'return-uploads'::text) AND ((owner = auth.uid()) OR is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'returns_management'::text, 'view_all_entities'::text) OR (EXISTS ( SELECT 1
   FROM return_upload_attempts a
  WHERE ((a.storage_path = objects.name) AND ((a.uploaded_by = auth.uid()) OR ((a.return_id IS NOT NULL) AND can_read_return_filed(auth.uid(), a.return_id)))))) OR (EXISTS ( SELECT 1
   FROM return_documents d
  WHERE ((d.file_path = objects.name) AND can_read_return_filed(auth.uid(), d.return_id)))))));
CREATE POLICY "applications_read" ON "public"."applications" AS PERMISSIVE FOR SELECT TO authenticated USING ((( SELECT application_read_all(( SELECT auth.uid() AS uid)) AS application_read_all) OR can_read_application(( SELECT auth.uid() AS uid), id)));
CREATE POLICY "licensees_read" ON "public"."licensees" AS PERMISSIVE FOR SELECT TO authenticated USING ((( SELECT licensee_read_all(( SELECT auth.uid() AS uid)) AS licensee_read_all) OR can_read_licensee(( SELECT auth.uid() AS uid), id)));
CREATE POLICY "licenses_read" ON "public"."licenses" AS PERMISSIVE FOR SELECT TO authenticated USING ((( SELECT license_read_all(( SELECT auth.uid() AS uid)) AS license_read_all) OR can_read_license(( SELECT auth.uid() AS uid), id)));
GRANT EXECUTE ON FUNCTION public.complaint_triage_inputs(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.entity_attach_license(uuid,uuid,boolean,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.entity_create_local(text,jsonb,uuid,text,text,uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.entity_resolution_finalise(uuid,text,uuid,uuid,uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.license_recipients_for_holder(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.perform_return_workflow_transition(uuid,uuid,uuid,text,text,uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.returns_obligation_scope(uuid) TO authenticated;
ALTER FUNCTION public.get_application_list_stats(uuid, uuid) SECURITY DEFINER;
