# Fix 1 of 12 — Returns and prudential security hotfixes (2026-12-11)

Draft `drft_01m9hx5ysefhytp82bg8d1qth3`. Migration `0100_returns_prudential_security_hotfixes` — applied to this draft's own database only. No business rows changed. Rollback: `rollback-0100.sql` (previous definitions kept verbatim in `before-0100/`).

## Found before the change
- **RET-09** `returns_can_view_filing_scope` and five more read routines passed anyone with `returns_management.view`, which three external roles hold. Confirmed live before the fix: a synthetic institution user listed both institutions in both queues and the calendar, opened the other institution's filing detail, and read its evidence, extension and overdue rows.
- **RET-10** `returns_extract_metrics` executable by `authenticated` with no caller check. `returns_validate_filing` rebuilt results for any version: the pre-fix run deleted a stored result of a SUBMITTED version when the institution user of another context called it.
- **PRU-09** the existing guard covered only status/sign-off fields. In this draft `authenticated` holds no INSERT/UPDATE privilege on `prudential_assessments`, so direct writes were already refused at the table grant; the update rule was unreachable here.
- **PRU-26** both sweep routines executable by `authenticated` with no check; an institution user ran both before the fix. Only the two page buttons called them.

## Changed
1. Staff test (`sec_is_internal_user` AND NOT `has_external_role` AND permission) in: `returns_can_view_filing_scope`, `returns_filing_metrics_display`, `returns_filing_detail`, `returns_filing_queue`, `returns_metric_series`, `returns_entity_calendar`, `returns_new_return_options`. Inherited through the helper: `returns_filing_queue_v2`, `returns_filing_queue_counts`, `returns_filing_workflow_state`, `returns_filing_related_cases`, `returns_resolve_legacy_filing`.
2. **Deviation from the plan:** the read rules on `return_filing_evidence`, `return_filing_extensions`, `return_overdue_events` carried their own bare permission check as well as the helper, so they did not inherit the fix. Each rule now reads `is_super_admin OR returns_can_view_filing_scope(entity_id)` (ALTER POLICY).
3. `returns_validate_filing`: sealed (anything other than DRAFT / CORRECTION_REQUESTED) returns stored counts + `sealed`, `results_on_record`; unsealed recalculates for filer, preparer, staff reviewer or Super Administrator.
4. `returns_extract_metrics`, `mark_prudential_actions_overdue`, `mark_prudential_actions_breached`: execute revoked from PUBLIC, anon, authenticated; granted to service_role.
5. `trg_prudential_assessments_content_write_guard` (BEFORE INSERT OR UPDATE).
6. Daily job `prudential-action-status-daily`, `10 0 * * *`, 1 run/day. **Accepting the draft schedules it in the app.**
7. Prudential Actions page: two sweep buttons and their mutations removed; note added.

## Verified (this draft, synthetic personas `qa-f1-*@qa.olras.invalid`, fixtures `fix-01-fixtures.sql`)
- `scripts/verify-returns-prudential-fix01.py` through the Data API as signed-in personas: 49/49 expectations pass after the fix; 27 failed before it.
  - Institution user: queues, counts and calendar show only own institution; detail / workflow state / related cases / metrics display of the other institution refused (42501); evidence, extension and overdue rows own institution only.
  - Returns officer and view-only staff: all 21 read observations identical before and after.
  - Sealed version: stored counts returned, stored row ids identical before and after the calls; no-rows case returns `errors 0, warnings 0, can_submit true, sealed true, results_on_record false`.
  - `authenticated` refused (42501) on the three service-role routines for every persona.
- `scripts/verify-returns-prudential-fix01-submit.sql` (rolled back): view-only staff refused by `returns_submit_filing` with the unchanged message; staff with `create` submitted successfully through the new validate check; staff reviewer recalculated an unsealed version; assessment saved through `prudential_assessment_save_draft` with the new guard in place.
- Read-back: grants (`authenticated` false, `service_role` true), guard trigger enabled, job present and active.
- Browser, signed in as the synthetic prudential user: note visible, no sweep buttons, New action still present, no page errors.

## Not verified / open
- **PRU-09 guard not exercised directly:** it fires only for the `authenticated` database role, and here that role is already refused by the table grant before the trigger runs. Check the app with: `select has_table_privilege('authenticated','public.prudential_assessments','update'), has_table_privilege('authenticated','public.prudential_assessments','insert');`
- **Institution submitter positive case not covered:** the synthetic institutions hold no licence, so `returns_entitlement_ok` refuses the institution user at submit and at validate alike (same rule both sides). Needs a licensed synthetic institution.
- **Mixed-role staff accounts** in the app: run the query below before accepting; any row would lose the all-institutions view.
- `app_certification_runner` still holds execute on the three service-role routines (pre-existing grant, outside this fix).
- `authenticated` holds TRUNCATE on `prudential_assessments` in this draft (pre-existing, not reachable through the Data API, outside this fix).
- Fixture rows and the four synthetic sign-ins remain in this draft's data only; they never move to the app.

```sql
SELECT p.id, p.email, p.full_name, p.user_type,
       public.sec_is_internal_user(p.id) AS internal_account,
       public.has_external_role(p.id)    AS has_external_role
  FROM public.profiles p
 WHERE public.has_permission(p.id, 'returns_management', 'view')
   AND NOT public.is_super_admin(p.id)
   AND (NOT public.sec_is_internal_user(p.id) OR public.has_external_role(p.id))
   AND (public.sec_is_internal_user(p.id) OR public.is_internal_staff(p.id))
 ORDER BY p.email;
```
