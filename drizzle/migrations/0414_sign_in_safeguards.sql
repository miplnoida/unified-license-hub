-- Sign-in safeguards (owner decision, 2026-12-26): five wrong passwords and a 15-minute lock stay.
-- Added: strangers can no longer lock a person out of a connection that person already uses, one
-- connection cannot try many accounts, one connection cannot keep re-locking an account, and the
-- robot check applies after repeated failures. Connections are stored only as keyed hashes.

CREATE TABLE IF NOT EXISTS public.auth_sign_in_attempts (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  source_key text NOT NULL,
  email_key text NOT NULL,
  succeeded boolean NOT NULL,
  caused_lock boolean NOT NULL DEFAULT false,
  at timestamptz NOT NULL DEFAULT now()
);
GRANT ALL ON public.auth_sign_in_attempts TO service_role;
ALTER TABLE public.auth_sign_in_attempts ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS auth_sign_in_attempts_source_idx ON public.auth_sign_in_attempts (source_key, at DESC);
CREATE INDEX IF NOT EXISTS auth_sign_in_attempts_pair_idx ON public.auth_sign_in_attempts (email_key, source_key, at DESC);
CREATE INDEX IF NOT EXISTS auth_sign_in_attempts_at_idx ON public.auth_sign_in_attempts (at);
COMMENT ON TABLE public.auth_sign_in_attempts IS 'Sign-in attempts by hashed connection and hashed address, kept 30 days. Server only.';

-- A connection that signed in to this address in the last 30 days has its own count and its own lock.
CREATE OR REPLACE FUNCTION public.auth_lockout_scope_key(_email text, _source text)
 RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT CASE WHEN COALESCE(_source,'') <> '' AND EXISTS (
           SELECT 1 FROM public.auth_sign_in_attempts a
            WHERE a.email_key = public.auth_lockout_key(_email) AND a.source_key = _source AND a.succeeded
              AND a.at > now() - interval '30 days')
         THEN public.auth_lockout_key(_email) || ':' || _source
         ELSE public.auth_lockout_key(_email) END $function$;

