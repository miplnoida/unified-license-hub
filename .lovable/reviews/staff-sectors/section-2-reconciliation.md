# Section 2 — refresh reconciliation, 2026-12-24

Recommendation: HOLD. Reconciliation of saved code is complete; combined-database release verification is NOT complete.

## Preserved work

- Restored all 891 draft-only paths using `lovable drafts restore --all`; retained every draft change or its explicitly mapped replacement.
- Hand-reviewed both versions of `drizzle/AGENTS.md`, `roadmap.md`, `src/components/licenses/LicenseCurrentStepPanel.tsx`, `src/integrations/supabase/types.ts`, `src/lib/applicationGovernedOps.ts`, `src/pages/applications/ApplicationQueue.tsx`, and the journal.
- Main's assignment result validation, internal/edit permission gate and application-detail cache refresh remain; draft's governed eligible-assignee list, reassignment notices and queue refresh remain.
- Main's response-document upload and centralized step-error handling remain; draft's exact second-officer refusal remains in the licence step panel.
- Root instructions restored byte-exact. No user rules shortened to address the inherited size warning.
- All 331 main SQL files and snapshots verified byte-exact. Main journal entries retained unchanged. Draft's 63 entries follow main at 0331–0393, with strictly increasing timestamps above both main and the newest applied draft history timestamp.
- 62 draft SQL files are byte-exact under their new names. The remaining SQL file, `0348_institution_regulator_scope.sql`, deliberately combines the draft's licence-scope check with main's reinstatement/surrender review timestamps and future-effective-date pending label.
- `perform_final_workflow_approval` retains main's body plus the draft's application-responsibility refusal. A complete routine-overlap scan found only these two CREATE FUNCTION overlaps; the third protection is main's execute revocation on `license_lifecycle_action`, retained unchanged. Main's direct licence-history write revocation remains.

## Checks exercised

- Drizzle journal check: exit 0, no warnings.
- Focused application/queue/licence tests: 24/24 PASS, five files; full log saved.
- Browser as licensing supervisor: scoped eligible-assignee explanation visible; cancelled without saving.
- Browser as read-only officer: no selection or triage controls. Both screenshots saved.
- Latest platform build entry after the screen changes: build OK (2026-12-24 14:08:26 UTC).
- Final draft verification: reports `dropped` solely for the 126 original SQL/snapshot paths renamed by the required reconciliation procedure. No non-migration change is dropped. Seven hand-merge paths listed above have been reviewed. Full mapping below and in `migration-renumbering.json`.

## Data/runtime mismatch — release blocker

Read-only query found 387 applied history rows, newest timestamp 1798120906208. None of main's seven newer migration timestamps are recorded here. Therefore main's newer functions/policies cannot be represented as applied to this draft's backend. No history row was inserted, removed or rewritten; no migration was run during reconciliation. No existing record was changed by a rehearsal. Browser sign-in uses disposable QA accounts, not real staff.

The combined source is not the combined running database. The renewal-application exception battery, suspension/reinstatement, final approval and no-fee runtime checks remain unverified against the final combined version. Upgrade/rollback rehearsal and data/history invariance have NOT been proven. Their completion requires a safe supported reconciliation of the draft's applied history and pending main migrations; no destructive reset or silent history rewrite was attempted.

## Remaining closure gates

- Section 1 evidence remains 99/100; E-04 remains INCOMPLETE. Prior PASS results are historical, not represented as retested on this combined backend.
- Independent release review, full combined suites, renewal exception battery, upgrade/rollback proof and AML/CFT read-only compatibility comparison remain open.
- Existing AML/CFT portfolio openness stays unchanged under the freeze and remains a previously recorded release blocker.
- Real-staff impact results have not been obtained or reviewed. No claim of real staff certification.
- One consolidated final closure report and workbook remain open; this is section evidence, not the final report.
- No acceptance, publication, deployment or merge into the app. Accepting, if later authorised, would apply recorded structural changes automatically; this draft's own data would not move to the app.

## Intentionally replaced paths

No functional change was skipped. These old migration paths are intentionally absent because their contents now have the following paths (both `.sql` and corresponding numbered snapshot):

