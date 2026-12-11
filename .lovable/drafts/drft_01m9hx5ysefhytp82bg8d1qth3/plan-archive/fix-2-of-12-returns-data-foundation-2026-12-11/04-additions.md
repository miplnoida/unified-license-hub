## Additions agreed on 11 Dec

### 1. Effective dates — count before building (read-only, from the app)
All five ratio metrics are effective from 20 Aug 2026 with one active rule each. Reporting periods ending before that date:

| Group | Count | Effect of this fix |
|---|---|---|
| Accepted filings | 91 | None. Sealed; never recalculated. Their 278 calculated values stay on record. |
| Submitted / under review filings | 2 | None while sealed. A correction version, if requested, would be calculated without these ratios. |
| Draft filings | 1 | Ratios will not be calculated when it is submitted. |
| Open periods with no filing yet | 194 | Ratios will not be calculated when a return is filed for them. |

For comparison, 84 periods (3 filings) end on or after 20 Aug 2026 and are unaffected. The metrics' effective dates are not changed in this fix; that decision is yours.

### 2. Test data stays out of anything that runs on acceptance
The synthetic fixtures and the verification script live only under `.lovable/reviews/returns-prudential/` (`fix-02-fixtures.sql`, `verify-fix02.sql`). The migration contains routine and trigger definitions only: no inserts, updates or deletes of records. Nothing is added to the example-data file or to any other file that runs when the draft is accepted.

### 3. Reporting what was run
The report will list each check under one of two headings: **Run in this draft** (with the result) or **Written as a script only, not run**. For clarity: the migration is applied to this draft's own separate database, so the server checks can be run here against synthetic records; nothing is applied to the app until the draft is accepted, so no check will be claimed as run against the app.

### 4. Lock trigger — fast path and the application lock
- The new trigger returns immediately when the row is not a return answer set: first test is `entity_type = 'return_filing_requirement'` on the old/new row; only then is the part and its version looked up. For other rows the only extra work is one indexed lookup of "is a return part pointing to this answer set", backed by a new index on `return_filing_form_requirements(form_response_id)`; rows with no such link return at once.
- `trg_form_responses_application_lock` and its function are not touched. Confirmation: its definition is compared byte-for-byte before and after the migration, and the verification script repeats its behaviour on synthetic application answer sets (editable application accepts a change; submitted application refuses with `APPLICATION_LOCKED`; staff with application edit rights still pass) before and after.
