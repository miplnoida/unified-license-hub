CREATE OR REPLACE FUNCTION public.correspondence_thread_visible(_thread_id uuid, _user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.correspondence_threads t
    WHERE t.id = _thread_id
      AND (
        (public.is_internal_staff(_user_id) AND (lower(COALESCE(t.source_type,'')) NOT IN ('application','applications') OR t.source_id IS NULL OR public.application_link_within_responsibility(_user_id,t.source_id)))
        OR (
          t.is_entity_facing = true
          AND (
            EXISTS (
              SELECT 1 FROM public.applications a
              WHERE a.id = t.source_id
                AND t.source_type = 'application'
                AND a.applicant_id = _user_id
            )
            OR (
              NOT EXISTS (
                SELECT 1 FROM public.pre_license_users u
                WHERE u.id = _user_id
                  AND public.user_licensee_id(_user_id) IS NULL
              )
              AND (
                (t.licensee_id IS NOT NULL AND t.licensee_id = public.user_licensee_id(_user_id))
                OR t.created_by = _user_id
              )
            )
          )
        )
      )
  );
$function$
;
