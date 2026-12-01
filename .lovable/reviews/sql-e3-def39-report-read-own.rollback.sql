ALTER POLICY "Internal users read reports" ON public.reports
  USING (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'report_management.view'::text));
