-- DEF-E4-61: provider_verified decides whether screening runs are treated as genuine.
-- Only a trusted backend caller (service_role) or a direct database migration may set or clear it.
CREATE OR REPLACE FUNCTION public.trg_integration_connections_protect_verified()
RETURNS trigger
LANGUAGE plpgsql
SET search_path TO 'public'
AS $fn$
DECLARE
  v_role text := COALESCE(NULLIF(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_trusted boolean;
BEGIN
  v_trusted := (v_role = 'service_role') OR (v_role = '' AND auth.uid() IS NULL);
  IF v_trusted THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF COALESCE(NEW.provider_verified, false) THEN
      RAISE EXCEPTION 'provider_verified_server_only' USING ERRCODE = '42501';
    END IF;
  ELSIF NEW.provider_verified IS DISTINCT FROM OLD.provider_verified THEN
    RAISE EXCEPTION 'provider_verified_server_only' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$fn$;

DROP TRIGGER IF EXISTS trg_integration_connections_protect_verified ON public.integration_connections;
CREATE TRIGGER trg_integration_connections_protect_verified
  BEFORE INSERT OR UPDATE ON public.integration_connections
  FOR EACH ROW EXECUTE FUNCTION public.trg_integration_connections_protect_verified();

-- Self-test: every change is rolled back; a failure aborts the migration.
DO $test$
DECLARE
  r text := '';
  v_sa uuid;
  v_id uuid;
  v_ok boolean;
BEGIN
  BEGIN
    SELECT p.id INTO v_sa FROM public.profiles p WHERE public.is_super_admin(p.id) LIMIT 1;
    SELECT id INTO v_id FROM public.integration_connections WHERE integration_key = 'sanctions_screening';
    IF v_sa IS NULL OR v_id IS NULL THEN r := r || 'FAIL:fixtures '; END IF;

    -- T1 signed-in Super Administrator cannot set the flag
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_sa, 'role', 'authenticated')::text, true);
    v_ok := false;
    BEGIN
      UPDATE public.integration_connections SET provider_verified = NOT provider_verified WHERE id = v_id;
    EXCEPTION WHEN insufficient_privilege THEN v_ok := true;
    END;
    r := r || CASE WHEN v_ok THEN 'T1:ok ' ELSE 'FAIL:T1 ' END;

    -- T2 other settings stay editable for the same caller
    v_ok := true;
    BEGIN
      UPDATE public.integration_connections SET description = description WHERE id = v_id;
    EXCEPTION WHEN OTHERS THEN v_ok := false;
    END;
    r := r || CASE WHEN v_ok THEN 'T2:ok ' ELSE 'FAIL:T2 ' END;

    -- T3 signed-in insert carrying the flag is refused
    v_ok := false;
    BEGIN
      INSERT INTO public.integration_connections (integration_key, name, provider_verified)
      VALUES ('selftest_def_e4_61', 'self-test', true);
    EXCEPTION WHEN insufficient_privilege THEN v_ok := true;
    END;
    r := r || CASE WHEN v_ok THEN 'T3:ok ' ELSE 'FAIL:T3 ' END;

    -- T4 trusted backend caller can change it
    PERFORM set_config('request.jwt.claims', jsonb_build_object('role', 'service_role')::text, true);
    v_ok := true;
    BEGIN
      UPDATE public.integration_connections SET provider_verified = NOT provider_verified WHERE id = v_id;
    EXCEPTION WHEN OTHERS THEN v_ok := false;
    END;
    r := r || CASE WHEN v_ok THEN 'T4:ok ' ELSE 'FAIL:T4 ' END;

    RAISE EXCEPTION 'SELFTEST_ROLLBACK:%', r;
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM NOT LIKE 'SELFTEST_ROLLBACK:%' THEN RAISE; END IF;
    r := SQLERRM;
  END;
  IF r LIKE '%FAIL%' THEN
    RAISE EXCEPTION 'DEF-E4-61 self-test failed: %', r;
  END IF;
END
$test$;