-- DS-2 stage 4: one gate in front of the whole Data API (tables, views, routines, GraphQL).
CREATE OR REPLACE FUNCTION public.second_factor_request_gate()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
DECLARE
  v_path text;
BEGIN
  -- Observable marker that the gate ran for this request.
  PERFORM set_config('response.headers', '[{"X-Second-Factor-Gate": "on"}]', true);
  IF auth.uid() IS NULL THEN
    RETURN;  -- signed-out visitor or trusted backend credential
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
$fn$;
REVOKE EXECUTE ON FUNCTION public.second_factor_request_gate() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.second_factor_request_gate() TO anon, authenticated, service_role;

ALTER ROLE authenticator SET pgrst.db_pre_request = 'public.second_factor_request_gate';

-- File storage and live updates do not pass through the Data API gate: same predicate as a restrictive rule.
DROP POLICY IF EXISTS second_factor_required ON storage.objects;
CREATE POLICY second_factor_required ON storage.objects AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.second_factor_satisfied())) WITH CHECK ((SELECT public.second_factor_satisfied()));

DROP POLICY IF EXISTS second_factor_required ON public.notifications;
CREATE POLICY second_factor_required ON public.notifications AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.second_factor_satisfied())) WITH CHECK ((SELECT public.second_factor_satisfied()));
DROP POLICY IF EXISTS second_factor_required ON public.approval_workflows;
CREATE POLICY second_factor_required ON public.approval_workflows AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.second_factor_satisfied())) WITH CHECK ((SELECT public.second_factor_satisfied()));
DROP POLICY IF EXISTS second_factor_required ON public.site_settings;
CREATE POLICY second_factor_required ON public.site_settings AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.second_factor_satisfied())) WITH CHECK ((SELECT public.second_factor_satisfied()));

-- Self-test. Everything inside is rolled back: no account keeps the check switched on.
DO $test$
DECLARE
  r text := '';
  v_sa uuid; v_probe uuid; v_uid uuid; v_sess uuid; v_ok boolean; v_label text; i int;
