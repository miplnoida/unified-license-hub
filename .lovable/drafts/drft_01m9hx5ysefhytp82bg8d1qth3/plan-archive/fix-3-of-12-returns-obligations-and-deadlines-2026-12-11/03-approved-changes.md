## Changes agreed on approval (these override the sections above where they differ)

1. Start date per rule. An obligation starts on the valid-from of the licence that makes its rule applicable, or the rule's effective date when that is later.
   - In the licence trigger: the licence being activated. Only rules that this licence makes applicable (its sector, or a rule that requires an active licence) are derived from it.
   - In "Re-derive obligations": for each rule, the active licence whose sector matches the rule; if several match, the one with the earliest valid-from among those matching licences only. A rule that applies without any licence (institution sector only, no licence required) keeps the rule's effective date, as today.
   - The earliest valid-from across all of the institution's licences is not used.

2. Baseline per period. A stage is recorded as baseline (no notice, no escalation) whenever its stage date (due date + 1, 7 or 30 days) falls before the period was created, or before the first staged run. This covers periods back-filled by Re-derive or by period generation at any later time. The first-run summary of returns already 30+ days late is still written once.

3. Time zone. A second server-side setting, `returns.local_time_zone` (default `America/Jamaica`), sits beside `returns.due_soon_days`. "Today", days late, the due-soon window, period opening and the baseline comparison all use the local date in that zone, through one helper `returns_local_today()`. `CURRENT_DATE` and UTC dates are not used in the new routines. The job's run time stays fixed in UTC (01:34), which is the previous evening in Jamaica; the helper makes the result correct whatever the run hour.

4. Extensions.
   - Granted: stages count from the extended due date (the granted date already replaces the period's due date). Stages recorded before the grant stay as history; none is repeated.
   - Pending request: the period is paused — no stage recorded, no notice.
   - Refused or withdrawn: counting resumes from the original due date; stages reached during the pause are recorded on the next run and act normally (they are not baseline).
   - No period is excluded permanently because of an extension.

5. Escalation link. The prudential escalation is always linked to the reporting period: related type `reporting_period`, related id = the period. The filing id (when one exists), obligation, due date and days late go in `evidence`. This needs the allowed related types on prudential escalations widened to include `reporting_period` (constraint replaced with the same list plus this value; existing rows unaffected). Any screen label that lists related types gets a "Reporting period" label so the new value does not show as a raw code.

Verification additions: a licence activated in one sector does not create obligations for rules of another sector, and start dates follow the right licence; a back-filled period records passed stages as baseline with nothing sent; a run just after midnight UTC uses the Jamaica date; grant / pending / refused extension cases; escalation row carries related type `reporting_period` and the filing id in evidence.
