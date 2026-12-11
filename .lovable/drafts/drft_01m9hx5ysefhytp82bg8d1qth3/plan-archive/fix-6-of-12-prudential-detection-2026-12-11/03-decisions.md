# Decisions

## Carry forward (answered)

- Breach records stay fully locked. The lock trigger is not touched. (Option A in the technical section is dropped.)
- New link list `prudential_breach_run_links` (breach id, run id, time seen), one row per breach per run, unique on (breach, run).
- The engine adds a link row for every breach it records (its first run) and for every identical breach it finds again on a re-run. A re-run that finds an identical breach adds a link row only: no new breach, no notice, no escalation.
- The breach's own run stays as "first detected in" and is never changed.
- The current-breach list (`v_prudential_current_breaches`, read by nine screens and counters) and the engine's repeated-breach count read the breaches linked to the latest run of the filing version.
- Existing breaches have no link rows and none are back-filled (no business rows change): a breach whose own run is the latest run still counts as current, so nothing disappears on acceptance.
- Read rules on the link list mirror the breach read rules (a link is readable only when its breach is); no insert, update or delete for any client; only the engine writes.
- Rollback drops only the link list as far as data objects go: breaches, escalations, alerts and actions are left alone. It must also restore the previous engine and current-list definitions, because they would otherwise refer to a list that no longer exists. Breaches carried forward after the fix then show as current only if their own run is the latest, as before the fix.

## Action uniqueness (answered)

- At most one open action per breach and per early-warning alert (source types `return_breach` and `ewi_alert` with a source record). "Open" means every status except completed, waived and cancelled.
- A second attempt is refused with a clear message naming the existing action reference; nothing is written.
- Actions from every other source (escalation, assessment, examination finding, stress indicator, group risk, PFMI and manual) keep today's behaviour.
- Note carried to Fix 11 in the review note: PFMI approval opens one action per principle rated partly / not observed; its duplicate protection is per principle rating and is handled in that fix, not here.
- Pre-acceptance read-only query in `verify-fix06.sql` Section 0: breaches or alerts that already have two open actions (the rule would not install in the app until you resolve them).
