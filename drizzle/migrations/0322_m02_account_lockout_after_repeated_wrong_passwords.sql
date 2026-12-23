ALTER TYPE public.security_event_type ADD VALUE IF NOT EXISTS 'ACCOUNT_LOCKED';
ALTER TYPE public.security_event_type ADD VALUE IF NOT EXISTS 'ACCOUNT_UNLOCKED';

CREATE TABLE public.auth_login_lockouts (
  email_key     text PRIMARY KEY,
  user_id       uuid,
  failed_at     timestamptz[] NOT NULL DEFAULT '{}',
  locked_at     timestamptz,
  locked_until  timestamptz,
  updated_at    timestamptz NOT NULL DEFAULT now()
);
GRANT ALL ON public.auth_login_lockouts TO service_role;
ALTER TABLE public.auth_login_lockouts ENABLE ROW LEVEL SECURITY;
CREATE INDEX auth_login_lockouts_user_locked_idx ON public.auth_login_lockouts (user_id) WHERE locked_until IS NOT NULL;
COMMENT ON TABLE public.auth_login_lockouts IS 'Wrong-password attempts and temporary sign-in locks per address (hashed). Server-only: no browser role may read or write it.';

CREATE OR REPLACE FUNCTION public.auth_lockout_key(_email text)
 RETURNS text LANGUAGE sql IMMUTABLE SET search_path TO 'public'
AS $function$ SELECT encode(sha256(convert_to(lower(btrim(COALESCE(_email,''))), 'UTF8')), 'hex') $function$;

CREATE OR REPLACE FUNCTION public.auth_lockout_log(_user_id uuid, _event text, _ip text, _ua text, _detail jsonb)
 RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE _inet inet;
BEGIN
  BEGIN
    _inet := NULLIF(btrim(split_part(COALESCE(_ip,''), ',', 1)), '')::inet;
  EXCEPTION WHEN others THEN
    _inet := NULL;
  END;
  INSERT INTO public.security_event_logs
    (user_id, event_type, ip_address, user_agent, target_resource, detail, severity, module, action, object_type)
  VALUES (_user_id, _event::public.security_event_type, _inet, left(COALESCE(_ua,''), 400), 'auth.session', _detail,
          CASE WHEN _event = 'ACCOUNT_LOCKED' THEN 'high' ELSE 'medium' END, 'authentication',
          lower(_event), 'sign_in');
EXCEPTION WHEN others THEN
  -- The audit entry must never decide whether sign-in protection works.
  RAISE WARNING 'auth_lockout_log failed: %', SQLERRM;
END $function$;

