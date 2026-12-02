# S2 - Role authority, strict scope

Status: prepared, NOT executed. Defects: DEF-E4-01, DEF-E4-02, DEF-E4-12. Prepared 2 Dec 2026. Executes only on your separate approval of this item.

## Dependencies
- S1 (applied). Replaces the S1 trigger function with a scoped version; its undo restores the S1 text.
- S3 and S4 (account functions) must be deployed together with S2, otherwise creation, reset, status, edit and delete still bypass the rule. S7 and S13 need S2's helpers.
- Shared helpers are identical in S2 and S6, so either can go first.

## Operational impact
- Role assignment needs "assign roles"; holding "edit accounts" alone no longer assigns roles. Today 3 accounts hold "assign roles" and all 3 are Super Administrators, so nobody loses a working ability they legitimately hold; System Administrator, Security Administrator and the QA administrator stop being able to assign roles.
- Protected roles (Super Admin, System Administrator, legacy admin level, developer level, any role that can create or edit accounts or roles) can be given, removed or managed only by a Super Administrator.
- Direct writes to the older role list become Super-Administrator-only (closes DEF-E4-12). The role command itself still maintains that list.
- Regulator edit on another account, removed by S1, returns in scoped form.
- No account, role or mapping row is changed by this statement.

## Read-only impact assessment (live data, 2 Dec 2026 06:21 UTC; nothing changed)

| Fact | Count |
|---|---|
| Accounts (profiles) | 64 |
| Accounts with a regulator on the profile | 1 |
| Staff with an active regulator portfolio | 3 (AML supervision officer, appeals panel member, auditor - none is an account administrator) |
| Institution accounts whose institution has a lead regulator | 1 of 6 |
| Staff accounts | 53 |
| Regulators | 6 |
| Holders of "edit accounts" / "create accounts" | 6: three Super Administrators, System Administrator, Security Administrator, QA administrator |
| Holders of "delete accounts" / "assign roles" | 3, all Super Administrators |

Legitimate operations that stop for non-Super-Administrators the moment S2 (with S3/S4) is applied, because neither they nor their targets carry a regulator:

| Operation | Who is affected today | After S2 |
|---|---|---|
| Create employee / institution user | System Administrator, Security Administrator, QA administrator | Refused until the administrator has a regulator and places the new account inside it |
| Reset password, activate / deactivate, edit details | same three | Refused for every target (59 of 64 targets have no resolvable regulator; the administrators have none) |
| Assign roles | same three (today through "edit accounts") | Refused: they do not hold "assign roles" |
| See other accounts (S7) | Security Administrator | Sees nobody until given a regulator |
| Everything above | the three Super Administrators | Unchanged |

Observation for your attention (not changed): `agent-test+ffde361b@example.com` holds Super Administrator authority. Please confirm it is an intended account.

Safe transition proposal (strict scope kept, no automatic changes to accounts):
1. Apply S2 + S3/S4 while only Super Administrators administer accounts - this is already the practical situation for role assignment.
2. A Super Administrator assigns a regulator, one account at a time through Employee Management, first to the administrators who must keep working (System Administrator, Security Administrator), then to the staff they are to manage. I supply a read-only worklist (account, role, suggested regulator source: portfolio, institution lead regulator, or "owner to decide"); I assign nothing.
3. An administrator who must cover several regulators receives one portfolio row per regulator through the existing portfolio screen.
4. After each assignment a read-only check lists who each administrator can now reach, so scope grows only by explicit owner action.
5. S7 is applied after step 2, otherwise the Security Administrator's list is empty.
6. The QA administrator stays unassigned unless you choose a QA regulator for it; QA accounts are then reachable only by a Super Administrator, which matches "the user performs any Super Admin-only grants".

