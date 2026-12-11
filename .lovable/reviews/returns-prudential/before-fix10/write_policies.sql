CREATE POLICY gcs_write ON public.group_consolidated_snapshots FOR ALL TO authenticated USING (can_manage_financial_group(auth.uid())) WITH CHECK (can_manage_financial_group(auth.uid()));
CREATE POLICY grs_write ON public.group_risk_scores FOR ALL TO authenticated USING (can_manage_financial_group(auth.uid())) WITH CHECK (can_manage_financial_group(auth.uid()));
