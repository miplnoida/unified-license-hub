# Verification scripts — safe execution classification (E4-B1, 2026-12-01)

Method: static reading of each script. "writes, rolled back" still takes locks and runs on the shared database, so it is not run without a separate decision. AML scripts are frozen regardless of class.

| Script | Class | AML frozen | Run in E4-B1 |
|---|---|---|---|
| scripts/a2/a2-scenarios.sql | writes to shared database | no | no |
| scripts/aml/aml-v11-reference-draft.generated.sql | writes to shared database | yes | no |
| scripts/aml/build-aml-v11-reference-draft.py | offline | yes | no |
| scripts/aml/simulate-reference-policy.sql | writes, rolled back | yes | no |
| scripts/aml07-preservation-census.sql | live read-only | yes | no |
| scripts/capture-methodology-read-model-fixtures.sql | writes, rolled back | yes | no |
| scripts/capture-question-plan-fixtures.sql | writes, rolled back | no | no |
| scripts/capture-user-manual-screenshots.mjs | offline | no | yes |
| scripts/cert-v2/00-inventory-classify.sql | live read-only | no | yes |
| scripts/cert-v2/01b-wave15-harness.sql | writes to shared database | no | no |
| scripts/cert-v2/01c-auth-identity-guard.sql | writes to shared database | no | no |
| scripts/cert-v2/01c-snapshot-report.py | writes to shared database | no | no |
| scripts/cert-v2/01c-true-zero-state.sql | writes to shared database | no | no |
| scripts/cert-v2/01c-zero-state-hardening.sql | writes to shared database | no | no |
| scripts/cert-v2/02-wave2-supervisory-universe.sql | writes to shared database | no | no |
| scripts/cert-v2/api.ts | live read-only | no | yes |
| scripts/cert-v2/mc05-signals.ts | offline | no | yes |
| scripts/cert-v2/mc06-patterns.ts | offline | no | yes |
| scripts/cert-v2/mc09-closure.ts | offline | no | yes |
| scripts/cert-v2/mc10-planning.ts | offline | no | yes |
| scripts/cert-v2/p05-fit-proper.ts | offline | no | yes |
| scripts/cert-v2/p06-returns.ts | offline | no | yes |
| scripts/cert-v2/p07-prudential.ts | offline | no | yes |
| scripts/cert-v2/p08-complaints-conduct.ts | live read-only | no | yes |
| scripts/cert-v2/p09-thematic.ts | offline | no | yes |
| scripts/cert-v2/p10-examination.ts | offline | no | yes |
| scripts/cert-v2/p11-enforcement.ts | offline | no | yes |
| scripts/cert-v2/p12-correspondence-notifications.ts | offline | no | yes |
| scripts/cert-v2/p13-supervisory-intelligence.ts | offline | no | yes |
| scripts/cert-v2/p14-configuration.ts | offline | no | yes |
| scripts/cert-v2/p15-platform-operations.ts | live read-only | no | yes |
| scripts/certify-f3c-retry.sql | writes, rolled back | no | no |
| scripts/certify-f4c.sql | writes, rolled back | no | no |
| scripts/certify-f5c.sql | writes, rolled back | no | no |
| scripts/certify-f6c.sql | writes to shared database | no | no |
| scripts/certify-f7c.sql | writes to shared database | no | no |
| scripts/comms-refresh/apply.py | live read-only | no | yes |
| scripts/demo/cleanup-aml-demo-dataset.sql | writes to shared database | yes | no |
| scripts/demo/cleanup-st-lucia-fsra-demo.sql | writes to shared database | no | no |
| scripts/demo/seed-ai-governance-presentation-aliases.sql | writes to shared database | no | no |
| scripts/demo/seed-aml-calculation-policy.sql | live read-only | yes | no |
| scripts/demo/seed-aml-demo-current-workflow.sql | live read-only | yes | no |
| scripts/demo/seed-aml-demo-dataset.sql | writes to shared database | yes | no |
| scripts/demo/seed-aml-demo-downstream.sql | live read-only | yes | no |
| scripts/demo/seed-aml-demo-rating-case.sql | live read-only | yes | no |
| scripts/demo/seed-st-lucia-fsra-demo.sql | writes to shared database | no | no |
| scripts/demo/seed-st-lucia-fsra-fit-and-proper.sql | writes to shared database | no | no |
| scripts/demo/seed-st-lucia-fsra-prudential.sql | writes to shared database | no | no |
| scripts/demo/seed-st-lucia-fsra-supervision.sql | writes to shared database | no | no |
| scripts/demo/verify-aml-demo.sql | live read-only | yes | no |
| scripts/demo/withdraw-aml-demo-duplicate-consequences.sql | live read-only | yes | no |
| scripts/epr03/enforcement-certification.sql | writes to shared database | no | no |
| scripts/external-portal-access-smoke.sql | writes, rolled back | no | no |
| scripts/generate-nav-snapshot.mjs | live read-only | no | yes |
| scripts/generate-permission-coverage.ts | offline | no | yes |
| scripts/generate-permission-disposition.ts | offline | no | yes |
| scripts/generate-rbac-audit.ts | offline | no | yes |
| scripts/generate-user-manual.ts | offline | no | yes |
| scripts/notification-closure-report.mjs | live read-only | no | yes |
| scripts/notification-trigger-scan.mjs | live read-only | no | yes |
| scripts/pcomp-r2f-live-governed-adoption.sql | writes to shared database | no | no |
| scripts/pcomp-r2f-live-governed-chain.sql | writes to shared database | no | no |
| scripts/rc1/db/bootstrap.sql | writes to shared database | no | no |
| scripts/rc1/db/generate-baseline.sh | writes to shared database | no | no |
| scripts/rc1/db/install-baseline.sh | live read-only | no | yes |
| scripts/rc1/db/migration-chain.sh | live read-only | no | yes |
| scripts/rc1/db/post-checks.sql | live read-only | no | yes |
| scripts/rc1/db/replay-continue.sh | live read-only | no | yes |
| scripts/rc1/perf-prudential-queue.ts | offline | no | yes |
| scripts/run-meth-read-gates.py | writes to shared database | yes | no |
| scripts/run-pgtap.sh | live read-only | no | yes |
| scripts/seeds/small-regulator-demo-1-cleanup.sql | writes to shared database | no | no |
| scripts/sync-permission-catalog.ts | live read-only | no | yes |
| scripts/sync-permission-dependencies.ts | writes to shared database | no | no |
| scripts/system-runtime/collect-contracts.mjs | offline | no | yes |
| scripts/system-runtime/column-census.mjs | writes to shared database | no | no |
| scripts/system-runtime/live-census.mjs | live read-only | no | yes |
| scripts/system-runtime/run-final-census.mjs | live read-only | no | yes |
| scripts/system-runtime/runtime-route-smoke.mjs | offline | no | yes |
| scripts/system-runtime/verify-dataapi-readiness.mjs | live read-only | no | yes |
| scripts/system-runtime/verify-forms-semantics.mjs | offline | no | yes |
| scripts/system-runtime/verify-internal-contracts.mjs | writes to shared database | no | no |
| scripts/system-runtime/verify-notification-health-perf.mjs | live read-only | no | yes |
| scripts/system-runtime/verify-prudential-universe-perf.mjs | writes to shared database | no | no |
| scripts/system-runtime/verify-system-runtime-schema.mjs | live read-only | no | yes |
| scripts/uat-aml-end-to-end.sql | writes, rolled back | yes | no |
| scripts/validate-nav-icons.mjs | live read-only | no | yes |
| scripts/verify-ai-governance-vendor-neutrality.sql | live read-only | no | yes |
| scripts/verify-aml-assessment-review-risk-publication.sql | writes, rolled back | yes | no |
| scripts/verify-aml-assessment-structural-integrity.sql | writes to shared database | yes | no |
| scripts/verify-aml-authority-ux-parity.sql | writes, rolled back | yes | no |
| scripts/verify-aml-calc-outcome-fixtures.sql | writes, rolled back | yes | no |
| scripts/verify-aml-calculation-governance.sql | writes, rolled back | yes | no |
| scripts/verify-aml-calculation-integrity.sql | writes, rolled back | yes | no |
| scripts/verify-aml-calculation-policy-engine.sql | writes, rolled back | yes | no |
| scripts/verify-aml-close-02-configuration-authority.sql | writes to shared database | yes | no |
| scripts/verify-aml-close-02b-final-closure.sql | writes to shared database | yes | no |
| scripts/verify-aml-close-02c-perimeter-gate.sql | writes to shared database | yes | no |
| scripts/verify-aml-close-02d-security.sql | writes to shared database | yes | no |
| scripts/verify-aml-demo-dataset.sql | live read-only | yes | no |
| scripts/verify-aml-dimension-linkage.sql | writes, rolled back | yes | no |
| scripts/verify-aml-evidence-fact-readiness.sql | writes, rolled back | yes | no |
| scripts/verify-aml-full-module-hardening.sql | writes, rolled back | yes | no |
| scripts/verify-aml-methodology-studio.sql | writes, rolled back | yes | no |
| scripts/verify-aml-monitoring-frontend-boundary.mjs | offline | yes | no |
| scripts/verify-aml-outcome-effectiveness-frontend-boundary.mjs | offline | yes | no |
| scripts/verify-aml-paged-listing.ts | offline | yes | no |
| scripts/verify-aml-policy-profile-kernel.sql | writes, rolled back | yes | no |
| scripts/verify-aml-portfolio-frontend-boundary.mjs | offline | yes | no |
| scripts/verify-aml-portfolio-reporting.sql | writes, rolled back | yes | no |
| scripts/verify-aml-recommendation-rounding.sql | live read-only | yes | no |
| scripts/verify-aml-review-publication-frontend-boundary.mjs | offline | yes | no |
| scripts/verify-aml-risk-monitoring-reassessment.sql | writes, rolled back | yes | no |
| scripts/verify-aml-route-register.sql | live read-only | yes | no |
| scripts/verify-aml-supervisory-consequence-frontend-boundary.mjs | offline | yes | no |
| scripts/verify-aml-supervisory-consequence-linkage.sql | writes, rolled back | yes | no |
| scripts/verify-aml-supervisory-outcome-effectiveness.sql | writes, rolled back | yes | no |
| scripts/verify-aml-v11-catalogue-design.py | offline | yes | no |
| scripts/verify-aml-v11-reference-draft.sql | live read-only | yes | no |
| scripts/verify-aml12-activation-rehearsal.sql | writes, rolled back | yes | no |
| scripts/verify-anon-execute.sql | live read-only | no | yes |
| scripts/verify-application-reapply-after-withdrawal.sql | live read-only | no | yes |
| scripts/verify-assessment-programme-configuration.sql | writes, rolled back | no | no |
| scripts/verify-assessment-question-plan.sql | writes, rolled back | no | no |
| scripts/verify-atomic-authz.mjs | offline | no | yes |
| scripts/verify-audit-contract.sql | writes to shared database | no | no |
| scripts/verify-authz-centralized.mjs | offline | no | yes |
| scripts/verify-breadcrumb-coverage.mjs | offline | no | yes |
| scripts/verify-calculation-frontend-boundary.mjs | offline | no | yes |
| scripts/verify-currency-integrity.mjs | offline | no | yes |
| scripts/verify-definer-guards.sql | live read-only | no | yes |
| scripts/verify-demo-temporal-integrity.sql | live read-only | no | yes |
| scripts/verify-dms-phase4-closure.sql | live read-only | no | yes |
| scripts/verify-edge-authz.mjs | offline | no | yes |
| scripts/verify-enforcement-penalty-currency.sql | writes to shared database | no | no |
| scripts/verify-entity-license-provisioning.sql | writes, rolled back | no | no |
| scripts/verify-epic-2-supervisory-spine.sql | writes, rolled back | no | no |
| scripts/verify-epic-3-aml-closed-loop.sql | writes, rolled back | yes | no |
| scripts/verify-epic-4-w3-entity-360.sql | writes, rolled back | no | no |
| scripts/verify-epic4-w4a4-examination-finding.sql | writes, rolled back | no | no |
| scripts/verify-epic4-w4a4-reconciliation.sql | writes, rolled back | no | no |
| scripts/verify-epic4-w4a5-residual-response.sql | writes, rolled back | no | no |
| scripts/verify-evidence-fact-frontend-boundary.mjs | offline | no | yes |
| scripts/verify-f0c-certification.sql | writes to shared database | no | no |
| scripts/verify-f1c-certification.sql | writes, rolled back | no | no |
| scripts/verify-f2b-remediation.sql | writes, rolled back | no | no |
| scripts/verify-f3b-remediation.sql | writes, rolled back | no | no |
| scripts/verify-f4b-remediation.sql | writes to shared database | no | no |
| scripts/verify-f4b3-coordination.sql | writes, rolled back | no | no |
| scripts/verify-f4b4-outbox.mjs | writes to shared database | no | no |
| scripts/verify-f5-discovery.sql | writes to shared database | no | no |
| scripts/verify-f5b1-privileges.sql | writes, rolled back | no | no |
| scripts/verify-f5b2-intake.sql | writes, rolled back | no | no |
| scripts/verify-f5b3-effects.sql | writes to shared database | no | no |
| scripts/verify-f5b3-establishments.sql | writes, rolled back | no | no |
| scripts/verify-f5b4-fit-and-proper.sql | writes to shared database | no | no |
| scripts/verify-f5b4-source-parity.sh | live read-only | no | yes |
| scripts/verify-f5b5x-surfaces.sh | offline | no | yes |
| scripts/verify-f5b5x.sql | writes, rolled back | no | no |
| scripts/verify-f6b.sql | writes, rolled back | no | no |
| scripts/verify-f6x-currency.sql | writes, rolled back | no | no |
| scripts/verify-f7b.sql | writes to shared database | no | no |
| scripts/verify-f7c-route-retirement.mjs | offline | no | yes |
| scripts/verify-f8-dms-scan-lifecycle.sql | writes, rolled back | no | no |
| scripts/verify-f8-w1a-ratio-store.sql | writes to shared database | no | no |
| scripts/verify-f8-w1b-group-supervision.sql | live read-only | no | yes |
| scripts/verify-f8-w1c-breach-lifecycle.sql | writes, rolled back | no | no |
| scripts/verify-f8-w1d-prudential-config-governance.sql | live read-only | no | yes |
| scripts/verify-f8-w1e-financial-group-management.sql | writes, rolled back | no | no |
| scripts/verify-f8-w1e2a-audit-mutations.sql | writes, rolled back | no | no |
| scripts/verify-f8-w1e2b-audit-convergence.sql | writes, rolled back | no | no |
| scripts/verify-f8-w2a-payment-incidents.sql | writes, rolled back | no | no |
| scripts/verify-f8-w2b-pfmi-assessment.sql | writes, rolled back | no | no |
| scripts/verify-f8-w2c-retail-volumes.sql | writes, rolled back | no | no |
| scripts/verify-f8-w3a-stress-events.sql | writes, rolled back | no | no |
| scripts/verify-f8a-b1.sql | writes, rolled back | no | no |
| scripts/verify-f8a-b2.sql | writes, rolled back | no | no |
| scripts/verify-f8a-b3.sql | writes, rolled back | no | no |
| scripts/verify-f8a-b4-runtime.sql | live read-only | no | yes |
| scripts/verify-f8a-b4.sql | writes, rolled back | no | no |
| scripts/verify-hardening.mjs | live read-only | no | yes |
| scripts/verify-hardening.sql | writes to shared database | no | no |
| scripts/verify-license-terms.sql | writes to shared database | no | no |
| scripts/verify-licensing-readiness-reconciliation.sql | writes, rolled back | no | no |
| scripts/verify-methodology-persona-matrix.sql | writes, rolled back | yes | no |
| scripts/verify-no-alias-namespaces.mjs | offline | no | yes |
| scripts/verify-offsite-activity-contract.sql | writes, rolled back | no | no |
| scripts/verify-os02d-action-convergence.sql | writes, rolled back | no | no |
| scripts/verify-os02e-detection-governance.sql | writes, rolled back | no | no |
| scripts/verify-os02f-management-assurance.sql | writes, rolled back | no | no |
| scripts/verify-os02g1-portfolio-thematic-intelligence.sql | writes, rolled back | no | no |
| scripts/verify-pcomp-r1-effective-policy-spine.sql | writes, rolled back | no | no |
| scripts/verify-pcomp-r2a-evidence-policy.sql | writes, rolled back | no | no |
| scripts/verify-pcomp-r2b-judgement-policy.sql | writes, rolled back | no | no |
| scripts/verify-pcomp-r2c-response-policy.sql | writes, rolled back | no | no |
| scripts/verify-pcomp-r2d-sla-policy.sql | writes, rolled back | no | no |
| scripts/verify-pcomp-r2e-integrated-policy-chain.sql | writes, rolled back | no | no |
| scripts/verify-pcomp-r2f-live-governed-adoption.sql | writes, rolled back | no | no |
| scripts/verify-pcomp-r2g-risk-history.sql | writes, rolled back | no | no |
| scripts/verify-permission-references.sql | live read-only | no | yes |
| scripts/verify-question-plan-frontend-boundary.mjs | offline | no | yes |
| scripts/verify-rbac-parity.mjs | offline | no | yes |
| scripts/verify-registration-workflow.sh | writes to shared database | no | no |
| scripts/verify-regulator-scope-contract.sql | live read-only | no | yes |
| scripts/verify-runtime-ownership.mjs | offline | no | yes |
| scripts/verify-service-completeness.sql | live read-only | no | yes |
| scripts/verify-st-lucia-demo.sql | live read-only | no | yes |
| scripts/verify-supervisory-authority-boundary.sql | writes, rolled back | no | no |
| scripts/verify-supervisory-methodology-admin-read-models.sql | writes, rolled back | yes | no |
| scripts/verify-supervisory-monitoring-register.sql | writes, rolled back | no | no |
| scripts/verify-supervisory-platform-contract.sql | writes, rolled back | no | no |
| scripts/verify-supervisory-policy-components.sql | writes, rolled back | no | no |
| scripts/verify-supervisory-regulator-methodology-authority.sql | writes, rolled back | yes | no |
| scripts/verify-traceability.mjs | offline | no | yes |
| scripts/verify-user-manual.mjs | live read-only | no | yes |
| scripts/verify-w1a2-dms-ingest.sql | writes, rolled back | no | no |
| scripts/verify-w4-a6-aml-closed-loop.sql | writes, rolled back | yes | no |
| scripts/verify-w4-question-governance.sql | writes, rolled back | no | no |
| scripts/verify-w5-enterprise-portfolio.sql | live read-only | no | yes |
| scripts/verify-w6-legacy-route-convergence.sql | writes, rolled back | no | no |
| scripts/verify-write-contract.mjs | writes to shared database | no | no |
| supabase/tests/certification/01_dataset_v1.sql | live read-only | no | yes |
| supabase/tests/certification/02_returns_filing_lifecycle.sql | live read-only | no | yes |
| supabase/tests/certification/03_audit_writer_contract.sql | live read-only | no | yes |
| supabase/tests/certification/04_prudential_analytics_canonical.sql | live read-only | no | yes |
| supabase/tests/certification/10_fixture_harness.sql | live read-only | no | yes |
| supabase/tests/complaints/01_intake.sql | live read-only | no | yes |
| supabase/tests/complaints/02_intake_rules.sql | live read-only | no | yes |
| supabase/tests/complaints/03_status_catalog.sql | writes, rolled back | no | no |
| supabase/tests/complaints/04_workflow.sql | live read-only | no | yes |
| supabase/tests/complaints/05_workflow_concurrency.sql | live read-only | no | yes |
| supabase/tests/complaints/06_duplicates.sql | writes, rolled back | no | no |
| supabase/tests/complaints/07_escalations.sql | writes, rolled back | no | no |
| supabase/tests/complaints/08_attachments.sql | writes, rolled back | no | no |
| supabase/tests/complaints/09_public_tracking.sql | writes, rolled back | no | no |
| supabase/tests/complaints/10_notifications.sql | live read-only | no | yes |
| supabase/tests/complaints/11_rls.sql | writes, rolled back | no | no |
| supabase/tests/complaints/12_audit.sql | live read-only | no | yes |
| supabase/tests/complaints/13_security.sql | live read-only | no | yes |
| supabase/tests/complaints/14_regulator_scope.sql | live read-only | no | yes |
| supabase/tests/complaints/15_regression.sql | live read-only | no | yes |
| supabase/tests/complaints/16_rpc_permissions.sql | writes, rolled back | no | no |
| supabase/tests/complaints/17_mc01_runtime_certification.sql | writes, rolled back | no | no |
| supabase/tests/complaints/18_mc02_jurisdiction_triage.sql | live read-only | no | yes |
| supabase/tests/complaints/19_mc03_workflow_convergence.sql | live read-only | no | yes |
| supabase/tests/conduct/01_interview_records.sql | writes, rolled back | no | no |
| supabase/tests/conduct/02_investigation_closure.sql | writes, rolled back | no | no |
| supabase/tests/conduct/03_supervision_loop.sql | live read-only | no | yes |
| supabase/tests/conduct/04_signal_layer.sql | live read-only | no | yes |
| supabase/tests/conduct/05_pattern_layer.sql | live read-only | no | yes |
| supabase/tests/conduct/06_conduct_360_fact_layer.sql | writes, rolled back | no | no |
| supabase/tests/conduct/07_ai_governance.sql | writes, rolled back | no | no |
| supabase/tests/conduct/08_ai_control_plane_certification.sql | writes, rolled back | no | no |
| supabase/tests/conduct/09_cross_entity_intelligence.sql | writes, rolled back | no | no |
| supabase/tests/conduct/10_intelligence_certification.sql | writes, rolled back | no | no |
| supabase/tests/conduct/11_mc10_planning_loop.sql | writes, rolled back | no | no |
| supabase/tests/conduct/12_mc11_reporting_certification.sql | writes, rolled back | no | no |
| supabase/tests/conduct_overdue_digest.sql | writes, rolled back | no | no |
| supabase/tests/config/02_f1b_decision_authority_completeness.sql | writes, rolled back | no | no |
| supabase/tests/convergence/01_checkpoint_b_decision_authority.sql | writes, rolled back | no | no |
| supabase/tests/convergence/02_checkpoint_c_work_model.sql | writes, rolled back | no | no |
| supabase/tests/convergence/03_checkpoint_d_e_services_providers.sql | writes, rolled back | no | no |
| supabase/tests/convergence/04_checkpoint_f_people_access.sql | writes, rolled back | no | no |
| supabase/tests/convergence/05_checkpoint_g_adoption.sql | writes, rolled back | no | no |
| supabase/tests/correspondence/01_read_model_contract.sql | writes, rolled back | no | no |
| supabase/tests/file_scan_enqueue.sql | writes, rolled back | no | no |
| supabase/tests/fpa/01_assessment_case_isolation.sql | writes, rolled back | no | no |
| supabase/tests/integrations/400_retry_queue.sql | writes, rolled back | no | no |
| supabase/tests/notifications/01_model.sql | writes, rolled back | no | no |
| supabase/tests/notifications/02_rls.sql | writes, rolled back | no | no |
| supabase/tests/notifications/03_preferences.sql | writes, rolled back | no | no |
| supabase/tests/notifications/04_delivery_audit.sql | writes, rolled back | no | no |
| supabase/tests/notifications/05_read_audit.sql | writes, rolled back | no | no |
| supabase/tests/notifications/06_centre_rpcs.sql | live read-only | no | yes |
| supabase/tests/notifications/07_preferences_matrix.sql | writes, rolled back | no | no |
| supabase/tests/notifications/08_digest.sql | writes, rolled back | no | no |
| supabase/tests/notifications/09_channel_health.sql | writes, rolled back | no | no |
| supabase/tests/notifications/10_communication_registry.sql | live read-only | no | yes |
| supabase/tests/onboarding/01_form_first_resolution.sql | writes, rolled back | no | no |
| supabase/tests/phase1/01_sla_runtime.sql | writes, rolled back | no | no |
| supabase/tests/phase1/02_decision_gates_artifacts.sql | writes, rolled back | no | no |
| supabase/tests/phase1/03_audit_appendonly.sql | writes, rolled back | no | no |
| supabase/tests/phase10/01_record_lineage.sql | writes, rolled back | no | no |
| supabase/tests/phase10/02_export_governance.sql | writes, rolled back | no | no |
| supabase/tests/phase11/01_prudential_sector_risk.sql | writes, rolled back | no | no |
| supabase/tests/phase11/02_kpi_reconciliation.sql | writes, rolled back | no | no |
| supabase/tests/phase2/01_ratio_engine.sql | writes, rolled back | no | no |
| supabase/tests/phase2/02_peer_comparison.sql | writes, rolled back | no | no |
| supabase/tests/phase2/03_ewi_engine.sql | writes, rolled back | no | no |
| supabase/tests/phase2/04_camels_lifecycle.sql | writes, rolled back | no | no |
| supabase/tests/phase2/05_group_consolidation.sql | writes, rolled back | no | no |
| supabase/tests/phase2/06_rls_persona_matrix.sql | writes, rolled back | no | no |
| supabase/tests/phase3/01_registry.sql | writes, rolled back | no | no |
| supabase/tests/phase3/02_pq.sql | writes, rolled back | no | no |
| supabase/tests/phase3/03_screening.sql | writes, rolled back | no | no |
| supabase/tests/phase3/04_assessment.sql | writes, rolled back | no | no |
| supabase/tests/phase3/05_committee.sql | writes, rolled back | no | no |
| supabase/tests/phase3/06_twin_peaks.sql | writes, rolled back | no | no |
| supabase/tests/phase3/07_conditions.sql | writes, rolled back | no | no |
| supabase/tests/phase3/08_rls_matrix.sql | writes, rolled back | no | no |
| supabase/tests/phase4/01_conduct_lifecycle.sql | live read-only | no | yes |
| supabase/tests/phase5/01_executive_ai_insights.sql | live read-only | no | yes |
| supabase/tests/phase6/01_licensing_residual.sql | writes, rolled back | no | no |
| supabase/tests/phase7/01_supervisory_actions.sql | writes, rolled back | no | no |
| supabase/tests/phase8/01_market_surveillance.sql | writes, rolled back | no | no |
| supabase/tests/phase8/02_referral.sql | writes, rolled back | no | no |
| supabase/tests/phase8/03_rule_versions.sql | writes, rolled back | no | no |
| supabase/tests/phase8/04_rls_personas.sql | writes, rolled back | no | no |
| supabase/tests/phase9/01_communication_lifecycle.sql | writes, rolled back | no | no |
| supabase/tests/phase9/02_timeline_rls_personas.sql | writes, rolled back | no | no |
| supabase/tests/rbac/00_helpers.sql | writes, rolled back | no | no |
| supabase/tests/rbac/100_prudential_rls.sql | live read-only | no | yes |
| supabase/tests/rbac/10_permission_dependencies.sql | writes, rolled back | no | no |
| supabase/tests/rbac/110_fit_and_proper_rls.sql | live read-only | no | yes |
| supabase/tests/rbac/120_enforcement_inspection_rls.sql | writes, rolled back | no | no |
| supabase/tests/rbac/130_critical_rpc_hardening.sql | live read-only | no | yes |
| supabase/tests/rbac/140_complaints_conduct_reports_rls.sql | writes, rolled back | no | no |
| supabase/tests/rbac/150_storage_policy_hardening.sql | live read-only | no | yes |
| supabase/tests/rbac/160_slice_b_scoped_permission.sql | writes, rolled back | no | no |
| supabase/tests/rbac/200_multi_role_scope.sql | writes, rolled back | no | no |
| supabase/tests/rbac/20_definer_search_path.sql | live read-only | no | yes |
| supabase/tests/rbac/210_application_list_owner_visibility.sql | writes, rolled back | no | no |
| supabase/tests/rbac/210_assigned_scope.sql | writes, rolled back | no | no |
| supabase/tests/rbac/211_application_draft_save_returned_for_correction.sql | writes, rolled back | no | no |
| supabase/tests/rbac/220_phase3_complaints_conduct.sql | writes, rolled back | no | no |
| supabase/tests/rbac/230_phase4_selector_validation.sql | writes, rolled back | no | no |
| supabase/tests/rbac/240_phase5_atomic_and_deps.sql | writes, rolled back | no | no |
| supabase/tests/rbac/250_phase6_sensitive_privileges.sql | writes, rolled back | no | no |
| supabase/tests/rbac/260_no_alias_namespaces.sql | live read-only | no | yes |
| supabase/tests/rbac/270_enforce_permission_helpers.sql | live read-only | no | yes |
| supabase/tests/rbac/271_application_rpcs_gated.sql | live read-only | no | yes |
| supabase/tests/rbac/272_export_and_escalate_gated.sql | live read-only | no | yes |
| supabase/tests/rbac/273_returns_reject_gated.sql | live read-only | no | yes |
| supabase/tests/rbac/274_enforce_action_gate.sql | live read-only | no | yes |
| supabase/tests/rbac/275_role_management_gates.sql | writes, rolled back | no | no |
| supabase/tests/rbac/276_form_management_gates.sql | writes, rolled back | no | no |
| supabase/tests/rbac/277_batch8_gates.sql | writes, rolled back | no | no |
| supabase/tests/rbac/278_batch9_gates.sql | writes, rolled back | no | no |
| supabase/tests/rbac/279_batch10_gates.sql | live read-only | no | yes |
| supabase/tests/rbac/280_batch11_gates.sql | live read-only | no | yes |
| supabase/tests/rbac/281_batch12_gates.sql | live read-only | no | yes |
| supabase/tests/rbac/282_final_closure_gates.sql | live read-only | no | yes |
| supabase/tests/rbac/283_custom_role_noop.sql | writes, rolled back | no | no |
| supabase/tests/rbac/284_custom_role_full_regression.sql | writes, rolled back | no | no |
| supabase/tests/rbac/285_application_draft_rpc.sql | writes, rolled back | no | no |
| supabase/tests/rbac/286_post_license_duplicate_guard.sql | writes, rolled back | no | no |
| supabase/tests/rbac/286_renewal_only_past_grace.sql | writes, rolled back | no | no |
| supabase/tests/rbac/290_workflow_guard.sql | writes, rolled back | no | no |
| supabase/tests/rbac/295_workflow_step_authorization.sql | writes, rolled back | no | no |
| supabase/tests/rbac/300_workflow_config_governed_writes.sql | live read-only | no | yes |
| supabase/tests/rbac/30_role_management_authz.sql | writes, rolled back | no | no |
| supabase/tests/rbac/40_returns_data_rls.sql | writes, rolled back | no | no |
| supabase/tests/rbac/50_returns_config_rls.sql | writes, rolled back | no | no |
| supabase/tests/rbac/60_applications_rls.sql | writes, rolled back | no | no |
| supabase/tests/rbac/70_licenses_licensees_rls.sql | writes, rolled back | no | no |
| supabase/tests/rbac/80_compliance_returns_rls.sql | writes, rolled back | no | no |
| supabase/tests/rbac/90_approval_workflows_rls.sql | writes, rolled back | no | no |
| supabase/tests/rdm/01_phase_1_1_hardening.sql | writes, rolled back | no | no |
| supabase/tests/rdm/02_phase_1_2_hardening.sql | writes, rolled back | no | no |
| supabase/tests/rdm/03_phase_2a_foundation.sql | writes, rolled back | no | no |
| supabase/tests/rdm/04_phase_2a1_corrections.sql | writes, rolled back | no | no |
| supabase/tests/rdm/05_phase_2b_registry_foundation.sql | writes, rolled back | no | no |
| supabase/tests/regulator_access/01_can_view_entity_returns.sql | writes, rolled back | no | no |
| supabase/tests/regulatory/01_phase_1_1_authority.sql | writes, rolled back | no | no |
| supabase/tests/regulatory/02_phase_2_entity_supervision.sql | writes, rolled back | no | no |
| supabase/tests/rule_engine/300_runtime_governance.sql | writes, rolled back | no | no |
| supabase/tests/rule_engine/310_module_tester.sql | live read-only | no | yes |
| supabase/tests/rule_engine/320_dry_run_isolation.sql | writes, rolled back | no | no |
| supabase/tests/rule_engine/330_tester_parity.sql | live read-only | no | yes |

Unit tests: `bunx vitest run` (src/**/*.test.*) and `deno test supabase/functions/_shared/qa-suppression_test.ts` are offline and are run.
