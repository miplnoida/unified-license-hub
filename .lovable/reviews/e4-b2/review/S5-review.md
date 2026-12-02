# S5 - Portal defaults routine closed to signed-in users

Status: prepared, NOT executed. Defects: DEF-E4-09. Prepared 2 Dec 2026. Executes only on your separate approval of this item.

## Dependencies
- None. Independent of every other item.
- Checked 2 Dec: the routine is called by `register-pre-licensee`, `approve-pre-licensee` (service rights) and by the trigger `user_roles_seed_dynamic_role`, whose function runs as owner - none of them needs the signed-in grant.

## Operational impact
- Signed-in users can no longer run the routine directly. Registration, approval and role seeding continue to work.
- No data changes.

## Test cases (run inside one rolled-back transaction on synthetic QA accounts, then a post-check that no row changed)
1. Signed-in ordinary user calls the routine -> refused (permission denied).
2. Signed-out caller -> refused.
3. Insert of an applicant role row (rolled back) still seeds portal defaults through the trigger.
4. Service-rights call -> allowed.

## Complete statement (`sql/v2/s5-seed-portal-defaults-revoke.sql`)
```sql
-- S5 - seed_external_portal_defaults is called only by backend functions (register-pre-licensee,
-- approve-pre-licensee); signed-in users no longer need to run it (DEF-E4-09). NOT APPLIED.
REVOKE EXECUTE ON FUNCTION public.seed_external_portal_defaults(uuid, uuid, public.app_role, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.seed_external_portal_defaults(uuid, uuid, public.app_role, uuid) TO service_role;
```

## Undo (`sql/v2/s5-seed-portal-defaults-revoke.rollback.sql`)
```sql
GRANT EXECUTE ON FUNCTION public.seed_external_portal_defaults(uuid, uuid, public.app_role, uuid) TO authenticated;
```
