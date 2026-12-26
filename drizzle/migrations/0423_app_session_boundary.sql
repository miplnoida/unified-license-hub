-- Only sessions opened by the app's own sign-in may reach data, files, live updates or background
-- services. A session opened at the sign-in service directly (around lockout, connection limits and the
-- robot check), or from an emailed password link, is refused everywhere except setting a password.
CREATE TABLE IF NOT EXISTS public.auth_app_sessions (
  session_id uuid PRIMARY KEY,
  user_id uuid NOT NULL,
  opened_at timestamptz NOT NULL DEFAULT now()
);
GRANT ALL ON public.auth_app_sessions TO service_role;
ALTER TABLE public.auth_app_sessions ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS auth_app_sessions_user_idx ON public.auth_app_sessions (user_id);
COMMENT ON TABLE public.auth_app_sessions IS 'Sessions opened by the app''s own sign-in. Server only.';

-- A new installation enforces the rule from the start. Here, sessions opened before the rule existed
-- continue until they end, so nobody is signed out by this change.
ALTER TABLE public.app_environment_config
  ADD COLUMN IF NOT EXISTS app_sign_in_enforced_from timestamptz NOT NULL DEFAULT '-infinity';
COMMENT ON COLUMN public.app_environment_config.app_sign_in_enforced_from IS 'Password sessions opened before this moment are still accepted without a record of the app''s own sign-in.';
UPDATE public.app_environment_config SET app_sign_in_enforced_from = now() + interval '10 minutes' WHERE environment = 'non_production';

CREATE OR REPLACE FUNCTION public.auth_app_session_record(_session_id uuid, _user_id uuid)
 RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public', 'auth'
AS $function$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.sessions s WHERE s.id = _session_id AND s.user_id = _user_id) THEN RETURN false; END IF;
  DELETE FROM public.auth_app_sessions a WHERE a.user_id = _user_id
     AND NOT EXISTS (SELECT 1 FROM auth.sessions s WHERE s.id = a.session_id);
  INSERT INTO public.auth_app_sessions (session_id, user_id) VALUES (_session_id, _user_id) ON CONFLICT (session_id) DO NOTHING;
  RETURN true;
END $function$;

CREATE OR REPLACE FUNCTION public.auth_session_admitted()
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT auth.uid() IS NULL
    OR EXISTS (SELECT 1 FROM public.auth_app_sessions a
                WHERE a.session_id::text = NULLIF(auth.jwt() ->> 'session_id', '') AND a.user_id = auth.uid())
    OR EXISTS (SELECT 1 FROM jsonb_array_elements(CASE WHEN jsonb_typeof(auth.jwt() -> 'amr') = 'array' THEN auth.jwt() -> 'amr' ELSE '[]'::jsonb END) m
                WHERE m ->> 'method' = 'password' AND (m ->> 'timestamp') ~ '^[0-9]+$'
                  AND to_timestamp((m ->> 'timestamp')::bigint)
                      < COALESCE((SELECT c.app_sign_in_enforced_from FROM public.app_environment_config c LIMIT 1), '-infinity'::timestamptz))
$function$;

CREATE OR REPLACE FUNCTION public.second_factor_satisfied()
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN auth.uid() IS NULL THEN true
    WHEN NOT public.auth_session_admitted() THEN false
    WHEN public.auth_session_locked() THEN false
    WHEN NOT (
      COALESCE((SELECT p.two_factor_enabled FROM public.profiles p WHERE p.id = auth.uid()), false)
      OR COALESCE((SELECT u.two_factor_enabled FROM public.pre_license_users u WHERE u.id = auth.uid()), false)
    ) THEN true
    ELSE EXISTS (
      SELECT 1 FROM public.auth_second_factor_sessions s
       WHERE s.session_id::text = NULLIF(auth.jwt() ->> 'session_id', '')
         AND s.user_id = auth.uid() AND s.revoked_at IS NULL AND s.expires_at > now())
  END
$function$;

CREATE OR REPLACE FUNCTION public.second_factor_request_gate()
 RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  v_path text := COALESCE(current_setting('request.path', true), '');
BEGIN
  -- Observable marker that the gate ran for this request.
  PERFORM set_config('response.headers', '[{"X-Second-Factor-Gate": "on"}]', true);
  IF auth.uid() IS NULL THEN
    RETURN;  -- signed-out visitor or trusted backend credential
  END IF;
  IF public.auth_session_locked() THEN
    RAISE EXCEPTION 'ACCOUNT_LOCKED'
      USING ERRCODE = '42501', HINT = 'Sign-in for this account is temporarily locked.';
  END IF;
  IF public.second_factor_satisfied() THEN
    PERFORM public.staff_function_request_gate(v_path);
    RETURN;
  END IF;
  IF v_path IN ('/rpc/second_factor_satisfied', '/rpc/second_factor_revoke_current') THEN
    RETURN;
  END IF;
  IF NOT public.auth_session_admitted() THEN
    RAISE EXCEPTION 'APP_SIGN_IN_REQUIRED'
      USING ERRCODE = '42501', HINT = 'Sign in on the sign-in page to continue.';
  END IF;
  RAISE EXCEPTION 'SECOND_FACTOR_REQUIRED'
    USING ERRCODE = '42501', HINT = 'Complete the sign-in code check for this session.';
