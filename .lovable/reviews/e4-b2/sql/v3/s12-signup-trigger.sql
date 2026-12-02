-- S12 FINAL (DEF-E4-11 Critical). NOT APPLIED - awaiting execution approval.
-- 1. A public sign-up can only ever become an applicant or a pre-licence registrant.
-- 2. Role and account type from the sign-up details are honoured ONLY for accounts created by the
--    account-administration backend functions, which set the server-only marker
--    app_metadata.olras_provisioned = true. Sign-up cannot set app_metadata, users cannot edit it,
--    and this routine runs only once, when the account row is created.
-- 3. The bootstrap Super Administrator email rule is REMOVED. Super Administrator authority is
--    granted only by the break-glass function and the Super-Administrator-only assignment path.
-- Deploy order: create-web-user and approve-pre-licensee (marker) FIRST, then this statement.

CREATE OR REPLACE FUNCTION public.signup_resolve_account(_user_meta jsonb, _app_meta jsonb)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path TO 'public'
AS $fn$
DECLARE
  provisioned boolean := COALESCE(_app_meta->>'olras_provisioned', '') = 'true';
  r text := COALESCE(NULLIF(btrim(_user_meta->>'role'), ''), 'applicant');
  ut text := NULLIF(btrim(_user_meta->>'user_type'), '');
  is_internal_role boolean;
  is_internal_admin_created boolean;
  is_entity_web_user boolean;
  profile_role text;
  grant_role text;
BEGIN
  IF NOT provisioned THEN
    IF r NOT IN ('applicant', 'pre_licensee') THEN r := 'applicant'; END IF;
    ut := NULL;
  END IF;
  -- Unknown role or account-type names are never trusted.
  IF NOT EXISTS (SELECT 1 FROM pg_enum e JOIN pg_type t ON t.oid = e.enumtypid
                  WHERE t.typnamespace = 'public'::regnamespace AND t.typname = 'app_role' AND e.enumlabel = r) THEN
    r := 'applicant';
  END IF;
  IF ut IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pg_enum e JOIN pg_type t ON t.oid = e.enumtypid
                  WHERE t.typnamespace = 'public'::regnamespace AND t.typname = 'user_type' AND e.enumlabel = ut) THEN
    ut := NULL;
  END IF;

  is_internal_role := r NOT IN ('applicant', 'pre_licensee', 'licensee_primary', 'licensee_secondary');
  is_internal_admin_created := COALESCE(ut = 'employee', false) OR is_internal_role;
  is_entity_web_user := r IN ('licensee_primary', 'licensee_secondary') AND COALESCE(ut, '') IN ('primary', 'secondary');

  profile_role := CASE
    WHEN is_internal_role OR is_entity_web_user OR r IN ('applicant', 'pre_licensee') THEN r
    ELSE 'applicant' END;

  -- Staff accounts receive their roles from the account-administration function, never from here.
  grant_role := CASE
    WHEN is_internal_admin_created THEN NULL
    WHEN is_entity_web_user OR r IN ('applicant', 'pre_licensee') THEN r
    ELSE 'applicant' END;

  RETURN jsonb_build_object('provisioned', provisioned, 'role', r, 'user_type', ut,
                            'profile_role', profile_role, 'grant_role', grant_role);
END;
$fn$;

REVOKE ALL ON FUNCTION public.signup_resolve_account(jsonb, jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.signup_resolve_account(jsonb, jsonb) TO service_role;

CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v jsonb;
BEGIN
  v := public.signup_resolve_account(COALESCE(NEW.raw_user_meta_data, '{}'::jsonb),
                                     COALESCE(NEW.raw_app_meta_data, '{}'::jsonb));

  IF v->>'role' = 'pre_licensee' THEN
    INSERT INTO public.pre_license_users (id, full_name, email, entity_name)
    VALUES (NEW.id,
            COALESCE(NEW.raw_user_meta_data->>'full_name', NEW.email),
            COALESCE(NEW.email, ''),
            COALESCE(NEW.raw_user_meta_data->>'entity_name', ''));
  ELSE
    INSERT INTO public.profiles (id, full_name, email, user_type, entity_name, role)
    VALUES (NEW.id,
            COALESCE(NEW.raw_user_meta_data->>'full_name', NEW.email),
            COALESCE(NEW.email, ''),
            COALESCE((v->>'user_type')::public.user_type, 'primary'),
            COALESCE(NEW.raw_user_meta_data->>'entity_name', ''),
            (v->>'profile_role')::public.app_role);
  END IF;

  IF v->>'grant_role' IS NOT NULL THEN
    INSERT INTO public.user_roles (user_id, role) VALUES (NEW.id, (v->>'grant_role')::public.app_role);
  END IF;

  RETURN NEW;
END;
$function$;
