CREATE TABLE public.qa_otp_capture_settings (id boolean PRIMARY KEY DEFAULT true CHECK (id), enabled boolean NOT NULL DEFAULT true, updated_at timestamptz NOT NULL DEFAULT now());
INSERT INTO public.qa_otp_capture_settings (id, enabled) VALUES (true, true);
CREATE TABLE public.qa_registration_otp_capture (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_email text NOT NULL CHECK (lower(user_email) LIKE '%@qa.olras.invalid'),
  purpose text NOT NULL,
  code text NOT NULL,
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  read_at timestamptz
);
REVOKE ALL ON public.qa_otp_capture_settings, public.qa_registration_otp_capture FROM anon, authenticated, public;
GRANT ALL ON public.qa_otp_capture_settings, public.qa_registration_otp_capture TO service_role;
ALTER TABLE public.qa_otp_capture_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.qa_registration_otp_capture ENABLE ROW LEVEL SECURITY;
CREATE INDEX qa_registration_otp_capture_email_idx ON public.qa_registration_otp_capture (lower(user_email), created_at DESC);

CREATE OR REPLACE FUNCTION public.qa_registration_otp_read(_email text)
RETURNS TABLE (code text, expires_at timestamptz)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.is_super_admin(auth.uid()) THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501'; END IF;
  IF _email IS NULL OR lower(_email) NOT LIKE '%@qa.olras.invalid' OR length(_email) > 254 THEN RAISE EXCEPTION 'QA_IDENTITY_ONLY' USING ERRCODE = '42501'; END IF;
  IF NOT (SELECT enabled FROM public.qa_otp_capture_settings WHERE id) THEN RAISE EXCEPTION 'QA_OTP_CAPTURE_DISABLED' USING ERRCODE = '42501'; END IF;
  RETURN QUERY
  UPDATE public.qa_registration_otp_capture c SET read_at = now()
  WHERE c.id = (SELECT x.id FROM public.qa_registration_otp_capture x WHERE lower(x.user_email) = lower(_email) AND x.expires_at > now() ORDER BY x.created_at DESC LIMIT 1)
  RETURNING c.code, c.expires_at;
END $$;
REVOKE ALL ON FUNCTION public.qa_registration_otp_read(text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.qa_registration_otp_read(text) TO authenticated, service_role;
