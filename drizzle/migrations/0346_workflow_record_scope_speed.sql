-- Registration, complaint and return workflow records never carry an application; skip the application lookup for them.
ALTER POLICY staff_responsibility_scope ON public.workflow_instances
 USING (entity_type IN ('registration','complaint','return','return_filing') OR EXISTS(SELECT 1 FROM public.applications a WHERE a.id=entity_id) OR public.application_link_within_responsibility((SELECT auth.uid()),entity_id))
 WITH CHECK (EXISTS(SELECT 1 FROM public.applications a WHERE a.id=entity_id) OR public.application_link_within_responsibility((SELECT auth.uid()),entity_id));