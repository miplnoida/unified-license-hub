# Fix 6 of 12 — Prudential detection

Date: 2026-12-11 · Migration: `drizzle/migrations/0105_prudential_detection.sql` · Rollback: `rollback-0105.sql`
Before-definitions: `before-0105/` · Fixtures (draft only): `fix-06-fixtures.sql` · Checks: `verify-fix06.sql`

No business rows change. Breach records stay fully locked (`tg_rtb_no_update` untouched).

## What was found (read before changing)

| Item | Finding |
|---|---|
| PRU-13 | The engine tested only `>=` and `<=`; `between` always came out "within tolerance"; the upper value was never read. |
| PRU-12 | Every run inserted a new breach row; the notice trigger fired on every insert. |
| PRU-17 | Any submitted / under-review / accepted version was evaluated; the sweep picked the highest version number. |
| PRU-18 | The engine opened no escalation; escalations could not link to a breach; nothing limited open actions per source. |
| PRU-28 | The early-warning notice looked for "medium / low / warning"; the engine writes "amber / warn". |
| PRU-01 | Fixed limit of 2000 institutions, unordered; 500 filings and 500 versions per institution. |
| PRU-02 | The run was logged "success" whenever it finished; recompute failures were swallowed. |
| PRU-19 | Breaches were counted through legacy return ids (always 0 for current breaches) and included warnings. |
| PRU-20 | Read a view on the retired ratio store; re-sent every critical row each run; counted failed sends as sent. |

Found while building (see "Deviations"): the old early-warning call went to a part of the notification
service that answers "Unknown action", so that notice was never actually sent.

## What changed

Server (migration 0105):

- `prudential_threshold_level(comparator, value, warn, breach, upper)` — the one comparator rule (`>`, `>=`, `<`, `<=`, `=`, `between`, `outside`). The comparator is the required condition; breach value is tested first, then warn value. `between` / `outside` without an upper value return "not evaluated". Service role only.
- `_prudential_canonical_detect_run` — uses the shared rule; reads the upper value with the same version resolution as `prudential_resolve_threshold`; records "not evaluated: threshold missing upper value" and a `not_evaluated` count; refuses a non-accepted version when the filing has an accepted one; carries an identical breach forward by a link row; opens one escalation per new breach; engine version `a2.canonical.v2`; run start/finish use the wall clock so runs in one transaction keep their order.
- `prudential_breach_run_links (breach_id, run_id, seen_at)` — one row per breach per run, unique. Readable only when the breach is readable; no client insert, update or delete. The breach's own run stays "first detected in".
- `v_prudential_current_breaches` (same columns) and the engine's repeated-breach count — a breach is current when linked to the latest run of its filing version, or (rows from before the link list, not back-filled) when its own run is that latest run.
- `prudential_escalations` may link to a breach (`related_type = 'breach'`, type `threshold_breach`); additive.
- `trg_return_threshold_breach_notification` — early-warning notice also for `amber` / `warn`.
- `prudential_action_issue` — at most one open action per breach and per early-warning alert (`return_breach`, `ewi_alert`); refusal names the existing action reference. Checked under a per-record lock, so it holds even without the index. Other sources unchanged.
- `prudential_sweep_targets(after, limit, entity)` — paged work list: every institution in a fixed order with the accepted version of its latest accepted reporting. Service role only.
- `prudential_ewi_alerts.announced_run_key` — marker for "announced once per detection run".

Background functions:

- `prudential-monitoring-sweep` — pages through the work list (500 per page, no ceiling); accepted versions only; institutions without one are counted as skipped; logged **failed** with counts and errors when any institution or any risk recompute fails.
- `risk-score-recompute` — counts current, unacknowledged, breach-level rows by institution; warnings not counted; reports its own save failures (`ok: false`, `failed`, `errors`).
- `evaluate-prudential-early-warnings` — reads open critical alerts from `prudential_ewi_alerts`; one notice per alert per detection run; counts a notice only when the notification queue accepted it; logged failed when any was refused.

Screens (text only, no new buttons): "Run monitoring sweep" and the risk recompute now say "finished with failures" / show the error when the run reports failures instead of "completed".

## Migration never fails on acceptance (approved change 1)

- The duplicate check inside `prudential_action_issue` is always active.
- `prudential_actions_open_source_uq` and `prudential_escalations_breach_uq` are created inside a guarded block: if existing rows conflict, the index is skipped, a NOTICE lists the conflicting records, and the migration continues.
- In this draft both indexes were created (check H3). In the app: run `verify-fix06.sql` 0a before accepting and 0d after. A skipped index can be installed in a later fix once the duplicates are resolved.
- The link list is a new empty table; the widened escalation link type keeps every existing value.

## Detection on acceptance (approved change 3)

`trg_prudential_detect_on_acceptance` runs the engine the moment a version becomes accepted, for the accepted version; this fix does not change it. If that run fails, the trigger records a failed run with the error and the acceptance still goes through. The daily accepted-only sweep is therefore a backstop. Shown in the browser journey: the breach and escalation exist after acceptance, before any sweep.

