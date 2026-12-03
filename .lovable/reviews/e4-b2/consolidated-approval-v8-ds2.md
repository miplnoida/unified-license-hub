# Approval package v8 - DS-2: server-side second sign-in check (NOT APPLIED)

Status: awaiting owner approval. Nothing below has been run.

## Root cause (confirmed by reading the code and live data, 2026-12-03)
- `AuthContext` treats the browser value `two_factor_verified_user_id` as proof. No database rule or backend function checks it.
- `verify-registration-otp` (purpose `login_2fa`) takes the email from the request body and does not bind the result to a session.
- `Profile.tsx` lets a password-only session switch `two_factor_enabled` off directly; the profile protection trigger does not cover that column.
- Live exposure today: 0 accounts have two-step sign-in enabled, so no account is currently relying on the control. Enforcement can therefore be introduced without locking anyone out.

## Design
One server record per signed-in session, one predicate everything calls.

| Requirement | How it is met |
|---|---|
| Session binding | Record keyed by the `session_id` claim of the caller's token; predicate compares it with `auth.jwt()`. |
| Expiry | `expires_at` = verification time + 12 hours (shorter than or equal to the sign-in session). |
| Replay prevention | One code verifies one session: `otp_id` is unique; the code row is already single-use; the email comes from the token, never the request. |
| Sign-out invalidation | `second_factor_revoke_current()` is called before sign-out; a deleted session's id is never reissued. |
| Direct API protection | `has_permission` returns false for the caller's own id until the predicate holds; restrictive rules on owner-row tables; shared backend gate returns 403. |
| Cannot be switched off with a password alone | Trigger refuses changing `two_factor_enabled` unless the predicate holds. |

## Stage 1 - record and predicate (no behaviour change for any account today)
```sql
CREATE TABLE public.auth_second_factor_sessions (
  session_id  uuid PRIMARY KEY,
  user_id     uuid NOT NULL,
  otp_id      uuid NOT NULL UNIQUE,
  verified_at timestamptz NOT NULL DEFAULT now(),
  expires_at  timestamptz NOT NULL,
  revoked_at  timestamptz
);
CREATE INDEX auth_second_factor_sessions_user_idx ON public.auth_second_factor_sessions (user_id);
GRANT ALL ON public.auth_second_factor_sessions TO service_role;
ALTER TABLE public.auth_second_factor_sessions ENABLE ROW LEVEL SECURITY;
-- no client policies: only the verification function (service role) writes; nobody reads it directly.

CREATE OR REPLACE FUNCTION public.second_factor_satisfied()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT CASE
    WHEN auth.uid() IS NULL THEN true   -- trusted backend callers carry no user
    WHEN NOT COALESCE((SELECT p.two_factor_enabled FROM public.profiles p WHERE p.id = auth.uid()), false) THEN true
    ELSE EXISTS (
      SELECT 1 FROM public.auth_second_factor_sessions s
       WHERE s.session_id = NULLIF(auth.jwt() ->> 'session_id', '')::uuid
         AND s.user_id = auth.uid() AND s.revoked_at IS NULL AND s.expires_at > now())
  END
$$;
REVOKE EXECUTE ON FUNCTION public.second_factor_satisfied() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.second_factor_satisfied() TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.second_factor_revoke_current()
RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path TO 'public' AS $$
  UPDATE public.auth_second_factor_sessions SET revoked_at = now()
   WHERE session_id = NULLIF(auth.jwt() ->> 'session_id', '')::uuid AND user_id = auth.uid() AND revoked_at IS NULL
$$;
REVOKE EXECUTE ON FUNCTION public.second_factor_revoke_current() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.second_factor_revoke_current() TO authenticated;
```
Code in the same stage:
- `verify-registration-otp`: for purpose `login_2fa` require the caller's token, take email and `session_id` from its verified claims, and on a correct code insert the record (conflict on `otp_id` or `session_id` = refused). Other purposes unchanged.
- `send-registration-otp`: for purpose `login_2fa` require the caller's token and send only to the token's email.
- `AuthContext`: read `second_factor_satisfied()` from the server instead of browser storage; sign-out calls `second_factor_revoke_current()` first.
- Tests: wrong session, expired record, reused code, revoked record, account without two-step.

