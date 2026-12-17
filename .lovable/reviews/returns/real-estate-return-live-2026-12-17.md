# Real Estate Developer Quarterly Return made fileable — 2026-12-17

Owner request: publish the return form so institutions can file it, and set its due dates.

Found first (read-only): the form was a draft; no return, applicability rule, filing duty or reporting period existed for Real Estate, which is why New Return said "no regulatory returns configured for your licensed sector". One institution holds an active Real Estate licence: Manjeet Ray (`e83deb62-…`, LIC-2026-000171, valid from 2026-12-17).

Run, in order (exact statements in this folder):
- `-a-publish-form.sql` — form template `2d26dbbf-…` published, version 2 (V1.0), draft version removed as the Publish button does. No form-published notification queued.
- `-b-definition.sql` — return `REAL_ESTATE_DEVELOPER_QTR` (`5b0e7c1a-…`): QUARTERLY, SOLO, due 30 days after period end, ACTIVE, regulator Apex Commercial Bank Regulatory Authority (the licence's regulator); form linked; rule `REAL_ESTATE_DEVELOPER_QTR_RULE` (`8c4d2a6e-…`) for Real Estate → Property Developers, active licence required.
- `-c-obligations.sql` — `returns_derive_entity_obligations_internal` for Manjeet Ray (created 1, closed 0) and `returns_generate_periods_internal` (created 1); audit rows written.

Read-back: obligation `5b87565a-…` ACTIVE from 2026-12-17, next due 2027-01-30; period 2026-Q4 (2026-10-01..2026-12-31), due 2027-01-30, SCHEDULED. No other institution holds a Real Estate licence. No notification event queued by these statements (the only event in the window was an unrelated role change made in the app).

Due-date rule (30 days) is the agent's choice, matching every existing quarterly return; owner asked to confirm.

Not done: legacy return configuration / Generate Due Dates (not used by New Return). Not checked in a browser: New Return list and the filing journey as the institution's user.

Undo (not run): `rollback-real-estate-return-live-2026-12-17.sql` — retire-only.

## Owner decision 09:27 UTC: due 90 days after quarter end
Two statements run: (1) `return_definitions.due_days_after_period_end = 90` for `5b0e7c1a-…`, the active obligation's `due_days_after_period_end = 90`, and `reporting_periods.due_date = period_end + 90` for its periods with no filing; (2) obligation `next_due_date` recalculated with the same expression the period generator uses (the first statement could not set it because the same row was already updated in that statement).
Read-back: definition 90, obligation 90, 2026-Q4 due 2027-03-31, next due 2027-03-31, 0 filings.
Undo (not run): set the three values back to 30 / `period_end + 30` and recalculate `next_due_date`.
