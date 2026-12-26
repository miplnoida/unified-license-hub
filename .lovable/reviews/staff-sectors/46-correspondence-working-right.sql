-- Opening a conversation records the reader as a participant; only colleagues who were added, or who recorded it, keep it open.
-- Read-only staff may read a conversation but never write in it, reclassify it or close it.
CREATE OR REPLACE FUNCTION public.correspondence_staff_in_scope(_user uuid,_thread uuid,_personal boolean DEFAULT true) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
 SELECT _user IS NOT NULL AND EXISTS(SELECT 1 FROM public.correspondence_threads t WHERE t.id=_thread AND (
   public.is_super_admin(_user)
   OR (_personal AND (t.assigned_officer_id=_user OR t.created_by=_user OR EXISTS(SELECT 1 FROM public.correspondence_thread_participants p WHERE p.thread_id=t.id AND p.user_id=_user AND p.is_internal)))
   OR CASE WHEN t.licensee_id IS NOT NULL THEN public.institution_in_scope(_user,t.licensee_id,'case')
           WHEN lower(COALESCE(t.source_type,'')) IN ('application','applications') AND t.source_id IS NOT NULL THEN public.application_link_within_responsibility(_user,t.source_id)
           WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(public.institution_staff_regulators(_user))
           ELSE true END)) $$;
CREATE OR REPLACE FUNCTION public.correspondence_staff_thread_ids(_user uuid) RETURNS uuid[]
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
 WITH e AS (SELECT public.institution_scope_ids(_user) ids, public.institution_staff_regulators(_user) regs)
 SELECT COALESCE(array_agg(t.id),'{}'::uuid[]) FROM public.correspondence_threads t, e WHERE _user IS NOT NULL AND (
   t.assigned_officer_id=_user OR t.created_by=_user OR EXISTS(SELECT 1 FROM public.correspondence_thread_participants p WHERE p.thread_id=t.id AND p.user_id=_user AND p.is_internal)
   OR CASE WHEN t.licensee_id IS NOT NULL THEN t.licensee_id=ANY(e.ids)
           WHEN lower(COALESCE(t.source_type,'')) IN ('application','applications') AND t.source_id IS NOT NULL THEN true -- the application rule on this table decides
           WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(e.regs) ELSE true END) $$;
CREATE OR REPLACE FUNCTION public.correspondence_staff_can_work(_user uuid,_thread uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
 SELECT _user IS NOT NULL AND (public.is_super_admin(_user)
  OR EXISTS(SELECT 1 FROM public.correspondence_threads t WHERE t.id=_thread AND (t.assigned_officer_id=_user OR t.created_by=_user OR EXISTS(SELECT 1 FROM public.correspondence_thread_participants p WHERE p.thread_id=t.id AND p.user_id=_user AND p.is_internal)))
  OR EXISTS(SELECT 1 FROM public.sec_user_permissions(_user) x WHERE x.action_key NOT IN ('view','view_all_entities','view_audit_logs','export','download','assure'))) $$;
REVOKE ALL ON FUNCTION public.correspondence_staff_can_work(uuid,uuid) FROM PUBLIC, anon, authenticated;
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
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_can_work(auth.uid(),OLD.id) THEN
  RAISE EXCEPTION 'Your access to conversations is read only.' USING ERRCODE='42501'; END IF;
 IF NEW.assigned_officer_id IS NOT NULL AND NEW.assigned_officer_id IS DISTINCT FROM OLD.assigned_officer_id
    AND NOT public.correspondence_staff_in_scope(NEW.assigned_officer_id,OLD.id,false) THEN
  RAISE EXCEPTION 'The chosen officer is not authorised for this institution. Choose an officer of its regulator.' USING ERRCODE='42501'; END IF;
 IF NEW.licensee_id IS NOT NULL AND NEW.licensee_id IS DISTINCT FROM OLD.licensee_id AND public.is_internal_staff(auth.uid())
    AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END $$;
CREATE OR REPLACE FUNCTION public.tg_correspondence_message_work_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
 IF auth.uid() IS NOT NULL AND public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_can_work(auth.uid(),NEW.thread_id) THEN
  RAISE EXCEPTION 'Your access to conversations is read only.' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.tg_correspondence_message_work_guard() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER trg_correspondence_message_work_guard BEFORE INSERT ON public.correspondence_messages FOR EACH ROW EXECUTE FUNCTION public.tg_correspondence_message_work_guard();
CREATE TRIGGER trg_correspondence_attachment_work_guard BEFORE INSERT ON public.correspondence_attachments FOR EACH ROW EXECUTE FUNCTION public.tg_correspondence_message_work_guard();

-- Sent letters follow the record they were sent about.
CREATE POLICY correspondence_dispatch_follows_record ON public.correspondence_dispatches AS RESTRICTIVE FOR SELECT TO authenticated
 USING (recipient_user_id=(SELECT auth.uid()) OR sent_by=(SELECT auth.uid()) OR (SELECT public.is_super_admin((SELECT auth.uid()))) OR public.document_source_in_scope((SELECT auth.uid()),source_type,source_id::text));
