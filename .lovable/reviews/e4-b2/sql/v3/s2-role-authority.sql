-- S2 v3 (corrected coordinated package with S3 + S4) - one authority rule for every role path
-- (DEF-E4-01, DEF-E4-02, DEF-E4-12). NOT APPLIED - awaiting execution approval.
-- v3 corrections: portfolio effective dates; self-scope refusal; privileged targets resolved from the
-- canonical, older, legacy and profile role sources; guards on every direct role write; role-edit
-- escalation guard; NULL / duplicate role ids refused; one shared lock for every privilege-removal path;
-- obsolete profile role cleared on assignment.
-- Revised 2 Dec 2026 for the owner decisions: strict regulator scope, operation-specific permissions,
-- protected roles Super-Administrator-only, role-level mappings untouched.
-- Shared helpers (idempotent; identical text in S2 and S6 so either can be applied alone).
CREATE OR REPLACE FUNCTION public.sec_user_regulators(_user_id uuid)
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT COALESCE(array_agg(DISTINCT s.x), '{}'::uuid[]) FROM (
    SELECT p.regulator_id AS x FROM public.profiles p WHERE p.id = _user_id AND p.regulator_id IS NOT NULL
    UNION
    SELECT sp.regulator_id FROM public.staff_portfolios sp
     WHERE sp.user_id = _user_id AND sp.regulator_id IS NOT NULL
       AND lower(COALESCE(sp.status, '')) = 'active'
       AND sp.effective_from <= now()
       AND (sp.effective_to IS NULL OR sp.effective_to > now())
  ) s;
$fn$;

-- STRICT scope (owner decision 2 Dec 2026): an actor with no regulator assignment reaches nobody,
-- and a target with no resolvable regulator is reachable only by a Super Administrator.
CREATE OR REPLACE FUNCTION public.sec_actor_covers_regulators(_actor uuid, _regulators uuid[])
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _actor IS NOT NULL AND (public.is_super_admin(_actor)
      OR (cardinality(public.sec_user_regulators(_actor)) > 0
          AND cardinality(COALESCE(_regulators, '{}'::uuid[])) > 0
          AND _regulators <@ public.sec_user_regulators(_actor)));
$fn$;

-- v3 correction: licensees.lead_regulator_id holds an OFFICER (a user), not a regulator, so it is never
-- used for scope. An institution's regulators come from the existing canonical rule
-- entity_regulator_bodies (supervision assignment, sector, reporting obligations; active regulators only).
CREATE OR REPLACE FUNCTION public.sec_entity_regulators(_entity_id uuid)
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT COALESCE(array_agg(DISTINCT (e->>'regulator_id')::uuid), '{}'::uuid[])
    FROM jsonb_array_elements(COALESCE(public.entity_regulator_bodies(_entity_id, CURRENT_DATE), '[]'::jsonb)) e
   WHERE _entity_id IS NOT NULL AND NULLIF(e->>'regulator_id', '') IS NOT NULL;
$fn$;

