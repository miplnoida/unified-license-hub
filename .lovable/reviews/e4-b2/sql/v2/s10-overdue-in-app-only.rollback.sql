UPDATE public.notification_event_configs
   SET channels = ARRAY['in_app','email'], updated_at = now()
 WHERE event_key = 'prudential_action_overdue' AND channels::text = '{in_app}';
