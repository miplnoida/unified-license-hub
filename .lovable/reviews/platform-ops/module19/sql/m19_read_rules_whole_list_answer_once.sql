-- Module 19 (DEF-E3-264): for people whose role lets them read every application, licence or
-- institution, the read rule is answered once per request instead of once per record.
-- Each helper is true only in cases where the existing per-record rule already answers yes
-- for every record, so nobody gains or loses access.
CREATE OR REPLACE FUNCTION public.application_read_all(_user uuid)
 RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  IF public.has_permission(_user, 'application_management', 'view_all_entities') THEN RETURN true; END IF;
  RETURN public.has_permission(_user, 'application_management', 'view') AND NOT public.has_external_role(_user);
END;
$function$;

CREATE OR REPLACE FUNCTION public.licensee_read_all(_user uuid)
 RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  IF public.has_permission(_user, 'licensee_management', 'view_all_entities')
     OR public.has_permission(_user, 'license_management', 'view_all_entities') THEN
    RETURN true;
  END IF;
  IF public.has_external_role(_user) THEN RETURN false; END IF;
  RETURN (public.has_permission(_user, 'licensee_management', 'view')
          AND public.user_scope_for(_user, 'licensee_management', 'view') ->> 'scope' = 'all')
      OR (public.has_permission(_user, 'license_management', 'view')
          AND public.user_scope_for(_user, 'license_management', 'view') ->> 'scope' = 'all');
END;
$function$;

CREATE OR REPLACE FUNCTION public.license_read_all(_user uuid)
 RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  RETURN public.has_permission(_user, 'license_management', 'view')
     AND public.user_scope_for(_user, 'license_management', 'view') ->> 'scope' = 'all';
END;
$function$;

REVOKE ALL ON FUNCTION public.application_read_all(uuid), public.licensee_read_all(uuid), public.license_read_all(uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.application_read_all(uuid), public.licensee_read_all(uuid), public.license_read_all(uuid) TO authenticated, service_role;

DROP POLICY IF EXISTS applications_read ON public.applications;
CREATE POLICY applications_read ON public.applications FOR SELECT TO authenticated
  USING ((SELECT public.application_read_all((SELECT auth.uid()))) OR public.can_read_application((SELECT auth.uid()), id));

DROP POLICY IF EXISTS licensees_read ON public.licensees;
CREATE POLICY licensees_read ON public.licensees FOR SELECT TO authenticated
  USING ((SELECT public.licensee_read_all((SELECT auth.uid()))) OR public.can_read_licensee((SELECT auth.uid()), id));

DROP POLICY IF EXISTS licenses_read ON public.licenses;
CREATE POLICY licenses_read ON public.licenses FOR SELECT TO authenticated
  USING ((SELECT public.license_read_all((SELECT auth.uid()))) OR public.can_read_license((SELECT auth.uid()), id));
