-- E4 Batch 1 — APPROVED by owner 2026-12-01 14:06 UTC for QA-B2 only. NOT YET APPLIED (QA-B2 Regulator does not exist yet).
-- Same approach as DEF-E3-12 (sql-e3-def12-qa-fp-gate.sql): one regulator-scoped declaration row.
-- Adds exactly one row; changes no existing row, regulator, sector, F&P requirement or global default.
-- Inserts nothing unless exactly the regulator with code QAB2 and name 'QA-B2 Regulator' exists.
INSERT INTO public.licensing_gate_configs (gate_key, applicability, regulator_id, notes, is_active, created_by)
SELECT 'fit_and_proper', 'NOT_APPLICABLE', r.id,
       'QA-E4 certification only (DEF-E3-12): no controlled functions bound to QA applications. Remove after certification.',
       true, 'f26c4940-d64a-4734-bc79-04cc37567b2d'
FROM public.regulators r
WHERE r.code = 'QAB2' AND r.name = 'QA-B2 Regulator'
  AND NOT EXISTS (SELECT 1 FROM public.licensing_gate_configs g
    WHERE g.gate_key = 'fit_and_proper' AND g.regulator_id = r.id AND g.is_active);
