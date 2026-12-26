-- A conversation about an institution is open to the staff of that institution's regulators, and to anyone it was given to or
-- who takes part in it. Conversations not yet linked to an institution or regulator stay in the shared intake queue.
CREATE OR REPLACE FUNCTION public.correspondence_staff_in_scope(_user uuid,_thread uuid,_personal boolean DEFAULT true) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
 SELECT _user IS NOT NULL AND EXISTS(SELECT 1 FROM public.correspondence_threads t WHERE t.id=_thread AND (
   public.is_super_admin(_user)
   OR (_personal AND (t.assigned_officer_id=_user OR t.created_by=_user OR EXISTS(SELECT 1 FROM public.correspondence_thread_participants p WHERE p.thread_id=t.id AND p.user_id=_user)))
   OR CASE WHEN t.licensee_id IS NOT NULL THEN public.institution_in_scope(_user,t.licensee_id,'case')
           WHEN lower(COALESCE(t.source_type,'')) IN ('application','applications') AND t.source_id IS NOT NULL THEN public.application_link_within_responsibility(_user,t.source_id)
           WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(public.institution_staff_regulators(_user))
           ELSE true END)) $$;
REVOKE ALL ON FUNCTION public.correspondence_staff_in_scope(uuid,uuid,boolean) FROM PUBLIC, anon, authenticated;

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
        (public.is_internal_staff(_user_id) AND public.correspondence_staff_in_scope(_user_id,t.id,true) AND (lower(COALESCE(t.source_type,'')) NOT IN ('application','applications') OR t.source_id IS NULL OR public.application_link_within_responsibility(_user_id,t.source_id)))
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

-- Lists read the table directly, so the same rule is applied set by set.
CREATE OR REPLACE FUNCTION public.correspondence_staff_thread_ids(_user uuid) RETURNS uuid[]
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
 WITH e AS (SELECT public.institution_scope_ids(_user) ids, public.institution_staff_regulators(_user) regs)
 SELECT COALESCE(array_agg(t.id),'{}'::uuid[]) FROM public.correspondence_threads t, e WHERE _user IS NOT NULL AND (
   t.assigned_officer_id=_user OR t.created_by=_user OR EXISTS(SELECT 1 FROM public.correspondence_thread_participants p WHERE p.thread_id=t.id AND p.user_id=_user)
   OR CASE WHEN t.licensee_id IS NOT NULL THEN t.licensee_id=ANY(e.ids)
           WHEN lower(COALESCE(t.source_type,'')) IN ('application','applications') AND t.source_id IS NOT NULL THEN true -- the application rule on this table decides
           WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(e.regs) ELSE true END) $$;
REVOKE ALL ON FUNCTION public.correspondence_staff_thread_ids(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.correspondence_staff_thread_ids(uuid) TO authenticated;
CREATE POLICY correspondence_follows_institution ON public.correspondence_threads AS RESTRICTIVE FOR ALL TO authenticated
 USING ((SELECT NOT public.is_internal_staff((SELECT auth.uid())) OR public.is_super_admin((SELECT auth.uid()))) OR id = ANY((SELECT public.correspondence_staff_thread_ids((SELECT auth.uid())))::uuid[]))
 WITH CHECK (true);
CREATE POLICY correspondence_file_delete_scope ON storage.objects AS RESTRICTIVE FOR DELETE TO authenticated
 USING (bucket_id<>'correspondence' OR public.safe_uuid((storage.foldername(name))[1]) IS NULL OR public.correspondence_thread_visible(public.safe_uuid((storage.foldername(name))[1]),(SELECT auth.uid())));

-- Commands run with owner rights, so the same rule is checked where they write; an owner must be able to open the conversation.
CREATE OR REPLACE FUNCTION public.tg_correspondence_scope_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
  IF NEW.licensee_id IS NOT NULL AND public.is_internal_staff(auth.uid()) AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
   RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
  RETURN NEW;
 END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_in_scope(auth.uid(),OLD.id,true) THEN
  RAISE EXCEPTION 'This conversation belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 IF NEW.assigned_officer_id IS NOT NULL AND NEW.assigned_officer_id IS DISTINCT FROM OLD.assigned_officer_id
    AND NOT public.correspondence_staff_in_scope(NEW.assigned_officer_id,OLD.id,false) THEN
  RAISE EXCEPTION 'The chosen officer is not authorised for this institution. Choose an officer of its regulator.' USING ERRCODE='42501'; END IF;
 IF NEW.licensee_id IS NOT NULL AND NEW.licensee_id IS DISTINCT FROM OLD.licensee_id AND public.is_internal_staff(auth.uid())
    AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.tg_correspondence_scope_guard() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER trg_correspondence_scope_guard BEFORE INSERT OR UPDATE ON public.correspondence_threads FOR EACH ROW EXECUTE FUNCTION public.tg_correspondence_scope_guard();
