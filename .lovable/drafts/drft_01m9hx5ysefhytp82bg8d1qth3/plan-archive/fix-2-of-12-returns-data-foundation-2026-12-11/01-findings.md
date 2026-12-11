# Fix 2 of 12 — Returns data foundation

No business rows change. Nothing has been changed yet; this is what the current code and database routines show in this draft.

## What I found

1. **RET-01 confirmed.** `returns_extract_metrics` reads only `form_submission_values`. Nothing writes that table (0 rows; no screen or routine inserts into it), so a submitted return never produces reported metrics. The answers themselves are saved by the filing screen into `form_responses.response_data`, keyed by field name, one answer set per part of the return (`entity_type = 'return_filing_requirement'`, `entity_id` = that part). The binding exists on `form_field_definitions.regulatory_metric_id`, and a definition's `field_key` is the field name used in the answers.
2. **RET-02 confirmed.** The filing screen writes `form_responses` straight from the browser under the "own rows" rule. The only lock on that table (`trg_form_responses_application_lock`) looks at applications, never at returns, so the author can keep changing answers after submission. `returns_attach_form_response` checks the caller and that the version is still editable, but accepts any answer-set id: it does not check the form, the form version, or that the answer set was created for that part.
3. **PRU-32 confirmed.** `returns_calculate_metrics` substitutes each input as `(1200)` and runs the text as SQL, so `(1200 / 10000) * 100` is integer arithmetic and gives 0.
4. **RET-15 / PRU-16 confirmed.** The calculation loops over every active rule of every active metric, ordered by the number of inputs. It does not pick one rule version per metric, does not follow real dependencies, ignores each metric's effective dates, and writes a "not available" or "error" row for metrics this return never collects (for example an insurance loss ratio on a bank return).

Also seen, relevant to the fix:
- A correction or amendment creates a new version with fresh, empty parts, so locking the answers of a sealed version does not block the next version.
- The five existing ratio metrics are effective from 20 Aug 2026. With the "effective on the period end" rule, a return for a period ending before that date will no longer get those ratios calculated. This is what the fix asks for; say if those dates should be different.
- `returns_calculate_metrics` is already closed to signed-in users (service role only), and both routines are called only from `returns_submit_filing`.
