# Workflow SLA display consistency

## Finding
The shared Total SLA badge displayed the sum of actual elapsed processing time, not the configured SLA budget. An eight-hour elapsed value could therefore appear alongside a 72-hour stage limit without either clock calculation being wrong.

## Change
- Display the configured workflow-step budget as Total SLA and elapsed time separately.
- Use the latest persisted stage duration for each step, consistent with the existing current-step clock source; otherwise use the configured approval-step duration.
- Missing durations or failed reads do not produce a partial total presented as a complete SLA.
- Remaining time and percentage continue to describe the current step, not the complete workflow budget.
- No configuration, business records, backend commands, permissions or schedulers changed.

## Verification
Eight focused tests passed: configured totals, persisted duration precedence, missing configuration, 72h limit after 8h elapsed yielding 64h remaining, fresh-query reload with controlled responses, and existing date regressions. Latest observed preview build: 2026-12-09T09:47:06Z, build OK. Diff whitespace check passed.

Signed-in browser verification against the reported workflow remains pending: no authorized QA case session was used in this turn. Controlled tests do not change the certification tracker or workbook statuses. No publishing performed.