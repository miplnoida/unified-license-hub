-- A notice about a Fit & Proper record or a letter goes only to staff who may open that record: within reach and holding the
-- right for that area. Its owner and participants are always told about a letter given to them.
CREATE OR REPLACE FUNCTION public.record_notice_recipients(_type text, _id text, _users uuid[]) RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT COALESCE((SELECT array_agg(u) FROM unnest(_users) u WHERE public.staff_record_in_scope(u, _type, _id)
   AND (NOT public.is_internal_staff(u) OR public.is_super_admin(u) OR CASE
     WHEN lower(COALESCE(_type,'')) LIKE 'fp\_%' OR lower(COALESCE(_type,'')) LIKE 'fit\_and\_proper%' THEN public.has_permission(u,'fit_and_proper','view')
     WHEN lower(COALESCE(_type,'')) LIKE 'correspondence%' THEN public.has_permission(u,'correspondence_management','view')
       OR EXISTS (SELECT 1 FROM public.correspondence_threads t WHERE t.id = public.safe_uuid(_id) AND (t.assigned_officer_id = u OR t.created_by = u
            OR EXISTS (SELECT 1 FROM public.correspondence_thread_participants p WHERE p.thread_id = t.id AND p.user_id = u AND p.is_internal)))
     ELSE true END)), '{}'::uuid[]) $f$;
