CREATE OR REPLACE FUNCTION public.application_notice_recipients(_application_id uuid, _users uuid[])
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT CASE WHEN NOT EXISTS(SELECT 1 FROM public.applications a WHERE a.id=_application_id) THEN COALESCE(_users,'{}'::uuid[])
  ELSE COALESCE((SELECT array_agg(u) FROM unnest(_users) u WHERE public.application_within_any_responsibility(u,_application_id)),'{}'::uuid[]) END $function$;