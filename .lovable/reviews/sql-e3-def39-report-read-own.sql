-- DEF-E3-39 (owner chose "own reports only"): staff with report view see only their own saved reports; Super Admin sees all.
ALTER POLICY "Internal users read reports" ON public.reports
  USING (is_super_admin(auth.uid()) OR (created_by = auth.uid() AND has_permission(auth.uid(), 'report_management'::text, 'view'::text)));
