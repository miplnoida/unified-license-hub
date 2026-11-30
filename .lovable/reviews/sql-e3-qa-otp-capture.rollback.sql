-- Disable only (keeps audit): UPDATE public.qa_otp_capture_settings SET enabled=false, updated_at=now();
-- Full rollback: redeploy send-registration-otp from commit before this change, then:
DROP FUNCTION IF EXISTS public.qa_registration_otp_read(text);
DROP TABLE IF EXISTS public.qa_registration_otp_capture;
DROP TABLE IF EXISTS public.qa_otp_capture_settings;
-- Function rollback: git show 05a803713:supabase/functions/send-registration-otp/index.ts > supabase/functions/send-registration-otp/index.ts and redeploy.
