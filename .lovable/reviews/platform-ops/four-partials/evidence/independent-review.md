## Review: step-level SLA escalation in the overdue sweep + single-request Fit & Proper dashboard summary
Status: findings
Reviewed at: 2db3c85cfb907da6360d99c06fdac70b6c1ad16e (26 files changed)

### Checks
- typecheck: passed — newest build-errors.log entry is "build OK"

### Findings

#### 1. [high] Signed-in regulator staff can raise the step-escalation notice themselves and choose its recipients
- Class: Offer vs enforce / Identity and trust
- Where: drizzle/migrations/0316_m01_workflow_step_escalation_honoured.sql:77-87 (event `workflow.step_escalation` with recipient rule `payload_user` key `escalation_user_ids`)
- Counterpart: supabase/functions/dispatch-notification-event/index.ts:1154-1159 (`TRUSTED_SERVER_ONLY_EVENTS`), 1172-1194, 1207-1250, 1281-1285, 760-774
- Trigger: Any internal-staff user posts to `dispatch-notification-event` with their own session, `event_key: "workflow.step_escalation"` and `payload.escalation_user_ids: [<any user ids>]`. The dispatcher accepts user sessions, the event is not in `TRUSTED_SERVER_ONLY_EVENTS`, `escalation_user_ids` is not in `CALLER_CONTROLLED_NOTIFICATION_FIELDS`, and `stripRecipientNamingFields` runs only for non-staff callers.
- Impact: A high-severity, non-mutable "Escalated … to you as <role>" notice with caller-written step, record and role names is delivered to arbitrary users, bypassing the role-holder and regulator-scope filter and the "background job only" rule.
- Fix: Add `"workflow.step_escalation"` to `TRUSTED_SERVER_ONLY_EVENTS` in `supabase/functions/dispatch-notification-event/index.ts`. The sweep's service-key `admin.functions.invoke` (sla-escalation-sweep/index.ts:155) must still pass the worker gate.

#### 2. [high] Stages that fell due before 23 Dec 2026 are still escalated
- Class: Schema vs code (rule stated vs rule enforced)
- Where: drizzle/migrations/0316_m01_workflow_step_escalation_honoured.sql:29-30 (same in .lovable/reviews/platform-ops/four-partials/sql/0316_…sql)
- Counterpart: n/a
- Trigger: The cutoff compares `due_at + escalation_after_hours` with 2026-12-23 00:00 UTC, not `due_at`. A breached stage due 22 Dec 10:00 on a step with 24 hours (or due 20 Dec with 72 hours) passes the filter on the next sweep.
- Impact: Stages that fell due before the rule existed get a permanent append-only `escalated` event and a high-severity notice to the role holders, which the requirement forbids.
- Fix: In `sla_stage_claim_step_escalations` replace the cutoff with `AND i.due_at >= timestamptz '2026-12-23 00:00:00+00'` (ship as a new migration; 0316 is already journaled). Keep the `now() >= i.due_at + make_interval(...)` condition.

### Open questions
- Fit & Proper summary: counts match the old six reads under the same row-level rules, except the old type breakdown read was capped by the API row limit (1000 by default); above that the new breakdown is the correct one and differs from before.

### Not reviewed
