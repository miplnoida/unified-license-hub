CREATE OR REPLACE FUNCTION public.is_internal_staff(_user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_roles ur
    WHERE ur.user_id = _user_id
      AND ur.role IN ('super_admin'::public.app_role, 'admin'::public.app_role, 'supervisor'::public.app_role, 'licensing_officer'::public.app_role, 'analyst'::public.app_role, 'legal_compliance'::public.app_role, 'developer'::public.app_role)
  )
  OR EXISTS (
    SELECT 1
    FROM public.user_dynamic_roles udr
    JOIN public.roles r ON r.id = udr.role_id
    WHERE udr.user_id = _user_id
      AND (
        r.role_type = 'internal'
        OR r.system_role IN ('super_admin', 'admin', 'supervisor', 'licensing_officer', 'analyst', 'legal_compliance', 'developer')
      )
  )
  OR EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = _user_id
      AND (
        p.role IN ('super_admin', 'admin', 'supervisor', 'licensing_officer', 'analyst', 'legal_compliance', 'developer')
        OR p.user_type = 'employee'
      )
  );
$function$
;
