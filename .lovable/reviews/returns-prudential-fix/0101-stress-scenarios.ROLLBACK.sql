-- Rollback for 0101 (PRU-22): removes stress scenarios and their stored runs (new objects only).
DROP FUNCTION IF EXISTS public.prudential_stress_run(uuid, uuid);
DROP FUNCTION IF EXISTS public.prudential_stress_scenario_set_status(uuid, text);
DROP FUNCTION IF EXISTS public.prudential_stress_scenario_save(uuid, text, text, jsonb);
DROP TABLE IF EXISTS public.prudential_stress_runs;
DROP TABLE IF EXISTS public.prudential_stress_scenarios;
