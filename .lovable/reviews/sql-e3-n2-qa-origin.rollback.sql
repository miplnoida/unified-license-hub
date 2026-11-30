DROP TRIGGER IF EXISTS trg_profiles_qa_identity_register ON public.profiles;
DROP FUNCTION IF EXISTS public.trg_qa_identity_register();
DROP FUNCTION IF EXISTS public.qa_identity_email_match(text);
-- restore previous notification_enqueue_event definition (captured at apply time)
DROP TABLE IF EXISTS public.qa_identity_registry;
-- edge: git restore qa-suppression.ts and redeploy dispatch-notification-event, send-notification
