CREATE TABLE public.auth_second_factor_sessions (
  session_id  uuid PRIMARY KEY,
  user_id     uuid NOT NULL,
  otp_id      uuid NOT NULL UNIQUE,
  verified_at timestamptz NOT NULL DEFAULT now(),
  expires_at  timestamptz NOT NULL,
  revoked_at  timestamptz
);
CREATE INDEX auth_second_factor_sessions_user_idx ON public.auth_second_factor_sessions (user_id);
REVOKE ALL ON public.auth_second_factor_sessions FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.auth_second_factor_sessions TO service_role;
ALTER TABLE public.auth_second_factor_sessions ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.second_factor_satisfied()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT CASE
    WHEN auth.uid() IS NULL THEN true
    WHEN NOT (
      COALESCE((SELECT p.two_factor_enabled FROM public.profiles p WHERE p.id = auth.uid()), false)
      OR COALESCE((SELECT u.two_factor_enabled FROM public.pre_license_users u WHERE u.id = auth.uid()), false)
    ) THEN true
    ELSE EXISTS (
      SELECT 1 FROM public.auth_second_factor_sessions s
       WHERE s.session_id::text = NULLIF(auth.jwt() ->> 'session_id', '')
         AND s.user_id = auth.uid() AND s.revoked_at IS NULL AND s.expires_at > now())
  END
$$;
REVOKE EXECUTE ON FUNCTION public.second_factor_satisfied() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.second_factor_satisfied() TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.second_factor_revoke_current()
RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path TO 'public' AS $$
  UPDATE public.auth_second_factor_sessions SET revoked_at = now()
   WHERE session_id::text = NULLIF(auth.jwt() ->> 'session_id', '') AND user_id = auth.uid() AND revoked_at IS NULL
$$;
REVOKE EXECUTE ON FUNCTION public.second_factor_revoke_current() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.second_factor_revoke_current() TO authenticated;

CREATE OR REPLACE FUNCTION public.second_factor_record(_session_id uuid, _user_id uuid, _otp_id uuid, _ttl_minutes integer DEFAULT 720)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_rows integer;
BEGIN
  IF _session_id IS NULL OR _user_id IS NULL OR _otp_id IS NULL OR _ttl_minutes IS NULL OR _ttl_minutes < 1 OR _ttl_minutes > 720 THEN
    RETURN false;
  END IF;
  BEGIN
    INSERT INTO public.auth_second_factor_sessions AS s (session_id, user_id, otp_id, verified_at, expires_at)
    VALUES (_session_id, _user_id, _otp_id, now(), now() + make_interval(mins => _ttl_minutes))
    ON CONFLICT (session_id) DO UPDATE
       SET otp_id = EXCLUDED.otp_id, verified_at = EXCLUDED.verified_at, expires_at = EXCLUDED.expires_at
     WHERE s.user_id = EXCLUDED.user_id AND s.revoked_at IS NULL AND s.expires_at <= now();
    GET DIAGNOSTICS v_rows = ROW_COUNT;
  EXCEPTION WHEN unique_violation THEN
    RETURN false;
  END;
  RETURN v_rows = 1;
END $$;
REVOKE EXECUTE ON FUNCTION public.second_factor_record(uuid, uuid, uuid, integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.second_factor_record(uuid, uuid, uuid, integer) TO service_role;