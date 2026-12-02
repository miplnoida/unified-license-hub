-- Undo S2 v3 (complete, executable). Order: remove the v3 guards, restore the S1 profile trigger routine
-- exactly as applied by migration 0035, restore the role-assignment command and the two access rules,
-- then drop the helpers.
DROP TRIGGER IF EXISTS trg_sec_last_super_admin_guard ON public.user_roles;
DROP TRIGGER IF EXISTS trg_sec_last_super_admin_guard ON public.sec_user_roles;
DROP TRIGGER IF EXISTS trg_sec_last_super_admin_guard ON public.profiles;
DROP TRIGGER IF EXISTS trg_sec_role_direct_write_guard ON public.user_roles;
DROP TRIGGER IF EXISTS trg_sec_role_direct_write_guard ON public.sec_user_roles;
DROP TRIGGER IF EXISTS trg_sec_role_direct_write_guard ON public.user_dynamic_roles;
DROP TRIGGER IF EXISTS trg_sec_role_edit_guard ON public.sec_role_permissions;
DROP TRIGGER IF EXISTS trg_sec_role_edit_guard ON public.role_permissions;
DROP TRIGGER IF EXISTS trg_sec_role_edit_guard ON public.sec_roles;
DROP TRIGGER IF EXISTS trg_sec_role_edit_guard ON public.roles;
DROP TRIGGER IF EXISTS trg_sec_staff_portfolio_guard ON public.staff_portfolios;
DROP FUNCTION IF EXISTS public.sec_last_super_admin_guard();
DROP FUNCTION IF EXISTS public.sec_role_direct_write_guard();
DROP FUNCTION IF EXISTS public.sec_role_edit_guard();
DROP FUNCTION IF EXISTS public.sec_staff_portfolio_guard();
DROP FUNCTION IF EXISTS public.sec_operational_super_admins(uuid);

-- S1 trigger routine restored (text of migration 0035_s1_profiles_protect_privileged_columns).
CREATE OR REPLACE FUNCTION public.trg_profiles_protect_privileged_columns()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $fn$
DECLARE uid uuid := auth.uid();
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') OR uid IS NULL THEN RETURN NEW; END IF;
  IF NEW.role IS NOT DISTINCT FROM OLD.role
     AND NEW.user_type IS NOT DISTINCT FROM OLD.user_type
     AND NEW.licensee_id IS NOT DISTINCT FROM OLD.licensee_id
     AND NEW.role_id IS NOT DISTINCT FROM OLD.role_id
     AND NEW.status IS NOT DISTINCT FROM OLD.status
     AND NEW.email IS NOT DISTINCT FROM OLD.email
     AND NEW.regulator_id IS NOT DISTINCT FROM OLD.regulator_id THEN
    RETURN NEW;
  END IF;
  IF public.is_super_admin(uid) THEN RETURN NEW; END IF;
  -- Existing Employee Management edit: an account administrator may set another account's regulator only.
  IF uid <> OLD.id
     AND public.has_permission(uid, 'user_management', 'edit')
     AND NEW.role IS NOT DISTINCT FROM OLD.role
     AND NEW.user_type IS NOT DISTINCT FROM OLD.user_type
     AND NEW.licensee_id IS NOT DISTINCT FROM OLD.licensee_id
     AND NEW.role_id IS NOT DISTINCT FROM OLD.role_id
     AND NEW.status IS NOT DISTINCT FROM OLD.status
     AND NEW.email IS NOT DISTINCT FROM OLD.email THEN
    RETURN NEW;
  END IF;
  RAISE EXCEPTION 'profile_privileged_field_protected' USING ERRCODE = '42501',
    DETAIL = 'Role, account type, institution, regulator, status and email are changed only through the account administration functions.';
END $fn$;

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

DROP FUNCTION IF EXISTS public.sec_user_is_privileged(uuid);
DROP FUNCTION IF EXISTS public.sec_privilege_lock();
-- sec_user_regulators / sec_actor_covers_regulators are shared with S6: drop them only if S6 is not applied.
-- Shared scope helpers: drop only when neither S2 nor S6 remains applied.
-- DROP FUNCTION IF EXISTS public.sec_actor_covers_entity(uuid, uuid);
-- DROP FUNCTION IF EXISTS public.sec_entity_regulators(uuid);
-- DROP FUNCTION IF EXISTS public.sec_actor_covers_regulators(uuid, uuid[]);
-- DROP FUNCTION IF EXISTS public.sec_user_regulators(uuid);
