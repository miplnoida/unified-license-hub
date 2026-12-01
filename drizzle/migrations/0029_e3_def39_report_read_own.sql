ALTER POLICY "Internal users read reports" ON public.reports
  USING (is_super_admin(auth.uid()) OR (created_by = auth.uid() AND has_permission(auth.uid(), 'report_management'::text, 'view'::text)));