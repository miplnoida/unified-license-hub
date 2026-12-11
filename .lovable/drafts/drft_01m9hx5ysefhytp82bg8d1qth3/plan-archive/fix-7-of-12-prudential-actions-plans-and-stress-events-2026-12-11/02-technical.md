# Technical details

## Migration `0106_prudential_actions_plans_stress` (CREATE OR REPLACE, grants kept)

- Before-bodies saved to `before-0106/`.
- `prudential_action_close_check(_action prudential_actions, _kind text, _actor uuid) RETURNS jsonb` — STABLE, SECURITY DEFINER, execute for service role only (called from owner-rights routines). Returns `{ok:true}` or `{error, code}` with codes `CLOSED`, `FORBIDDEN`, `OUT_OF_SCOPE`, `ISSUER_CANNOT_CLOSE`, `EVIDENCE_NOT_ACCEPTED`.
  - Scope and permission: `has_scoped_permission(actor,'prudential_supervision','manage_remediation', entity, sector, NULL)`; Super Administrator passes. `manage_remediation` is what `prudential_action_update` already enforces for closure.
  - Evidence: latest `entity_response` must be followed by a `supervisor_review` with decision `accepted`.
- `close_prudential_action`, `prudential_action_update` (closing statuses only) and `review_prudential_action_response` (Accept) call the check. Review Accept passes the response being accepted as the accepted evidence; Reject is unchanged apart from scope and open-state checks.
- `trg_prudential_actions_client_write_guard` BEFORE INSERT/UPDATE/DELETE: refuses when `current_user` is `authenticated` or `anon` (same technique as the Fix 1 assessment guard). Owner-rights routines, the daily job and the trusted backend are unaffected. Existing policies are left in place.
- `supervisory_plan_lifecycle`: before COMPLETED, only when the plan's `domain_code` is not AML/CFT, count `examinations` with `plan_id` and `stage` not in (`closed`,`cancelled`) and `supervisory_plan_assessment` joined to `supervisory_assessment` with status not in (`approved`,`closed`,`superseded`); raise `plan_has_open_work` (22023) with the counts.
- New `prudential_action_reminders` (action_id, due_date, stage, sent_at), unique (action_id, due_date, stage), RLS on with no policies, no client grants.
- `notify_overdue_prudential_actions`: days late = `returns_local_today() - due_date`; stage = highest of (1,7,14,30) reached; send when no row exists for that action and due date with stage >= it; exclude closed statuses and `awaiting_review`; insert the reminder row and queue the notice with idempotency suffix `overdue:d<N>:<due_date>`.
- Daily job `prudential-action-status-daily` (same schedule, 1 run per day) command extended with `select public.notify_overdue_prudential_actions();`, guarded by the pg_cron existence check.
- `prudential_stress_events`: add nullable `acknowledged_at timestamptz`, `acknowledged_by uuid`. No backfill.
- `prudential_stress_event_acknowledge`: `prudential_enforce('edit', entity)`, refuse when `acknowledged_at` is already set (the old `notified` flag is ignored), set `acknowledged_at/by`, leave `notified` untouched, audit as today. The return type is unchanged; the Stress tab reads the acknowledger's display name with the event through a small read routine `prudential_stress_event_acknowledgers(_entity_id)` gated like the event read rule, if staff names are not already readable there.
- `trg_prudential_stress_events_client_write_guard`: same client-role refusal.

## Edge function

- `evaluate-return-prudential`: remove the `update({ notified: true })` after the notice is sent. Redeploy.

## Frontend

- `usePrudentialActionLifecycle.ts`: add `['my_supervisory_actions']` to the invalidation.
- `usePrudentialSupervision.ts`: remove the automatic acknowledge loop in `useEvaluateStressForReturn`; add `useAcknowledgeStressEvent`; extend `StressEvent`.
- `PrudentialEntityProfile.tsx` Stress tab: "Acknowledged" column (name and time) and `GuardedButton` (`prudential_supervision.edit`); legacy note when `notified` is true and `acknowledged_at` is empty. The decision of which state to show lives in a small helper (`stressEventAcknowledgement.ts`) with unit tests.
- Closure refusal codes mapped to plain messages in the action drawer and Findings panel (text only).
- Small unit tests for the reminder-day list and the refusal messages mirror.

## Rollback (`rollback-0106.sql`)

Restores the before-bodies, drops the two guards and the check routine, restores the job command. Keeps the two new nullable columns and the reminder list so no record is touched. Never re-grants the sweep routines to signed-in users.

## Notes for the review note

- Follow-up: `submit_prudential_action_response` and Reject keep their own permission lists.
- Follow-up: reminder day counting uses the database date, like the overdue sweep.
