# Form Preview and Submitted Application view — 2026-12-16

## Root cause of the "missing" answers
Stored answers were intact. Read-only check of 14 applications: 418 table cells, 396 filled, 0 held under a column the form does not have; table column ids are stable across form versions; `form_responses` and the application working copy agree on every table.

The answers looked missing because of display faults:
1. **Review & Submit collapsed later sections.** `ReviewAcknowledgement` set its open sections once, on first paint, when each form was still one placeholder block. When the form's questions finished loading and split into sections, every section after the first per form stayed closed. Tables sit in later sections (Credit Union Profile, Governance, Fit & Proper, Business Plan), so their rows were hidden behind a closed header.
2. **Read-only view used disabled entry boxes.** Table cells were fixed-height boxes that cut long text (67 cells in 8 applications exceed the visible width), dates were shown in the browser's own format, and a number or choice box shows nothing when the stored value does not fit the control.
3. **Review gaps.** Repeating-section entries were never listed; an unticked box showed a dash; list-backed dropdowns showed the record id; a form still loading was dumped as raw keys.

## Corrected components
- New shared layout: `src/components/form-renderer/AnswerDisplay.tsx`, wording rules `src/lib/formAnswerDisplay.ts`, name lookup `src/hooks/useMasterItemNames.ts`.
- `FormRenderer` (`readOnly`): Submitted Forms, staff/officer/finance review, post-licence, returns answers, Fit & Proper declaration, licence action form.
- `ReviewAcknowledgement` + `ApplicationReviewBuilder`: Review Entered Data, Review & Submit, Review Application dialog, registration review step.
- `AttachmentDisplay`, `RegistrationReviewDetail` rows, `LicenseActionFormViewer` (date format, load failure message).
- Form design previews (`FormTemplateView`, `VersionHistory`) keep entry controls via `readOnlyStyle="inputs"`.

No database change, no stored answer changed, no workflow/payment/approval code touched.

## Checks run
- Unit/component: 25 files, 165 tests pass (new: `formAnswerDisplay.test.ts`, `readOnlyFormAnswers.test.tsx`, `applicationReviewAnswers.test.tsx`; updated `reviewTableColumns.test.tsx`).
- Browser (`/tmp/browser/read-only-answers/check.py`): isolated page rendering the real components with the real Credit Union form version 2.0 and the stored answers of APP-2026-002022; every backend request answered by the script, no sign-in, no writes.
  - Submitted Forms view: text answers, no entry controls; Branch details, Board of directors, Senior management rows in configured column order; empty cell shows a dash; tick boxes Yes/No; dates yyyy-mm-dd; image file offers Preview and Download.
  - Review & Submit: 11 sections, 0 closed; same table rows.
  - Phone (390px): no sideways page scroll; table scrolls inside its frame.

## Not verified
- Signed-in journeys in the real app (fill → save draft → reopen → submit → staff review), which need a normal browser session.
- Renewal/amendment change highlighting, returns and Fit & Proper screens, and an application on an older form version were covered by code and tests only, not viewed.
- Opening a real stored file from the new file row (actions are unchanged code).
- List-backed dropdown names with live data (only two questions use them).
