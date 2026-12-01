-- Rollback DEF-E3-12: removes only the QA-B1 Regulator declaration.
DELETE FROM public.licensing_gate_configs
WHERE gate_key='fit_and_proper' AND regulator_id='7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece';