BEGIN
  BEGIN
    SELECT p.id INTO v_sa FROM public.profiles p WHERE public.is_super_admin(p.id)
      ORDER BY (p.email ILIKE 'qa-%') DESC LIMIT 1;
    SELECT id INTO v_probe FROM public.profiles WHERE email = 'qa-s12-probe-1@qa.olras.invalid';
    IF v_sa IS NULL OR v_probe IS NULL THEN r := r || 'FAIL:fixtures '; END IF;

    -- signed-out and trusted backend callers pass
    PERFORM set_config('request.path', '/profiles', true);
    PERFORM set_config('request.jwt.claims', jsonb_build_object('role', 'anon')::text, true);
    v_ok := true; BEGIN PERFORM public.second_factor_request_gate(); EXCEPTION WHEN OTHERS THEN v_ok := false; END;
    r := r || CASE WHEN v_ok THEN 'anon:ok ' ELSE 'FAIL:anon ' END;
    PERFORM set_config('request.jwt.claims', jsonb_build_object('role', 'service_role')::text, true);
    v_ok := true; BEGIN PERFORM public.second_factor_request_gate(); EXCEPTION WHEN OTHERS THEN v_ok := false; END;
    r := r || CASE WHEN v_ok THEN 'service:ok ' ELSE 'FAIL:service ' END;

    FOR i IN 1..2 LOOP
      v_uid := CASE i WHEN 1 THEN v_sa ELSE v_probe END;
      v_label := CASE i WHEN 1 THEN 'sa' ELSE 'user' END;
      v_sess := gen_random_uuid();

      -- A: check not required for the account -> passes
      PERFORM set_config('request.path', '/profiles', true);
      PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_uid, 'role', 'authenticated', 'session_id', v_sess)::text, true);
      v_ok := true; BEGIN PERFORM public.second_factor_request_gate(); EXCEPTION WHEN OTHERS THEN v_ok := false; END;
      r := r || v_label || CASE WHEN v_ok THEN '-A:ok ' ELSE '-A:FAIL ' END;

      -- switch the check on for this account inside the rolled-back block only
      PERFORM set_config('request.jwt.claims', '', true);
      UPDATE public.profiles SET two_factor_enabled = true WHERE id = v_uid;
      PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_uid, 'role', 'authenticated', 'session_id', v_sess)::text, true);

      -- B: data and routine requests refused
      v_ok := false; BEGIN PERFORM public.second_factor_request_gate(); EXCEPTION WHEN insufficient_privilege THEN v_ok := true; END;
      r := r || v_label || CASE WHEN v_ok THEN '-B1:ok ' ELSE '-B1:FAIL ' END;
      PERFORM set_config('request.path', '/rpc/sec_assign_user_roles', true);
      v_ok := false; BEGIN PERFORM public.second_factor_request_gate(); EXCEPTION WHEN insufficient_privilege THEN v_ok := true; END;
      r := r || v_label || CASE WHEN v_ok THEN '-B2:ok ' ELSE '-B2:FAIL ' END;

      -- C: status and sign-out calls stay reachable
      PERFORM set_config('request.path', '/rpc/second_factor_satisfied', true);
      v_ok := true; BEGIN PERFORM public.second_factor_request_gate(); EXCEPTION WHEN OTHERS THEN v_ok := false; END;
      r := r || v_label || CASE WHEN v_ok AND NOT public.second_factor_satisfied() THEN '-C1:ok ' ELSE '-C1:FAIL ' END;
      PERFORM set_config('request.path', '/rpc/second_factor_revoke_current', true);
      v_ok := true; BEGIN PERFORM public.second_factor_request_gate(); EXCEPTION WHEN OTHERS THEN v_ok := false; END;
      r := r || v_label || CASE WHEN v_ok THEN '-C2:ok ' ELSE '-C2:FAIL ' END;

      -- D: a passed check for exactly this session opens the gate
      PERFORM set_config('request.path', '/profiles', true);
      INSERT INTO public.auth_second_factor_sessions (session_id, user_id, otp_id, verified_at, expires_at)
      VALUES (v_sess, v_uid, gen_random_uuid(), now(), now() + interval '10 minutes');
      v_ok := true; BEGIN PERFORM public.second_factor_request_gate(); EXCEPTION WHEN OTHERS THEN v_ok := false; END;
      r := r || v_label || CASE WHEN v_ok THEN '-D:ok ' ELSE '-D:FAIL ' END;

      -- E: another session of the same account is still refused (no replay across sessions)
      PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_uid, 'role', 'authenticated', 'session_id', gen_random_uuid())::text, true);
      v_ok := false; BEGIN PERFORM public.second_factor_request_gate(); EXCEPTION WHEN insufficient_privilege THEN v_ok := true; END;
      r := r || v_label || CASE WHEN v_ok THEN '-E:ok ' ELSE '-E:FAIL ' END;

      -- F: sign-out revocation closes the gate again
      PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_uid, 'role', 'authenticated', 'session_id', v_sess)::text, true);
      PERFORM public.second_factor_revoke_current();
      v_ok := false; BEGIN PERFORM public.second_factor_request_gate(); EXCEPTION WHEN insufficient_privilege THEN v_ok := true; END;
      r := r || v_label || CASE WHEN v_ok THEN '-F:ok ' ELSE '-F:FAIL ' END;

      -- G: an expired record does not count
      UPDATE public.auth_second_factor_sessions SET revoked_at = NULL, expires_at = now() - interval '1 second' WHERE session_id = v_sess;
      v_ok := false; BEGIN PERFORM public.second_factor_request_gate(); EXCEPTION WHEN insufficient_privilege THEN v_ok := true; END;
      r := r || v_label || CASE WHEN v_ok THEN '-G:ok ' ELSE '-G:FAIL ' END;
    END LOOP;

    RAISE EXCEPTION 'SELFTEST_ROLLBACK:%', r;
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM NOT LIKE 'SELFTEST_ROLLBACK:%' THEN RAISE; END IF;
    r := SQLERRM;
  END;
  IF r LIKE '%FAIL%' THEN
    RAISE EXCEPTION 'DS-2 stage 4 self-test failed: %', r;
  END IF;
  IF EXISTS (SELECT 1 FROM public.profiles WHERE two_factor_enabled) THEN
    RAISE EXCEPTION 'DS-2 stage 4 self-test left the check switched on';
  END IF;
END
$test$;

NOTIFY pgrst, 'reload config';