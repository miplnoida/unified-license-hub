-- DEF-M10-01: a prudential officer who may run the monitoring sweep could not read the engine run log,
-- so the Operations screen showed "No runs logged" straight after a recorded run.
-- The log is readable by the same right that authorises the run (can_act_on_prudential); writes stay server-side.
DROP POLICY IF EXISTS prudential_data_feed_logs_read ON public.prudential_data_feed_logs;
CREATE POLICY prudential_data_feed_logs_read ON public.prudential_data_feed_logs
  FOR SELECT TO authenticated
  USING (
    public.is_super_admin(auth.uid())
    OR public.has_permission(auth.uid(), 'prudential_supervision', 'view_all_entities')
    OR public.can_act_on_prudential(auth.uid())
  );