DROP TRIGGER IF EXISTS trg_thematic_findings_closed_guard ON public.thematic_review_findings;
DROP TRIGGER IF EXISTS trg_thematic_actions_closed_guard ON public.thematic_review_actions;
DROP TRIGGER IF EXISTS trg_thematic_evidence_closed_guard ON public.thematic_review_evidence;
DROP FUNCTION IF EXISTS public.thematic_review_closed_guard();
