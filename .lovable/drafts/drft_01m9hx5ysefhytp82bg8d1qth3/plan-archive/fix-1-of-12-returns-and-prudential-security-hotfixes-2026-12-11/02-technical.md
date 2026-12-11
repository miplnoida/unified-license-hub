## Technical details

**Migration `0100_returns_prudential_security_hotfixes`** (via the migration tool, which registers the journal entry and snapshot):

- `CREATE OR REPLACE` of the helper and the six routines listed under "RET-09 line changes"; each body is otherwise byte-identical and grants are preserved.
- `CREATE OR REPLACE FUNCTION public.returns_validate_filing(uuid)` — sealed/unsealed branch and caller check as above; rule evaluation text unchanged.
- `REVOKE EXECUTE ... FROM PUBLIC, anon, authenticated; GRANT EXECUTE ... TO service_role` for `returns_extract_metrics(uuid)`, `mark_prudential_actions_overdue()`, `mark_prudential_actions_breached()`.
- `CREATE FUNCTION public.trg_prudential_assessments_content_write_guard()` + `BEFORE INSERT OR UPDATE` trigger; same `current_user IN ('authenticated','anon')` test as the existing sign-off guard; raises `prudential_assessment_content_via_routine_only` (42501).
- `cron.schedule('prudential-action-status-daily', '10 0 * * *', 'select public.mark_prudential_actions_overdue(); select public.mark_prudential_actions_breached();')`, guarded so a database without the scheduler still applies the migration. 1 run per day.
- No `UPDATE`, `DELETE` or `INSERT` on business tables.

**Frontend**

- `src/pages/prudential/ActionsList.tsx`: remove the two buttons and now-unused imports; add the note.
- `src/hooks/usePrudentialSupervision.ts`: remove `useMarkOverdue`. `src/hooks/usePrudentialActionLifecycle.ts`: remove `useSweepBreachedActions`.
- No new or changed button, so no new `PermissionGate`; `src/test/rbac/actionCoverage` re-run to confirm the removed markers leave it green.

**Rollback** — `.lovable/reviews/returns-prudential/rollback-0100.sql`: restores the eight previous function bodies verbatim, drops the content guard trigger and function, unschedules the daily job. It does not re-grant `returns_extract_metrics` or the two sweep routines to `authenticated`.

**Review note** — `.lovable/reviews/returns-prudential/fix-01-security-hotfixes.md`: findings before the change, exact SQL, what was verified and what was not.

**AGENTS.md** — one line each in `drizzle/AGENTS.md` for the staff-read test, the service-role-only routines and the content guard.

## Verification

`scripts/verify-returns-prudential-fix01.sql` — runs in one rolled-back transaction with synthetic personas and two synthetic institutions (roles granted as the TEST super administrator, per the fixture rule). This draft has no users or filings, so nothing real is read or changed.

- **Regulated Entity User:** filing queue (`returns_filing_queue_v2`, `returns_filing_queue`, counts) and reporting calendar (`returns_entity_calendar`) list only their own institution; detail, metric series, workflow state, related cases and new-return options are refused for the other institution; rows of `return_filing_evidence`, `return_filing_extensions` and `return_overdue_events` are visible for their own institution only.
- **Returns officer (internal, view):** queue, calendar and the three tables above return the same rows before and after the migration (captured before applying, compared after).
- **Submission:** an institution submitter and a staff user with `create` both submit an unsealed version successfully through the new validate check. A staff user holding only `view` is refused by `returns_submit_filing` with the same message as before the change, is refused recalculation of an unsealed version, and gets stored results for a sealed one.
- **Sealed versions:** result rows identical before and after a validate call; the no-rows case returns the defined shape and writes nothing.
- **Grants:** `authenticated` refused on `returns_extract_metrics` and both sweep routines; daily job present.
- **Assessments:** direct rating / evidence / narrative update and a direct insert carrying them refused; create, save-draft, transition and link routines accepted.
- Typecheck and unit tests (including `src/test/rbac/actionCoverage`) compared with the pre-change baseline; any new failure reported.
- Browser: the Actions page shows the note and no sweep buttons, if a staff QA session is available; otherwise reported as not checked.

## Confirmed before building

- **Screen calls to the revoked routines:** `returns_extract_metrics` — none in `src` or `supabase/functions`. The two sweep routines — only `usePrudentialSupervision.ts:593` and `usePrudentialActionLifecycle.ts:237`, both removed by this fix. No backend function calls any of the three.
- **Direct writes to `prudential_assessments`:** none. The screens only read it (three hooks/components) and reports read it; saves go through `prudential_assessment_create`, `_save_draft` and `_transition`.
- **Owner rights:** `prudential_assessment_create`, `prudential_assessment_save_draft`, `prudential_assessment_transition` and `supervisory_assessment_link_domain_record` are all SECURITY DEFINER, owned by `postgres`, `search_path = public`. Inside them `current_user` is `postgres`, which the guard lets through. `returns_submit_filing` is the same.

## Mixed-role account query (read-only, run against the app before approving)

Lists accounts that read all returns as staff today and would stop after this fix: internal accounts that also hold a legacy applicant/licensee role, and legacy-only staff that the role model does not class as internal.

```sql
SELECT p.id, p.email, p.full_name, p.user_type,
       public.sec_is_internal_user(p.id) AS internal_account,
       public.has_external_role(p.id)    AS has_external_role,
       (SELECT string_agg(r.name || ' (' || r.role_type || ')', ', ' ORDER BY r.name)
          FROM public.sec_user_roles ur
          JOIN public.sec_roles r ON r.id = ur.role_id
         WHERE ur.user_id = p.id AND ur.status = 'active') AS active_roles,
       (SELECT string_agg(ur.role::text, ', ' ORDER BY ur.role::text)
          FROM public.user_roles ur WHERE ur.user_id = p.id) AS legacy_roles
  FROM public.profiles p
 WHERE public.has_permission(p.id, 'returns_management', 'view')
   AND NOT public.is_super_admin(p.id)
   AND (NOT public.sec_is_internal_user(p.id) OR public.has_external_role(p.id))
   AND (public.sec_is_internal_user(p.id) OR public.is_internal_staff(p.id))
 ORDER BY p.email;
```

Zero rows means every staff account keeps today's results. Any row is an account to correct (or a reason to change the staff test) before accepting.

## Not changed

- `can_view_entity_returns`, `can_read_return_filed`, `can_read_return_filed_row`, `can_read_entity_returns` and the table read rules that check `view_all_entities` or `edit`.
- Accepting the draft carries this migration to the app with no extra step; this draft's own data never moves.
