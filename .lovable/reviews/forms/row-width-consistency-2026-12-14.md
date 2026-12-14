# Row and field-width consistency — 2026-12-14

## Rule and root cause

A form row's configured column count and every field's displayed/applied width must agree. A one-column row gives its field the full row; two, three and four columns give each slot 1/2, 1/3 and 1/4 respectively.

The application builder had two competing controls: `SectionManager` and the real renderer used `row.columns`, while `FieldProperties` displayed and wrote legacy `field.colSpan`. A saved `colSpan: 2` therefore showed “1/2 (2 per row)” inside a one-column row even though the builder and applicant renderer already gave it the full row.

## Correction

- `FormBuilder.tsx` finds the selected field's actual row and passes its column count to Field Properties.
- `FieldProperties.tsx` now presents Width as a read-only consequence of that row: Full, 1/2, 1/3 or 1/4. The row's Columns control remains the only width/layout control. Existing `colSpan` values and saved answers are not rewritten.
- Repeatable registration entries previously flattened all configured rows into one CSS grid. `RegistrationStepRenderer.tsx` now retains one grid per configured row, matching the registration builder, preview and non-repeatable applicant path. Field names, repeated-entry naming and answers are unchanged.

## Code-read audit of user-facing paths

All paths below were located and their layout/delegation code read during this correction.

| Place | Result |
| --- | --- |
| Application Form Builder row canvas (`SectionManager`) | Uses `row.columns` for one to four equal slots; unchanged. |
| Application Form Builder Field Properties | Fixed: displayed Width now comes from the selected field's row, never legacy `colSpan`. |
| Application Form Builder inline preview | Uses `repeat(row.columns, minmax(0, 1fr))`; follows the rule. |
| Saved form preview (`pages/FormPreview`) | Delegates to `FormRenderer`; follows the rule. |
| Shared application renderer (`FormRenderer`) | Migrates old flat schemas to one-column rows and renders both ordinary and repeatable sections through `RowsGrid`, which uses `row.columns`; follows the rule. |
| New Application and Application Forms | Both delegate to the shared `FormRenderer`; inherit the checked row layout. |
| Post-Licence Application Forms and Form Detail | Both delegate to the shared `FormRenderer`; inherit the checked row layout. |
| Admin Form Template View and Version History preview | Both delegate to the shared `FormRenderer`; inherit the checked row layout. |
| Submitted Forms and Submitted Declaration View | Both delegate to the shared `FormRenderer`; inherit the checked row layout. |
| Pinned PQ and public Declaration Questionnaire | Both delegate to the shared `FormRenderer`; inherit the checked row layout. |
| Licence Action Dialog and Licence Action Form Viewer | Both delegate to the shared `FormRenderer`; inherit the checked row layout. |
| Return Detail, Entity Filing Form, Return Review Panel and View Return Page | All delegate to the shared `FormRenderer`; inherit the checked row layout. |
| Registration builder (`StepEditor`) | Each row uses its configured column spans directly; follows the rule. |
| Registration previews (`FormPreview`, `FullRegistrationPreview`, preview page) | Each preview row uses the same configured spans and preserves row boundaries; follows the rule. |
| Public registration (`PreLicenseeRegistration` → `RegistrationStepRenderer`) | Ordinary steps already preserve rows and spans. Repeatable steps fixed to do the same. |
| Form import | Imported flat fields are migrated to one-column rows, so each is full width; no separate width choice is introduced. |
| Save/version persistence | Version schema snapshots retain the sections and rows. The normalized field fallback reconstructs one-column rows when no snapshot exists; it does not invent a conflicting field width. |
| Background jobs and database functions | None decide browser field width or row layout. No database function, migration, permissions or saved business record was changed. |

## Verification

- Focused Vitest: 5 files, 19 tests passed (`formBuilderRowWidth`, `registrationRepeatableRows`, `photographRequiredToggle`, `formRowDnd`, `batch1FormBuilderAuth`).
- New concrete checks cover a legacy half-width value inside a one-column row, all four row column counts, separate rows inside a repeatable registration entry, drag/drop layout regressions and existing builder authorization.
- The existing builder authorization test mock was completed with the already-used `useFormVersions` read; no assertion or authorization rule was weakened.
- Preview build log: `build OK` at 2026-12-14T09:44:25Z.
- Isolated browser control check using the real preview modules: one column displayed read-only `Full (1 per row)`; two columns displayed read-only `1/2 (2 per row)`; screenshot inspected; no page errors.
- Not exercised: the exact signed-in administrator form from the screenshot, saving/reopening that form, or a signed-in public repeatable registration journey. No genuine account, replacement QA account, business-record write, email, payment, publish or scheduler action was used.
