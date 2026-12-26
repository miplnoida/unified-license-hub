-- The general workflow permission let staff read and change the workflow record of any regulator's application directly.
-- The application's own rule now applies to its workflow record as well; other workflow records are unaffected.
CREATE OR REPLACE FUNCTION public.can_view_workflow_records(_user uuid) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT public.is_super_admin(_user) OR public.has_permission(_user,'workflow_management','view') OR public.has_permission(_user,'workflow_management','view_all')
  OR public.can_view_any_workflow_entity(_user) OR public.is_workflow_step_participant(_user) $f$;
REVOKE ALL ON FUNCTION public.can_view_workflow_records(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.can_view_workflow_records(uuid) TO authenticated,service_role;
DROP POLICY IF EXISTS workflow_instances_read ON public.workflow_instances;
CREATE POLICY workflow_instances_read ON public.workflow_instances FOR SELECT TO authenticated USING ((SELECT public.can_view_workflow_records((SELECT auth.uid()))) OR public.can_read_workflow_instance((SELECT auth.uid()),entity_id));
CREATE POLICY staff_responsibility_scope ON public.workflow_instances AS RESTRICTIVE FOR ALL TO authenticated
 USING (EXISTS(SELECT 1 FROM public.applications a WHERE a.id=entity_id) OR public.application_link_within_responsibility((SELECT auth.uid()),entity_id))
 WITH CHECK (EXISTS(SELECT 1 FROM public.applications a WHERE a.id=entity_id) OR public.application_link_within_responsibility((SELECT auth.uid()),entity_id));
CREATE POLICY staff_responsibility_read ON public.sla_stage_instances AS RESTRICTIVE FOR SELECT TO authenticated USING (public.application_link_within_responsibility((SELECT auth.uid()),public.safe_uuid(entity_id::text)));
