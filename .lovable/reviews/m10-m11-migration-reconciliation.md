# Structure-change numbering: this draft against the app

Prepared 2026-12-21. Nothing here has been run; the draft is not merged, accepted or published.

## Finding

The app's latest copy available in this draft (commit 4bfcfe310, 13:00 UTC) has structure changes up to 0166. This draft branched at 0156 and added 13 of its own, numbered 0157 to 0169. Numbers 0157 to 0166 are therefore used twice, for different changes.

| Number | In the app | In this draft |
|---|---|---|
| 0157 | institution_users_own_structure_and_requests | prudential_engine_run_log_visible_to_runner |
| 0158 | regulatory_request_workflow_state_order | prudential_threshold_save_validates_bands |
| 0159 | legal_name_change_updates_matching_display_name | prudential_threshold_save_defaults_start_date |
| 0160 | institution_change_proposals_with_evidence | prudential_rating_components_governed_save_and_score |
| 0161 | change_evidence_read_check | prudential_assessment_submit_action_permission |
| 0162 | registrations_read_requires_registration_permission | prudential_assessment_submit_requires_complete |
| 0163 | licence_decision_records_legal_basis_given_at_decision | prudential_breach_escalation_link_atomic |
| 0164 | licence_institution_resolved_through_licence_register | financial_group_changes_follow_group_scope |
| 0165 | institution_users_read_own_supervisory_actions | institution_reads_own_supervisory_actions |
| 0166 | licence_lists_show_institution_of_later_licences | question_evidence_count_before_answer |
| 0167-0169 | not used yet | calc_question_matched_by_identity, outcome_evidence_resolve_document, review_and_target_dates_not_in_past |

No database object is defined by both sides, so the changes do not overwrite each other.

## One functional overlap to decide

Both sides fixed "institution users cannot see actions issued to them" (0165 on each side) in different ways. The app's version uses access rules on the actions list; the draft's adds a separate read command (`my_supervisory_actions`) and changes `src/hooks/usePrudentialActionLifecycle.ts` to call it. Recommended: keep the app's version, drop the draft's hook change, and leave the draft's read command unused (or retire it in a follow-up).

## Reconciliation steps (when the owner decides to bring the draft in)

1. Refresh the draft from the app so the app's entries 0157 onwards, their files and snapshots arrive unchanged. Re-check the app's latest number at that moment; it may be above 0166.
2. Renumber the draft's 13 entries to continue after the app's last one (0167 to 0179 if the app is still at 0166), renaming each SQL file and snapshot together with its journal entry.
3. Give each draft entry a timestamp later than the app's newest (1797857702344 at the time of writing), strictly increasing.
4. Chain the first draft snapshot to the app's last snapshot and each later one to the one before.
5. Run the journal check until it reports no warnings other than ones between the app's own unchanged entries.
6. Resolve the code conflict in `usePrudentialActionLifecycle.ts` as decided above; re-run `src/test/m10m11RulesMigration.test.ts` and `scripts/verify-m10-m11-rules.sql`.
7. Only then consider accepting. Accepting applies the 13 changes to the app; the draft's example data never moves.

## Changes that widen or tighten access (for the owner's attention before accepting)

- Tightens: financial group changes limited to supervisory scope (0164).
- Widens: institution users see their own issued actions (0165, already present in the app in another form).
- Aligns: AML/CFT portfolio page uses the same rule as the server (code only, no structure change).

## Done on 2026-12-21 (draft updated from the app)

Steps 1 to 5 were carried out when the draft was updated: the draft's 13 changes are now 0167 to 0179, in the same order, after the app's 0166, and the journal check reports no problems. Step 6 (the 0165/0175 overlap) still needs the owner's decision. Nothing was accepted or published.
