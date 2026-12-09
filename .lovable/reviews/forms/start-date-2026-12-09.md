# Form start date validation and availability — 2026-12-09

Database change: `drizzle/migrations/0092_form_start_date_validation_and_availability.sql`
(copy: `sql-0092-start-date.sql`, rollback: `rollback-0092.sql`). No stored record was altered.

Checked
- `bunx vitest run src/test/formStartDate.test.ts` — 12 passed (business date, yesterday refused, today/future allowed, V1 served until V2 starts, future form held back).
- `scripts/verify-form-start-date.sql` against the database, rolled back, 0 leftover rows: yesterday refused on publish and on draft save with the exact message; today accepted and offered by `application_resolve_form_set`; future-dated form not offered; past re-dating refused with the saved date kept; V1 chosen while V2 waits; V2 chosen once its date has passed.

Not checked
- The publish and schedule dialogs in a signed-in browser, and an applicant starting an application (no administrator or applicant session available in this run).

Known limits
- An application left in draft is moved to the current version once its own version has been retired (existing rule, unchanged).
- Form versions remain readable through the data API by any signed-in user (existing access rule, unchanged).
