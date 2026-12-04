CREATE OR REPLACE FUNCTION public.profile_names(_ids uuid[])
RETURNS TABLE(id uuid, full_name text, email text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT p.id, p.full_name, p.email
  FROM public.profiles p
  WHERE auth.uid() IS NOT NULL
    AND coalesce(cardinality(_ids), 0) BETWEEN 1 AND 1000
    AND p.id = ANY(_ids)
    AND (
      p.id = auth.uid()
      OR public.has_role(auth.uid(), 'super_admin'::public.app_role)
      OR public.has_role(auth.uid(), 'admin'::public.app_role)
      OR public.has_role(auth.uid(), 'supervisor'::public.app_role)
      OR public.has_role(auth.uid(), 'licensing_officer'::public.app_role)
      OR public.has_role(auth.uid(), 'analyst'::public.app_role)
      OR public.has_role(auth.uid(), 'legal_compliance'::public.app_role)
    )
$$;
COMMENT ON FUNCTION public.profile_names(uuid[]) IS 'S7: single name lookup for record labels (id, name, email only). Visibility mirrors the profiles read rules; tighten here, not in screens.';
REVOKE ALL ON FUNCTION public.profile_names(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.profile_names(uuid[]) TO authenticated, service_role;

DO $$
BEGIN
  IF has_function_privilege('anon', 'public.profile_names(uuid[])', 'EXECUTE') THEN
    RAISE EXCEPTION 'profile_names must not be callable signed-out';
  END IF;
  IF EXISTS (SELECT 1 FROM public.profile_names(ARRAY(SELECT id FROM public.profiles LIMIT 5))) THEN
    RAISE EXCEPTION 'profile_names returned rows without a signed-in caller';
  END IF;
END $$;