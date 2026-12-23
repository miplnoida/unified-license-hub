-- Module 19 (DEF-E3-264): the role permission lookup starts from the caller's own roles
-- (one or two rows) instead of from every role that holds the permission.
-- Same answer as before for every input; only the order of the lookups changes.
CREATE OR REPLACE FUNCTION public.sec_has_permission(p_user_id uuid, p_module text, p_action text)
 RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  v_perm uuid;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN false;
  END IF;
  IF NOT public.package_module_enabled(p_module) THEN
    RETURN false;
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.sec_user_roles ur
    JOIN public.sec_roles r ON r.id = ur.role_id
    WHERE ur.user_id = p_user_id AND ur.status = 'active' AND r.is_break_glass
  ) THEN
    RETURN true;
  END IF;

  SELECT p.id INTO v_perm
    FROM public.sec_modules m
    JOIN public.sec_permissions p ON p.module_id = m.id AND p.is_active
   WHERE m.is_active
     AND m.key = lower(regexp_replace(coalesce(p_module,''), '\s+', '_', 'g'))
     AND p.key = lower(trim(coalesce(p_action,'')));
  IF v_perm IS NULL THEN
    RETURN false;
  END IF;

  RETURN EXISTS (
    SELECT 1
      FROM public.sec_user_roles ur
      JOIN public.sec_roles r ON r.id = ur.role_id AND r.status = 'active'
      JOIN public.sec_role_permissions rp ON rp.role_id = ur.role_id AND rp.permission_id = v_perm
     WHERE ur.user_id = p_user_id
       AND ur.status = 'active'
       AND (ur.effective_from IS NULL OR ur.effective_from <= now())
       AND (ur.effective_until IS NULL OR ur.effective_until > now())
  );
END;
$function$;
