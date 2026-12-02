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