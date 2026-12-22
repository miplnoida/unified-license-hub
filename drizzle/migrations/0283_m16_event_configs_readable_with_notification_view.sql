-- M16: the Events & Routing screen is gated by notification_management.view and saved through
-- notification_event_config_save (manage_events), but the list itself was readable only by the
-- admin role, so a Notification Administrator saw an empty screen. Read follows the screen gate,
-- as notification_event_channel_templates already does. Writes are unchanged.
CREATE POLICY "Notification staff read event configs"
  ON public.notification_event_configs
  FOR SELECT TO authenticated
  USING ((SELECT public.has_permission(auth.uid(), 'notification_management'::text, 'view'::text)));