## Test cases (run inside one rolled-back transaction on synthetic QA accounts, then a post-check that no row changed)
1. Security Administrator with no regulator: assign an ordinary role -> refused (`not_authorized`, lacks assign roles).
2. Synthetic holder of "assign roles" with regulator R1: ordinary role to target in R1 -> allowed; target in R2 -> refused; target with no regulator -> refused.
3. Same actor: protected role (System Administrator, Security Administrator, Super Admin) -> refused `role_not_grantable`; removal of a protected role -> refused.
4. Same actor on themselves -> refused; on a target holding an administrator level -> refused `target_not_manageable`.
5. Built-in admin, direct insert / delete on the older role list -> refused by the new rules.
6. Super Administrator: every case above -> allowed; last break-glass protection still refuses.
7. Scoped regulator edit: in-scope target to an in-scope regulator -> allowed; to an out-of-scope regulator -> refused; own profile -> refused.
8. S1 tests rerun unchanged (eight fields, profile ID, legitimate edits).
9. Post-check: counts of profiles, role rows and policies equal the before-snapshot.

## Complete statement (`sql/v2/s2-role-authority.sql`)
```sql
-- S2 v2 - one authority rule for every role-assignment path (DEF-E4-01, DEF-E4-02). NOT APPLIED.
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
       AND lower(COALESCE(sp.status, 'active')) = 'active'
       AND (sp.effective_to IS NULL OR sp.effective_to > now())
    UNION
    SELECT l.lead_regulator_id FROM public.profiles p JOIN public.licensees l ON l.id = p.licensee_id
     WHERE p.id = _user_id AND l.lead_regulator_id IS NOT NULL
  ) s;
$fn$;

-- STRICT scope (owner decision 2 Dec 2026): an actor with no regulator assignment reaches nobody,
-- and a target with no resolvable regulator is reachable only by a Super Administrator.
CREATE OR REPLACE FUNCTION public.sec_actor_covers_regulators(_actor uuid, _regulators uuid[])
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT public.is_super_admin(_actor)
      OR (cardinality(public.sec_user_regulators(_actor)) > 0
          AND cardinality(COALESCE(_regulators, '{}'::uuid[])) > 0
          AND _regulators <@ public.sec_user_regulators(_actor));
$fn$;

REVOKE ALL ON FUNCTION public.sec_user_regulators(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sec_actor_covers_regulators(uuid, uuid[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sec_user_regulators(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.sec_actor_covers_regulators(uuid, uuid[]) TO service_role;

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

-- Who may act on an account. Each operation needs its own permission (owner decision):
--   assign_roles -> role_management.assign      create -> user_management.create
--   delete       -> user_management.delete      edit / reset_password / status -> user_management.edit
-- Institution scope: an institution account resolves to its institution's lead regulator in sec_user_regulators.
CREATE OR REPLACE FUNCTION public.sec_can_manage_user(_actor uuid, _target uuid, _operation text DEFAULT 'edit')
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _actor IS NOT NULL AND _target IS NOT NULL AND (
    public.is_super_admin(_actor)
    OR (
      _actor <> _target
      AND CASE _operation
            WHEN 'assign_roles'   THEN public.has_permission(_actor, 'role_management', 'assign')
            WHEN 'create'         THEN public.has_permission(_actor, 'user_management', 'create')
            WHEN 'delete'         THEN public.has_permission(_actor, 'user_management', 'delete')
            WHEN 'edit'           THEN public.has_permission(_actor, 'user_management', 'edit')
            WHEN 'reset_password' THEN public.has_permission(_actor, 'user_management', 'edit')
            WHEN 'status'         THEN public.has_permission(_actor, 'user_management', 'edit')
            ELSE false END
      AND NOT EXISTS (SELECT 1 FROM public.sec_user_roles ur
                       WHERE ur.user_id = _target AND ur.status = 'active'
                         AND public.sec_role_is_protected(ur.role_id))
      AND NOT EXISTS (SELECT 1 FROM public.user_roles ur
                       WHERE ur.user_id = _target AND ur.role::text IN ('super_admin', 'admin', 'developer'))
      AND public.sec_actor_covers_regulators(_actor, public.sec_user_regulators(_target))
    )
  );
$fn$;

-- Which roles an actor may give or take away: Super Administrator, or a non-protected role
-- for a holder of role_management.assign. user_management.edit no longer substitutes for it.
CREATE OR REPLACE FUNCTION public.sec_can_grant_role(_actor uuid, _role_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _actor IS NOT NULL AND EXISTS (SELECT 1 FROM public.sec_roles r WHERE r.id = _role_id AND r.status = 'active')
     AND (
       public.is_super_admin(_actor)
       OR (NOT public.sec_role_is_protected(_role_id)
           AND public.has_permission(_actor, 'role_management', 'assign'))
     );
$fn$;

REVOKE ALL ON FUNCTION public.sec_role_is_protected(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sec_can_manage_user(uuid, uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sec_can_grant_role(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sec_role_is_protected(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.sec_can_manage_user(uuid, uuid, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.sec_can_grant_role(uuid, uuid) TO service_role;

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
  -- S2: role assignment needs role_management.assign; user_management.edit is not a substitute.
  IF NOT (public.is_super_admin(uid)
          OR public.has_permission(uid, 'role_management', 'assign')) THEN
    RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501';
  END IF;
  IF p_user_id IS NULL THEN RAISE EXCEPTION 'user_id_required' USING ERRCODE = '22023'; END IF;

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
```

