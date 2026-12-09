-- Behaviour test for migration 0092 (rolled back). Notification enqueue is stubbed.
DROP FUNCTION IF EXISTS public.notification_enqueue_event(text, text, uuid, jsonb, text, uuid, text);
CREATE FUNCTION public.notification_enqueue_event(_event_key text, _entity_type text DEFAULT NULL, _entity_id uuid DEFAULT NULL,
  _payload jsonb DEFAULT '{}'::jsonb, _idempotency_suffix text DEFAULT NULL, _correlation_id uuid DEFAULT NULL, _reminder_window text DEFAULT NULL)
RETURNS uuid LANGUAGE sql AS $$ SELECT NULL::uuid $$;

DO $$
DECLARE ent uuid := gen_random_uuid(); fil uuid := gen_random_uuid(); ver uuid := gen_random_uuid();
        per uuid := gen_random_uuid(); met uuid := gen_random_uuid(); r1 jsonb; r2 jsonb; n int;
BEGIN
  -- Comparators (required condition; breach = failure).
  IF public.prudential_breach_level(7, '>=', 10, 8, NULL) <> 'breach' THEN RAISE EXCEPTION '>= breach'; END IF;
  IF public.prudential_breach_level(9, '>=', 10, 8, NULL) <> 'warn' THEN RAISE EXCEPTION '>= warn'; END IF;
  IF public.prudential_breach_level(11, '>=', 10, 8, NULL) IS NOT NULL THEN RAISE EXCEPTION '>= ok'; END IF;
  IF public.prudential_breach_level(5, 'between', NULL, 10, 20) <> 'breach' THEN RAISE EXCEPTION 'between low'; END IF;
  IF public.prudential_breach_level(25, 'between', NULL, 10, 20) <> 'breach' THEN RAISE EXCEPTION 'between high'; END IF;
  IF public.prudential_breach_level(15, 'between', NULL, 10, 20) IS NOT NULL THEN RAISE EXCEPTION 'between ok'; END IF;
  IF public.prudential_breach_level(15, 'outside', NULL, 10, 20) <> 'breach' THEN RAISE EXCEPTION 'outside'; END IF;
  IF public.prudential_breach_level(8, '>', NULL, 8, NULL) <> 'breach' THEN RAISE EXCEPTION '>'; END IF;
  IF public.prudential_breach_level(9, '<=', 8.5, 10, NULL) <> 'warn' THEN RAISE EXCEPTION '<= warn'; END IF;

  INSERT INTO public.licensees(id, name) VALUES (ent, 'Test Bank');
  INSERT INTO public.regulatory_metrics(id, code, name, data_type, aggregation_type, frequency_compatibility,
      sensitivity, is_calculated, effective_from, is_active, is_system)
  VALUES (met, 'T_CAR', 'Capital adequacy', 'PERCENTAGE', 'NONE', '{QUARTERLY}', 'INTERNAL', false, '2020-01-01', true, false);
  INSERT INTO public.prudential_thresholds(metric_key, label, comparator, warn_value, breach_value, is_active, current_version, effective_from)
  VALUES ('T_CAR', 'Minimum CAR', '>=', 10, 8, true, 1, '2020-01-01');
  INSERT INTO public.reporting_periods(id, entity_reporting_obligation_id, period_label, period_start, period_end, due_date, status)
  VALUES (per, gen_random_uuid(), '2026-Q3', '2026-07-01', '2026-09-30', '2026-10-30', 'OPEN');
  INSERT INTO public.return_filings(id, filing_reference, entity_id, entity_reporting_obligation_id, reporting_period_id,
      return_definition_id, status, accepted_version_id)
  VALUES (fil, 'RF-P-1', ent, gen_random_uuid(), per, gen_random_uuid(), 'ACCEPTED', ver);
  INSERT INTO public.return_filing_versions(id, return_filing_id, version_number, status, is_immutable)
  VALUES (ver, fil, 1, 'ACCEPTED', true);
  INSERT INTO public.return_metric_values(return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id,
      value_numeric, availability, source_kind)
  VALUES (ver, ent, met, per, 7, 'AVAILABLE', 'REPORTED');

  r1 := public._prudential_canonical_detect_run(ver, 'test', NULL);
  r2 := public._prudential_canonical_detect_run(ver, 'test', NULL);
  RAISE NOTICE 'run1 breaches=% run2 breaches=%', r1->>'breaches_created', r2->>'breaches_created';

  SELECT count(*) INTO n FROM public.return_threshold_breaches WHERE return_filing_version_id = ver;
  IF n <> 1 THEN RAISE EXCEPTION 'expected 1 breach row after two runs, got %', n; END IF;
  IF (SELECT detection_run_id FROM public.return_threshold_breaches WHERE return_filing_version_id = ver)
     <> (r2->>'run_id')::uuid THEN
    RAISE EXCEPTION 'breach was not carried forward to the latest run';
  END IF;
  SELECT count(*) INTO n FROM public.prudential_escalations WHERE entity_id = ent AND escalation_type = 'threshold_breach';
  IF n <> 1 THEN RAISE EXCEPTION 'expected 1 escalation, got %', n; END IF;
  RAISE NOTICE 'ALL 0092 CHECKS PASSED';
END $$;
