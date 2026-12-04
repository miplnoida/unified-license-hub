-- PREPARED, NOT APPLIED. Package v13, item P11a. Apply only after the owner's approval.
-- Signed-out complaint tracking needs the access code; knowing the reference and the email on file is no longer enough. IMPACT: 18 of 27 complaints have no active access code today, so their complainants could track only after signing in as the complainant or being issued a code.
-- Rollback: re-create the routine with the email path (reopens the finding).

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

  IF auth.uid() IS NOT NULL AND v_c.complainant_id = auth.uid() THEN
    v_ok := true;
  END IF;

  IF NOT v_ok AND NULLIF(btrim(coalesce(p_access_code,'')),'') IS NOT NULL THEN
    SELECT * INTO v_cred FROM public.complaint_tracking_credentials
     WHERE complaint_id = v_c.id AND revoked_at IS NULL
       AND (expires_at IS NULL OR expires_at > now());
    IF FOUND THEN
      v_hash := encode(extensions.digest(upper(btrim(p_access_code)) || ':' || v_c.id::text, 'sha256'),'hex');
      IF v_hash = v_cred.code_hash THEN
        v_ok := true;
        UPDATE public.complaint_tracking_credentials
           SET last_used_at = now(), use_count = use_count + 1
         WHERE id = v_cred.id;
      END IF;
    END IF;
  END IF;

  -- An email address alone is not a tracking credential.

  IF NOT v_ok THEN
    RETURN jsonb_build_object('found', false);
  END IF;

  RETURN public.get_public_complaint_tracking_raw(btrim(p_reference), v_c.email);
END;
$function$;
