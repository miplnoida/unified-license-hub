-- v7 item 1b (approved 2026-12-03): close two directly runnable internal routines to ordinary accounts.
-- Callers (returns_submit_filing, cert_v2_seed_calculate, supervisory_assessment_evidence_link,
-- supervisory_assessment_evidence_register, supervisory_assessment_risk_lineage) are owner-rights routines
-- and are unaffected.
-- Rollback (never re-opens to ordinary accounts):
--   GRANT EXECUTE ON FUNCTION public.supervisory_evidence_source_resolve(uuid, text, uuid, uuid) TO service_role;
--   GRANT EXECUTE ON FUNCTION public.returns_calculate_metrics(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.supervisory_evidence_source_resolve(uuid, text, uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.supervisory_evidence_source_resolve(uuid, text, uuid, uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.returns_calculate_metrics(uuid) FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.returns_calculate_metrics(uuid) TO service_role;