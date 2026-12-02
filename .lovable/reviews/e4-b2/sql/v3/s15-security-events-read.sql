-- S15 (DEF-E4-16) - Security Events screen readable by holders of "view security". NOT APPLIED.
-- Today the read rule needs the built-in admin level, so a Security Administrator sees an empty list
-- (888 events exist on 2 Dec 2026). External users stay refused by the existing deny rule.
DROP POLICY IF EXISTS sel_admin_read ON public.security_event_logs;
CREATE POLICY sel_admin_read ON public.security_event_logs FOR SELECT TO authenticated
  USING ((SELECT public.has_role((SELECT auth.uid()), 'super_admin'::app_role))
      OR (SELECT public.has_role((SELECT auth.uid()), 'admin'::app_role))
      OR (SELECT public.has_permission((SELECT auth.uid()), 'security_management', 'view')));
