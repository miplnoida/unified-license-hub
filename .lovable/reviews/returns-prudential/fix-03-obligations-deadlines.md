# Fix 3 of 12 — Returns obligations and deadlines (RET-03, RET-04, RET-05, RET-06)

Date: 2026-12-11. Draft "Returns & prudential fixes". Migration `0102_returns_obligations_and_deadlines`
(applied to this draft's own database only; it reaches the app when the draft is accepted).
No existing obligation, period or filing is changed by the migration.

## Found before the change
- RET-05: obligations were created only by the "Re-derive obligations" button and started on the rule's effective date; period creation was also manual, from that date to today.
- RET-06: `returns_derive_entity_obligations` counted skipped inserts as created and always returned `closed: 0`. The button carried only a `data-rbac="returns_management.edit"` label; the server checks `returns_management.manage_config`.
- RET-03: nothing opened ended periods, created upcoming periods or sent a due-soon reminder.
- RET-04: `returns_overdue_sweep` wrote one event and one notice per period per day, with no stage and no escalation.
- A new licence is linked to its institution through `entity_licenses` (`entity_attach_license`), usually after the licence row is created, so a trigger on `licenses` alone would miss it.

## What changed
- **Automatic derivation**: triggers on `licenses` (insert, status change into an active status) and on `entity_licenses` (insert) call `returns_auto_derive_for_license`. Only rules that the licence makes applicable are derived (rule sector = licence sector, or a no-sector rule that requires an active licence). Start = the later of the rule's effective date and that licence's valid-from (local date). Periods are generated from that start. A failure is logged (warning + audit `DERIVE_REPORTING_OBLIGATIONS_FAILED`) and never blocks the licence change.
- **Re-derive**: `returns_derive_entity_obligations` keeps its signature and `manage_config` check and returns exact `created`, `closed` and a `reason` when both are 0. Per rule, the start is the valid-from of the matching active licence (earliest among matching licences only); a rule that applies without a licence keeps the rule date.
- **Daily job** `returns_daily_run()` (service role only; `pg_cron` `returns-daily-run`, `34 1 * * *`, one run per day): opens ended SCHEDULED periods; generates the current and next period per active calendar obligation, forward only (never back-fills history); queues one `compliance.return_due` ("Return Due Reminder") event per period inside the due-soon window and stamps `reporting_periods.due_soon_notified_at`; runs the staged sweep.
- **Staged sweep** `returns_overdue_sweep`: one `return_overdue_events` row per period per stage — LATE (day 1), FOLLOW_UP (day 7), ESCALATED (day 30); one `return.overdue` notice per stage (idempotency suffix = stage). ESCALATED inserts one `prudential_escalations` row: type `late_return`, related type `reporting_period`, related id = the period, filing id and details in `evidence`, priority high, no user as creator; mirrored to the Escalation Hub by the existing trigger; id stored on the stage event. One per period for ever (stage unique index + partial unique index on the escalation). Nothing closes it when the return is filed.
- **Baseline**: a stage whose date (due date + 1/7/30) is before the period was created or before the first staged run is recorded with `is_baseline = true`, no notice, no escalation. The first staged run stores the list of returns already 30+ days late in `returns_job_state` (`overdue_staging`) and in the audit log (`return_overdue_sweep` / `BASELINE`).
- **Extensions**: pending request = paused; granted = counted from the moved due date, earlier stages kept and not repeated; refused/withdrawn = counted from the original date, stages reached during the pause act on the next run.
- **Local dates**: `returns_local_today()` from `site_settings` key `returns.local_time_zone` (default `America/Jamaica`, invalid names fall back). `returns.due_soon_days` (default 7, 1–90). Neither row is created by the migration; the defaults apply until an administrator stores a value. No screen was added.
- A signed-in caller of the sweep can no longer pass a future date (clamped to today).
- **Screen**: Entity Obligations Workbench shows "Obligations updated: X created, Y closed" or "No obligations changed: <reason>" (`src/lib/obligationsDerivedMessage.ts`); the button is inside `PermissionGate` `returns_management.manage_config`. `late_return` has a label in the prudential escalation type labels.

## Verification actually run (this draft's database, synthetic records, one rolled-back transaction)
Script `verify-fix03.sql`, output `verify-fix03-output-2026-12-11.txt` (46 lines). Highlights:
- Licence active on insert (valid from 10 days ago): two obligations start on the valid-from date, 0 overdue periods; the sector-two rule is not derived.
- Second licence (sector two, valid from 400 days ago) by status change: its obligation starts on its own valid-from; the others keep theirs.
- Licence attached through the licence link: obligation derived, starts on that licence's valid-from.
- Re-derive: `0/0` with a reason; `closed: 1` after a rule was switched off; `0/0` again; view-only staff refused (42501).
- First staged run: 41 stages recorded as baseline, 0 notices, 0 escalations; summary stored with the 30+ day list (includes back-filled periods).
- Stages reached today: day 1, day 7 and day 30 each acted once (3 notices); one prudential escalation with related type `reporting_period`, filing id in evidence, Escalation Hub entry present; same-day re-run changed nothing; filing afterwards left it open; resolving it did not create another.
- Extension pending: no stage. Refused: LATE and FOLLOW_UP acted on the next run. Granted: no stage repeated.
- Daily job: ended scheduled period opened; reminder queued once for a period due in 5 days and not for one due in 10; second run same day created nothing; with the setting at 14 the 10-day period was reminded; a Fix 1 fixture obligation gained only the current and next period (no history); a signed-in Super Administrator calling the job was refused (42501).
- Time zone: default America/Jamaica; changing the setting changed the local date; an invalid name fell back.
- Grants read back (`grants-after-0102.txt`): the ten new routines have no `authenticated`/`anon`/PUBLIC execute; the three existing ones are unchanged. Both scheduled jobs read back from `cron.job`.

## Not run
- The Re-derive button and its message in a browser: the page opened without errors for the draft's synthetic Super Administrator, but the institution search (registry search) does not list the synthetic institutions, so the button could not be reached. The message wording is covered by a unit test and the server result by the script.
- The licence-issue journey in a browser (application approval creating the licence). The triggers were exercised by direct inserts/updates of synthetic licences.
- The "failure never blocks the licence" path was not forced.
- Delivery of the queued notices (email stays suppressed; only the queue rows were read).
- Anything against the app.

## Known limits (outside this fix, not changed)
- The Escalation Hub mirror keeps one open hub entry per institution and event, so two late periods of the same institution open two prudential escalations but may share one hub entry while it is open.
- An obligation closed by Re-derive cannot be re-created with the same start date (existing unique index on institution, return and start date); Re-derive then reports that the obligation already exists.
- `app_certification_runner` still holds execute on the internal routines (default privilege of that role, as noted in Fix 1).

## Rollback
`rollback-0102.sql` restores the three previous routine bodies (`before-0102/`), unschedules the job, drops the triggers and new routines. It deletes no rows and grants nothing. New columns/table are kept by default; an optional operator section removes them only when no staged rows exist.
