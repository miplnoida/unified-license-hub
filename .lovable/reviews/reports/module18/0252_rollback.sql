-- Rollback for 0252_m18_report_read_rules_and_schedule_controls.
-- Restores the previous read rules (which used the non-existent action key) and direct schedule writes.
DROP POLICY IF EXISTS "Read report definitions" ON public.report_definitions;
CREATE POLICY "Read report definitions" ON public.report_definitions FOR SELECT
  USING (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management', 'report_management.view'));
DO $$ DECLARE t text; BEGIN
  FOREACH t IN ARRAY ARRAY['report_sources','report_source_columns','report_source_filters','report_dashboard_layouts','report_dashboard_widgets'] LOOP
    EXECUTE format('DROP POLICY IF EXISTS rpt_cfg_read ON public.%I', t);
    EXECUTE format($p$CREATE POLICY rpt_cfg_read ON public.%I FOR SELECT USING (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management', 'report_management.view'))$p$, t);
  END LOOP; END $$;
DROP POLICY IF EXISTS "Read own schedules" ON public.report_schedules;
CREATE POLICY "Read schedules" ON public.report_schedules FOR SELECT USING ((created_by = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role));
CREATE POLICY "Create schedules" ON public.report_schedules FOR INSERT WITH CHECK ((auth.uid() = created_by) AND (has_role(auth.uid(), 'super_admin'::app_role) OR has_role(auth.uid(), 'admin'::app_role) OR has_role(auth.uid(), 'supervisor'::app_role)));
CREATE POLICY "Update schedules" ON public.report_schedules FOR UPDATE USING ((created_by = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role));
CREATE POLICY "Delete schedules" ON public.report_schedules FOR DELETE USING ((created_by = auth.uid()) OR has_role(auth.uid(), 'super_admin'::app_role));
GRANT INSERT, UPDATE, DELETE ON public.report_schedules TO authenticated;
-- The previous report_schedule_save body is in drizzle history (migration that last defined it); the helper
-- functions report_schedule_recipient_ok / _owner_can_run / _next_run can stay (unused) or be dropped.
