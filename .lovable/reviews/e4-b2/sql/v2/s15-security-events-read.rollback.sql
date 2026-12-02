DROP POLICY IF EXISTS sel_admin_read ON public.security_event_logs;
CREATE POLICY sel_admin_read ON public.security_event_logs FOR SELECT
  USING (has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role));
