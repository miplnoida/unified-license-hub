ALTER POLICY approval_steps_read ON public.approval_steps USING (can_read_approval_config(auth.uid()));
ALTER POLICY approval_steps_write ON public.approval_steps USING (can_mutate_approval_config(auth.uid())) WITH CHECK (can_mutate_approval_config(auth.uid()));
ALTER POLICY workflow_instances_write ON public.workflow_instances USING (can_act_on_approval(auth.uid()) OR can_mutate_approval_config(auth.uid())) WITH CHECK (can_act_on_approval(auth.uid()) OR can_mutate_approval_config(auth.uid()));
