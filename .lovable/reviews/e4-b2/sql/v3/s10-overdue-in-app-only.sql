-- S10 (DEF-E4-04) - internal overdue prudential action notices become in-app only. NOT APPLIED.
-- 782 of the 800 undelivered 'processing' email rows are this one event (5 Nov - 1 Dec 2026, about 26 a day).
-- One settings row; historical rows are not touched and never retried.
UPDATE public.notification_event_configs
   SET channels = ARRAY['in_app'], updated_at = now()
 WHERE event_key = 'prudential_action_overdue' AND channels::text = '{in_app,email}';
