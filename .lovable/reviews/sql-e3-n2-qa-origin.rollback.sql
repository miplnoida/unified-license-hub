DROP TRIGGER IF EXISTS trg_notification_queue_qa_origin ON public.notification_event_queue;
DROP FUNCTION IF EXISTS public.trg_notification_queue_qa_origin();
ALTER TABLE public.notification_event_queue DROP COLUMN IF EXISTS qa_origin;
DROP TRIGGER IF EXISTS trg_profiles_qa_identity_register ON public.profiles;
DROP FUNCTION IF EXISTS public.trg_qa_identity_register();
DROP FUNCTION IF EXISTS public.qa_identity_email_match(text);
DROP TABLE IF EXISTS public.qa_identity_registry;
-- Edge: git restore supabase/functions/_shared/qa-suppression.ts supabase/functions/dispatch-notification-event/index.ts; redeploy dispatch-notification-event.
