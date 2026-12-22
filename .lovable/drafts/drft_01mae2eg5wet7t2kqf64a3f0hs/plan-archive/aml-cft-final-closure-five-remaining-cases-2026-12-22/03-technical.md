## Technical details

- Structure changes continue from 0183 (0180–0182 are recorded in this draft; the app's newest is 0179).
- `supervisory_methodology_action_capabilities` currently answers `can_activate` with "not included in this review wave"; change it to allow activation only with the existing permission and a current independent approval row. No other lifecycle rule changes.
- Client: `MethodologyActionBar.tsx` (New version via `useMethodologyNewVersion`, Activate via `useMethodologyLifecycleTransition`), `studio/MetadataEditorDialog.tsx` (sector select; `supervisory_methodology_metadata_save` already accepts `sector_id`).
- Policy basis: `supervisory_assessment_policy_basis_check_internal` (0181) is the single consistency rule used by eligibility and the snapshot stamp; the screen only displays it.
- Access overlap: forward migration recreating `prudential_actions_read` for staff scope only; institution reads go through `my_supervisory_actions` and the response/evidence commands, checked for membership of the action's institution. Verify response history and document reads still resolve before and after.
- Tests: extend `src/test/m10m11RulesMigration.test.ts` (policy basis mismatch codes, carry-forward, activation needs independent approval, staff-only table policy) and `scripts/verify-m10-m11-rules.sql`.
- Browser journeys run as the existing QA staff personas through the screens; API calls only for read-only checks and refusals.
- Deliverables: workbook v9, updated `OLRAS_Modules_10_11_Report`, tracker, checkpoint, rollback script under `.lovable/reviews/`.
