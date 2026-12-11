# Fix 12 of 12 — Stress scenarios (PRU-22): where the work stopped (2026-12-11)

Approved plan: `.lovable/drafts/drft_01m9hx5ysefhytp82bg8d1qth3/plan-archive/fix-12-of-12-stress-scenarios-pru-22-2026-12-11`.

## Done
- Migration `0113_prudential_stress_scenarios` applied in this draft (new tables, write guards, calculator, inputs, scenario commands, run, reads). Additive only; no existing object changed.
- Example data: `fix-12-fixtures.sql` (three accepted returns for QA-F4 Institution ending 2027-03-31; Returns Officer role also holds prudential manage_config). Applied in this draft only.
- `verify-fix12.sql`: Section 0 read-only (0a-0h, written, NOT yet run once); Section 1 rolled back, run: 71 result lines, no "NOT REFUSED", no "CHANGED". Output in `verify-fix12-output-2026-12-11.txt`.

## Decisions taken while building (to state in the review note)
- Institution's regulator = `sec_entity_regulators(entity)`; the scenario's regulator must be one of them (`REGULATOR_MISMATCH`). `has_scoped_permission` itself uses no regulator.
- Drafting/submitting/approving/returning/retiring also require `user_has_regulator_authority(..., 'manage_config', scenario regulator)` (Super Administrator passes), on top of the permission.
- Reported values with `source_kind <> 'CALCULATED'` are the amounts; stored calculated ratios are never read, only compared in the check (C12: 3 compared, 0 differing).
- Runs refuse UPDATE and DELETE for every role, owner included (trigger), so example runs cannot be cleaned up without the rollback script.
- People's names are returned by the staff-only list routines (from `profiles.full_name`), not looked up by the screen.

## Not done
- All frontend: `src/lib/stressScenarioRules.ts` + tests, `src/hooks/useStressScenarios.ts`, `StressScenariosAdmin.tsx` (WorkingRegulatorBar, GuardedButton on `prudential_supervision.manage_config`), route `/prudential/stress-scenarios` + navigation entry (module `prudential_supervision`, already mapped to the `prudential` package feature) + its unit test, `ScenarioRunsCard.tsx` on the institution's Stress tab (Run as GuardedButton on `prudential_supervision.edit`, return type picker from `prudential_stress_run_return_options`, result dialog with the "Thresholds changed since this return's period; judged against current thresholds." note and "Check reproduction").
- Browser journeys (A drafts and submits, A's Approve refused, B approves, A runs, reload, view-only sees no Run) and REST negatives for direct writes and internal routines.
- `rollback-0113.sql`, review note `fix-12-stress-scenarios.md`, rule in `drizzle/AGENTS.md`, typecheck entry check, action-coverage check, full unit run against the 9 baseline failures.
- Then, in the order approved: Fix 9 (four approved changes; two design departures in `fix-09-handover.md` still need the owner's answer), and re-run `verify-fix10.sql` and `verify-fix12.sql` against Fix 9's threshold resolution.
- Still open from before: Fix 11 (second officer's Approve journey, missing submitter name, paperwork — `fix-11-handover.md`), Fix 4 review note.
