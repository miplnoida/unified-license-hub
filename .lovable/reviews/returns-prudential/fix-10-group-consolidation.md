# Fix 10 of 12 — Group consolidation (PRU-21)

Status: built and verified in the isolated draft on 2026-12-11. Not in the app until the draft is accepted.
Migrations: `0110_group_consolidation_runs`, `0111_group_profile_member_ratings_and_breaches`.
No existing snapshot, score, alert or methodology row is changed by either migration.

## What was found

1. Accepted, Submitted and Under review versions were all read (`group_member_ratios`).
2. Only calculated measurements were read, so reported amounts were never consolidated.
3. "Consolidated" ratios were ownership-weighted averages (or sums) of member ratios.
4. One total of all eliminated exposures was subtracted from every marked line, percentages included.
5. Each recompute overwrote the period's only snapshot and score.
6. Snapshots and group scores were directly writable by any officer with group edit rights.
7. The Recompute button had no permission wrapper.
8. The Create Group wizard's starting methodology named "CAR", which is not a measurement code.
9. Found during verification: `prudential_group_consolidated` calls `group_member_camels` and
   `group_member_breaches`, which did not exist in this draft's data or in any migration, so the group profile
   could not load. Owner decision 2026-12-11: add them in this fix (0111).

## What changed

- **Source**: each summed member's latest ACCEPTED version of each return whose reporting period ends on the
  group period's end date (`group_period_end`, `group_member_accepted_values`). The label is only used to resolve
  the end date.
- **Amounts**: reported numeric measurements are summed; full members at 100%, proportional at ownership share;
  equity-method and excluded members are not summed.
- **Eliminations**: taken off a reported amount only when its methodology rule is marked and lists exposure types
  (`exposure_types` on the rule); exposures between two summed members, at the smaller share; same currency only.
- **Ratios**: same rule selection as `returns_calculate_metrics` and the same `returns_eval_arithmetic`; inputs are
  the consolidated amounts after elimination. Withheld when the inputs were not reported by the same members.
- **Currencies**: a currency amount reported in more than one currency (or with no recorded currency) is stored as
  "Not available: members report in different currencies" with the members; so is every ratio using it.
- **Runs**: `group_consolidation_runs` keeps every recompute (numbered per group and period, unchangeable). The
  snapshot is updated to the latest run and points to it (`latest_run_id`). A snapshot from the earlier method is
  copied into run 0 the first time its period is recomputed, so its figures are kept.
- **Access**: direct writes to snapshots, scores and runs are refused; the internal routines are not callable by
  signed-in users. Who may recompute and view is unchanged.
- **Screens**: Consolidated position tab (amounts, ratios, warnings, members not summed, earlier-method label);
  History tab from runs; Recompute shown for prudential edit OR workflow action; methodology editor with per-amount
  exposure types and no aggregation choice; wizard default without "CAR".
- **0111**: `group_member_camels` returns each member's ratings from its current risk of record only, and only where
  the reader may read that member's risk of record; `group_member_breaches` returns the members' current breaches
  for the period end, only for members the reader may view.

## Differences from the approved plan

- `group_data_coverage` was also restated: it sets the snapshot's data state, so it had to follow the same rule
  (summed members, accepted returns, period end). The data state no longer counts equity-method members.
- The earlier-method snapshot is preserved as run 0 on first recompute (the plan only said existing snapshots stay
  untouched; without this their figures would be lost at the first recompute).
- The methodology editor does not restrict "Net off intra-group" to amounts (it takes a typed code and has no
  measurement catalogue); it explains the rule and the server warns on the run instead.
- The snapshot's `member_count` is now the number of summed members.
- Two migrations instead of one (0111 by owner decision).
- Fix 9's parked migration draft was written expecting number 0110; it will take the next free number when built.

## Verification

- `verify-fix10.sql` Section 1, one rolled-back transaction, 37 lines, no "NOT REFUSED"
  (`verify-fix10-output-2026-12-11.txt`): accepted-only and latest accepted version; skipped members named; a
  one-member group reproduces the member's own stored ratios exactly; sums at 60% share; ratios from consolidated
  amounts (10.4839 / 5.9677, not the averages 11.0 / 7.5); elimination only on the marked amount with listed types;
  warnings; unknown exposure type refused; end-date match under a different label; uneven inputs withheld with the
  member named; equity member not summed; mixed currencies never added; counts still summed; directly reported
  percentage not consolidated; view-only refused, workflow-only and edit allowed; runs 0/1/2; snapshot points to the
  latest; other period untouched; run immutable; audit; payload; the two 0111 routines; grants.
- Browser, three sign-ins (`browser-fix10-group-profile-2026-12-11.txt`).
- Access tests (`browser-fix10-access-tests-2026-12-11.txt`).
- Unit: `src/test/groupConsolidationRun.test.ts` (7 tests). Action coverage lists the same 8 baseline buttons.

## Not exercised

- `rollback-0110.sql` (written, not run).
- A published ratio and an elimination in the browser (server checks only); the methodology editor and wizard.
- `group_member_breaches` with rows and `group_member_camels` with component ratings (no such example records).
- Anything against the app's own groups: run Section 0 there first. Query 0i shows whether the app already has its
  own versions of the two 0111 routines, which 0111 would replace.

## Before accepting

Run Section 0 of `verify-fix10.sql` (read-only) against the app: 0b existing snapshots, 0c marked rules that will
eliminate nothing until types are chosen, 0d equity-method members, 0e mixed currencies, 0f/0g period matching,
0i the two routines.

## Follow-ups

- PRU-51: membership is judged on today's date, not at the period end (unchanged; the run records the members used).
- PRU-52: the large-exposure threshold looks for group capital among calculated measurements only, so it falls back
  to total exposure; alerts unchanged by this fix.
- PRU-53: saving a methodology is two direct writes from the browser with no second person.
- PRU-54: group alert acknowledgement is a direct write from the browser.
- PRU-55: intragroup exposures are keyed by period label, not period end date, and default to currency JMD.
- PRU-56: currency conversion for groups whose members report in different currencies.
- PRU-57: the "Member reported facts" panel shows only calculated ratios, not the reported amounts.
- PRU-58: `group_data_coverage` is callable by any signed-in user without a group read check (unchanged).
- PRU-59: restrict "Net off intra-group" in the methodology editor to reported amounts from the catalogue.
- PRU-60: the group score still counts equity-method members' risk scores (unchanged by this fix).
