## Technical details

### Migration `0102_returns_obligations_and_deadlines` (via the migration tool, journal + snapshot)

Additive only; `CREATE OR REPLACE` keeps grants. No business rows are updated or deleted.

- `return_overdue_events`: add nullable `stage text` (LATE / FOLLOW_UP / ESCALATED), `is_baseline boolean default false`, `prudential_escalation_id uuid`. Existing rows keep `stage NULL` and the existing (period, date) unique index stays. New partial unique index on `(reporting_period_id, stage) WHERE stage IS NOT NULL`.
- `reporting_periods`: add nullable `due_soon_notified_at timestamptz`.
- `returns_derive_entity_obligations_internal(_entity_id, _actor)` — no client execute. Holds the derivation logic; start date = greatest(rule effective date, earliest valid-from of the institution's active licences); counts with `GET DIAGNOSTICS` for inserts and for closes; returns `{created, closed, reason}`. Reasons: no active licence, no matching rule, all matching obligations already exist.
- `returns_derive_entity_obligations(_entity_id)` — same signature and permission check (`manage_config`), delegates to the internal routine.
- `returns_generate_periods_internal(_obligation_id, _through)` — no client execute; the existing public routine keeps its check and delegates. Body unchanged.
- `trg_licenses_derive_reporting_obligations` — AFTER INSERT OR UPDATE OF status on `licenses`; acts only on a transition into an active status (same status list the derivation already uses); derives for the holder and creates periods up to today. Wrapped so a derivation failure never blocks licence issue (logged as a warning + audit entry).
- `returns_overdue_sweep(_as_of)` — same signature and caller check. For each unfiled, un-extended late period: record every stage whose day threshold is reached and not yet recorded. First run (no staged rows exist yet) records all reached stages with `is_baseline = true`, sends nothing, opens nothing, and writes the BASELINE audit summary of returns 30+ days late. Later runs: one notice per new stage (idempotency suffix = stage); ESCALATED inserts one row in `prudential_escalations` (type `late_return`, related type `return`, related id = the filing when one exists, otherwise the period; the period, obligation, due date and days late in `evidence`; no user as creator; audit event recorded) and stores its id on the stage event. The existing mirror trigger shows it in the Escalation Hub. The (period, stage) unique index guarantees one per period, including after the escalation is resolved or withdrawn. No routine in this fix updates or closes an escalation when the return is filed.
- `prudential_escalation_raise` is not changed and not used by the job: it requires a signed-in supervisor.
- `returns_daily_run()` — `service_role` only. Order: open ended SCHEDULED periods; generate periods for active calendar obligations through the next period; due-soon reminders (sets `due_soon_notified_at`); overdue sweep; audit entry with counts.
- `pg_cron` job `returns-daily-run`, once a day at `34 1 * * *` (one run per day), guarded like Fix 1's job.
- Due-soon lead time: one server-side setting `returns.due_soon_days` (default 7), read by `returns_due_soon_days()`. Stored in an existing settings table if one fits; otherwise a single-row `returns_settings` table readable by returns staff and changeable only by a Super Administrator. No screen.
- Due-soon reminder: for OPEN or SCHEDULED periods with no submitted/accepted/withdrawn filing, due within the setting and not yet reminded, enqueue the existing `compliance.return_due` event ("Return Due Reminder" template and its configured channels) with return name and due date, idempotent per period, then set `due_soon_notified_at`. No new template or event setting is created; if the event is switched off in the app, nothing is sent. A granted extension does not trigger a second reminder.
- Periods already inside the 7-day window on the first run get their one reminder then; periods already past due get none.

### Frontend

- `useWaveC.ts`: result type `{created, closed, reason}`.
- `EntityObligationsWorkbench.tsx`: the two messages above; button wrapped in `PermissionGate` (`returns_management.manage_config`). Nothing else on the page changes.

### Deliverables under `.lovable/reviews/returns-prudential/`

- `before-0102/` previous routine bodies, `rollback-0102.sql` (restores bodies, drops trigger, job, new routines and columns; never widens grants), `fix-03-obligations-deadlines.md`, `fix-03-fixtures.sql`, `verify-fix03.sql` and its output. No test records in the migration.
- One rule added to `drizzle/AGENTS.md` for the staged sweep and the internal/derive split.

### Verification (draft database, synthetic records, rolled back)

- Licence becomes active with valid-from this month: obligations start on valid-from, no period is overdue.
- Re-derive: exact created/closed counts; second run returns 0/0 with a reason; existing obligations untouched.
- Daily run twice on the same day: no duplicate periods, reminders or events.
- Due soon: reminder queued once at 7 days with the Return Due Reminder event; changing the setting to 14 moves the window without a code change.
- Stages at day 1, 7, 30: one event and one notice each; one prudential escalation at day 30, visible in the Escalation Hub; none on re-run or after it is resolved; filing the return afterwards leaves it open.
- First-run baseline: no notices, no escalations, summary lists the 30+ day returns.
- Extension requested or return submitted: no stage recorded.
- Grants read back; typecheck, unit tests against the Fix 2 baseline (9 known failures), action-coverage test; workbench checked in the browser as a synthetic user.

### Notes

- A user holding only `returns_management.edit` will no longer see the Re-derive button; the server already refuses them today.
- Accepting the draft schedules the daily job in the app; this needs your approval, as with Fix 1.
