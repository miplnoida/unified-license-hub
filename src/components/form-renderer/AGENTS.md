# Form renderer

- Required-field and cell validation remains inline with first-invalid-field focus, with one short common toast only when Next is blocked (no field list or modal), so the form stays visible while the applicant corrects it. Keep save/upload errors and confirmation dialogs separate.

- Table validation highlighting is keyed to the exact cell error, never the first cell or whole row; valid cells remain unmarked and correction clears its own highlight.

- Table edits only clear existing validation errors; new cell errors are reported by explicit Next/Submit attempts, never by typing in another cell, to avoid flooding incomplete tables.
