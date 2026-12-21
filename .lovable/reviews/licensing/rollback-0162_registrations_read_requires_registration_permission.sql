-- Rollback for 0162: restore reading of registration records by base staff type.
ALTER POLICY "Internal staff read all registrations" ON public.registrations
  USING (has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role)
      OR has_role(auth.uid(), 'supervisor'::app_role) OR has_role(auth.uid(), 'licensing_officer'::app_role)
      OR has_role(auth.uid(), 'analyst'::app_role));
