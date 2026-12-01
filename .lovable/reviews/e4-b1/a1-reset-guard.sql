-- E4-B1 A1: switch off destructive certification reset. One row, no record deleted.
-- Before-state (2026-12-01 12:55 UTC): id=true, environment=non_production, reset_enabled=true,
--   note='Wave D Step 0 certification reset allow-list', updated_at=2026-08-20T11:51:05Z
-- Counts before: applications 58, licenses 121, complaints 26, examinations 31
UPDATE public.cert_nonproduction_guard SET reset_enabled = false, updated_at = now()
 WHERE id = true AND reset_enabled = true;
