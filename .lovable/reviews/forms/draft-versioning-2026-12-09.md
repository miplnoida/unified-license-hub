# Keep the published version live while the next version is drafted — 2026-12-09

## Faults found
- Save Form in the builder set the form (and its legacy mirror) to Draft, so a published form stopped being offered to applicants as soon as an admin saved an edit.
- The draft carried the published version's number, so the list showed one version instead of "V2.0 · Published" and "V3.0 · Draft".
- An unfinished application was moved to the newest version once its own version's availability period ended (`resolve_application_form_version`, reason `repinned_after_archive`).
- At submission, form requirements pinned at that moment took the newest version, not the one the application holds.

## Changes
- `src/lib/formVersionDraft.ts`: `nextVersionLabel`, `templateStatusAfterSave`, `summarizeVersions`, `versionChips`, `displayVersion`.
- `useSaveFormTemplate`: one draft per form (continued on every later save), labelled with the number Publish will give it; publish uses the same numbering.
- `FormBuilder.tsx`: a Published form stays Published on save; header shows both versions; a link naming an older version opens the draft in progress.
- `FormManagement.tsx`: version column shows live / scheduled / draft; row action "Publish Vx.0 draft" opens the existing publish dialog (start date rule unchanged).
- Migration `0093_keep_application_on_started_form_version` (copy: `sql-0093-version-pinning.sql`, rollback: `rollback-0093.sql`).

## Evidence
- `src/test/formVersionDraft.test.ts` — 7 tests pass (with 17 existing start-date/window tests).
- `scripts/verify-form-version-pinning.sql` against the database, rolled back, 0 leftover rows — checks 1–7:
  1 new application receives V2.0 while V3.0 is a draft; 2 future-dated V3.0 not given out; 3 application started on V2.0 stays on V2.0 after V3.0 is live and V2.0's period ended; 4 separate new application receives V3.0; 5 requirement pinned to V2.0 is honoured; 6 requirement of a started application is checked against V2.0; 7 new application's requirement keeps the newest version.

## Not verified
- The builder, the form list and an applicant journey in a signed-in browser (no administrator or applicant sign-in available to the agent).

## Follow-up (same day)
- Form list: the draft in progress is its own entry under the published entry (status Draft, own Edit / Preview / Publish actions).
- Numbering: every edited version takes the next whole number (`nextVersionLabel`); a draft stored earlier as 1.1 is shown as 2.0 and receives 2.0 on its next save or on publish.
