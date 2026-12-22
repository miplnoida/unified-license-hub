-- Rollback for 0195: removes the server checks and server audit on AI assessment decisions.
-- (The browser no longer writes its own audit entry, so restore that block in
--  src/components/applications/ApplicationAiAssessmentPanel.tsx from commit history if this is rolled back.)
DROP TRIGGER IF EXISTS trg_application_ai_assessment_decision_guard ON public.application_ai_assessments;
DROP TRIGGER IF EXISTS trg_application_ai_assessment_decision_audit ON public.application_ai_assessments;
COMMENT ON FUNCTION public.trg_application_ai_assessment_decision_guard() IS 'DEPRECATED: no longer attached (rollback of 0195)';
COMMENT ON FUNCTION public.trg_application_ai_assessment_decision_audit() IS 'DEPRECATED: no longer attached (rollback of 0195)';
