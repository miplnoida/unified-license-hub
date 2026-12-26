CREATE OR REPLACE FUNCTION public.can_read_application(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.application_within_responsibility(_user,_application_id) AND CASE
    WHEN _user IS NULL OR _application_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'application_management','view_all_entities') THEN true
    ELSE EXISTS (
      SELECT 1 FROM public.applications a
       WHERE a.id = _application_id
         AND (
           a.applicant_id = _user
           OR (public.has_permission(_user, 'application_management','view')
               AND NOT public.has_external_role(_user))
           OR (public.user_licensee_id(_user) IS NOT NULL
               AND a.id IN (SELECT public.application_ids_for_licensee(public.user_licensee_id(_user))))
           OR a.applicant_id IN (
             SELECT p.id FROM public.profiles p
              WHERE p.licensee_id IN (SELECT public.ppoc_mapped_licensee_ids(_user))
           )
           OR public.external_can_access_application(_user, a.id, 'can_view'::text)
         )
    )
  END
$function$;
