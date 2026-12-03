CREATE OR REPLACE FUNCTION public.is_super_admin(_user_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  RETURN _user_id IS NOT NULL AND public.has_role(_user_id, 'super_admin'::app_role);
END;
$function$
;
