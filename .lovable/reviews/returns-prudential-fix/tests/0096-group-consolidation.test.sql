-- Behaviour test for migration 0096 (rolled back). Group permission, exposure matrix, EWI and coverage stubbed.
CREATE OR REPLACE FUNCTION public.can_manage_financial_group(_user uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT true $$;
CREATE OR REPLACE FUNCTION public.intragroup_exposure_matrix(_group_id uuid, _period_key text) RETURNS jsonb LANGUAGE sql
  AS $$ SELECT '{"large_exposures":[],"circular_chains":[],"by_type":{}}'::jsonb $$;
CREATE OR REPLACE FUNCTION public.group_ewi_evaluate(_group_id uuid, _period_key text DEFAULT NULL) RETURNS integer LANGUAGE sql AS $$ SELECT 0 $$;
CREATE OR REPLACE FUNCTION public.group_data_coverage(_group_id uuid, _period_key text) RETURNS jsonb LANGUAGE sql
  AS $$ SELECT '{"data_state":"COMPLETE_GROUP_DATA"}'::jsonb $$;

DO $$
DECLARE g uuid := gen_random_uuid(); a uuid := gen_random_uuid(); b uuid := gen_random_uuid();
        cap uuid := gen_random_uuid(); rwa uuid := gen_random_uuid(); car uuid := gen_random_uuid();
        r jsonb; v numeric; e uuid; per uuid; fil uuid; ver uuid; i int := 0;
BEGIN
  INSERT INTO public.licensees(id, name) VALUES (a, 'Parent Bank'), (b, 'Half-owned Sub');
  INSERT INTO public.financial_groups(id, group_code, name, status) VALUES (g, 'G1', 'Test Group', 'active');
  INSERT INTO public.financial_group_members(group_id, licensee_id, member_role, ownership_percentage, consolidation_treatment)
  VALUES (g, a, 'ultimate_holding', 100, 'full'), (g, b, 'subsidiary', 50, 'proportional');
  INSERT INTO public.group_consolidation_methods(group_id, version, ratio_rules, eliminate_exposure_types, large_exposure_pct, is_active)
  VALUES (g, 1, '[{"ratio_key":"G_CAP","eliminate":true}]', '{capital}', 25, true);
  INSERT INTO public.intragroup_exposures(group_id, from_entity_id, to_entity_id, exposure_type, amount, currency, period_key, source)
  VALUES (g, a, b, 'capital', 50, 'USD', '2026-Q3', 'manual');
  INSERT INTO public.regulatory_metrics(id, code, name, data_type, unit, aggregation_type, frequency_compatibility, sensitivity,
      is_calculated, effective_from, is_active, is_system)
  VALUES (cap, 'G_CAP', 'Capital', 'NUMBER', NULL, 'SUM', '{QUARTERLY}', 'INTERNAL', false, '2020-01-01', true, false),
         (rwa, 'G_RWA', 'Risk-weighted assets', 'NUMBER', NULL, 'SUM', '{QUARTERLY}', 'INTERNAL', false, '2020-01-01', true, false),
         (car, 'G_CAR', 'Capital adequacy', 'PERCENTAGE', '%', 'NONE', '{QUARTERLY}', 'INTERNAL', true, '2020-01-01', true, false);
  INSERT INTO public.metric_calculation_rules(regulatory_metric_id, version, expression, dependency_metric_codes, on_missing_dependency, is_active)
  VALUES (car, 1, 'G_CAP / G_RWA * 100', '{G_CAP,G_RWA}', 'NOT_AVAILABLE', true);

  -- a: accepted 100/1000 (10%); b: accepted 300/1000 (30%) plus a newer unaccepted 900 that must be ignored.
  FOR e, v IN SELECT * FROM (VALUES (a, 100::numeric), (b, 300), (b, 900)) x LOOP
    i := i + 1;
    per := gen_random_uuid(); fil := gen_random_uuid(); ver := gen_random_uuid();
    IF i < 3 THEN
      INSERT INTO public.reporting_periods(id, entity_reporting_obligation_id, period_label, period_start, period_end, due_date, status)
      VALUES (per, gen_random_uuid(), '2026-Q3', '2026-07-01', '2026-09-30', '2026-10-30', 'OPEN');
      INSERT INTO public.return_filings(id, filing_reference, entity_id, entity_reporting_obligation_id, reporting_period_id, return_definition_id, status)
      VALUES (fil, 'RF-G-' || i, e, gen_random_uuid(), per, gen_random_uuid(), 'ACCEPTED');
      INSERT INTO public.return_filing_versions(id, return_filing_id, version_number, status, is_immutable) VALUES (ver, fil, 1, 'ACCEPTED', true);
    ELSE
      SELECT id INTO fil FROM public.return_filings WHERE filing_reference = 'RF-G-2';
      SELECT reporting_period_id INTO per FROM public.return_filings WHERE id = fil;
      INSERT INTO public.return_filing_versions(id, return_filing_id, version_number, status, is_immutable) VALUES (ver, fil, 2, 'SUBMITTED', false);
    END IF;
    INSERT INTO public.return_metric_values(return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id, value_numeric, availability, source_kind)
    VALUES (ver, e, cap, per, v, 'AVAILABLE', 'REPORTED'), (ver, e, rwa, per, 1000, 'AVAILABLE', 'REPORTED');
  END LOOP;

  r := public.group_consolidated_recompute(g, '2026-Q3');
  -- capital 100 + 150 - 50 eliminated = 200; RWA 1000 + 500 = 1500; CAR = 13.33 (an average of ratios would be 20).
  SELECT (x->>'value')::numeric INTO v FROM jsonb_array_elements(r->'ratios') x WHERE x->>'ratio_key' = 'G_CAP';
  IF v <> 200 THEN RAISE EXCEPTION 'capital % <> 200', v; END IF;
  SELECT (x->>'value')::numeric INTO v FROM jsonb_array_elements(r->'ratios') x WHERE x->>'ratio_key' = 'G_CAR';
  IF round(v, 2) <> 13.33 THEN RAISE EXCEPTION 'CAR % <> 13.33', v; END IF;
  PERFORM public.group_consolidated_recompute(g, '2026-Q3');
  IF (SELECT count(*) FROM public.group_consolidation_runs WHERE group_id = g) <> 2 THEN RAISE EXCEPTION 'runs not kept'; END IF;
  IF (SELECT run_id FROM public.group_consolidated_snapshots WHERE group_id = g) IS NULL THEN RAISE EXCEPTION 'snapshot not linked'; END IF;
  RAISE NOTICE 'ALL 0096 CHECKS PASSED';
END $$;
