# Technical details

## Migration

Next free number after `0112_pfmi_assessment_approval` (0113), registered in `drizzle/migrations/meta/_journal.json` with its snapshot via the migration tool. Additive only.

### Tables (all new, row security on, read by policy, no client write)

- `prudential_stress_scenarios` — id, scenario_key (stable across versions), version, name, description, regulator_id, sector_id (nullable), status (`draft`, `pending_approval`, `approved`, `returned`, `retired`), created_by, submitted_by/at, approved_by/at, returned_by/at, return_reason, retired_by/at, timestamps. Unique (scenario_key, version); at most one `approved` and one open (draft/pending/returned) version per scenario_key (partial unique indexes).
- `prudential_stress_scenario_shocks` — scenario_id, regulatory_metric_id, metric_code, shock_type (`percent`, `absolute`), shock_value numeric, unique (scenario_id, regulatory_metric_id). Check: percent ≥ −100.
- `prudential_stress_scenario_contributors` — scenario_id, user_id, first_at (creator and everyone who saved the draft), as in Fix 8.
- `prudential_stress_scenario_runs` — id, entity_id, run_number (per institution, advisory lock), scenario_id, scenario_version, return_filing_id, return_filing_version_id, period_end, sector_id, run_by, run_at, `inputs` jsonb (scenario copy + shocks, reported values with source kind, formulas with rule id/version/expression/dependencies/on-missing, thresholds resolved with id/version/comparator/values), `results` jsonb (baseline and shocked values, ratios, outcomes, warnings), `engine_version` text. Immutable trigger (no update, no delete), as `group_consolidation_runs`.
- Client write guard trigger on all four tables (refuses the signed-in role; routines are owner-rights).

### Routines

- `prudential_stress_scenario_save(_payload jsonb, _scenario_id uuid)` — `prudential_supervision.manage_config`; only draft/returned; validates shocks (active, non-calculated measurement; type; value); records contributor; audit. Saving against an approved scenario creates the next version as draft.
- `prudential_stress_scenario_submit(_scenario_id)` — needs at least one shock; draft/returned → pending_approval.
- `prudential_stress_scenario_decide(_scenario_id, _decision, _reason)` — `enforce_permission('prudential_supervision','manage_config')`; refuses `SAME_PERSON` if caller is a contributor or the submitter (no Super Administrator exemption); `approve` retires the previously approved version of the same key; `return` needs a reason of at least 10 characters.
- `prudential_stress_scenario_retire(_scenario_id, _reason)` — manage_config.
- `prudential_stress_compute(_inputs jsonb)` — internal, pure, IMMUTABLE-style (reads nothing): applies shocks, evaluates formulas in dependency order with `returns_eval_arithmetic`, same missing-input and cycle handling as `returns_calculate_metrics`, judges with `prudential_threshold_level`. Returns `results`. Not callable by signed-in users.
- `prudential_stress_run_inputs(_entity_id, _scenario_id)` — internal: latest ACCEPTED version of the chosen return type (see decisions), its AVAILABLE non-calculated values, the active formula per measurement effective at period end (same selection as `returns_calculate_metrics`), thresholds via `prudential_resolve_threshold` plus the same upper-value lookup as detection, resolved as of `returns_local_today()` (used to judge) and as of the period end (stored for the "thresholds changed" note only; see decisions).
- `prudential_stress_scenario_run(_entity_id, _scenario_id, _return_definition_id)` — `prudential_supervision.edit` plus `can_read_prudential_entity`; scenario must be `approved` (and its sector, if set, must match the institution); refuses `NO_ACCEPTED_RETURN`; builds inputs, computes, inserts the run, audit. Returns the run.
- `prudential_stress_run_verify(_run_id)` — recomputes from stored `inputs` and returns match / differences. Writes nothing.
- `prudential_stress_scenarios_list`, `prudential_stress_scenario_runs_list(_entity_id)`, `prudential_stress_run_get(_run_id)` — staff-only reads; institution portal users get nothing (tested).

The baseline column of a run is produced by the same calculator with no shocks; the verification script checks it equals the return's stored calculated ratios, which guards against the new calculator drifting from `returns_calculate_metrics`. Sharing one calculator between both is a follow-up because it would change an existing routine.

## Frontend

- `src/lib/stressScenarioRules.ts` (+ unit tests): status labels, editable rule, shock formatting, outcome labels, refusal messages.
- `src/hooks/useStressScenarios.ts`: governed routine calls only; invalidates lists and the institution's runs.
- `src/pages/prudential/StressScenariosAdmin.tsx`: `WorkingRegulatorBar`, list by `activeRegulatorId`, editor dialog, Submit, Approve/Return (reason box), Retire — every button a `GuardedButton` on `prudential_supervision.manage_config`. Route `/prudential/stress-scenarios` and a navigation entry next to Stress Indicators.
- `src/components/prudential/ScenarioRunsCard.tsx` on the institution's Stress tab: approved-scenario picker, Run (`GuardedButton` on `prudential_supervision.edit`), runs list, result dialog with "Check reproduction".
- Action coverage: new buttons must not add to the 8 baseline entries.

## Verification and paperwork

- `verify-fix12.sql`: Section 0 read-only (measurements and formulas configured; formulas whose inputs include a calculated ratio; thresholds in force today; institutions with no accepted return; who holds manage_config; overlap with any existing object names). Section 1 rolled back: draft cannot run; creator/editor/submitter cannot approve (Super Administrator included); another officer approves; shock on a ratio refused; percent and absolute shocks; zero-shock baseline equals stored ratios; return rows unchanged (row counts and checksums before/after); no breach, alert, event, action or notification created; run immutable; second run numbered; verify reproduces after a formula and a threshold are changed inside the transaction; direct writes refused; institution user reads nothing.
- Browser: officer A drafts and submits, A's Approve refused, officer B approves, A runs it on an example institution, result shown, reload keeps it, view-only officer sees no Run. REST negatives for direct writes.
- `rollback-0113.sql`, review note `fix-12-stress-scenarios.md`, one `drizzle/AGENTS.md` rule, example data for this draft, typecheck and full unit run compared with the 9 baseline failures.
