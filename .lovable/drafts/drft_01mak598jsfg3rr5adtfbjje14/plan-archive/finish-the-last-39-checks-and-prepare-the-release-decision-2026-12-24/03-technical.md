# Technical details

## Returns (migration `0355`)

- Root predicates gain `module_entity_in_scope(user, entity, ARRAY['returns_management'])` for internal staff: `can_read_entity_returns`, `returns_can_view_filing_scope`, `returns_can_file` (which feeds `returns_can_prepare`, `returns_can_file_obligation`, submit, open, amendment, extension and evidence). Membership branches stay as they are.
- Routines with their own inline staff check: `returns_filing_detail`, `returns_new_return_options`, `returns_metric_series`, `returns_entity_summary(uuid)`, `returns_entity_calendar`, `returns_filing_queue`, `returns_compare_filing_versions`, `returns_assign_filing` (assignee must also be covered), `returns_rebase_filing_currency`, `returns_snapshot_filing_currency`, `returns_obligation_scope`, `evaluate_stress_indicators_for_filing`, `returns_overdue_sweep`.
- Legacy path: `can_mutate_return_filed`, `decide_return_edit_request`, `legacy_return_review_decision`, `legacy_return_can_file`, `reject_return`, `start_return_workflow`, `recompute_return_ratios`, `evaluate_return_validations`, the unscoped `returns_filed` child write policies and `return_uploads_read`.
- `perform_return_workflow_transition` has no `auth.uid()` check and is executable by `authenticated`. Its edge function calls it with the service role and the verified caller, so execute is revoked from clients, matching `resubmit_return`. Other callers are searched first.
- `can_read_compliance_return` and `can_mutate_compliance_return` gain the institution's regulator.
- A restrictive `case_regulator_boundary` policy on the return tables, as on the supervision tables, plus a write guard.
- Reports and exports: the generator already uses the caller's own access. Return reports, `prudential_sector_risk`, Entity 360 timeline and the return analysis functions are rerun as another regulator.

## Documents (migration `0356`)

- `sec_secure_document_readable`: the four blanket rights are replaced by the module right for the file's record type (`dms_staff_reads_source`, extended to every type `document_source_in_scope` knows) together with the existing record scope.
- Audit view and explicit document rights remain, limited to the person's regulators. Unlinked files stay with the uploader, audit and Super Administrator.
- `file_uploads`, `document_groups` and `documents` rows follow the same rule, so names do not leak where files are closed.
- AML types keep their current branch.

## Tests

- New rollback-only file `returns_regulator_boundary.sql`: another regulator refused on each read and write, own regulator and two-regulator authority allowed, institution users unchanged, impersonation refused.
- `portal_capability_and_documents.sql` extended with wrong-module, right-module, audit and Finance cases.
- Earlier definitions saved as `31-before.sql` and `32-before.sql` for rollback.

## Combining with the app

- Last known app version is `e9a5919c0`; I could not confirm from here whether it has moved since. The refresh uses its latest saved version.
- App entries stay byte-exact. The draft's own entries, now `0324` to `0354` plus the new ones, are renumbered after them with later timestamps and a relinked snapshot chain. If the app has moved, the numbers shift.
- One closing migration restores the combined `perform_final_workflow_approval` (app body plus `application_within_responsibility`) and `license_adverse_matter_case` (app dates and `pending` state plus `license_scope_require`).
- `license_lifecycle_step`, `license_representation_documents` and `license_actions_read` are checked against regulator and own-institution scope.
- `ApplicationQueue.tsx` keeps the app's edit rule and refresh fix together with the draft's banner. `drizzle/AGENTS.md`, `roadmap.md` and generated types keep both sides.
- Draft version saved before the refresh. If records are rebuilt, the packs in `db/snapshots` are reloaded and only records needed for retests are recreated.
- Replay and rollback run on a separate database, never on this draft's working data or the app.
