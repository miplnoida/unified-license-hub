# S7 - Scoped account visibility for account administrators

Status: prepared, NOT executed. Defects: DEF-E4-03. Prepared 2 Dec 2026. Executes only on your separate approval of this item.

## Dependencies
- S2 (helpers). Apply after regulators are assigned to the administrators concerned, otherwise their list stays empty.
- Before calling S7 complete: any export function that reads accounts with service rights must be checked (not yet done).

## Operational impact
- Adds one read rule; removes nothing. A holder of "view accounts" sees an account only when that account's regulators are inside their own. Super Administrators and each user's own profile are unchanged.
- With today's data the Security Administrator still sees nobody.

## Test cases (run inside one rolled-back transaction on synthetic QA accounts, then a post-check that no row changed)
1. Security Administrator, no regulator -> sees only own profile.
2. Synthetic viewer with regulator R1 -> sees accounts in R1, not R2, not unassigned.
3. Probe of another administrator's scope through the helper -> false.
4. Ordinary staff without the permission -> unchanged.
5. Super Administrator -> all accounts.

## Complete statement (`sql/v2/s7-profiles-read-for-user-admins.sql`)
```sql
-- S7 v2 - account administrators see only the accounts inside their management scope (DEF-E4-03). NOT APPLIED.
-- Needs S2 v2 (sec_user_regulators, sec_actor_covers_regulators). Super Administrators already read all profiles.
-- Callable by signed-in users only for their own id, so it cannot be used to probe other administrators' scope.
CREATE OR REPLACE FUNCTION public.sec_can_view_user(_actor uuid, _target uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _actor IS NOT NULL AND _actor = auth.uid()
     AND public.has_permission(_actor, 'user_management', 'view')
     AND public.sec_actor_covers_regulators(_actor, public.sec_user_regulators(_target));
$fn$;
REVOKE ALL ON FUNCTION public.sec_can_view_user(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sec_can_view_user(uuid, uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.sec_user_regulators(uuid) TO service_role;

CREATE POLICY "User administrators can read profiles in scope" ON public.profiles
  FOR SELECT TO authenticated
  USING ((SELECT public.has_permission((SELECT auth.uid()), 'user_management', 'view'))
         AND public.sec_can_view_user((SELECT auth.uid()), id));
```

## Undo (`sql/v2/s7-profiles-read-for-user-admins.rollback.sql`)
```sql
DROP POLICY IF EXISTS "User administrators can read profiles in scope" ON public.profiles;
DROP FUNCTION IF EXISTS public.sec_can_view_user(uuid, uuid);
```
