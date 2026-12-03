-- N3 / N6 rollback never re-opens the routines to ordinary accounts:
GRANT EXECUTE ON FUNCTION public._prudential_canonical_detect_run(uuid, text, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.resubmit_return(uuid, uuid, text) TO service_role;
-- N5 rollback removes only the registry edit guard; the in-routine allow-list stays:
DROP TRIGGER IF EXISTS trg_review_narrative_fields_allowlist ON public.review_narrative_fields;