-- Owner decision 2 Dec 2026: an institution is in an actor's scope only when the actor is assigned to
-- EVERY one of its regulators.
-- An institution with no resolvable regulator, or an actor with none, is Super-Administrator-only.
CREATE OR REPLACE FUNCTION public.sec_actor_covers_entity(_actor uuid, _entity_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _actor IS NOT NULL AND _entity_id IS NOT NULL
     AND EXISTS (SELECT 1 FROM public.licensees l WHERE l.id = _entity_id)
     AND (public.is_super_admin(_actor)
          OR (cardinality(public.sec_entity_regulators(_entity_id)) > 0
              AND public.sec_entity_regulators(_entity_id) <@ public.sec_user_regulators(_actor)));
$fn$;

REVOKE ALL ON FUNCTION public.sec_user_regulators(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sec_actor_covers_regulators(uuid, uuid[]) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sec_entity_regulators(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sec_actor_covers_entity(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sec_user_regulators(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.sec_actor_covers_regulators(uuid, uuid[]) TO service_role;
GRANT EXECUTE ON FUNCTION public.sec_entity_regulators(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.sec_actor_covers_entity(uuid, uuid) TO service_role;

-- Protected = Super Admin (break-glass), any role mapped to the built-in admin / super_admin / developer
-- level in either role list, and any role that can create or edit accounts or roles.
CREATE OR REPLACE FUNCTION public.sec_role_is_protected(_role_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT EXISTS (SELECT 1 FROM public.sec_roles r WHERE r.id = _role_id
                  AND (r.is_break_glass OR COALESCE(r.system_role, '') IN ('admin', 'super_admin', 'developer')))
      OR EXISTS (SELECT 1 FROM public.roles lr WHERE lr.id = _role_id
                  AND COALESCE(lr.system_role, '') IN ('admin', 'super_admin', 'developer'))
      OR EXISTS (SELECT 1 FROM public.sec_role_permissions rp
                  JOIN public.sec_permissions p ON p.id = rp.permission_id AND p.is_active
                  JOIN public.sec_modules m ON m.id = p.module_id
                 WHERE rp.role_id = _role_id
                   AND m.key IN ('user_management', 'role_management') AND p.key <> 'view');
$fn$;

-- v3: an account is privileged when ANY role source says so (canonical list, older list, legacy level,
-- or the profile's role field). Only a Super Administrator may act on a privileged account.
CREATE OR REPLACE FUNCTION public.sec_user_is_privileged(_user_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _user_id IS NOT NULL AND (
       EXISTS (SELECT 1 FROM public.sec_user_roles ur
                WHERE ur.user_id = _user_id AND ur.status = 'active' AND public.sec_role_is_protected(ur.role_id))
    OR EXISTS (SELECT 1 FROM public.user_dynamic_roles d
                WHERE d.user_id = _user_id AND public.sec_role_is_protected(d.role_id))
    OR EXISTS (SELECT 1 FROM public.user_roles ur
                WHERE ur.user_id = _user_id AND ur.role::text IN ('super_admin', 'admin', 'developer'))
    OR EXISTS (SELECT 1 FROM public.profiles p
                WHERE p.id = _user_id AND p.role::text IN ('super_admin', 'admin', 'developer')));
$fn$;
REVOKE ALL ON FUNCTION public.sec_user_is_privileged(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sec_user_is_privileged(uuid) TO service_role;

-- Who may act on an account. Each operation needs its own permission (owner decision):
--   assign_roles -> role_management.assign_role      create -> user_management.create
--   delete       -> user_management.delete      edit / reset_password / status -> user_management.edit
-- Institution scope: an institution account is in scope when the actor covers its institution (sec_actor_covers_entity).
CREATE OR REPLACE FUNCTION public.sec_can_manage_user(_actor uuid, _target uuid, _operation text DEFAULT 'edit')
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _actor IS NOT NULL AND _target IS NOT NULL AND (
    public.is_super_admin(_actor)
    OR (
      _actor <> _target
      AND CASE _operation
            WHEN 'assign_roles'   THEN public.has_permission(_actor, 'role_management', 'assign_role')
            WHEN 'create'         THEN public.has_permission(_actor, 'user_management', 'create')
            WHEN 'delete'         THEN public.has_permission(_actor, 'user_management', 'delete')
            WHEN 'edit'           THEN public.has_permission(_actor, 'user_management', 'edit')
            WHEN 'reset_password' THEN public.has_permission(_actor, 'user_management', 'edit')
            WHEN 'status'         THEN public.has_permission(_actor, 'user_management', 'edit')
            ELSE false END
      AND NOT public.sec_user_is_privileged(_target)
      AND CASE WHEN (SELECT p.licensee_id FROM public.profiles p WHERE p.id = _target) IS NOT NULL
               THEN public.sec_actor_covers_entity(_actor, (SELECT p.licensee_id FROM public.profiles p WHERE p.id = _target))
               ELSE public.sec_actor_covers_regulators(_actor, public.sec_user_regulators(_target)) END
    )
  );
$fn$;

-- Which roles an actor may give or take away: Super Administrator, or a non-protected role
-- for a holder of role_management.assign_role. user_management.edit no longer substitutes for it.
CREATE OR REPLACE FUNCTION public.sec_can_grant_role(_actor uuid, _role_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _actor IS NOT NULL AND EXISTS (SELECT 1 FROM public.sec_roles r WHERE r.id = _role_id AND r.status = 'active')
     AND (
       public.is_super_admin(_actor)
       OR (NOT public.sec_role_is_protected(_role_id)
           AND public.has_permission(_actor, 'role_management', 'assign_role'))
     );
$fn$;

REVOKE ALL ON FUNCTION public.sec_role_is_protected(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sec_can_manage_user(uuid, uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sec_can_grant_role(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sec_role_is_protected(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.sec_can_manage_user(uuid, uuid, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.sec_can_grant_role(uuid, uuid) TO service_role;

-- v3: one shared lock, taken by every path that can remove privileged authority.
CREATE OR REPLACE FUNCTION public.sec_privilege_lock()
RETURNS void LANGUAGE sql VOLATILE SET search_path TO 'public' AS $fn$
  SELECT pg_advisory_xact_lock(hashtextextended('olras.privilege_change', 0));
$fn$;
REVOKE ALL ON FUNCTION public.sec_privilege_lock() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sec_privilege_lock() TO service_role;

-- Role assignment command: live definition of 2026-12-02 with one added block (marked S2).
CREATE OR REPLACE FUNCTION public.sec_assign_user_roles(p_user_id uuid, p_role_ids uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  v_ids uuid[] := COALESCE(p_role_ids, '{}'::uuid[]);
  v_before jsonb;
  v_after jsonb;
  v_primary uuid;
  v_system_roles text[];
  v_bad uuid;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501'; END IF;
  -- S2: role assignment needs role_management.assign_role; user_management.edit is not a substitute.
  IF NOT (public.is_super_admin(uid)
          OR public.has_permission(uid, 'role_management', 'assign_role')) THEN
    RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501';
  END IF;
  IF p_user_id IS NULL THEN RAISE EXCEPTION 'user_id_required' USING ERRCODE = '22023'; END IF;
  -- S2 v3: malformed lists are refused, never silently cleaned.
  IF EXISTS (SELECT 1 FROM unnest(v_ids) AS t(x) WHERE x IS NULL) THEN
    RAISE EXCEPTION 'role_id_required' USING ERRCODE = '22023';
  END IF;
  IF (SELECT count(*) <> count(DISTINCT x) FROM unnest(v_ids) AS t(x)) THEN
    RAISE EXCEPTION 'duplicate_role_id' USING ERRCODE = '22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = p_user_id) THEN
    RAISE EXCEPTION 'unknown_user' USING ERRCODE = '22023';
  END IF;
  -- S2 v3: every privilege change waits its turn, so two removals can never both pass the last-administrator check.
  PERFORM public.sec_privilege_lock();

  SELECT x INTO v_bad FROM unnest(v_ids) AS t(x)
  WHERE NOT EXISTS (SELECT 1 FROM public.sec_roles r WHERE r.id = t.x AND r.status = 'active')
  LIMIT 1;
  IF v_bad IS NOT NULL THEN
    RAISE EXCEPTION 'unknown_or_inactive_role: %', v_bad USING ERRCODE = '22023';
  END IF;

  -- S2 (DEF-E4-01/02): hierarchy, protected roles, target and regulator scope.
  IF NOT public.is_super_admin(uid) THEN
    IF NOT public.sec_can_manage_user(uid, p_user_id, 'assign_roles') THEN
      RAISE EXCEPTION 'target_not_manageable' USING ERRCODE = '42501';
    END IF;
    SELECT r.id INTO v_bad FROM public.sec_roles r
     WHERE ((r.id = ANY(v_ids)) <> EXISTS (
              SELECT 1 FROM public.sec_user_roles ur
              WHERE ur.user_id = p_user_id AND ur.role_id = r.id AND ur.status = 'active'))
       AND NOT public.sec_can_grant_role(uid, r.id)
     LIMIT 1;
    IF v_bad IS NOT NULL THEN
      RAISE EXCEPTION 'role_not_grantable: %', v_bad USING ERRCODE = '42501';
    END IF;
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.sec_roles r
    WHERE r.is_break_glass
      AND ((r.id = ANY(v_ids)) <> EXISTS (
            SELECT 1 FROM public.sec_user_roles ur
            WHERE ur.user_id = p_user_id AND ur.role_id = r.id AND ur.status = 'active'))
  ) AND NOT public.is_super_admin(uid) THEN
    RAISE EXCEPTION 'break_glass_role_protected' USING ERRCODE = '42501';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.sec_user_roles ur
    JOIN public.sec_roles r ON r.id = ur.role_id
    WHERE ur.user_id = p_user_id AND ur.status = 'active' AND r.is_break_glass
      AND NOT (r.id = ANY(v_ids))
      AND (SELECT count(*) FROM public.sec_user_roles u2
           JOIN public.sec_roles r2 ON r2.id = u2.role_id
           WHERE r2.is_break_glass AND u2.status = 'active') <= 1
  ) THEN
    RAISE EXCEPTION 'last_break_glass_admin_protected' USING ERRCODE = '42501';
  END IF;

  SELECT COALESCE(jsonb_agg(role_id), '[]'::jsonb) INTO v_before
  FROM public.sec_user_roles WHERE user_id = p_user_id AND status = 'active';

  DELETE FROM public.sec_user_roles
  WHERE user_id = p_user_id AND NOT (role_id = ANY(v_ids));

  INSERT INTO public.sec_user_roles (user_id, role_id, status, assigned_by)
  SELECT p_user_id, x, 'active', uid FROM unnest(v_ids) AS t(x)
  ON CONFLICT (user_id, role_id)
  DO UPDATE SET status = 'active', assigned_by = uid, updated_at = now();

  DELETE FROM public.user_dynamic_roles
  WHERE user_id = p_user_id AND NOT (role_id = ANY(v_ids));
  INSERT INTO public.user_dynamic_roles (user_id, role_id)
  SELECT p_user_id, x FROM unnest(v_ids) AS t(x)
  WHERE EXISTS (SELECT 1 FROM public.roles r WHERE r.id = t.x)
  ON CONFLICT (user_id, role_id) DO NOTHING;

  -- Only mirror the primary role onto the legacy profile when a legacy
  -- counterpart exists; canonical-only roles must not break assignment.
  SELECT x INTO v_primary FROM unnest(v_ids) AS t(x)
  WHERE EXISTS (SELECT 1 FROM public.roles r WHERE r.id = t.x)
  LIMIT 1;
  IF v_primary IS NOT NULL THEN
    UPDATE public.profiles SET role_id = v_primary, updated_at = now() WHERE id = p_user_id;
  END IF;

  SELECT ARRAY(
    SELECT DISTINCT r.system_role FROM public.sec_roles r
    WHERE r.id = ANY(v_ids) AND COALESCE(r.system_role, '') <> ''
      AND r.system_role <> 'custom'
  ) INTO v_system_roles;

  IF array_length(v_system_roles, 1) > 0 THEN
    DELETE FROM public.user_roles
    WHERE user_id = p_user_id AND NOT (role::text = ANY(v_system_roles));
    INSERT INTO public.user_roles (user_id, role)
    SELECT p_user_id, x::app_role FROM unnest(v_system_roles) AS t(x)
    ON CONFLICT DO NOTHING;
  ELSE
    DELETE FROM public.user_roles WHERE user_id = p_user_id;
  END IF;

  -- S2 v3: a staff level left on the profile after its role was removed is cleared, so an obsolete
  -- profile reference cannot keep a removed privilege alive.
  UPDATE public.profiles p
     SET role = COALESCE((SELECT ur.role FROM public.user_roles ur WHERE ur.user_id = p_user_id ORDER BY ur.role LIMIT 1),
                         'applicant'::public.app_role),
         updated_at = now()
   WHERE p.id = p_user_id
     AND p.role::text IN ('super_admin', 'admin', 'developer', 'supervisor', 'licensing_officer', 'analyst', 'legal_compliance')
     AND NOT EXISTS (SELECT 1 FROM public.user_roles ur WHERE ur.user_id = p_user_id AND ur.role = p.role);

  SELECT COALESCE(jsonb_agg(role_id), '[]'::jsonb) INTO v_after
  FROM public.sec_user_roles WHERE user_id = p_user_id AND status = 'active';

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (uid, 'security.assign_user_roles', 'user', p_user_id::text,
          jsonb_build_object('role_ids', v_before), jsonb_build_object('role_ids', v_after));

  RETURN jsonb_build_object('user_id', p_user_id, 'role_ids', v_after);
END;
$function$;


-- Legacy direct path: the older role list could be written directly by the built-in admin level
-- (policies "Admins insert dynamic roles" / "Admins delete dynamic roles"). Role changes go through
-- sec_assign_user_roles (which runs as owner and is unaffected); direct writes become Super-Administrator-only.
DROP POLICY IF EXISTS "Admins insert dynamic roles" ON public.user_dynamic_roles;
DROP POLICY IF EXISTS "Admins delete dynamic roles" ON public.user_dynamic_roles;
CREATE POLICY "Super admins insert dynamic roles" ON public.user_dynamic_roles
  FOR INSERT TO authenticated WITH CHECK ((SELECT public.is_super_admin((SELECT auth.uid()))));
CREATE POLICY "Super admins delete dynamic roles" ON public.user_dynamic_roles
  FOR DELETE TO authenticated USING ((SELECT public.is_super_admin((SELECT auth.uid()))));

-- Restores, in scoped form, the regulator edit removed by S1: an account administrator may set
-- another account's regulator only when sec_can_manage_user(actor, target, 'edit') holds.
CREATE OR REPLACE FUNCTION public.trg_profiles_protect_privileged_columns()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $fn$
DECLARE uid uuid := auth.uid();
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE'
     AND NEW.id IS NOT DISTINCT FROM OLD.id
     AND NEW.role IS NOT DISTINCT FROM OLD.role
     AND NEW.user_type IS NOT DISTINCT FROM OLD.user_type
     AND NEW.licensee_id IS NOT DISTINCT FROM OLD.licensee_id
     AND NEW.role_id IS NOT DISTINCT FROM OLD.role_id
     AND NEW.status IS NOT DISTINCT FROM OLD.status
     AND NEW.email IS NOT DISTINCT FROM OLD.email
     AND NEW.force_password_change IS NOT DISTINCT FROM OLD.force_password_change
     AND (NEW.regulator_id IS NOT DISTINCT FROM OLD.regulator_id
          OR (uid IS NOT NULL AND public.sec_profile_regulator_edit_allowed(uid, OLD.id, NEW.regulator_id))) THEN
    RETURN NEW;
  END IF;
  IF uid IS NOT NULL AND public.is_super_admin(uid) THEN RETURN NEW; END IF;
  RAISE EXCEPTION 'profile_privileged_field_protected' USING ERRCODE = '42501',
    DETAIL = 'Role, account type, institution, regulator, status, email and the password-change requirement are changed only through the account administration functions.';
END $fn$;

-- Callable by signed-in users because the trigger runs as the caller; it only answers yes/no for the caller's own id.
CREATE OR REPLACE FUNCTION public.sec_profile_regulator_edit_allowed(_actor uuid, _target uuid, _new_regulator uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _actor = auth.uid()
     AND public.sec_can_manage_user(_actor, _target, 'edit')
     AND _new_regulator IS NOT NULL
     AND _new_regulator = ANY (public.sec_user_regulators(_actor));
$fn$;
REVOKE ALL ON FUNCTION public.sec_profile_regulator_edit_allowed(uuid, uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sec_profile_regulator_edit_allowed(uuid, uuid, uuid) TO authenticated, service_role;

-- ===================== v3 additions =====================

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