## Undo (`sql/v2/s2-role-authority.rollback.sql`)
```sql
-- Undo S2: restore sec_assign_user_roles exactly as it was live on 2026-12-02 05:05 UTC, then drop the helpers.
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
  IF NOT (public.is_super_admin(uid)
          OR public.has_permission(uid, 'user_management', 'edit')
          OR public.has_permission(uid, 'role_management', 'assign')) THEN
    RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501';
  END IF;
  IF p_user_id IS NULL THEN RAISE EXCEPTION 'user_id_required' USING ERRCODE = '22023'; END IF;

  SELECT x INTO v_bad FROM unnest(v_ids) AS t(x)
  WHERE NOT EXISTS (SELECT 1 FROM public.sec_roles r WHERE r.id = t.x AND r.status = 'active')
  LIMIT 1;
  IF v_bad IS NOT NULL THEN
    RAISE EXCEPTION 'unknown_or_inactive_role: %', v_bad USING ERRCODE = '22023';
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

  SELECT COALESCE(jsonb_agg(role_id), '[]'::jsonb) INTO v_after
  FROM public.sec_user_roles WHERE user_id = p_user_id AND status = 'active';

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (uid, 'security.assign_user_roles', 'user', p_user_id::text,
          jsonb_build_object('role_ids', v_before), jsonb_build_object('role_ids', v_after));

  RETURN jsonb_build_object('user_id', p_user_id, 'role_ids', v_after);
END;
$function$;

DROP FUNCTION IF EXISTS public.sec_can_grant_role(uuid, uuid);
DROP FUNCTION IF EXISTS public.sec_can_manage_user(uuid, uuid, text);
DROP FUNCTION IF EXISTS public.sec_role_is_protected(uuid);
-- sec_user_regulators / sec_actor_covers_regulators are shared with S6: drop only if S6 is not applied.
-- DROP FUNCTION IF EXISTS public.sec_actor_covers_regulators(uuid, uuid[]);
-- DROP FUNCTION IF EXISTS public.sec_user_regulators(uuid);


-- v2 additions
DROP POLICY IF EXISTS "Super admins insert dynamic roles" ON public.user_dynamic_roles;
DROP POLICY IF EXISTS "Super admins delete dynamic roles" ON public.user_dynamic_roles;
CREATE POLICY "Admins insert dynamic roles" ON public.user_dynamic_roles
  FOR INSERT TO authenticated WITH CHECK (has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role));
CREATE POLICY "Admins delete dynamic roles" ON public.user_dynamic_roles
  FOR DELETE TO authenticated USING (has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role));
-- Restore the S1 trigger function text exactly as applied in migration 0035_s1_profiles_protect_privileged_columns, then:
DROP FUNCTION IF EXISTS public.sec_profile_regulator_edit_allowed(uuid, uuid, uuid);
```
