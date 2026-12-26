CREATE OR REPLACE FUNCTION public.license_case_in_scope(_user uuid, _license uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT _user IS NOT NULL AND _license IS NOT NULL AND (public.license_scope_open(_user,'case')
  OR public.license_regulator_of(_license)=ANY(public.institution_staff_regulators(_user))
  OR EXISTS(SELECT 1 FROM public.licenses l WHERE l.id=_license AND l.holder_id=_user)
  OR (public.has_external_role(_user) AND _license=ANY(public.license_scope_ids(_user)))
  OR EXISTS(SELECT 1 FROM public.entity_supervision_assignments a WHERE a.entity_id=public.entity_for_license(_license) AND COALESCE(a.status,'active')='active' AND (a.effective_to IS NULL OR a.effective_to>now())
     AND _user IN (a.lead_supervisor_user_id,a.alternate_supervisor_user_id,a.supervisor_id))) $function$
;
CREATE OR REPLACE FUNCTION public.license_scope_ids(_user uuid)
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 WITH regs AS (SELECT public.institution_staff_regulators(_user) r), mine AS (
   SELECT a.entity_id FROM public.entity_supervision_assignments a WHERE COALESCE(a.status,'active')='active' AND (a.effective_to IS NULL OR a.effective_to>now())
     AND _user IN (a.lead_supervisor_user_id,a.alternate_supervisor_user_id,a.supervisor_id))
   , own AS (SELECT public.external_user_entity_ids(_user) entity_id UNION SELECT m.entity_id FROM public.entity_user_memberships m WHERE m.user_id=_user AND public.entity_membership_current(m.status,m.effective_from,m.effective_to))
 SELECT COALESCE(array_agg(DISTINCT id),'{}'::uuid[]) FROM (
  SELECT l.id FROM public.licenses l LEFT JOIN public.applications ap ON ap.id=l.application_id LEFT JOIN public.sectors s ON s.id=l.sector_id, regs
   WHERE COALESCE(l.regulator_id,ap.regulator_id,CASE WHEN l.application_id IS NOT NULL THEN (public.application_responsibility_scope(l.application_id)).regulator_id END,s.regulator_id)=ANY(regs.r)
  UNION SELECT l.id FROM public.licenses l WHERE l.holder_id=_user
  UNION SELECT l.id FROM public.licenses l JOIN public.applications a ON a.id=l.application_id WHERE a.applicant_id=_user
  UNION SELECT public.ppoc_accessible_license_ids(_user)
  UNION SELECT x.id FROM own JOIN LATERAL (
     SELECT el.license_id id FROM public.entity_licenses el WHERE el.entity_id=own.entity_id UNION SELECT e.license_id FROM public.licensees e WHERE e.id=own.entity_id
     UNION SELECT l.id FROM public.licenses l JOIN public.applications a ON a.id=l.application_id WHERE a.entity_id=own.entity_id UNION SELECT l.id FROM public.licenses l WHERE l.holder_id=own.entity_id) x ON true
  UNION SELECT el.license_id FROM public.entity_licenses el WHERE el.entity_id IN (SELECT entity_id FROM mine)
  UNION SELECT e.license_id FROM public.licensees e WHERE e.id IN (SELECT entity_id FROM mine)
 ) z WHERE id IS NOT NULL $function$
;