CREATE OR REPLACE FUNCTION public.auth_sign_in_status(_email text, _source text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _k text := public.auth_lockout_scope_key(_email, _source);
  _e text := public.auth_lockout_key(_email);
  _user uuid; _locked_at timestamptz; _until timestamptz;
  _source_fails int; _pair_fails int; _pair_locks int; _known boolean; _accounts int;
BEGIN
  _known := _k <> _e;
  SELECT count(*) FILTER (WHERE a.at > now() - interval '15 minutes'),
         count(*) FILTER (WHERE a.email_key = _e AND a.at > now() - interval '15 minutes'),
         count(*) FILTER (WHERE a.email_key = _e AND a.caused_lock),
         count(DISTINCT a.email_key) FILTER (WHERE a.at > now() - interval '15 minutes')
    INTO _source_fails, _pair_fails, _pair_locks, _accounts
    FROM public.auth_sign_in_attempts a
   WHERE a.source_key = _source AND NOT a.succeeded AND a.at > now() - interval '24 hours';

  -- One connection guessing across accounts.
  IF COALESCE(_source,'') <> '' AND NOT _known AND (_source_fails >= 30 OR _accounts >= 10) THEN
    RETURN jsonb_build_object('allowed', false, 'show_lock', true, 'reason', 'connection_limit');
  END IF;
  -- The same unfamiliar connection has already locked this address twice today.
  IF NOT _known AND _pair_locks >= 2 THEN
    RETURN jsonb_build_object('allowed', false, 'show_lock', true, 'reason', 'repeat_lock');
  END IF;

  SELECT l.user_id, l.locked_at, l.locked_until INTO _user, _locked_at, _until
    FROM public.auth_login_lockouts l WHERE l.email_key = _k FOR UPDATE;
  IF _until IS NOT NULL AND _until > now() THEN
    -- Only the connection that caused the lock is told about it; anyone else gets the ordinary answer.
    RETURN jsonb_build_object('allowed', false, 'show_lock', _known OR _pair_fails >= 5, 'reason', 'locked');
  END IF;
  IF _until IS NOT NULL THEN
    UPDATE public.auth_login_lockouts SET failed_at = '{}', locked_at = NULL, locked_until = NULL, updated_at = now()
     WHERE email_key = _k;
    PERFORM public.auth_lockout_log(_user, 'ACCOUNT_UNLOCKED', NULL, NULL,
      jsonb_build_object('reason', 'lock_period_ended', 'locked_at', _locked_at, 'locked_until', _until));
  END IF;
  RETURN jsonb_build_object('allowed', true, 'challenge', _source_fails >= 3);
END $function$;

CREATE OR REPLACE FUNCTION public.auth_sign_in_failed(_email text, _source text, _ip text DEFAULT NULL, _ua text DEFAULT NULL)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  _k text := public.auth_lockout_scope_key(_email, _source);
  _e text := public.auth_lockout_key(_email);
  _uid uuid; _prior timestamptz[]; _recent timestamptz[]; _until timestamptz; _n int; _locks boolean;
BEGIN
  SELECT u.id INTO _uid FROM auth.users u WHERE lower(u.email) = lower(btrim(COALESCE(_email,''))) LIMIT 1;
  INSERT INTO public.auth_login_lockouts (email_key, user_id) VALUES (_k, _uid) ON CONFLICT (email_key) DO NOTHING;
  SELECT l.failed_at, l.locked_until INTO _prior, _until
    FROM public.auth_login_lockouts l WHERE l.email_key = _k FOR UPDATE;

  -- An attempt during a lock is recorded and never moves its end.
  IF _until IS NOT NULL AND _until > now() THEN
    PERFORM public.auth_lockout_log(_uid, 'AUTH_FAILED', _ip, _ua,
      jsonb_build_object('reason', 'attempt_while_locked', 'locked_until', _until));
    INSERT INTO public.auth_sign_in_attempts (source_key, email_key, succeeded) VALUES (COALESCE(_source,''), _e, false);
    RETURN jsonb_build_object('locked', true, 'newly_locked', false);
  END IF;

  SELECT COALESCE(array_agg(t ORDER BY t), '{}') INTO _recent FROM unnest(CASE WHEN _until IS NULL THEN _prior ELSE '{}' END) t
   WHERE t > now() - interval '15 minutes';
  _recent := _recent || now();
  _n := COALESCE(array_length(_recent, 1), 0);
  _locks := _n >= 5;
  INSERT INTO public.auth_sign_in_attempts (source_key, email_key, succeeded, caused_lock)
  VALUES (COALESCE(_source,''), _e, false, _locks);
  PERFORM public.auth_lockout_log(_uid, 'AUTH_FAILED', _ip, _ua, jsonb_build_object('reason', 'wrong_password', 'attempt', _n));
  UPDATE public.auth_login_lockouts
     SET user_id = COALESCE(_uid, user_id), failed_at = _recent, updated_at = now(),
         locked_at = CASE WHEN _locks THEN now() END,
         locked_until = CASE WHEN _locks THEN now() + interval '15 minutes' END
   WHERE email_key = _k;
  IF _locks THEN
    PERFORM public.auth_lockout_log(_uid, 'ACCOUNT_LOCKED', _ip, _ua,
      jsonb_build_object('attempts', _n, 'locked_until', now() + interval '15 minutes', 'familiar_connection', _k <> _e));
  END IF;
  RETURN jsonb_build_object('locked', _locks, 'attempts', _n, 'newly_locked', _locks);
END $function$;

CREATE OR REPLACE FUNCTION public.auth_sign_in_succeeded(_email text, _source text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  UPDATE public.auth_login_lockouts SET failed_at = '{}', updated_at = now()
   WHERE email_key = public.auth_lockout_scope_key(_email, _source) AND (locked_until IS NULL OR locked_until <= now());
  IF COALESCE(_source,'') <> '' THEN
    INSERT INTO public.auth_sign_in_attempts (source_key, email_key, succeeded) VALUES (_source, public.auth_lockout_key(_email), true);
  END IF;
  DELETE FROM public.auth_sign_in_attempts WHERE at < now() - interval '30 days';
END $function$;

-- A verified password reset clears every lock on the account, and the record of who caused them.
CREATE OR REPLACE FUNCTION public.auth_lockout_clear_after_reset()
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE _uid uuid := auth.uid(); _email text; _was timestamptz;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE = '42501'; END IF;
  IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(COALESCE(auth.jwt() -> 'amr', '[]'::jsonb)) a
                  WHERE a ->> 'method' IN ('recovery', 'otp')) THEN RETURN false; END IF;
  SELECT u.email INTO _email FROM auth.users u WHERE u.id = _uid;
  SELECT max(l.locked_until) INTO _was FROM public.auth_login_lockouts l WHERE l.user_id = _uid;
  UPDATE public.auth_login_lockouts SET failed_at = '{}', locked_at = NULL, locked_until = NULL, updated_at = now() WHERE user_id = _uid;
  UPDATE public.auth_sign_in_attempts SET caused_lock = false WHERE email_key = public.auth_lockout_key(_email) AND caused_lock;
  IF _was IS NOT NULL AND _was > now() THEN
    PERFORM public.auth_lockout_log(_uid, 'ACCOUNT_UNLOCKED', NULL, NULL,
      jsonb_build_object('reason', 'verified_password_reset', 'locked_until', _was));
  END IF;
  RETURN true;
END $function$;

-- Requests anyone can make without signing in: a ceiling per connection and hour.
CREATE TABLE IF NOT EXISTS public.public_request_counts (
  bucket text NOT NULL,
  source_key text NOT NULL,
  hour timestamptz NOT NULL,
  n integer NOT NULL DEFAULT 0,
  PRIMARY KEY (bucket, source_key, hour)
);
GRANT ALL ON public.public_request_counts TO service_role;
ALTER TABLE public.public_request_counts ENABLE ROW LEVEL SECURITY;
CREATE OR REPLACE FUNCTION public.public_request_allowed(_bucket text, _source text, _max integer)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _n int;
BEGIN
  IF COALESCE(_source,'') = '' THEN RETURN true; END IF;
  INSERT INTO public.public_request_counts AS c (bucket, source_key, hour, n) VALUES (_bucket, _source, date_trunc('hour', now()), 1)
  ON CONFLICT (bucket, source_key, hour) DO UPDATE SET n = c.n + 1 RETURNING n INTO _n;
  IF _n = 1 THEN DELETE FROM public.public_request_counts WHERE hour < now() - interval '2 days'; END IF;
  RETURN _n <= _max;
END $function$;

REVOKE ALL ON FUNCTION public.auth_lockout_scope_key(text, text), public.auth_sign_in_status(text, text),
  public.auth_sign_in_failed(text, text, text, text), public.auth_sign_in_succeeded(text, text),
  public.public_request_allowed(text, text, integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.auth_lockout_scope_key(text, text), public.auth_sign_in_status(text, text),
  public.auth_sign_in_failed(text, text, text, text), public.auth_sign_in_succeeded(text, text),
  public.public_request_allowed(text, text, integer) TO service_role;

-- Nobody outside the server may ask whether an address has an account.
REVOKE EXECUTE ON FUNCTION public.check_primary_user_email_exists(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.check_primary_user_email_exists(text) TO service_role;
