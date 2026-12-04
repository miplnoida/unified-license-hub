-- W-CFG (part) and W-DYN containment. Package v12 groups.
-- Rollback W-CFG: re-create the four read rules with the staff predicates loosened only by a new reviewed change (never back to "any signed-in account").
-- Rollback W-DYN guard: DROP TRIGGER trg_config_governed_tables_protect (the engine keeps its own registry and permission checks).

-- ---------- W-CFG ----------
DROP POLICY IF EXISTS "auth read scoring config" ON public.complaint_duplicate_scoring_config;
CREATE POLICY "staff read scoring config" ON public.complaint_duplicate_scoring_config
  FOR SELECT TO authenticated
  USING ((SELECT public.is_internal_staff((SELECT auth.uid()))));

DROP POLICY IF EXISTS party_kinds_read_internal ON public.party_kinds;
CREATE POLICY party_kinds_read_internal ON public.party_kinds
  FOR SELECT TO authenticated
  USING ((SELECT public.is_internal_staff((SELECT auth.uid()))));

DROP POLICY IF EXISTS "component type catalogue readable by authenticated staff" ON public.supervisory_policy_component_type;
CREATE POLICY "component type catalogue readable by authenticated staff" ON public.supervisory_policy_component_type
  FOR SELECT TO authenticated
  USING ((SELECT public.is_super_admin((SELECT auth.uid()))
              OR public.has_any_permission((SELECT auth.uid()), ARRAY['supervisory_spine.view', 'prudential_supervision.view', 'market_conduct.run_conduct_analytics', 'aml_supervision.view'])));

DROP POLICY IF EXISTS "domain component requirement floor readable by staff" ON public.supervisory_policy_domain_component_requirement;
CREATE POLICY "domain component requirement floor readable by staff" ON public.supervisory_policy_domain_component_requirement
  FOR SELECT TO authenticated
  USING ((SELECT public.is_super_admin((SELECT auth.uid()))
              OR public.has_any_permission((SELECT auth.uid()), ARRAY['supervisory_spine.view', 'prudential_supervision.view', 'market_conduct.run_conduct_analytics', 'aml_supervision.view'])));

-- ---------- W-DYN containment ----------
CREATE OR REPLACE FUNCTION public.config_table_is_protected(_table_name text)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
SET search_path TO 'public'
AS $$
  SELECT coalesce(_table_name, '') ~ '^(sec_|auth_|cert_|rc1_)'
      OR _table_name IN ('user_roles', 'profiles', 'pre_license_users', 'roles', 'role_permissions', 'user_dynamic_roles',
                         'config_governed_tables', 'config_public_read_allowlist', 'config_change_log',
                         'entity_user_access', 'entity_user_memberships', 'integration_connections', 'integration_credentials',
                         'audit_logs', 'compliance_audit_logs', 'api_keys', 'captcha_secrets', 'qa_identity_registry',
                         'payments', 'licenses', 'applications');
$$;

CREATE OR REPLACE FUNCTION public.trg_config_governed_tables_protect()
RETURNS trigger
LANGUAGE plpgsql
SET search_path TO 'public'
AS $fn$
BEGIN
  IF public.config_table_is_protected(NEW.table_name) THEN
    RAISE EXCEPTION 'config_table_protected: % cannot be managed by the configuration engine', NEW.table_name USING ERRCODE = '42501';
  END IF;
  IF to_regclass(format('public.%I', NEW.table_name)) IS NULL THEN
    RAISE EXCEPTION 'config_table_unknown: %', NEW.table_name USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END $fn$;

REVOKE EXECUTE ON FUNCTION public.trg_config_governed_tables_protect() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_config_governed_tables_protect ON public.config_governed_tables;
CREATE TRIGGER trg_config_governed_tables_protect
  BEFORE INSERT OR UPDATE ON public.config_governed_tables
  FOR EACH ROW EXECUTE FUNCTION public.trg_config_governed_tables_protect();

-- ---------- self-test (rolled back) ----------
DO $selftest$
DECLARE
  v_ext uuid := 'f7f97c1d-e172-461c-87e0-b6d5ebb61195';
  v_sa uuid; v_cnt int; v_total int; v_hit boolean; t text;
BEGIN
  SELECT p.id INTO v_sa FROM public.profiles p WHERE public.is_super_admin(p.id) ORDER BY p.id LIMIT 1;
  IF v_sa IS NULL OR public.is_internal_staff(v_ext) OR NOT public.has_external_role(v_ext) THEN
    RAISE EXCEPTION 'SELFTEST fixture missing: super administrator / institution user';
  END IF;
  IF EXISTS (SELECT 1 FROM public.config_governed_tables g WHERE public.config_table_is_protected(g.table_name)) THEN
    RAISE EXCEPTION 'SELFTEST: a protected table is already registered with the configuration engine';
  END IF;

  BEGIN
    FOREACH t IN ARRAY ARRAY['complaint_duplicate_scoring_config', 'party_kinds', 'supervisory_policy_component_type', 'supervisory_policy_domain_component_requirement'] LOOP
      EXECUTE format('SELECT count(*) FROM public.%I', t) INTO v_total;

      PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_ext, 'role', 'authenticated')::text, true);
      PERFORM set_config('request.jwt.claim.sub', v_ext::text, true);
      SET LOCAL ROLE authenticated;
      EXECUTE format('SELECT count(*) FROM public.%I', t) INTO v_cnt;
      RESET ROLE;
      IF v_cnt <> 0 THEN RAISE EXCEPTION 'SELFTEST W-CFG: institution user reads % rows of %', v_cnt, t; END IF;

      PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_sa, 'role', 'authenticated')::text, true);
      PERFORM set_config('request.jwt.claim.sub', v_sa::text, true);
      SET LOCAL ROLE authenticated;
      EXECUTE format('SELECT count(*) FROM public.%I', t) INTO v_cnt;
      RESET ROLE;
      IF v_cnt <> v_total THEN RAISE EXCEPTION 'SELFTEST W-CFG: staff read % of % rows of %', v_cnt, v_total, t; END IF;
    END LOOP;

    v_hit := false;
    BEGIN
      INSERT INTO public.config_governed_tables
      SELECT * FROM jsonb_populate_record(NULL::public.config_governed_tables,
        (SELECT to_jsonb(g) FROM public.config_governed_tables g ORDER BY g.table_name LIMIT 1) || jsonb_build_object('table_name', 'user_roles'));
    EXCEPTION WHEN insufficient_privilege THEN v_hit := (SQLERRM LIKE 'config_table_protected%'); END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST W-DYN: a security table was registered'; END IF;

    -- Existing registrations still pass the guard.
    UPDATE public.config_governed_tables SET table_name = table_name;

    RAISE EXCEPTION 'SELFTEST_ROLLBACK' USING ERRCODE = 'ZZ999';
  EXCEPTION WHEN SQLSTATE 'ZZ999' THEN
    NULL;
  END;

  RESET ROLE;
  PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('request.jwt.claim.sub', '', true);
END $selftest$;