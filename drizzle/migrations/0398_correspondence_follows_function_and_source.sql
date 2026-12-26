CREATE OR REPLACE FUNCTION public.correspondence_staff_in_scope(_user uuid,_thread uuid,_personal boolean DEFAULT true)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT _user IS NOT NULL AND EXISTS(SELECT 1 FROM public.correspondence_threads t WHERE t.id=_thread AND (
 public.is_super_admin(_user)
 OR (_personal AND (t.assigned_officer_id=_user OR t.created_by=_user OR EXISTS(SELECT 1 FROM public.correspondence_thread_participants p WHERE p.thread_id=t.id AND p.user_id=_user AND p.is_internal)))
 OR CASE
 WHEN lower(COALESCE(t.source_type,'')) LIKE 'aml%' THEN CASE WHEN t.licensee_id IS NOT NULL THEN public.institution_in_scope(_user,t.licensee_id,'case') WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(public.institution_staff_regulators(_user)) ELSE COALESCE(public.is_internal_staff(t.created_by) AND public.institution_staff_regulators(t.created_by) && public.institution_staff_regulators(_user),false) END
 WHEN lower(COALESCE(t.source_type,'')) IN ('application','applications') AND t.source_id IS NOT NULL THEN EXISTS(SELECT 1 FROM public.applications ap WHERE ap.id=t.source_id) AND public.application_within_responsibility(_user,t.source_id)
 WHEN t.source_id IS NOT NULL AND NULLIF(t.source_type,'') IS NOT NULL THEN public.staff_record_in_scope(_user,t.source_type,t.source_id::text)
 WHEN t.licensee_id IS NOT NULL THEN public.module_entity_in_scope(_user,t.licensee_id,ARRAY['correspondence_management'])
 WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(public.sec_user_regulators(_user,ARRAY['correspondence_management']))
 ELSE COALESCE(public.is_internal_staff(t.created_by) AND public.sec_user_regulators(t.created_by,ARRAY['correspondence_management']) && public.sec_user_regulators(_user,ARRAY['correspondence_management']),false) END));
$$;