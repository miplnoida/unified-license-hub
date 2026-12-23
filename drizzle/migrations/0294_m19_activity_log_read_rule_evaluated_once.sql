DROP POLICY IF EXISTS "Internal staff can read audit logs" ON public.audit_logs;
CREATE POLICY "Internal staff can read audit logs" ON public.audit_logs
  FOR SELECT TO authenticated
  USING ((SELECT public.is_internal_staff((SELECT auth.uid()))));