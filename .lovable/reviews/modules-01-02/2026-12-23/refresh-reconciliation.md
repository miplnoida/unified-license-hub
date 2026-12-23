# Draft refresh reconciliation — 2026-12-23

Updated base: 9e0ebab2c1ad. Preserved draft tip: origin/_pre-refresh/drft_01magzb33bfcqavv9h9w4cna5p. Original base: 51d013dbe2fe.

All draft-only paths were restored with `lovable drafts restore --all`. No feature, evidence script, persona fixture or archived plan was intentionally omitted.

## Shared files

- `roadmap.md`: kept main's Module 19 run and appended the draft's parked Modules 01–02 tasks verbatim. Both v25 references describe separate historical workbooks, not a newly reconciled total.
- `src/integrations/supabase/types.ts`: kept main's generator metadata, non-null JSON definitions, computed-column restrictions and `fp_caller_reads_any`; added the draft's lockout table and seven lockout routines. Intentionally did not carry generator-wide formatting/nullability/signature churn unrelated to these features.
- Migration journal: main's 320 entries preserved; four draft entries appended as 0320–0323, with timestamps greater than main's newest timestamp and each prior appended entry. Main SQL files and snapshots verified byte-exact. Draft SQL files verified byte-exact at their new paths.

## Migration mapping

| Historical draft path | Current path |
| --- | --- |
| drizzle/migrations/0318_m01_policy_regulator_choices_follow_each_area.sql | drizzle/migrations/0320_m01_policy_regulator_choices_follow_each_area.sql |
| drizzle/migrations/0319_m01_policy_period_of_effect_must_be_ordered.sql | drizzle/migrations/0321_m01_policy_period_of_effect_must_be_ordered.sql |
| drizzle/migrations/0320_m02_account_lockout_after_repeated_wrong_passwords.sql | drizzle/migrations/0322_m02_account_lockout_after_repeated_wrong_passwords.sql |
| drizzle/migrations/0321_m02_request_gate_setting_reasserted.sql | drizzle/migrations/0323_m02_request_gate_setting_reasserted.sql |

Historical snapshots `meta/0318_snapshot.json` through `meta/0321_snapshot.json` now correspond to `meta/0320_snapshot.json` through `meta/0323_snapshot.json`, preserving snapshot IDs and updating predecessor IDs. Main's 0318/0319 snapshots remain byte-exact. These eight old paths are expected `dropped` classifications from the verifier; their work survives at the mapped paths.

Verifier also requires judgment on the hand-merged journal, roadmap and generated types. Each was reviewed to preserve both substantive changes.

## Checks and limits

- `bunx drizzle-kit check`: exit 0, no warnings.
- Focused secure-sign-in and policy refusal tests: 11/11 passed.
- Build log after reconciliation: build OK.
- No new certification cases run, no main PASS results changed, no deployment, acceptance or publishing.
- This verifies restoration and file compatibility, not migration application or the still-open authentication journeys. Existing parked tasks and the not-ready acceptance verdict remain.
