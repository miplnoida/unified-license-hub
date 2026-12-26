-- Letters have no separate view right in this system: every member of staff of the institution's regulator may read them. Their
-- notices therefore follow the record rule alone; Fit & Proper notices also need the Fit & Proper view right.
CREATE OR REPLACE FUNCTION public.record_notice_recipients(_type text, _id text, _users uuid[]) RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT COALESCE((SELECT array_agg(u) FROM unnest(_users) u WHERE public.staff_record_in_scope(u, _type, _id)
   AND (NOT (lower(COALESCE(_type,'')) LIKE 'fp\_%' OR lower(COALESCE(_type,'')) LIKE 'fit\_and\_proper%')
        OR NOT public.is_internal_staff(u) OR public.has_permission(u,'fit_and_proper','view'))), '{}'::uuid[]) $f$;
