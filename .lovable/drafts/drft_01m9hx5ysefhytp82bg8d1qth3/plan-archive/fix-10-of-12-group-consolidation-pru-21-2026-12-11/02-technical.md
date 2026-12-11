# Technical details

## Migration (next free number, additive, CREATE OR REPLACE)

New table `public.group_consolidation_runs`:
`id`, `group_id` (fk), `period_key`, `run_number` (per group+period, unique), `methodology_version`, `method_basis` ('consolidated_amounts_v1'), `members` jsonb (licensee, treatment, share, filing id, version id, version number, accepted_at, reporting currency), `amounts` jsonb, `ratios` jsonb, `eliminations` jsonb, `warnings` jsonb, `data_state`, `excluded_members`, `score`, `band`, `score_components`, `computed_at`, `computed_by`.
RLS: read via `can_read_financial_group`; no client write policy; immutability trigger (no UPDATE/DELETE except owner-rights cascade).

`group_consolidated_snapshots`: add nullable `latest_run_id` (fk to runs) and `method_basis`. Existing rows keep NULL.

Client write guard trigger (refuses `authenticated`/`anon`) on `group_consolidated_snapshots`, `group_risk_scores`, `group_consolidation_runs`; drop `gcs_write` and `grs_write` policies (read policies stay).

New internal routines (no client execute):
- `group_member_accepted_values(_group_id, _period_key)` — per member and measurement, the value from the latest ACCEPTED version (`return_filing_versions.status = 'ACCEPTED'`, highest `version_number`) of each filing whose reporting period label matches; when one measurement appears in two returns of the same member, the most recently accepted wins and a warning is recorded.
- `group_consolidation_compute(_group_id, _period_key)` — returns members, amounts, ratios, eliminations, warnings. Amounts: reported numeric measurements (CURRENCY/NUMERIC/INTEGER) summed with weight 1 (full) or ownership/100 (proportional). Eliminations per the answered rule. Ratios: same rule selection as `returns_calculate_metrics` (latest active rule version, measurement effective at period end), dependency order, inputs replaced by consolidated amounts, evaluated by `returns_eval_arithmetic`; missing input gives NOT_AVAILABLE with reason.

Replaced (bodies saved first under `.lovable/reviews/returns-prudential/before-<n>/`):
- `group_member_ratios` — ACCEPTED only (also narrows coverage and the member metrics panel to accepted figures).
- `group_consolidated_recompute` — same permission test; calls compute; inserts a run; upserts the snapshot with `latest_run_id`; `ratios` on the snapshot holds the run's ratio lines in the existing shape (ratio_key, label, display_format, method = 'recalculated', contributors, gross_value, eliminated = 0, value) so older readers keep working; score/alert steps unchanged; audit row gains run number.
- `prudential_group_consolidated` — adds `run` (latest run) and `runs` (list) to the payload.
- `tg_group_snapshot_data_state` unchanged.

`tg_gcm_validate` unchanged (still accepts stored `method` values).

## Frontend

- `src/lib/groupConsolidation.ts`: types for run amounts/ratios, `isLegacySnapshot`, warning wording; unit tests.
- `ConsolidatedRatiosPanel.tsx`: amounts table + ratios table + warnings + legacy label.
- `FinancialGroupProfile.tsx`: Recompute in `GuardedButton` (prudential_supervision.edit); History tab from runs.
- `useFinancialGroups.ts`: read runs through the payload; no direct table write added.
- `MethodologyRulesEditor.tsx`, `CreateFinancialGroupWizard.tsx`: as in the overview.

## Evidence

- `verify-fix10.sql` — Section 0 read-only: existing snapshots/scores/alerts counts; snapshots whose figures used unaccepted versions; methodology rules marking a ratio "eliminate" or naming an unknown code; groups whose members report in different currencies; staff who can write snapshots directly today. Section 1 in one rolled-back transaction: accepted-only; later accepted version wins; sum with proportional share; elimination only on marked amounts; ratio equals formula on consolidated amounts; a one-member full group reproduces the member's own stored ratios exactly; two recomputes give run 1 and run 2 and the snapshot points to run 2; run immutable; direct writes refused; existing snapshot row untouched.
- `fix-10-fixtures.sql` (draft-only example data via db/seed.sql rules), `rollback-<n>.sql`, review note `fix-10-group-consolidation.md`, one rule in `drizzle/AGENTS.md`.
- Browser: officer recomputes a period twice on the group profile and sees amounts, ratios, warnings and two runs; view-only officer sees no enabled Recompute.
- Typecheck and full unit run against the baseline of 9 failures in 3 files.
