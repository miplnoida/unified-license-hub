# Fix 6 of 12 — Prudential detection

No business rows change. Existing breaches, alerts, escalations and actions stay as they are.

## What I found (read before changing anything)

| Item | Finding | Confirmed |
|---|---|---|
| PRU-13 | The current engine tests only `>=` and `<=`. A `between` threshold is resolved, counted, and always reported "within tolerance". The legacy engine treats the comparator as the required condition and uses the upper value for `between`. The current engine never reads the upper value at all. | Yes |
| PRU-12 | Every run inserts a fresh breach row (the only uniqueness is per run), and the notice trigger fires on every insert, so a daily run repeats the breach and its notices. | Yes |
| PRU-17 | The engine accepts any submitted, under-review or accepted version. The sweep picks the highest version number of the latest period, so a newer unaccepted amendment is evaluated instead of the accepted one. | Yes |
| PRU-18 | The engine opens no escalation at all. Escalations cannot point at a breach today (the allowed link types do not include it). Nothing stops two open supervisory actions for the same source record. | Yes |
| PRU-28 | The early-warning notice fires only for risk level "medium"/"low" or level "warning". The engine writes "amber" and "warn", so the notice never fires. | Yes |
| PRU-01 | The sweep reads institutions with a fixed limit of 2000 in no fixed order, and at most 500 filings and 500 versions per institution. | Yes |
| PRU-02 | The sweep logs "success" whenever it finishes, even if institutions failed. Risk-recompute failures are swallowed, and the recompute itself only prints save errors. | Yes |
| PRU-19 | The risk score counts breaches through legacy return ids. Current breaches have no legacy return id, so the count is always 0. It also counts warnings. | Yes |
| PRU-20 | The early-warning function reads a view built on the retired ratio store, sends a notice for every critical row on every run, and counts a send as successful even when it failed. | Yes |

Two further facts that shape the fix:

- Breach records are locked: no update or delete is allowed on them, by anyone. "Carry forward to the new run" therefore needs a decision (question asked).
- Nine screens and counters decide which breaches are "current" by matching the breach to the latest run of its filing version. A carried-forward breach must still match, or it would disappear from those screens.

## What changes

1. **One comparator rule (PRU-13).** A single shared server rule decides the level for every comparator (`>`, `>=`, `<`, `<=`, `=`, `between`, `outside`), with the legacy meaning: the comparator is the required condition, breach value is tested first, then warn value; `between`/`outside` use the upper value and give no result when it is missing. The engine uses only this rule. The deterioration early-warning direction keeps today's behaviour for `>=` and `<=`.
2. **Carry forward (PRU-12).** On a re-run, a breach that is identical (same filing version, metric, level, value, threshold value, comparator and threshold version) is carried to the new run through a separate link list; the breach record itself is never changed. No new breach, no notice, no escalation. A breach that differs is recorded as new. A breach that no longer applies is simply not carried and drops out of the current list, as today. Run totals report "new" and "carried forward" separately.
3. **Accepted version wins (PRU-17).** If a filing has an accepted version, the engine refuses any other version of that filing with a clear message. Filings with no accepted version behave as today for manual detection.
4. **One escalation per new breach (PRU-18).** A newly recorded breach-level row (not a warning, not a carried one) opens one escalation of type "threshold breach" for a supervisory decision, linked to the breach, visible in the Escalation Hub, with metric, value, threshold, filing reference and period in its evidence. If an open escalation already exists for the same institution, period and metric (for example after an amended version is accepted), no second one is opened. Supervisory actions: at most one open action per breach and per early-warning alert; a second attempt is refused with a clear message. Other sources keep today's behaviour.
5. **Warn-level notices (PRU-28).** The early-warning notice also fires for the engine's warn / amber rows. Carried-forward rows send nothing.
6. **Sweep paging (PRU-01).** The sweep asks the server for its work list in pages (ordered, no fixed ceiling) until every supervised institution is covered. For each institution it evaluates the accepted version of the latest period that has an accepted filing. Institutions with no accepted filing are counted as scanned and skipped. This is a behaviour change: today the sweep also evaluates submitted, unaccepted filings.
7. **Honest run log (PRU-02).** If any institution or any risk recompute fails, the run is logged as failed with scanned, evaluated, skipped, failed and recompute-failed counts and the error list. The risk recompute reports its own save failures instead of only printing them.
8. **Risk score breach count (PRU-19).** Count current, unacknowledged, breach-level rows by institution directly; warnings are not counted.
9. **Early warnings (PRU-20).** Read open critical alerts from the alert register. Each alert is announced once per detection run (a repeat call for the same alert and run sends nothing). Only sends the notification service confirms are counted; failed ones are counted separately and make the log "failed".

## Requested test

On a synthetic institution in this draft: accept a return whose ratio is below its threshold, run detection twice, and confirm exactly one breach and one escalation, one notice, and the second run reporting "1 carried forward, 0 new". Also: `between` inside and outside the range, warn-level notice, refusal of a newer unaccepted version, second open action refused, risk score counting 1.

Positive steps go through the screens where a screen exists (accepting the return, "Run sweep now"); the comparator and refusal cases run as rolled-back server checks.

## Not changed

- Thresholds, early-warning rules, existing breach, alert, escalation and action rows.
- The legacy engine, permissions, screens' layout, who may run detection.
- The schedules of the two daily jobs (they already exist; none is added).

## To check before accepting (read-only queries I will provide)

- Breaches or early-warning alerts that already have two open actions (the new rule would not install until resolved by you).
- Institutions the sweep will now skip because they have no accepted filing.
