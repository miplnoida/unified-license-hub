-- An overdue escalation goes to people who hold the right for that area of work and are responsible for the record, so a
-- complaints or enforcement supervisor is no longer told about a licence application. Kinds of record without their own
-- area right keep the responsibility check only.
CREATE FUNCTION public.escalation_notice_recipients(_type text, _id text, _users uuid[]) RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT COALESCE((SELECT array_agg(u) FROM unnest(_users) u WHERE public.document_source_in_scope(u, _type, _id)
   AND (lower(COALESCE(_type,'')) !~ '^(pre_|post_)?(license_)?applications?$|^registration|^return|^complaint|^examination|^enforcement|^prudential|^fp_' OR public.document_staff_right(u, _type, _id))), '{}'::uuid[]) $f$;
REVOKE ALL ON FUNCTION public.escalation_notice_recipients(text,text,uuid[]) FROM PUBLIC, anon, authenticated; GRANT EXECUTE ON FUNCTION public.escalation_notice_recipients(text,text,uuid[]) TO service_role;
