-- EV-E4-39 isolated draft: the QA code-reader switch row is created by database change 0022 in the app but is absent from a fresh draft.
INSERT INTO public.qa_otp_capture_settings (id, enabled) VALUES (true, true);
