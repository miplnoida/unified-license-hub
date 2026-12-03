-- ITEM A (DS-2 stage 4) - PREPARED, NOT APPLIED. Apply only after the QA-account test (owner condition).
-- second_factor_satisfied() is true for accounts with the check off, so all of this is a no-op for the
-- 71 current accounts (0 have it on, measured 3 Dec 2026).
-- Measured scope: 769 public tables (all with row security), 41 storage.objects policies,
-- 1,740 owner-rights routines callable by signed-in users, of which 1,218 (211 SQL, 1,007 plpgsql,
-- triggers excluded) do not pass through a shared authorization check and need the guard in step 3.

-- 1. Shared authorization checks: nothing is granted to the caller's own session until the check is passed.
--    Super Administrator is not exempt (is_super_admin itself answers false).
--    Same first line in is_super_admin, is_internal_staff, has_role, sec_has_permission, sec_can_manage_user,
--    sec_can_grant_role, sec_actor_covers_entity (current texts saved as *.before.sql in this folder).
CREATE OR REPLACE FUNCTION public.has_permission(_user_id uuid, _module text, _action text)
 RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  IF _user_id IS NOT NULL AND _user_id = auth.uid() AND NOT public.second_factor_satisfied() THEN
    RETURN false;
  END IF;
  RETURN _user_id IS NOT NULL
     AND (public.is_super_admin(_user_id) OR public.sec_has_permission(_user_id, _module, _action));
END;
$function$;

-- 2. Restrictive rule on every table with row security (service_role is not subject to row security;
--    backend functions are covered by step 4). The challenge needs no table read: the two_factor flag
--    is read inside second_factor_satisfied() with owner rights.
DO $$
DECLARE t record;
BEGIN
  FOR t IN SELECT c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname = 'public' AND c.relkind = 'r' AND c.relrowsecurity LOOP
    EXECUTE format('DROP POLICY IF EXISTS second_factor_required ON public.%I', t.relname);
    EXECUTE format('CREATE POLICY second_factor_required ON public.%I AS RESTRICTIVE FOR ALL TO authenticated '
                || 'USING ((select public.second_factor_satisfied())) WITH CHECK ((select public.second_factor_satisfied()))', t.relname);
  END LOOP;
END $$;
-- Storage: one restrictive policy on storage.objects for authenticated with the same predicate
-- (policy only; no change to managed storage tables or functions).
CREATE POLICY second_factor_required ON storage.objects AS RESTRICTIVE FOR ALL TO authenticated
  USING ((select public.second_factor_satisfied())) WITH CHECK ((select public.second_factor_satisfied()));

-- 3. Routines not covered by step 1 (1,218): OUTSTANDING. Each gets
--      IF NOT public.second_factor_satisfied() THEN RAISE EXCEPTION 'SECOND_FACTOR_REQUIRED' USING ERRCODE='42501'; END IF;
--    Exempt list to confirm by review: second_factor_satisfied, second_factor_revoke_current, public
--    register / complaint tracking routines that run signed-out. The per-routine list is generated from the
--    catalogue and reviewed before this item is applied; it is not written yet.

-- 4. Backend functions: _shared/secondFactor.ts gate with the caller's own token before any full-rights
--    client is used; exempt send-registration-otp, verify-registration-otp. OUTSTANDING (90 functions).

-- ROLLBACK POLICY: enforcement is never removed. A faulty statement is corrected by a new change.
-- If a table rule blocks the challenge itself, only that one table's rule is replaced with a narrower one.