END;
$function$;

-- The lock ends only once the server has saved the new password, never from the browser.
CREATE OR REPLACE FUNCTION public.auth_lockout_clear_after_password_saved(_user_id uuid)
 RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public', 'auth'
AS $function$
DECLARE _email text; _was timestamptz;
BEGIN
  SELECT u.email INTO _email FROM auth.users u WHERE u.id = _user_id;
  SELECT max(l.locked_until) INTO _was FROM public.auth_login_lockouts l WHERE l.user_id = _user_id;
  UPDATE public.auth_login_lockouts SET failed_at = '{}', locked_at = NULL, locked_until = NULL, updated_at = now() WHERE user_id = _user_id;
  UPDATE public.auth_sign_in_attempts SET caused_lock = false WHERE email_key = public.auth_lockout_key(_email) AND caused_lock;
  IF _was IS NOT NULL AND _was > now() THEN
    PERFORM public.auth_lockout_log(_user_id, 'ACCOUNT_UNLOCKED', NULL, NULL,
      jsonb_build_object('reason', 'verified_password_reset', 'locked_until', _was));
  END IF;
END $function$;

REVOKE ALL ON FUNCTION public.auth_app_session_record(uuid, uuid), public.auth_lockout_clear_after_password_saved(uuid),
  public.auth_lockout_clear_after_reset() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.auth_app_session_record(uuid, uuid), public.auth_lockout_clear_after_password_saved(uuid) TO service_role;
REVOKE ALL ON FUNCTION public.auth_session_admitted() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.auth_session_admitted() TO authenticated, service_role;
COMMENT ON FUNCTION public.auth_lockout_clear_after_reset() IS 'DEPRECATED: replaced by auth_lockout_clear_after_password_saved, called by the server after the password is saved.';

-- Self-test, rolled back.
DO $test$
DECLARE r text := ''; u uuid; s uuid := gen_random_uuid(); t bigint := extract(epoch FROM now())::bigint; ok boolean;
BEGIN
  BEGIN
    SELECT id INTO u FROM public.profiles WHERE status = 'active' AND NOT COALESCE(two_factor_enabled, false) LIMIT 1;
    IF u IS NULL THEN RETURN; END IF;  -- an empty installation has no accounts yet
    UPDATE public.app_environment_config SET app_sign_in_enforced_from = '-infinity';
    PERFORM set_config('request.path', '/profiles', true);
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', u, 'role', 'authenticated', 'session_id', s, 'amr', jsonb_build_array(jsonb_build_object('method','password','timestamp',t)))::text, true);
    ok := false; BEGIN PERFORM public.second_factor_request_gate(); EXCEPTION WHEN insufficient_privilege THEN ok := SQLERRM = 'APP_SIGN_IN_REQUIRED'; END;
    r := r || CASE WHEN ok THEN 'direct:ok ' ELSE 'direct:FAIL ' END;
    INSERT INTO public.auth_app_sessions VALUES (s, u, now());
    ok := true; BEGIN PERFORM public.second_factor_request_gate(); EXCEPTION WHEN OTHERS THEN ok := false; END;
    r := r || CASE WHEN ok THEN 'app:ok ' ELSE 'app:FAIL ' END;
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', u, 'role', 'authenticated', 'session_id', gen_random_uuid(), 'amr', jsonb_build_array(jsonb_build_object('method','otp','timestamp',t)))::text, true);
    r := r || CASE WHEN NOT public.second_factor_satisfied() THEN 'link:ok ' ELSE 'link:FAIL ' END;
    UPDATE public.app_environment_config SET app_sign_in_enforced_from = now() + interval '1 minute';
    r := r || CASE WHEN NOT public.second_factor_satisfied() THEN 'link2:ok ' ELSE 'link2:FAIL ' END;
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', u, 'role', 'authenticated', 'session_id', gen_random_uuid(), 'amr', jsonb_build_array(jsonb_build_object('method','password','timestamp',t)))::text, true);
    r := r || CASE WHEN public.second_factor_satisfied() THEN 'earlier:ok ' ELSE 'earlier:FAIL ' END;
    RAISE EXCEPTION 'SELFTEST:%', r;
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM NOT LIKE 'SELFTEST:%' OR SQLERRM LIKE '%FAIL%' THEN RAISE; END IF;
  END;
END $test$;