| Old tag / snapshot | New tag / snapshot |
|---|---|
| `0324_staff_sector_atomic_changes` / `0324_snapshot.json` | `0331_staff_sector_atomic_changes` / `0331_snapshot.json` |
| `0325_staff_portfolio_atomic_editor` / `0325_snapshot.json` | `0332_staff_portfolio_atomic_editor` / `0332_snapshot.json` |
| `0326_staff_sector_review_safeguards` / `0326_snapshot.json` | `0333_staff_sector_review_safeguards` / `0333_snapshot.json` |
| `0327_staff_application_sector_scope` / `0327_snapshot.json` | `0334_staff_application_sector_scope` / `0334_snapshot.json` |
| `0328_staff_responsibility_version_clock` / `0328_snapshot.json` | `0335_staff_responsibility_version_clock` / `0335_snapshot.json` |
| `0329_staff_responsibility_boundaries` / `0329_snapshot.json` | `0336_staff_responsibility_boundaries` / `0336_snapshot.json` |
| `0330_staff_responsibility_open_work_safeguard` / `0330_snapshot.json` | `0337_staff_responsibility_open_work_safeguard` / `0337_snapshot.json` |
| `0331_staff_responsibility_unassigned_sector` / `0331_snapshot.json` | `0338_staff_responsibility_unassigned_sector` / `0338_snapshot.json` |
| `0332_staff_responsibility_end_before_start` / `0332_snapshot.json` | `0339_staff_responsibility_end_before_start` / `0339_snapshot.json` |
| `0333_application_regulator_boundary` / `0333_snapshot.json` | `0340_application_regulator_boundary` / `0340_snapshot.json` |
| `0334_application_list_speed` / `0334_snapshot.json` | `0341_application_list_speed` / `0341_snapshot.json` |
| `0335_application_queue_default_time` / `0335_snapshot.json` | `0342_application_queue_default_time` / `0342_snapshot.json` |
| `0336_workflow_records_follow_application_scope` / `0336_snapshot.json` | `0343_workflow_records_follow_application_scope` / `0343_snapshot.json` |
| `0337_application_scope_rule_access` / `0337_snapshot.json` | `0344_application_scope_rule_access` / `0344_snapshot.json` |
| `0338_approval_step_rule_speed` / `0338_snapshot.json` | `0345_approval_step_rule_speed` / `0345_snapshot.json` |
| `0339_workflow_record_scope_speed` / `0339_snapshot.json` | `0346_workflow_record_scope_speed` / `0346_snapshot.json` |
| `0340_application_notice_recipients` / `0340_snapshot.json` | `0347_application_notice_recipients` / `0347_snapshot.json` |
| `0341_institution_regulator_scope` / `0341_snapshot.json` | `0348_institution_regulator_scope` / `0348_snapshot.json` |
| `0342_portal_users_own_records` / `0342_snapshot.json` | `0349_portal_users_own_records` / `0349_snapshot.json` |
| `0343_finance_payment_labels` / `0343_snapshot.json` | `0350_finance_payment_labels` / `0350_snapshot.json` |
| `0344_workflow_record_quick_check` / `0344_snapshot.json` | `0351_workflow_record_quick_check` / `0351_snapshot.json` |
| `0345_supervision_regulator_boundary` / `0345_snapshot.json` | `0352_supervision_regulator_boundary` / `0352_snapshot.json` |
| `0346_supervision_write_guard_and_monitoring` / `0346_snapshot.json` | `0353_supervision_write_guard_and_monitoring` / `0353_snapshot.json` |
| `0347_activity_log_follows_record_access` / `0347_snapshot.json` | `0354_activity_log_follows_record_access` / `0354_snapshot.json` |
| `0348_activity_log_rule_speed` / `0348_snapshot.json` | `0355_activity_log_rule_speed` / `0355_snapshot.json` |
| `0349_sector_limit_for_plans_and_examinations` / `0349_snapshot.json` | `0356_sector_limit_for_plans_and_examinations` / `0356_snapshot.json` |
| `0350_examination_lead_can_run_own_prudential_examination` / `0350_snapshot.json` | `0357_examination_lead_can_run_own_prudential_examination` / `0357_snapshot.json` |
| `0351_institution_capability_and_document_scope` / `0351_snapshot.json` | `0358_institution_capability_and_document_scope` / `0358_snapshot.json` |
| `0352_document_scope_return_link` / `0352_snapshot.json` | `0359_document_scope_return_link` / `0359_snapshot.json` |
| `0353_my_work_links_and_assignees` / `0353_snapshot.json` | `0360_my_work_links_and_assignees` / `0360_snapshot.json` |
| `0354_complaint_and_conduct_write_scope` / `0354_snapshot.json` | `0361_complaint_and_conduct_write_scope` / `0361_snapshot.json` |
| `0355_returns_follow_institution_regulator` / `0355_snapshot.json` | `0362_returns_follow_institution_regulator` / `0362_snapshot.json` |
| `0356_documents_follow_module_and_record` / `0356_snapshot.json` | `0363_documents_follow_module_and_record` / `0363_snapshot.json` |
| `0357_older_returns_institution_filing_check` / `0357_snapshot.json` | `0364_older_returns_institution_filing_check` / `0364_snapshot.json` |
| `0358_returns_right_covers_own_institution` / `0358_snapshot.json` | `0365_returns_right_covers_own_institution` / `0365_snapshot.json` |
| `0359_notices_follow_record_responsibility` / `0359_snapshot.json` | `0366_notices_follow_record_responsibility` / `0366_snapshot.json` |
| `0360_escalation_notices_follow_area_right` / `0360_snapshot.json` | `0367_escalation_notices_follow_area_right` / `0367_snapshot.json` |
| `0361_fit_proper_lookups_follow_record_access` / `0361_snapshot.json` | `0368_fit_proper_lookups_follow_record_access` / `0368_snapshot.json` |
| `0362_returns_given_only_to_officers_who_can_act` / `0362_snapshot.json` | `0369_returns_given_only_to_officers_who_can_act` / `0369_snapshot.json` |
| `0363_committee_decision_needs_quorum` / `0363_snapshot.json` | `0370_committee_decision_needs_quorum` / `0370_snapshot.json` |
| `0364_committee_decision_quorum_only` / `0364_snapshot.json` | `0371_committee_decision_quorum_only` / `0371_snapshot.json` |
| `0365_fit_proper_reassessment_replaces_finished_case` / `0365_snapshot.json` | `0372_fit_proper_reassessment_replaces_finished_case` / `0372_snapshot.json` |
| `0366_licence_files_follow_responsibility` / `0366_snapshot.json` | `0373_licence_files_follow_responsibility` / `0373_snapshot.json` |
| `0367_prudential_assessment_period_order` / `0367_snapshot.json` | `0374_prudential_assessment_period_order` / `0374_snapshot.json` |
| `0368_prudential_actions_follow_responsibility` / `0368_snapshot.json` | `0375_prudential_actions_follow_responsibility` / `0375_snapshot.json` |
| `0369_correspondence_follows_institution` / `0369_snapshot.json` | `0376_correspondence_follows_institution` / `0376_snapshot.json` |
| `0370_correspondence_read_only_staff` / `0370_snapshot.json` | `0377_correspondence_read_only_staff` / `0377_snapshot.json` |
| `0371_unknown_records_are_refused` / `0371_snapshot.json` | `0378_unknown_records_are_refused` / `0378_snapshot.json` |
| `0372_renewal_needs_second_officer` / `0372_snapshot.json` | `0379_renewal_needs_second_officer` / `0379_snapshot.json` |
| `0373_fit_proper_and_letter_notices_need_the_right` / `0373_snapshot.json` | `0380_fit_proper_and_letter_notices_need_the_right` / `0380_snapshot.json` |
| `0374_letter_notices_follow_regulator` / `0374_snapshot.json` | `0381_letter_notices_follow_regulator` / `0381_snapshot.json` |
| `0375_document_register_follows_record` / `0375_snapshot.json` | `0382_document_register_follows_record` / `0382_snapshot.json` |
| `0376_document_register_no_direct_changes` / `0376_snapshot.json` | `0383_document_register_no_direct_changes` / `0383_snapshot.json` |
| `0377_activity_log_follows_record` / `0377_snapshot.json` | `0384_activity_log_follows_record` / `0384_snapshot.json` |
| `0378_activity_log_readable_tables_only` / `0378_snapshot.json` | `0385_activity_log_readable_tables_only` / `0385_snapshot.json` |
| `0379_expired_responsibility_can_be_given_again` / `0379_snapshot.json` | `0386_expired_responsibility_can_be_given_again` / `0386_snapshot.json` |
| `0380_emptied_responsibility_no_longer_attaches` / `0380_snapshot.json` | `0387_emptied_responsibility_no_longer_attaches` / `0387_snapshot.json` |
| `0381_conduct_reading_follows_regulator` / `0381_snapshot.json` | `0388_conduct_reading_follows_regulator` / `0388_snapshot.json` |
| `0382_conduct_notices_need_the_right` / `0382_snapshot.json` | `0389_conduct_notices_need_the_right` / `0389_snapshot.json` |
| `0383_aml_activity_entries_as_before` / `0383_snapshot.json` | `0390_aml_activity_entries_as_before` / `0390_snapshot.json` |
| `0384_message_history_follows_record` / `0384_snapshot.json` | `0391_message_history_follows_record` / `0391_snapshot.json` |
| `0385_outside_users_reach_own_records_only` / `0385_snapshot.json` | `0392_outside_users_reach_own_records_only` / `0392_snapshot.json` |
| `0386_complaint_triage_details_internal` / `0386_snapshot.json` | `0393_complaint_triage_details_internal` / `0393_snapshot.json` |
