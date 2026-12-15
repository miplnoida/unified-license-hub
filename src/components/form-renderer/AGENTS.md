# Form renderer

- Required-field and cell validation remains inline with first-invalid-field focus, with one short common toast only when Next is blocked (no field list or modal), so the form stays visible while the applicant corrects it. Keep save/upload errors and confirmation dialogs separate.

- Table validation highlighting is keyed to the exact cell error, never the first cell or whole row; valid cells remain unmarked and correction clears its own highlight.

- Table edits only clear existing validation errors; new cell errors are reported by explicit Next/Submit attempts, never by typing in another cell, to avoid flooding incomplete tables.

- Person-name text and table cells use `personNameInputAllowed` for typing/paste and `personNameError` via `tableAnswerIssues` on Next/Submit; non-name fields stay unchanged and stored answers are never sanitized — so signs cannot replace a name and legacy errors target the exact cell.

- Which table cells a started row must fill comes only from `requiredTableColumnIds` (`tableAnswers.ts`): every value column in a period-series table, date columns in any other mandatory table; the header asterisk and the Next/Submit check both read it — so the marker and the rule cannot disagree.
