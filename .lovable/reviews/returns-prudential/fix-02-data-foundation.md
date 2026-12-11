# Fix 2 of 12 — Returns data foundation (RET-01, RET-02, PRU-32, RET-15 / PRU-16)

Date: 2026-12-11. Draft `drft_01m9hx5ysefhytp82bg8d1qth3`. No business rows change.

## Found before changing
- RET-01: `returns_extract_metrics` read only `form_submission_values` (0 rows, nothing writes it); answers live in `form_responses.response_data` keyed by field name, one answer set per return part (`entity_type = 'return_filing_requirement'`).
- RET-02: only the application lock guarded `form_responses`; `returns_attach_form_response` accepted any answer-set id.
- PRU-32: inputs were substituted as integers and the formula run as SQL, so `(1200 / 10000) * 100` gave 0.
- RET-15 / PRU-16: every active rule of every active metric ran, ordered by number of inputs, ignoring versions, effective dates and whether the inputs belong to the return.

## Changed (migration `0101_returns_data_foundation`)
- `returns_extract_metrics`: second source from `response_data` through the binding of the form version pinned on each part (field's linked definition, else template + field key). `form_submission_values` still wins; legacy evidence rows untouched. Values stored by metric data type; blank/unreadable → not available.
- `returns_calculate_metrics`: latest active rule version per metric; metric effective on the period end; rule runs only when every input is collected by this return or produced by another in-scope rule; dependency order; circular rules marked error. Missing value of an in-scope input keeps the rule's own setting.
- New `returns_eval_arithmetic(text)` (service role only): decimal-only evaluator for + − × ÷ and brackets. **Deviation from the plan:** the plan cast numbers to decimal and kept the dynamic statement; the draft's acceptance check refuses routines that run dynamic SQL, so the formula is now evaluated without it. Result is the same (decimal arithmetic), and the safe-character check is kept.
- `returns_attach_form_response`: answer set must have been created for that part, with that part's form and pinned version, and not be attached elsewhere.
- New `tg_form_responses_return_lock` + `trg_form_responses_return_lock` on `form_responses`: refuses insert/update/delete with `RETURN_LOCKED` (42501) when the return version is not Draft / Correction requested. Exempt only when there is no signed-in user (trusted backend). Fast path: non-return rows do one indexed lookup (`idx_rffr_form_response`) on update/delete and nothing on insert.
- Unchanged: `returns_submit_filing`, `returns_validate_filing`, grants, read rules, the application lock, all screens.

## Effective-date count (read-only, app, periods ending before 20 Aug 2026)
91 accepted filings (unaffected, 278 calculated values stay), 2 submitted/under review (unaffected while sealed), 1 draft and 194 open periods without a filing (would not get the five ratios). 84 periods / 3 filings end on or after the date. Effective dates not changed — owner decision pending.

## Verification

### Run in this draft (separate database, synthetic records, one rolled-back transaction)
Script `verify-fix02.sql`, output `verify-fix02-output-2026-12-11.txt`. Personas set through request claims; routines and triggers exercised, row-level rules not (session is the sandbox role).
- 1200 / 10000: submit succeeded; TOTAL_CAPITAL 1200 and RWA 10000 recorded as reported from the answers; CAPITAL_ADEQUACY_RATIO = 12; exactly 3 metric rows (other ratios write nothing).
- Lock: update, delete, re-point, relabel, new answer set for a sealed part, Super Administrator update — all refused `RETURN_LOCKED`; stored answers unchanged. Correction version accepts new answers; superseded version stays locked. Draft-version update and delete allowed.
- Attach: another part, another form, another form version, non-return answer set — refused; correct one accepted.
- Priority: `form_submission_values` 5000 beats the answer 1200 (ratio 50); without it the answer "1,200.00" is read as 1200 (ratio 12).
- Rules: v2 of two active versions ran (120), inactive v3 ignored; chained metric calculated after its input (60); whole-number division 10000 / 3 = 3333.3333; not-yet-effective and no-longer-effective metrics not calculated; four ratios with inputs outside the return write nothing; circular pair marked error.
- Application lock: function and trigger definitions identical before and after (md5 `9e53a0df…|b8d276bb…`); editable application accepts a change, submitted application refuses `APPLICATION_LOCKED`, Super Administrator passes.
- Grants read back: extract, calculate, evaluator service role only; attach unchanged (signed-in users).
- Build check OK; unit tests 2,598 with 9 failures in 3 files (form builder auth, master configuration guard, RBAC coverage) — the same count as the Fix 1 baseline, none new.

### Not run
- The filing screen in a browser (institution user typing 1200 / 10000 and pressing Submit). The same server commands the screen calls were run instead; the synthetic institution is not licensed, so its user cannot submit (open item from Fix 1).
- Row-level write rules on `form_responses` as a real signed-in session.
- Application-lock behaviour *before* the migration was not captured as a run; equality rests on the unchanged definitions.
- Nothing was run against the app.

## Observations outside this fix (not changed)
- The existing application lock lets any holder of `application_management.edit` change answers of a submitted application; the "Licensee Primary User" role holds that permission in this draft.
- If saving an answer set succeeds but attaching fails, the next save inserts again and hits the one-answer-set-per-part uniqueness rule.

## Files
- `drizzle/migrations/0101_returns_data_foundation.sql` (+ journal, snapshot)
- `rollback-0101.sql`, `before-0101/` (previous routine bodies, application-lock md5)
- `fix-02-fixtures.sql`, `verify-fix02.sql`, `verify-fix02-output-2026-12-11.txt` — this folder only; nothing that inserts test records runs on acceptance.