## Verification

Run in the browser (test Super Administrator, synthetic QA-F1 Institution A) — `browser-fix06-acceptance-and-sweep-2026-12-11.txt`:

- Started review and accepted the submitted return on the filing screen (capital ratio 6 against a required >= 8).
- After acceptance, before any sweep: 1 breach, 1 escalation, 1 link, 1 breach notice, 1 completed run.
- "Run monitoring sweep" twice from Prudential engine operations: each run "0 new, 1 carried forward"; still **exactly 1 breach and 1 escalation**, 1 notice; links 2 then 3; feed log "success"; 3 scanned, 1 evaluated, 2 skipped (no accepted filing).
- Risk score for the institution counts 1 prudential breach.

Run in the browser — `browser-fix06-early-warning-2026-12-11.txt`: "Recompute" on Early warnings twice with one open critical alert: first run queued 1 notice, second run queued 0 ("already announced 1").

Run on the server in one rolled-back transaction — `verify-fix06-output-2026-12-11.txt` (53 lines):

- A: 18 comparator cases, all as expected (including `between` inside / outside, warn band, missing upper value, `outside`).
- B: acceptance through the normal review command ran detection itself: 2 breaches (one via `between`), 1 warning, 1 "not evaluated"; 2 escalations with audit entries and Escalation Hub entries; warn-level row queued the early-warning notice.
- C: second and third run: 0 new, 3 carried forward; no new breach, escalation or notice; breach keeps its first run; breach update still refused; risk count 2 (warning excluded).
- D: a new threshold version gives 1 new breach and no second escalation while one is open for the same period and metric.
- E: newer unaccepted version of a filing with an accepted version is refused, nothing recorded; a filing with no accepted version is still evaluated on manual detection.
- F: work list and paging (page size 1 → 3 pages for 3 institutions), single-institution filter.
- G: second open action refused for a breach and for an alert; allowed after the first is cancelled; two open actions from another source still allowed; index refuses a direct duplicate.
- H: grants (new routines service role only), link list read-only for signed-in users, both indexes present, lock trigger present.

Read-only / negative checks through the app's data interface: an institution viewer reads 0 links, 0 breaches and 0 current breaches; a Super Administrator reads 3 links; insert and delete on the link list and calls to the two internal routines are refused (403) for both.

Scripted or read only, NOT exercised:

- The "index skipped" branch of the guarded block (this draft has no duplicates).
- A sweep with a failing institution or failing recompute (no failing institution in this draft); the failed-status path was read, not run.
- Delivery of queued notices (queue acceptance only; no emails sent).
- The scheduled (worker-triggered) invocation of both jobs; runs were started from the screens.
- A sweep over more than one page of real institutions (paging proved on the server with page size 1).

## Deviations from the plan

1. Early-warning notices go through the standard notification queue (`notification_enqueue_event`, the channel the breach notice uses) under the configured event `prudential.early_warning_triggered`. The old call (`send-notification` with event `prudential.early_warning`) reaches a branch that answers "Unknown action" and that event has no template, so it never delivered. "Counted as sent" now means "accepted by the queue"; delivery is the dispatcher's job.
2. The once-per-run rule uses both the queue's idempotency key and the `announced_run_key` marker.
3. Two screens got a wording change so a failed run is not shown as completed.

## To check before accepting (read-only, `verify-fix06.sql` Section 0)

- 0a: breaches / alerts that already have more than one open action.
- 0b: institutions the sweep will now skip because they have no accepted filing.
- 0c: active `between` / `outside` thresholds with no upper value (will report "not evaluated").
- 0d (after accepting): which guarded indexes exist.

## Rollback

`rollback-0105.sql` restores the previous engine, current-breach list, notice trigger and action routine, drops the two helper routines and the two indexes, and drops only the link list. No breach, escalation, alert, action or run is deleted. It never grants the engine to `authenticated`. The widened escalation link type and the unused marker column stay. The three background functions must be restored from the previous commit with it.

## Follow-ups (not changed in this fix)

- PRU-33: the Early warnings screen list still reads the view on the retired ratio store; only the background function was moved.
- PRU-34: the sweep evaluates one accepted filing per institution (latest period). Other accepted returns of the same institution are evaluated at acceptance only.
- PRU-35: "current" follows the latest run of a filing version whatever its status, so a failed latest run hides that version's current breaches until the next good run.
- PRU-36: warn-level breach rows store the breach value as their threshold value (kept as before).
- Escalation Hub mirror may share one open hub entry per institution (same known limit as Fix 3).
- `app_certification_runner` still holds execute on the new internal routines through default privileges (same as earlier fixes).
- Note for Fix 11: PFMI approval opens one action per principle rated partly / not observed; its duplicate protection is per principle rating and is handled there, not here.
