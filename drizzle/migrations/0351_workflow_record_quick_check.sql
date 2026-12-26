-- The workflow record rule compared an application with its own institution instead of the workflow record, so its
-- quick check never matched and every row fell back to the slow one. Same access, answered once per request.
ALTER POLICY staff_responsibility_scope ON public.workflow_instances USING (
  entity_type = ANY (ARRAY['registration'::text,'complaint'::text,'return'::text,'return_filing'::text])
  OR EXISTS (SELECT 1 FROM public.applications a WHERE a.id = workflow_instances.entity_id)
  OR public.application_link_within_responsibility((SELECT auth.uid()), workflow_instances.entity_id))
 WITH CHECK (EXISTS (SELECT 1 FROM public.applications a WHERE a.id = workflow_instances.entity_id)
  OR public.application_link_within_responsibility((SELECT auth.uid()), workflow_instances.entity_id));
