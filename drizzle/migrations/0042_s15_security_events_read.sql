DROP POLICY IF EXISTS sel_admin_read ON public.security_event_logs;
CREATE POLICY sel_admin_read ON public.security_event_logs FOR SELECT TO authenticated
  USING ((SELECT public.has_role((SELECT auth.uid()), 'super_admin'::app_role))
      OR (SELECT public.has_role((SELECT auth.uid()), 'admin'::app_role))
      OR (SELECT public.has_permission((SELECT auth.uid()), 'security_management', 'view')));