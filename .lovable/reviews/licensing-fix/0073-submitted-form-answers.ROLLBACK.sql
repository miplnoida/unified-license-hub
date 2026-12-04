-- Undo of 0073. NOT APPLIED.
-- 1. Remove the read-only lookup (the screen then shows the working copy only, as before).
REVOKE ALL ON FUNCTION public.application_submitted_form_answers(uuid) FROM authenticated;
-- 2. Restore application_classification_update exactly as created by 0071
--    (drizzle/migrations/0071_licensing_lifecycle.sql). Do NOT restore any earlier version:
--    versions before 0071 allow classification changes on submitted applications.
