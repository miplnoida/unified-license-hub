-- Operational Super Administrators = hold the level, profile active, sign-in not blocked.
CREATE OR REPLACE FUNCTION public.sec_operational_super_admins(_excluding uuid)
RETURNS integer LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT count(DISTINCT ur.user_id)::int
    FROM public.user_roles ur
    JOIN public.profiles p ON p.id = ur.user_id AND lower(COALESCE(p.status::text, '')) = 'active'
    JOIN auth.users u ON u.id = ur.user_id AND (u.banned_until IS NULL OR u.banned_until <= now())
   WHERE ur.role = 'super_admin'::public.app_role
     AND ur.user_id IS DISTINCT FROM _excluding;
$fn$;
REVOKE ALL ON FUNCTION public.sec_operational_super_admins(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sec_operational_super_admins(uuid) TO service_role;

-- Last-Super-Administrator protection on EVERY removal path: legacy level removed or changed, canonical
-- break-glass assignment removed / deactivated / expired, profile deactivated or deleted (which is also
-- what account deletion and the status function do). All paths take the same lock before counting.
CREATE OR REPLACE FUNCTION public.sec_last_super_admin_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_user uuid; v_loses boolean := false;
BEGIN
  IF TG_TABLE_NAME = 'user_roles' THEN
    v_user := OLD.user_id;
    v_loses := OLD.role = 'super_admin'::public.app_role
       AND (TG_OP = 'DELETE' OR NEW.role IS DISTINCT FROM OLD.role OR NEW.user_id IS DISTINCT FROM OLD.user_id);
  ELSIF TG_TABLE_NAME = 'sec_user_roles' THEN
    v_user := OLD.user_id;
    v_loses := OLD.status = 'active'
       AND EXISTS (SELECT 1 FROM public.sec_roles r WHERE r.id = OLD.role_id AND r.is_break_glass)
       AND (TG_OP = 'DELETE' OR NEW.status IS DISTINCT FROM 'active' OR NEW.role_id IS DISTINCT FROM OLD.role_id
            OR NEW.user_id IS DISTINCT FROM OLD.user_id
            OR (NEW.effective_until IS NOT NULL AND NEW.effective_until <= now()));
  ELSIF TG_TABLE_NAME = 'profiles' THEN
    v_user := OLD.id;
    v_loses := lower(COALESCE(OLD.status::text, '')) = 'active'
       AND (TG_OP = 'DELETE' OR lower(COALESCE(NEW.status::text, '')) <> 'active')
       AND public.is_super_admin(OLD.id);
  END IF;

  IF v_loses THEN
    PERFORM public.sec_privilege_lock();
    IF TG_TABLE_NAME = 'sec_user_roles' THEN
      IF NOT EXISTS (SELECT 1 FROM public.sec_user_roles u2
                       JOIN public.sec_roles r2 ON r2.id = u2.role_id AND r2.is_break_glass
                      WHERE u2.status = 'active' AND u2.user_id <> v_user
                        AND (u2.effective_until IS NULL OR u2.effective_until > now())) THEN
        RAISE EXCEPTION 'last_break_glass_admin_protected' USING ERRCODE = '42501';
      END IF;
    ELSIF public.sec_operational_super_admins(v_user) = 0 THEN
      RAISE EXCEPTION 'last_super_admin_protected' USING ERRCODE = '42501';
    END IF;
  END IF;

  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END $fn$;

DROP TRIGGER IF EXISTS trg_sec_last_super_admin_guard ON public.user_roles;
CREATE TRIGGER trg_sec_last_super_admin_guard BEFORE UPDATE OR DELETE ON public.user_roles
  FOR EACH ROW EXECUTE FUNCTION public.sec_last_super_admin_guard();
DROP TRIGGER IF EXISTS trg_sec_last_super_admin_guard ON public.sec_user_roles;
CREATE TRIGGER trg_sec_last_super_admin_guard BEFORE UPDATE OR DELETE ON public.sec_user_roles
  FOR EACH ROW EXECUTE FUNCTION public.sec_last_super_admin_guard();
DROP TRIGGER IF EXISTS trg_sec_last_super_admin_guard ON public.profiles;
CREATE TRIGGER trg_sec_last_super_admin_guard BEFORE UPDATE OF status OR DELETE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.sec_last_super_admin_guard();

-- Direct writes to any role list from a browser session (INSERT, UPDATE or DELETE) are
-- Super-Administrator-only, whatever the table's access rules say. The commands that run with owner
-- rights (sec_assign_user_roles and friends) carry their own checks and are unaffected.
CREATE OR REPLACE FUNCTION public.sec_role_direct_write_guard()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $fn$
BEGIN
  IF current_user IN ('authenticated', 'anon')
     AND (auth.uid() IS NULL OR NOT public.is_super_admin(auth.uid())) THEN
    RAISE EXCEPTION 'role_direct_write_refused' USING ERRCODE = '42501';
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END $fn$;

DROP TRIGGER IF EXISTS trg_sec_role_direct_write_guard ON public.user_roles;
CREATE TRIGGER trg_sec_role_direct_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.user_roles
  FOR EACH ROW EXECUTE FUNCTION public.sec_role_direct_write_guard();
DROP TRIGGER IF EXISTS trg_sec_role_direct_write_guard ON public.sec_user_roles;
CREATE TRIGGER trg_sec_role_direct_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.sec_user_roles
  FOR EACH ROW EXECUTE FUNCTION public.sec_role_direct_write_guard();
DROP TRIGGER IF EXISTS trg_sec_role_direct_write_guard ON public.user_dynamic_roles;
CREATE TRIGGER trg_sec_role_direct_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.user_dynamic_roles
  FOR EACH ROW EXECUTE FUNCTION public.sec_role_direct_write_guard();

-- Escalation through role editing. For a signed-in actor who is not a Super Administrator:
--   a protected role cannot be edited; a role the actor holds cannot be edited; account- or
--   role-administration permissions cannot be added to any role; a role cannot be mapped to the
--   admin / super_admin / developer level or flagged break-glass.
CREATE OR REPLACE FUNCTION public.sec_role_edit_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE uid uuid := auth.uid(); j jsonb; v_role uuid;
BEGIN
  IF uid IS NULL OR public.is_super_admin(uid) THEN
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
  END IF;
  IF TG_OP = 'DELETE' THEN j := to_jsonb(OLD); ELSE j := to_jsonb(NEW); END IF;
  v_role := COALESCE(j->>'role_id', j->>'id')::uuid;

  IF v_role IS NULL THEN
    RAISE EXCEPTION 'role_id_required' USING ERRCODE = '22023';
  END IF;
  IF public.sec_role_is_protected(v_role)
     OR (TG_OP = 'UPDATE' AND public.sec_role_is_protected(COALESCE(to_jsonb(OLD)->>'role_id', to_jsonb(OLD)->>'id')::uuid)) THEN
    RAISE EXCEPTION 'protected_role_edit_refused' USING ERRCODE = '42501';
  END IF;
  IF EXISTS (SELECT 1 FROM public.sec_user_roles ur WHERE ur.user_id = uid AND ur.role_id = v_role AND ur.status = 'active')
     OR EXISTS (SELECT 1 FROM public.user_dynamic_roles d WHERE d.user_id = uid AND d.role_id = v_role) THEN
    RAISE EXCEPTION 'own_role_edit_refused' USING ERRCODE = '42501';
  END IF;
  IF TG_TABLE_NAME = 'sec_role_permissions' AND TG_OP <> 'DELETE'
     AND EXISTS (SELECT 1 FROM public.sec_permissions p JOIN public.sec_modules m ON m.id = p.module_id
                  WHERE p.id = (j->>'permission_id')::uuid
                    AND m.key IN ('user_management', 'role_management') AND p.key <> 'view') THEN
    RAISE EXCEPTION 'administration_permission_refused' USING ERRCODE = '42501';
  END IF;
  IF TG_TABLE_NAME IN ('sec_roles', 'roles') AND TG_OP <> 'DELETE'
     AND (COALESCE(j->>'system_role', '') IN ('admin', 'super_admin', 'developer')
          OR COALESCE((j->>'is_break_glass')::boolean, false)) THEN
    RAISE EXCEPTION 'privileged_role_level_refused' USING ERRCODE = '42501';
  END IF;

  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END $fn$;

DROP TRIGGER IF EXISTS trg_sec_role_edit_guard ON public.sec_role_permissions;
CREATE TRIGGER trg_sec_role_edit_guard BEFORE INSERT OR UPDATE OR DELETE ON public.sec_role_permissions
  FOR EACH ROW EXECUTE FUNCTION public.sec_role_edit_guard();
DROP TRIGGER IF EXISTS trg_sec_role_edit_guard ON public.role_permissions;
CREATE TRIGGER trg_sec_role_edit_guard BEFORE INSERT OR UPDATE OR DELETE ON public.role_permissions
  FOR EACH ROW EXECUTE FUNCTION public.sec_role_edit_guard();
DROP TRIGGER IF EXISTS trg_sec_role_edit_guard ON public.sec_roles;
CREATE TRIGGER trg_sec_role_edit_guard BEFORE INSERT OR UPDATE OR DELETE ON public.sec_roles
  FOR EACH ROW EXECUTE FUNCTION public.sec_role_edit_guard();
DROP TRIGGER IF EXISTS trg_sec_role_edit_guard ON public.roles;
CREATE TRIGGER trg_sec_role_edit_guard BEFORE INSERT OR UPDATE OR DELETE ON public.roles
  FOR EACH ROW EXECUTE FUNCTION public.sec_role_edit_guard();

-- Regulator portfolios: nobody widens their own scope. A signed-in actor who is not a Super
-- Administrator cannot create or change a portfolio for themselves, and only inside a regulator
-- they already cover. No portfolio is created or changed by this package.
CREATE OR REPLACE FUNCTION public.sec_staff_portfolio_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE uid uuid := auth.uid();
BEGIN
  IF uid IS NULL OR public.is_super_admin(uid) THEN RETURN NEW; END IF;
  IF NEW.user_id = uid THEN
    RAISE EXCEPTION 'own_portfolio_refused' USING ERRCODE = '42501';
  END IF;
  IF NEW.regulator_id IS NULL OR NOT (NEW.regulator_id = ANY (public.sec_user_regulators(uid))) THEN
    RAISE EXCEPTION 'portfolio_regulator_out_of_scope' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END $fn$;

DROP TRIGGER IF EXISTS trg_sec_staff_portfolio_guard ON public.staff_portfolios;
CREATE TRIGGER trg_sec_staff_portfolio_guard BEFORE INSERT OR UPDATE ON public.staff_portfolios
  FOR EACH ROW EXECUTE FUNCTION public.sec_staff_portfolio_guard();

REVOKE ALL ON FUNCTION public.sec_last_super_admin_guard() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sec_role_edit_guard() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sec_staff_portfolio_guard() FROM PUBLIC, anon, authenticated;