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

## 23 Dec open-items run (0298-0301)
- 0298 package gate. Rollback: recreate `has_permission`, `user_has_permission`, `has_any_permission`, `sec_user_permissions`, `notification_worker_kick` and the three `notify_*` routines without the `package_module_enabled` / `package_job_enabled` lines (bodies in this migration minus those lines); the two list tables may stay. Site settings: drop the two new read rules and recreate "Public read non-sensitive site_settings" for anon and authenticated with `key <> 'email_sms_settings'` (not recommended: re-exposes expiry rules). `PT404` back to `P0002` is not recommended.
- 0299. Rollback: recreate `enforce_permission`, `can_act_on_fp`, `can_manage_fp_config` without the package line; drop `package_module_status`.
- 0300. Rollback: `DROP POLICY package_module_on ON public.<each of the 23 fp_ tables>;` (rehearsed 23 Dec, see evidence).
- 0301. Rollback: recreate `sec_has_permission` as the single SQL statement in 0298.
- Functions: remove the `packageJobRefusal` line from the five functions and redeploy.
- Screens: `--success` back to `152 60% 40%` in `src/index.css`.
- Live test record: two package history rows at 08:06:18 and 08:07:30 UTC (Fit & Proper off, then restored). The final check run also started the two Fit & Proper jobs by hand once: 5 periodic reassessments were opened; the monitoring run re-screened nobody (DEF-E3-270).
- 0302 read rules. Rollback: recreate the three read rules as `can_read_application/can_read_licensee/can_read_license(auth.uid(), id)` only; drop `application_read_all`, `licensee_read_all`, `license_read_all`.
- fp-screening-run: remove the worker branch to return to staff-only starts (re-screening by schedule stops again).
- Test accounts: Super Admin role removed from licensing_supervisor, licensing_officer, qa-e4-officer via User Management (re-assign there if ever needed).

## 23 Dec remaining-cases run (0314)
- 0314 dashboard totals. Rollback: restore `supervisory_dashboard_operational_summary` from `.lovable/reviews/platform-ops/module19/sql/m19_dashboard_counts_single_scan.sql`'s preceding definition (also in `supabase/migrations/20261007041152_f5a0819a-1430-44fd-9323-6a9e46debc5f.sql`), then revoke and drop `supervisory_dashboard_application_summary(uuid)`. No business rows changed.
- Equivalence evidence: `evidence/m19finish/verify_counts.txt` compares all ten totals and the five pending rows with `get_application_list_page` for seven staff roles and four sector choices, and compares the whole dashboard result with the saved pre-change result. `verify_external.txt` checks the available external account. Signed-out calls are refused.
- Speed result: the agreed mixed-screen run remains 17 of 20 within 3 s, but Dashboard improved from 4.56 / 8.74 s to 3.35 / 3.28 s and there were no server errors. The separate dashboard-only diagnostic was intentionally harsher and saturated the service; it is not the agreed target run.
