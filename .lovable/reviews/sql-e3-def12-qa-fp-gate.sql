-- DEF-E3-12 APPROVED by owner 2026-12-01 05:37 UTC; applied as written.
-- QA-only declaration: fit & proper is not a licensing prerequisite for the QA-B1 Regulator (7ddec9a7…).
-- Mirrors the single existing baseline row (regulator 8dd8ac87…). No other regulator is affected.
INSERT INTO public.licensing_gate_configs (gate_key, applicability, regulator_id, notes, is_active, created_by)
SELECT 'fit_and_proper', 'NOT_APPLICABLE', '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece',
       'QA-E3 certification only (DEF-E3-12): no controlled functions bound to QA applications. Remove after certification.',
       true, 'f26c4940-d64a-4734-bc79-04cc37567b2d'
WHERE NOT EXISTS (SELECT 1 FROM public.licensing_gate_configs
  WHERE gate_key='fit_and_proper' AND regulator_id='7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece' AND is_active);