Rollback stage 1: restore the three code files; the table and functions stay unused. Nothing is re-opened.

## Stage 2 - enforcement on direct API calls
```sql
-- (a) two-step cannot be switched off, and privileged fields stay protected, with a password alone
CREATE OR REPLACE FUNCTION public.trg_profiles_second_factor_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF current_user IN ('authenticated','anon')
     AND NEW.two_factor_enabled IS DISTINCT FROM OLD.two_factor_enabled
     AND OLD.two_factor_enabled AND NOT public.second_factor_satisfied() THEN
    RAISE EXCEPTION 'second_factor_required' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_profiles_second_factor_guard BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.trg_profiles_second_factor_guard();

-- (b) permission checks: amend has_permission in place so that, for the caller's own id,
--     it returns false until the second check holds. Exact amendment (asserted, as in 0058):
--     first statement of the body becomes
--       IF _user_id = auth.uid() AND NOT public.second_factor_satisfied() THEN RETURN false; END IF;
--     has_any_permission and has_complaint_perm delegate to has_permission and need no change
--     (to be confirmed by reading their bodies in a rolled-back run before applying).

-- (c) owner-row tables whose rules do not go through has_permission
CREATE POLICY second_factor_required ON public.applications   AS RESTRICTIVE FOR ALL TO authenticated USING (public.second_factor_satisfied()) WITH CHECK (public.second_factor_satisfied());
CREATE POLICY second_factor_required ON public.payments       AS RESTRICTIVE FOR ALL TO authenticated USING (public.second_factor_satisfied()) WITH CHECK (public.second_factor_satisfied());
CREATE POLICY second_factor_required ON public.file_uploads   AS RESTRICTIVE FOR ALL TO authenticated USING (public.second_factor_satisfied()) WITH CHECK (public.second_factor_satisfied());
CREATE POLICY second_factor_required ON public.returns_filed  AS RESTRICTIVE FOR ALL TO authenticated USING (public.second_factor_satisfied()) WITH CHECK (public.second_factor_satisfied());
CREATE POLICY second_factor_required ON public.complaints     AS RESTRICTIVE FOR ALL TO authenticated USING (public.second_factor_satisfied()) WITH CHECK (public.second_factor_satisfied());
CREATE POLICY second_factor_required ON public.correspondence_messages AS RESTRICTIVE FOR ALL TO authenticated USING (public.second_factor_satisfied()) WITH CHECK (public.second_factor_satisfied());
CREATE POLICY second_factor_required ON public.licenses       AS RESTRICTIVE FOR ALL TO authenticated USING (public.second_factor_satisfied()) WITH CHECK (public.second_factor_satisfied());
```
Code in the same stage: `_shared/authz.ts` `requireUserPermission` asks `second_factor_satisfied()` with the caller's own session and answers 403 `SECOND_FACTOR_REQUIRED`.

The table list in (c) is a starting set, not a complete inventory. A full list of tables whose read rules do not pass through `has_permission` will be produced by query before stage 2 is applied and attached for approval.

Impact stage 2: none for accounts without two-step (all accounts today). An account that enables it must enter the emailed code once per session; until then pages show the code screen and direct API calls return no data.
Rollback stage 2: `CREATE OR REPLACE FUNCTION public.second_factor_satisfied() ... SELECT true` disables enforcement in one statement without removing any rule; this returns behaviour to today's (browser-only) state and is the only rollback that relaxes anything.

## Owner decisions needed
1. Approve stage 1, stage 2, or both.
2. Validity period of a completed check (proposed 12 hours).
3. Whether two-step should become mandatory for staff roles (not proposed here).
