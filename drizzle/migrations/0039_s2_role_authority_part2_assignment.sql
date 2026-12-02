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