-- Is this address locked right now? Ends an expired lock (and records the unlock).
CREATE OR REPLACE FUNCTION public.auth_lockout_status(_email text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  _k text := public.auth_lockout_key(_email);
  _user uuid; _locked_at timestamptz; _locked_until timestamptz; _found boolean := false;
BEGIN
  SELECT true, l.user_id, l.locked_at, l.locked_until
    INTO _found, _user, _locked_at, _locked_until
    FROM public.auth_login_lockouts l WHERE l.email_key = _k FOR UPDATE;
  IF NOT COALESCE(_found, false) OR _locked_until IS NULL THEN
    RETURN jsonb_build_object('locked', false);
  END IF;
  IF _locked_until > now() THEN
    RETURN jsonb_build_object('locked', true, 'locked_until', _locked_until);
  END IF;
  UPDATE public.auth_login_lockouts
     SET failed_at = '{}', locked_at = NULL, locked_until = NULL, updated_at = now()
   WHERE email_key = _k;
  PERFORM public.auth_lockout_log(_user, 'ACCOUNT_UNLOCKED', NULL, NULL,
    jsonb_build_object('reason', 'lock_period_ended', 'locked_at', _locked_at, 'locked_until', _locked_until));
  RETURN jsonb_build_object('locked', false);
END $function$;

-- One wrong password (or an attempt while locked). Five within 15 minutes lock for 15 minutes.
CREATE OR REPLACE FUNCTION public.auth_lockout_record_failure(_email text, _ip text DEFAULT NULL, _ua text DEFAULT NULL)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  _k text := public.auth_lockout_key(_email);
  _uid uuid; _row_user uuid;
  _prior timestamptz[]; _recent timestamptz[];
  _locked_at timestamptz; _locked_until timestamptz;
  _n int;
BEGIN
  SELECT u.id INTO _uid FROM auth.users u WHERE lower(u.email) = lower(btrim(COALESCE(_email,''))) LIMIT 1;

  INSERT INTO public.auth_login_lockouts (email_key, user_id) VALUES (_k, _uid)
  ON CONFLICT (email_key) DO NOTHING;
  SELECT l.user_id, l.failed_at, l.locked_at, l.locked_until
    INTO _row_user, _prior, _locked_at, _locked_until
    FROM public.auth_login_lockouts l WHERE l.email_key = _k FOR UPDATE;
  _uid := COALESCE(_uid, _row_user);

  -- Still locked: refuse and record, never move the end time.
  IF _locked_until IS NOT NULL AND _locked_until > now() THEN
    PERFORM public.auth_lockout_log(_uid, 'AUTH_FAILED', _ip, _ua,
      jsonb_build_object('reason', 'attempt_while_locked', 'locked_until', _locked_until));
    RETURN jsonb_build_object('locked', true, 'locked_until', _locked_until, 'newly_locked', false);
  END IF;

  -- A lock that has run out ends here.
  IF _locked_until IS NOT NULL THEN
    PERFORM public.auth_lockout_log(_uid, 'ACCOUNT_UNLOCKED', NULL, NULL,
      jsonb_build_object('reason', 'lock_period_ended', 'locked_at', _locked_at, 'locked_until', _locked_until));
    _prior := '{}';
  END IF;

  SELECT COALESCE(array_agg(t ORDER BY t), '{}') INTO _recent
    FROM unnest(_prior) t WHERE t > now() - interval '15 minutes';
  _recent := _recent || now();
  _n := COALESCE(array_length(_recent, 1), 0);

  PERFORM public.auth_lockout_log(_uid, 'AUTH_FAILED', _ip, _ua,
    jsonb_build_object('reason', 'wrong_password', 'attempt', _n));

  IF _n >= 5 THEN
    UPDATE public.auth_login_lockouts
       SET user_id = _uid, failed_at = _recent,
           locked_at = now(), locked_until = now() + interval '15 minutes', updated_at = now()
     WHERE email_key = _k;
    PERFORM public.auth_lockout_log(_uid, 'ACCOUNT_LOCKED', _ip, _ua,
      jsonb_build_object('reason', 'five_wrong_passwords_in_15_minutes', 'locked_until', now() + interval '15 minutes'));
    RETURN jsonb_build_object('locked', true, 'locked_until', now() + interval '15 minutes', 'newly_locked', true);
  END IF;

  UPDATE public.auth_login_lockouts
     SET user_id = _uid, failed_at = _recent,
         locked_at = NULL, locked_until = NULL, updated_at = now()
   WHERE email_key = _k;
  RETURN jsonb_build_object('locked', false, 'attempts', _n);
END $function$;

-- A correct password while not locked clears the count.
CREATE OR REPLACE FUNCTION public.auth_lockout_record_success(_email text)
 RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path TO 'public'
AS $function$
  UPDATE public.auth_login_lockouts
     SET failed_at = '{}', updated_at = now()
   WHERE email_key = public.auth_lockout_key(_email)
     AND (locked_until IS NULL OR locked_until <= now());
$function$;

REVOKE ALL ON FUNCTION public.auth_lockout_log(uuid, text, text, text, jsonb) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.auth_lockout_status(text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.auth_lockout_record_failure(text, text, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.auth_lockout_record_success(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.auth_lockout_status(text) TO service_role;
GRANT EXECUTE ON FUNCTION public.auth_lockout_record_failure(text, text, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.auth_lockout_record_success(text) TO service_role;

-- A password sign-in made at or after the start of a lock that is still running.
-- The password step's own time is used, so a session refreshed during a lock is unaffected.
CREATE OR REPLACE FUNCTION public.auth_session_locked()
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT auth.uid() IS NOT NULL AND EXISTS (
    SELECT 1
      FROM public.auth_login_lockouts l
     WHERE l.user_id = auth.uid()
       AND l.locked_until IS NOT NULL AND l.locked_until > now()
       AND EXISTS (
         SELECT 1 FROM jsonb_array_elements(COALESCE(auth.jwt() -> 'amr', '[]'::jsonb)) a
          WHERE a ->> 'method' = 'password'
            AND (a ->> 'timestamp') ~ '^[0-9]+$'
            AND to_timestamp((a ->> 'timestamp')::bigint) >= l.locked_at - interval '2 seconds'))
$function$;
REVOKE ALL ON FUNCTION public.auth_session_locked() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.auth_session_locked() TO authenticated, service_role;

-- After a password reset completed from a verified reset link: end the caller's own lock.
CREATE OR REPLACE FUNCTION public.auth_lockout_clear_after_reset()
 RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid(); _verified boolean;
  _k text; _locked_at timestamptz; _locked_until timestamptz;
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE = '42501';
  END IF;
  SELECT EXISTS (
    SELECT 1 FROM jsonb_array_elements(COALESCE(auth.jwt() -> 'amr', '[]'::jsonb)) a
     WHERE a ->> 'method' IN ('recovery', 'otp')) INTO _verified;
  IF NOT _verified THEN
    RETURN false;
  END IF;

  SELECT l.email_key, l.locked_at, l.locked_until INTO _k, _locked_at, _locked_until
    FROM public.auth_login_lockouts l WHERE l.user_id = _uid LIMIT 1 FOR UPDATE;
  IF _k IS NULL THEN
    RETURN false;
  END IF;
  UPDATE public.auth_login_lockouts
     SET failed_at = '{}', locked_at = NULL, locked_until = NULL, updated_at = now()
   WHERE email_key = _k;
  IF _locked_until IS NOT NULL AND _locked_until > now() THEN
    PERFORM public.auth_lockout_log(_uid, 'ACCOUNT_UNLOCKED', NULL, NULL,
      jsonb_build_object('reason', 'verified_password_reset', 'locked_at', _locked_at, 'locked_until', _locked_until));
  END IF;
  RETURN true;
END $function$;
REVOKE ALL ON FUNCTION public.auth_lockout_clear_after_reset() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.auth_lockout_clear_after_reset() TO authenticated, service_role;

-- The existing request gate and its companion rule also refuse a locked session.
CREATE OR REPLACE FUNCTION public.second_factor_satisfied()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN auth.uid() IS NULL THEN true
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
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_path text;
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
    RETURN;
  END IF;
  v_path := COALESCE(current_setting('request.path', true), '');
  IF v_path IN ('/rpc/second_factor_satisfied', '/rpc/second_factor_revoke_current') THEN
    RETURN;
  END IF;
  RAISE EXCEPTION 'SECOND_FACTOR_REQUIRED'
    USING ERRCODE = '42501', HINT = 'Complete the sign-in code check for this session.';
END;
$function$;