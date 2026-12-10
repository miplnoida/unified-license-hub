-- Behaviour test for migration 0105 (rolled back; apply 0099 first). Permission and audit routines stubbed.
CREATE OR REPLACE FUNCTION public.enforce_permission(_module text, _action text) RETURNS void LANGUAGE sql AS $$ SELECT $$;
CREATE OR REPLACE FUNCTION public.can_read_prudential_entity(_user uuid, _entity_id uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT true $$;
CREATE OR REPLACE FUNCTION public.is_super_admin(_user_id uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT false $$;
DROP FUNCTION IF EXISTS public.prudential_audit_event(text, text, uuid, jsonb, jsonb, jsonb, text, public.compliance_audit_action);
CREATE FUNCTION public.prudential_audit_event(_action text, _entity_type text, _entity_id uuid, _before jsonb DEFAULT NULL,
  _after jsonb DEFAULT NULL, _context jsonb DEFAULT '{}'::jsonb, _justification text DEFAULT NULL,
  _compliance_action public.compliance_audit_action DEFAULT 'WORKFLOW_TRANSITION') RETURNS void LANGUAGE sql AS 'SELECT';

DO $$
DECLARE maker uuid := gen_random_uuid(); checker uuid := gen_random_uuid(); ent uuid := gen_random_uuid();
        cap uuid := gen_random_uuid(); rwa uuid := gen_random_uuid(); car uuid := gen_random_uuid();
        per uuid := gen_random_uuid(); fil uuid := gen_random_uuid(); ver uuid := gen_random_uuid();
        sc public.prudential_stress_scenarios; r public.prudential_stress_runs; x jsonb;
BEGIN
  INSERT INTO public.licensees(id, name) VALUES (ent, 'Stress Bank');
  INSERT INTO public.regulatory_metrics(id, code, name, data_type, unit, aggregation_type, frequency_compatibility, sensitivity,
      is_calculated, effective_from, is_active, is_system)
  VALUES (cap, 'S_CAP', 'Capital', 'NUMBER', NULL, 'SUM', '{QUARTERLY}', 'INTERNAL', false, '2020-01-01', true, false),
         (rwa, 'S_RWA', 'RWA', 'NUMBER', NULL, 'SUM', '{QUARTERLY}', 'INTERNAL', false, '2020-01-01', true, false),
         (car, 'S_CAR', 'CAR', 'PERCENTAGE', '%', 'NONE', '{QUARTERLY}', 'INTERNAL', true, '2020-01-01', true, false);
  INSERT INTO public.metric_calculation_rules(regulatory_metric_id, version, expression, dependency_metric_codes, on_missing_dependency, is_active)
  VALUES (car, 1, 'S_CAP / S_RWA * 100', '{S_CAP,S_RWA}', 'NOT_AVAILABLE', true);
  INSERT INTO public.prudential_thresholds(metric_key, label, comparator, warn_value, breach_value, is_active, current_version, effective_from)
  VALUES ('S_CAR', 'Minimum CAR', '>=', 10, 8, true, 1, '2020-01-01');
  INSERT INTO public.reporting_periods(id, entity_reporting_obligation_id, period_label, period_start, period_end, due_date, status)
  VALUES (per, gen_random_uuid(), '2026-Q3', '2026-07-01', '2026-09-30', '2026-10-30', 'OPEN');
  INSERT INTO public.return_filings(id, filing_reference, entity_id, entity_reporting_obligation_id, reporting_period_id, return_definition_id, status, accepted_version_id)
  VALUES (fil, 'RF-S-1', ent, gen_random_uuid(), per, gen_random_uuid(), 'ACCEPTED', ver);
  INSERT INTO public.return_filing_versions(id, return_filing_id, version_number, status, is_immutable) VALUES (ver, fil, 1, 'ACCEPTED', true);
  INSERT INTO public.return_metric_values(return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id, value_numeric, availability, source_kind)
  VALUES (ver, ent, cap, per, 120, 'AVAILABLE', 'REPORTED'), (ver, ent, rwa, per, 1000, 'AVAILABLE', 'REPORTED');

  PERFORM set_config('request.jwt.claim.sub', maker::text, false);
  sc := public.prudential_stress_scenario_save(NULL, 'Capital loss 40%', 'Severe credit losses',
          '[{"metric_code":"S_CAP","type":"pct","value":-40}]'::jsonb);
  BEGIN
    PERFORM public.prudential_stress_run(sc.id, ent);
    RAISE EXCEPTION 'draft scenario ran';
  EXCEPTION WHEN invalid_parameter_value THEN RAISE NOTICE 'draft run refused';
  END;
  BEGIN
    PERFORM public.prudential_stress_scenario_set_status(sc.id, 'approved');
    RAISE EXCEPTION 'maker approved own scenario';
  EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'self-approval refused';
  END;
  PERFORM set_config('request.jwt.claim.sub', checker::text, false);
  PERFORM public.prudential_stress_scenario_set_status(sc.id, 'approved');
  r := public.prudential_stress_run(sc.id, ent);
  SELECT e INTO x FROM jsonb_array_elements(r.results) e WHERE e->>'metric_code' = 'S_CAR';
  -- base 12% (ok); stressed 72/1000 = 7.2% (breach under >= 8)
  IF round((x->>'base_value')::numeric, 2) <> 12 OR round((x->>'stressed_value')::numeric, 2) <> 7.2 THEN RAISE EXCEPTION 'values %', x; END IF;
  IF x->>'base_level' <> 'ok' OR x->>'stressed_level' <> 'breach' OR r.breaches <> 1 THEN RAISE EXCEPTION 'levels %', x; END IF;
  IF (SELECT value_numeric FROM public.return_metric_values WHERE return_filing_version_id = ver AND regulatory_metric_id = cap) <> 120 THEN
    RAISE EXCEPTION 'return figures were changed';
  END IF;
  RAISE NOTICE 'ALL 0105 CHECKS PASSED';
END $$;
