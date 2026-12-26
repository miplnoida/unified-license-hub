-- The same permission checks, answered once per request instead of once for every row.
ALTER POLICY approval_steps_read ON public.approval_steps USING ((SELECT public.can_read_approval_config((SELECT auth.uid()))));
ALTER POLICY approval_steps_write ON public.approval_steps USING ((SELECT public.can_mutate_approval_config((SELECT auth.uid())))) WITH CHECK ((SELECT public.can_mutate_approval_config((SELECT auth.uid()))));
ALTER POLICY workflow_instances_write ON public.workflow_instances USING ((SELECT public.can_act_on_approval((SELECT auth.uid()))) OR (SELECT public.can_mutate_approval_config((SELECT auth.uid())))) WITH CHECK ((SELECT public.can_act_on_approval((SELECT auth.uid()))) OR (SELECT public.can_mutate_approval_config((SELECT auth.uid()))));
