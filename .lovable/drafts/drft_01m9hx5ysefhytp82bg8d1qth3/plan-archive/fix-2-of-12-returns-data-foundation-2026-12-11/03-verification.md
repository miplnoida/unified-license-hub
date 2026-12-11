## Verification

Synthetic records in this draft only, loaded from the fixtures file under the reviews folder (nothing reaches the app):
- an institution return whose form has two fields bound to `TOTAL_CAPITAL` and `RWA`, period ending after 20 Aug 2026.

Checks:
1. **Your test:** file the return with capital 1200 and risk-weighted assets 10000 through the filing screen as the synthetic institution user. After submit, the capital adequacy ratio on record must be 12, with both inputs recorded as reported from the answers.
2. **Lock:** after submission, an update, delete and re-point of the answer set by its author must be refused with `RETURN_LOCKED`, and the stored answers must be unchanged. A new correction version must still accept answers.
3. **Attach:** attaching an answer set from another part, another form, or another form version is refused; the correct one is accepted.
4. **Priority:** when `form_submission_values` holds a value for a metric, it wins over the answer.
5. **Rules:** two active versions of one metric → only the latest runs; a chained metric (ratio of a ratio) is calculated in order; a metric not effective on the period end is not calculated; a rule with an input outside the return writes nothing; a circular pair is marked error.
6. Unit tests and typecheck compared with the Fix 1 baseline (2,598 tests, 9 pre-existing failures); any new failure reported.

## Deliverables
- `drizzle/migrations/0101_returns_data_foundation.sql`, registered in the journal with its snapshot.
- `.lovable/reviews/returns-prudential/rollback-0101.sql` restoring the previous routine bodies (saved under `before-0101/`) and dropping the new trigger. It grants nothing to signed-in users.
- `.lovable/reviews/returns-prudential/fix-02-data-foundation.md` review note; `fix-02-fixtures.sql` and `verify-fix02.sql` in the same folder only.
- Rules added to `drizzle/AGENTS.md`: return answers are locked by the sealed-version trigger; metric extraction and calculation are the single source for reported and calculated values.

## Technical details
- Changed routines: `returns_extract_metrics`, `returns_calculate_metrics`, `returns_attach_form_response`. New: `tg_form_responses_return_lock` + trigger `trg_form_responses_return_lock` on `form_responses`.
- Unchanged: `returns_submit_filing`, `returns_validate_filing`, grants, read rules, all tables and rows.
- Decimal cast: `regexp_replace(resolved, '(\d+(\.\d+)?)', '\1::numeric', 'g')` applied after the existing `^[0-9+\-*/(). ]+$` check.
- Dependency order: iterative pass over in-scope rules, evaluating a rule once all its inputs that are themselves calculated have been evaluated; whatever remains is the circular set.
