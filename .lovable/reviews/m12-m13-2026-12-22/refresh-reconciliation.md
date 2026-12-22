# Modules 12–13 refresh reconciliation

App revision preserved: `78a3d573468c`. Draft source: pre-refresh saved version.

## Migration mapping

| Saved draft migration | Reconciled migration |
|---|---|
| 0212_annual_supervisory_plan_and_plan_changes | 0226_annual_supervisory_plan_and_plan_changes |
| 0213_plan_activity_officer_eligibility | 0227_plan_activity_officer_eligibility |
| 0214_examination_from_plan_scope_requests_closure | 0228_examination_from_plan_scope_requests_closure |
| 0215_examination_team_conflict_restriction | 0229_examination_team_conflict_restriction |
| 0216_examination_child_records_need_institution_responsibility | 0230_examination_child_records_need_institution_responsibility |
| 0217_examination_requests_use_institution_membership | 0231_examination_requests_use_institution_membership |
| 0218_examination_staff_open_institution_response_documents | 0232_examination_staff_open_institution_response_documents |
| 0219_examination_records_scope_for_read_and_remaining_writes | 0233_examination_records_scope_for_read_and_remaining_writes |
| 0220_finding_responsible_officer_assignment | 0234_finding_responsible_officer_assignment |
| 0221_closed_examination_records_read_only | 0235_closed_examination_records_read_only |
| 0222_examination_team_candidates | 0236_examination_team_candidates |
| 0223_thematic_report_independent_approval | 0237_thematic_report_independent_approval |
| 0224_thematic_review_close_needs_approved_closure | 0238_thematic_review_close_needs_approved_closure |
| 0225_closed_thematic_review_read_only | 0239_closed_thematic_review_read_only |
| 0226_offsite_review_information_thematic_scope_open_actions | 0240_offsite_review_information_thematic_scope_open_actions |
| 0227_prudential_findings_limited_to_institution_responsibility | 0241_prudential_findings_limited_to_institution_responsibility |
| 0228_prudential_findings_scope_without_spine_exception | 0242_prudential_findings_scope_without_spine_exception |

## Preservation checks

Main migrations 0000–0225 and snapshots remain byte-exact. Main journal entries retained; draft entries appended with strictly increasing timestamps above 1797934991197. Draft snapshots are relocated, preserving their content except predecessor links. Original rollback scripts are preserved; interpret historical migration numbers using the mapping above.

Shared files manually reconciled: roadmap.md, generated database types, migration journal. Task sections from Modules 08 and 09 remain; draft-only tables, views, routines and fields appended to existing main definitions. Main generated-type metadata and existing definitions retained instead of draft generator-wide formatting/nullability changes.

## Remaining final-preparation tasks

No new certification claim is made during refresh reconciliation. Final-report server prerequisites, institution-issued-report access, on-screen notification verification, scope regression and new automated server-rule tests remain open. Workbook/tracker/consolidated report have not yet been updated for final preparation. No acceptance, publication or live data change.

## Latest refresh — 2026-12-22, app revision 2927e071ca55

App migrations 0000–0229, their SQL files, snapshots and journal prefix are preserved byte-exact. All 21 draft SQL files remain byte-exact, relocated from 0226–0246 to 0230–0250. Journal timestamps exceed both the app timestamp and the latest applied draft timestamp 1797937529466; snapshot predecessor links are chained.

The functional tracker, architecture notes, roadmap and generated database types contain both sides’ changes. Module 08 completion and outstanding owner decisions remain intact. No draft feature or evidence file was intentionally skipped. Historical numbering in the workbook, report and undo scripts describes the earlier run; use this mapping for current acceptance.

| Pre-refresh draft migration | Current migration |
|---|---|
| 0226_annual_supervisory_plan_and_plan_changes | 0230_annual_supervisory_plan_and_plan_changes |
| 0227_plan_activity_officer_eligibility | 0231_plan_activity_officer_eligibility |
| 0228_examination_from_plan_scope_requests_closure | 0232_examination_from_plan_scope_requests_closure |
| 0229_examination_team_conflict_restriction | 0233_examination_team_conflict_restriction |
| 0230_examination_child_records_need_institution_responsibility | 0234_examination_child_records_need_institution_responsibility |
| 0231_examination_requests_use_institution_membership | 0235_examination_requests_use_institution_membership |
| 0232_examination_staff_open_institution_response_documents | 0236_examination_staff_open_institution_response_documents |
| 0233_examination_records_scope_for_read_and_remaining_writes | 0237_examination_records_scope_for_read_and_remaining_writes |
| 0234_finding_responsible_officer_assignment | 0238_finding_responsible_officer_assignment |
| 0235_closed_examination_records_read_only | 0239_closed_examination_records_read_only |
| 0236_examination_team_candidates | 0240_examination_team_candidates |
| 0237_thematic_report_independent_approval | 0241_thematic_report_independent_approval |
| 0238_thematic_review_close_needs_approved_closure | 0242_thematic_review_close_needs_approved_closure |
| 0239_closed_thematic_review_read_only | 0243_closed_thematic_review_read_only |
| 0240_offsite_review_information_thematic_scope_open_actions | 0244_offsite_review_information_thematic_scope_open_actions |
| 0241_prudential_findings_limited_to_institution_responsibility | 0245_prudential_findings_limited_to_institution_responsibility |
| 0242_prudential_findings_scope_without_spine_exception | 0246_prudential_findings_scope_without_spine_exception |
| 0243_final_report_prerequisites_and_institution_issued_reports | 0247_final_report_prerequisites_and_institution_issued_reports |
| 0244_examination_stage_change_needs_institution_responsibility | 0248_examination_stage_change_needs_institution_responsibility |
| 0245_institution_reads_reports_released_for_management_response | 0249_institution_reads_reports_released_for_management_response |
| 0246_overview_examinations_follow_read_rules | 0250_overview_examinations_follow_read_rules |

The verification CLI reports only the relocated migration SQL paths 0226–0246 and snapshot paths meta/0226_snapshot.json through meta/0246_snapshot.json as dropped or changed; these are expected relocations, not lost work. Shared files need human judgment in the CLI; both sides have been verified. Drizzle validation passed. Focused annual-plan and examination-request tests: 14/14 passed after refresh. No new claim about the 33 journeys or server checks is made; those were not rerun. No acceptance, publication or app-data write.
