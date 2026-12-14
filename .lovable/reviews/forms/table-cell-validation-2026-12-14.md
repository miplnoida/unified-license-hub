# Required table-cell validation

The supplied screenshot shows Year 3 Deposits and Net surplus blank. The existing check correctly named both in one combined message, but counted the whole table as one field and focused its first input (Members) rather than the missing cell.

## Changes
`tableAnswerIssues` preserves missing/duplicate-period and blank-table guidance, while returning each missing cell separately when the period rows exist. `FormRenderer` uses those issues on Next, Submit (including skipped sections) and after correction, shows a message beside each cell, counts cells separately and focuses the first missing cell. Numeric zero remains visible and valid. No mandatory-column rules were added to ordinary tables, no saved answers were changed, and no database change was made.

## Verification
- 25 tests passed across tableCellValidation, tableAnswers, formPreviewValidation and formRowDeleteConfirmation.
- Latest build entry: build OK.
- Browser: actual shared FormRenderer mounted in an isolated in-memory check using the application's loaded providers. Verified Next blocks, both individual errors appear, Deposits receives focus, Submit checks the skipped projection section, filling Deposits clears only its error, zero is accepted, and completing Net surplus permits one local submit callback. No runtime errors and no record writes.
- Browser script: `/tmp/browser/table-cells/check.py`; screenshot: `/tmp/browser/table-cells/missing-cells.png`.
- Signed-in applicant journey not exercised: requires an approved existing synthetic applicant session. Genuine user account and application records were not used. Not published; certification trackers and holds unchanged.

## Files changed
`src/lib/tableAnswers.ts`, `src/components/form-renderer/FormRenderer.tsx`, `src/test/tableCellValidation.test.tsx`, `roadmap.md`, and this note. The architecture note could not be added to root AGENTS.md within its size limit; existing rules were preserved.