CREATE OR REPLACE FUNCTION public.fp_my_regulators()
RETURNS TABLE(id uuid, name text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $$
  SELECT r.id, r.name::text
    FROM public.regulators r
   WHERE auth.uid() IS NOT NULL
     AND public.is_internal_staff(auth.uid())
     AND ( (public.is_super_admin(auth.uid()) AND lower(COALESCE(r.status::text,'active')) = 'active')
        OR r.id = ANY(public.sec_user_regulators(auth.uid())) )
   ORDER BY r.name;
$$;
REVOKE ALL ON FUNCTION public.fp_my_regulators() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_my_regulators() TO authenticated, service_role;