-- Rollback: removes only the QA-B2 Regulator declaration. The FSRA baseline row and the QA-B1 row are not matched.
DELETE FROM public.licensing_gate_configs
WHERE gate_key = 'fit_and_proper'
  AND regulator_id = (SELECT id FROM public.regulators WHERE code = 'QAB2' AND name = 'QA-B2 Regulator');
