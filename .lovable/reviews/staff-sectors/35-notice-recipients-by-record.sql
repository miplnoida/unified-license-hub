-- Escalation and other automatic notices reach staff only when the record is within their responsibility. A notice about
-- an application that no longer exists reaches nobody (it used to reach every supervisor). Institution users, applicants
-- and Super Administrators keep their notices; AML/CFT notices are unchanged.
CREATE FUNCTION public.record_notice_recipients(_type text, _id text, _users uuid[]) RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT COALESCE((SELECT array_agg(u) FROM unnest(_users) u WHERE public.document_source_in_scope(u, _type, _id)), '{}'::uuid[]) $f$;
REVOKE ALL ON FUNCTION public.record_notice_recipients(text,text,uuid[]) FROM PUBLIC, anon, authenticated; GRANT EXECUTE ON FUNCTION public.record_notice_recipients(text,text,uuid[]) TO service_role;


CREATE OR REPLACE FUNCTION public.application_notice_recipients(_application_id uuid, _users uuid[])
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT CASE WHEN NOT EXISTS(SELECT 1 FROM public.applications a WHERE a.id=_application_id) THEN '{}'::uuid[]
  ELSE COALESCE((SELECT array_agg(u) FROM unnest(_users) u WHERE public.application_within_any_responsibility(u,_application_id)),'{}'::uuid[]) END $function$;