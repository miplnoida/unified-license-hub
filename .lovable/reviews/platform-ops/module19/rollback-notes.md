# Module 19 rollback notes (23 Dec 2026)

Applied: 0288-0294. Each can be reverted on its own; none changed stored business records.

- 0288 background jobs / failed-job recovery. Rollback: `GRANT EXECUTE ON FUNCTION public.worker_kick(text), public.notification_worker_kick(text), public.escalation_health_sweep(integer) TO authenticated;` (not recommended: re-opens job starting to every user); restore `integration_retry_assert_operator` to settings.edit only; restore the `integration_logs` read policy to the two legacy role checks; drop `integration_operator_run_worker`, `licensing_provisioning_task_list`, `licensing_provisioning_replay`; restore `licensing_provisioning_claim` without the stale-processing branch. The four `replay_*` columns on `licensing_provisioning_outbox` stay (additive).
- 0289 scheduled notice routines. Rollback: `GRANT EXECUTE ... TO authenticated` on the five `notify_*` functions (not recommended).
- 0290 / 0291 My Work assignment. Rollback: recreate `supervisory_work_item_assign` as the earlier owner-rights function (body in migration 0290's predecessor in the migration history) and drop `supervisory_work_item_assign_apply`; recreate `supervisory_work_item_source` without the closed-examination condition on the information-request branch.
- 0292 My Work list order. Rollback: previous `supervisory_work_queue` body (limit before ordering).
- 0293 prudential read rule. Rollback: recreate the three SELECT policies with `can_read_prudential_entity(auth.uid(), entity_id)`; drop `prudential_scope_entity_ids()`.
- 0294 activity log read rule. Rollback: recreate the policy as `USING (is_internal_staff(auth.uid()))`.
- Functions `fp-monitoring-sweep`, `fp-cycle-scheduler`: to stop the scheduled runs again, remove the worker gate (or unschedule the three Fit & Proper jobs).

QA records touched: assignment overlay on `EXAMINATION_STAGE_DECISION:caaa7361-...` (owner back with the Inspection Supervisor); set-up job for VRF-WF-303484ba completed (second certificate version on LIC-2026-000124). No temporary roles or accounts were created.
