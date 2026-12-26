DROP POLICY IF EXISTS workflow_instances_read ON public.workflow_instances;
CREATE POLICY workflow_instances_read ON public.workflow_instances FOR SELECT TO authenticated USING (can_read_workflow_instance(auth.uid(), entity_id));
DROP POLICY IF EXISTS staff_responsibility_scope ON public.workflow_instances;
DROP POLICY IF EXISTS staff_responsibility_read ON public.sla_stage_instances;
