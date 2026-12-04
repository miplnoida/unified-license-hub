ALTER TABLE public.complaint_tracking_credentials
  ADD COLUMN IF NOT EXISTS failed_attempts integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS locked_until timestamptz,
  ADD COLUMN IF NOT EXISTS pending_code_hash text,
  ADD COLUMN IF NOT EXISTS pending_code_hint text,
  ADD COLUMN IF NOT EXISTS pending_issued_at timestamptz,
  ADD COLUMN IF NOT EXISTS last_requested_at timestamptz;

CREATE OR REPLACE FUNCTION public.get_public_complaint_tracking_v2(p_reference text, p_access_code text DEFAULT NULL::text, p_email text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_c record;
  v_cred record;
  v_hash text;
  v_ok boolean := false;
  v_uid uuid := auth.uid();
BEGIN
  IF p_reference IS NULL OR length(btrim(p_reference)) < 4 THEN
    RETURN jsonb_build_object('found', false);
  END IF;

  SELECT id, email, complainant_id INTO v_c
    FROM public.complaints WHERE complaint_number = btrim(p_reference) LIMIT 1;

  -- Uniform response: never disclose whether the reference exists.
  IF NOT FOUND THEN
    RETURN jsonb_build_object('found', false);
  END IF;

  -- Signed-in complainant: the account that filed it, or an account whose confirmed address is the address on file.
  IF v_uid IS NOT NULL THEN
    IF v_c.complainant_id = v_uid THEN
      v_ok := true;
    ELSIF v_c.email IS NOT NULL AND EXISTS (
        SELECT 1 FROM auth.users u
         WHERE u.id = v_uid AND u.email_confirmed_at IS NOT NULL
           AND lower(btrim(u.email)) = lower(btrim(v_c.email))) THEN
      v_ok := true;
    END IF;
  END IF;

  IF NOT v_ok AND NULLIF(btrim(coalesce(p_access_code,'')),'') IS NOT NULL THEN
    SELECT * INTO v_cred FROM public.complaint_tracking_credentials
     WHERE complaint_id = v_c.id AND revoked_at IS NULL
       AND (expires_at IS NULL OR expires_at > now())
     FOR UPDATE;
    IF FOUND AND (v_cred.locked_until IS NULL OR v_cred.locked_until <= now()) THEN
      v_hash := encode(extensions.digest(upper(btrim(p_access_code)) || ':' || v_c.id::text, 'sha256'),'hex');
      IF v_hash = v_cred.code_hash THEN
        v_ok := true;
        UPDATE public.complaint_tracking_credentials
           SET last_used_at = now(), use_count = use_count + 1, failed_attempts = 0, locked_until = NULL
         WHERE id = v_cred.id;
      ELSIF v_cred.pending_code_hash IS NOT NULL AND v_hash = v_cred.pending_code_hash
            AND v_cred.pending_issued_at > now() - interval '24 hours' THEN
        -- First use of a replacement code promotes it; the earlier code stops working.
        v_ok := true;
        UPDATE public.complaint_tracking_credentials
           SET code_hash = pending_code_hash, code_hint = pending_code_hint, issued_at = pending_issued_at,
               pending_code_hash = NULL, pending_code_hint = NULL, pending_issued_at = NULL,
               last_used_at = now(), use_count = use_count + 1, failed_attempts = 0, locked_until = NULL
         WHERE id = v_cred.id;
      ELSE
        UPDATE public.complaint_tracking_credentials
           SET failed_attempts = CASE WHEN failed_attempts + 1 >= 5 THEN 0 ELSE failed_attempts + 1 END,
               locked_until = CASE WHEN failed_attempts + 1 >= 5 THEN now() + interval '30 minutes' ELSE locked_until END
         WHERE id = v_cred.id;
      END IF;
    END IF;
  END IF;

  -- An email address alone is not a tracking credential (p_email is ignored).

  IF NOT v_ok THEN
    RETURN jsonb_build_object('found', false);
  END IF;

  RETURN public.get_public_complaint_tracking_raw(btrim(p_reference), v_c.email);
END;
$function$;

-- Issues a code for the address already on the complaint. Trusted backend only; the caller emails it and
-- always gives the requester the same answer.
CREATE OR REPLACE FUNCTION public.complaint_tracking_code_request(p_reference text, p_email text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_c record;
  v_cred record;
  v_code text;
  v_hash text;
  v_ttl integer;
BEGIN
  IF p_reference IS NULL OR length(btrim(p_reference)) < 4
     OR NULLIF(btrim(coalesce(p_email,'')),'') IS NULL THEN
    RETURN jsonb_build_object('issue', false);
  END IF;

  SELECT id, email, complaint_number INTO v_c
    FROM public.complaints
   WHERE complaint_number = btrim(p_reference)
     AND email IS NOT NULL AND lower(btrim(email)) = lower(btrim(p_email))
   LIMIT 1;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('issue', false);
  END IF;

  SELECT * INTO v_cred FROM public.complaint_tracking_credentials WHERE complaint_id = v_c.id FOR UPDATE;
  IF FOUND AND v_cred.last_requested_at IS NOT NULL AND v_cred.last_requested_at > now() - interval '15 minutes' THEN
    RETURN jsonb_build_object('issue', false);
  END IF;

  SELECT tracking_code_ttl_days INTO v_ttl FROM public.complaint_public_intake_config WHERE regulator_id IS NULL LIMIT 1;
  v_code := upper(encode(extensions.gen_random_bytes(6),'hex'));
  v_hash := encode(extensions.digest(v_code || ':' || v_c.id::text, 'sha256'),'hex');

  IF v_cred.id IS NULL THEN
    INSERT INTO public.complaint_tracking_credentials (complaint_id, code_hash, code_hint, expires_at, last_requested_at)
    VALUES (v_c.id, v_hash, right(v_code,4),
            CASE WHEN v_ttl IS NOT NULL THEN now() + make_interval(days => v_ttl) END, now());
  ELSIF v_cred.revoked_at IS NOT NULL OR (v_cred.expires_at IS NOT NULL AND v_cred.expires_at <= now()) THEN
    UPDATE public.complaint_tracking_credentials
       SET code_hash = v_hash, code_hint = right(v_code,4), issued_at = now(), revoked_at = NULL,
           expires_at = CASE WHEN v_ttl IS NOT NULL THEN now() + make_interval(days => v_ttl) END,
           pending_code_hash = NULL, pending_code_hint = NULL, pending_issued_at = NULL,
           failed_attempts = 0, locked_until = NULL, last_requested_at = now()
     WHERE id = v_cred.id;
  ELSE
    UPDATE public.complaint_tracking_credentials
       SET pending_code_hash = v_hash, pending_code_hint = right(v_code,4), pending_issued_at = now(),
           last_requested_at = now()
     WHERE id = v_cred.id;
  END IF;

  RETURN jsonb_build_object('issue', true, 'code', v_code, 'email', v_c.email,
                            'complaint_id', v_c.id, 'reference', v_c.complaint_number);
END;
$function$;
REVOKE EXECUTE ON FUNCTION public.complaint_tracking_code_request(text, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complaint_tracking_code_request(text, text) TO service_role;

-- Self-test, rolled back: nothing below is kept.
DO $$
DECLARE c record; c2 record; r jsonb; code text; i int;
BEGIN
  BEGIN
    SELECT co.id, co.complaint_number, co.email INTO c FROM public.complaints co
     WHERE co.email IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.complaint_tracking_credentials t WHERE t.complaint_id = co.id) LIMIT 1;
    SELECT co.id, co.complaint_number, co.email INTO c2 FROM public.complaints co
     WHERE co.email IS NOT NULL AND EXISTS (SELECT 1 FROM public.complaint_tracking_credentials t WHERE t.complaint_id = co.id AND t.revoked_at IS NULL) LIMIT 1;
    IF c.id IS NULL OR c2.id IS NULL THEN RAISE EXCEPTION 'P11 self-test: fixtures missing'; END IF;

    -- T1 reference + email no longer opens a complaint
    IF (public.get_public_complaint_tracking_v2(c.complaint_number, NULL, c.email)->>'found')::boolean IS TRUE THEN
      RAISE EXCEPTION 'P11 T1 failed: email path still open'; END IF;
    -- T2 wrong address or unknown reference issues nothing
    IF (public.complaint_tracking_code_request(c.complaint_number, 'nobody@example.invalid')->>'issue')::boolean
       OR (public.complaint_tracking_code_request('CMP-0000-NOPE', c.email)->>'issue')::boolean THEN
      RAISE EXCEPTION 'P11 T2 failed'; END IF;
    -- T3 request for a complaint without a code issues one that opens it
    r := public.complaint_tracking_code_request(c.complaint_number, upper(c.email));
    IF NOT (r->>'issue')::boolean THEN RAISE EXCEPTION 'P11 T3 failed: no code issued'; END IF;
    code := r->>'code';
    IF (public.get_public_complaint_tracking_v2(c.complaint_number, lower(code), NULL)->>'found')::boolean IS NOT TRUE THEN
      RAISE EXCEPTION 'P11 T3 failed: issued code refused'; END IF;
    -- T4 a second request within 15 minutes issues nothing
    IF (public.complaint_tracking_code_request(c.complaint_number, c.email)->>'issue')::boolean THEN
      RAISE EXCEPTION 'P11 T4 failed'; END IF;
    -- T5 existing code keeps working after a replacement is requested; replacement works and retires it
    UPDATE public.complaint_tracking_credentials
       SET code_hash = encode(extensions.digest('OLDCODE00001:' || c2.id::text, 'sha256'),'hex'), expires_at = NULL, locked_until = NULL, failed_attempts = 0, last_requested_at = NULL
     WHERE complaint_id = c2.id;
    r := public.complaint_tracking_code_request(c2.complaint_number, c2.email);
    IF NOT (r->>'issue')::boolean THEN RAISE EXCEPTION 'P11 T5 failed: no replacement'; END IF;
    IF (public.get_public_complaint_tracking_v2(c2.complaint_number, 'OLDCODE00001', NULL)->>'found')::boolean IS NOT TRUE THEN
      RAISE EXCEPTION 'P11 T5 failed: existing code stopped working'; END IF;
    IF (public.get_public_complaint_tracking_v2(c2.complaint_number, r->>'code', NULL)->>'found')::boolean IS NOT TRUE THEN
      RAISE EXCEPTION 'P11 T5 failed: replacement refused'; END IF;
    IF (public.get_public_complaint_tracking_v2(c2.complaint_number, 'OLDCODE00001', NULL)->>'found')::boolean IS TRUE THEN
      RAISE EXCEPTION 'P11 T5 failed: retired code still works'; END IF;
    -- T6 five wrong codes pause entry, so the right code is then refused
    FOR i IN 1..5 LOOP PERFORM public.get_public_complaint_tracking_v2(c.complaint_number, 'WRONGWRONG00', NULL); END LOOP;
    IF (public.get_public_complaint_tracking_v2(c.complaint_number, code, NULL)->>'found')::boolean IS TRUE THEN
      RAISE EXCEPTION 'P11 T6 failed: no pause after five wrong codes'; END IF;
    RAISE EXCEPTION 'P11_SELFTEST_ROLLBACK';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'P11_SELFTEST_ROLLBACK' THEN RAISE; END IF;
  END;
END $$;