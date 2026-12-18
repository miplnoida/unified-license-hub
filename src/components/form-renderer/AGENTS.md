# Form renderer

- Required-field and cell validation remains inline with first-invalid-field focus, with one short common toast only when Next is blocked (no field list or modal), so the form stays visible while the applicant corrects it. Keep save/upload errors and confirmation dialogs separate.

- Table validation highlighting is keyed to the exact cell error, never the first cell or whole row; valid cells remain unmarked and correction clears its own highlight.

- Table edits only clear existing validation errors; new cell errors are reported by explicit Next/Submit attempts, never by typing in another cell, to avoid flooding incomplete tables.

- Person-name text and table cells use `personNameInputAllowed` for typing/paste (always passed the answer already in the box, so an edit that only removes or keeps older refused characters is accepted and a legacy answer can be erased; number boxes do the same through `numberEntryAllowed`) and `personNameError` via `tableAnswerIssues` on Next/Submit; non-name fields stay unchanged and stored answers are never sanitized — so signs cannot replace a name and legacy errors target the exact cell.

- Which table cells a started row must fill comes only from `requiredTableColumnIds` (`tableAnswers.ts`): every value column in a period-series table, date columns in any other mandatory table; the header asterisk and the Next/Submit check both read it — so the marker and the rule cannot disagree.

- Read-only answers are presented only through `AnswerDisplay.tsx` with wording from `formAnswerDisplay.ts` (`FormRenderer` `readOnly`, `ReviewAcknowledgement`, `AttachmentDisplay`): text instead of disabled controls, configured table columns only, blank rows dropped, 0/No/false shown, record ids shown by name. `readOnlyStyle="inputs"` is only for screens showing a form's design — so every screen shows the same answers the same way.

- Completion buttons rendered outside the form (return filing "Mark form complete" / "Save & continue") must call the validator from `onCompletionValidator`, which checks every visible section; the server repeats the mandatory-field check at return submission (`REQUIRED_FIELD_MISSING` in `returns_validate_filing`, via `form_missing_required_items`) — so a form can never count as complete with blank mandatory fields.
