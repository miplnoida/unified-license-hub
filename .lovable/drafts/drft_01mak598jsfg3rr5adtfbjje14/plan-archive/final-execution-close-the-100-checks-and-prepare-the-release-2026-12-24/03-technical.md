# Technical details

## Divergence from the app (checked against `origin/main` at `e9a5919c0`)

- Common ancestor `f71c681a0`. Main has 330 journal entries (last `0329_licence_history_written_by_server_only`); this draft has 350, of which 26 (`0324` to `0349`) are its own.
- Main-only entries: `0324_restore_post_licence_final_approval_limit`, `0325_post_licence_final_approval_on_by_default`, `0326_no_fee_post_licence_requests_can_be_submitted`, `0327_suspension_due_process_dates_and_documents`, `0328_licence_history_outcomes_only_for_institutions`, `0329_licence_history_written_by_server_only`.
- A trial merge reports conflicts in the journal, snapshots `0324` to `0329`, `types.ts`, `ApplicationQueue.tsx`, `drizzle/AGENTS.md` and `roadmap.md`.

## Combining

1. Save the draft, export the evidence records, and keep the rollback definitions.
2. Update the draft from main with the draft refresh. Main's entries stay byte-exact; the draft's 26 are renumbered to `0330` to `0355` with later timestamps and a relinked snapshot chain, following the history-repair procedure. If main has moved further, the numbers shift.
3. Because the draft's changes would run after main's, their older full copies of two functions would overwrite main's. One new migration at the end restores the combined versions:
   - `perform_final_workflow_approval`: main's body plus the draft's `application_within_responsibility` check.
   - `license_adverse_matter_case`: main's extra review dates and the `pending` state for future dates, plus the draft's `license_scope_require` check.
4. Check main's new `license_lifecycle_step`, `license_representation_documents` and `license_actions_read` against the draft's regulator scope and own-institution rules.
5. `ApplicationQueue.tsx`: keep main's edit-permission rule and refresh fix together with the draft's queue banner.
6. Add regression assertions for both combined functions, so a later change cannot drop either side.

If the refresh rebuilds the draft's data, the fixture packs in `db/snapshots` are reloaded and only the records needed for the retests are recreated on screen. That is why the case work comes first.

## Verification

- Browser work with the saved scripts in `.lovable/reviews/staff-sectors/scripts`; results in `results.json` and `results.md`.
- Database tests: every file in `supabase/tests/regulatory`, each rolled back.
- Replay and rollback run on a separate database, never on this draft's working data or the app.
- AML-CLOSE-08 freeze applies: no AML rule, function or record is changed.
