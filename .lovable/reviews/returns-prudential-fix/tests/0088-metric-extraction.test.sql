-- Behaviour test for migration 0088 (run inside a transaction that is rolled back).
-- Scenario: a return whose answers are only in form_responses.response_data.
--   tier1 = "1,200" (currency, text with separator), rwa = {"value": 10000}, badnum = "abc" (numeric metric)
--   CAR = TIER1 / RWA * 100 (percentage, calculated), CAR_BUF = CAR - 8 (ratio built on a ratio),
--   LCR = LIQ / OUTFLOW * 100 (inputs not part of this return -> must not be written).
-- Expected: TIER1 1200, RWA 10000, CAR 12, CAR_BUF 4, BADNUM availability ERROR, LCR absent;
--           answers locked once the version is SUBMITTED.
DO $$
DECLARE
  ent uuid := gen_random_uuid(); def uuid := gen_random_uuid(); obl uuid := gen_random_uuid();
  per uuid := gen_random_uuid(); fil uuid := gen_random_uuid(); ver uuid := gen_random_uuid();
  tpl uuid := gen_random_uuid(); fv uuid := gen_random_uuid(); req uuid := gen_random_uuid();
  resp uuid := gen_random_uuid(); usr uuid := gen_random_uuid();
  m_t1 uuid := gen_random_uuid(); m_rwa uuid := gen_random_uuid(); m_car uuid := gen_random_uuid();
  m_buf uuid := gen_random_uuid(); m_bad uuid := gen_random_uuid(); m_lcr uuid := gen_random_uuid();
  r record; n int; v_ok boolean;
BEGIN
  INSERT INTO public.regulatory_metrics(id, code, name, data_type, aggregation_type, frequency_compatibility,
      sensitivity, is_calculated, effective_from, is_active, is_system)
  VALUES (m_t1, 'T_TIER1', 'Tier 1', 'CURRENCY', 'SUM', '{QUARTERLY}', 'INTERNAL', false, '2020-01-01', true, false),
         (m_rwa, 'T_RWA', 'RWA', 'CURRENCY', 'SUM', '{QUARTERLY}', 'INTERNAL', false, '2020-01-01', true, false),
         (m_car, 'T_CAR', 'CAR', 'PERCENTAGE', 'NONE', '{QUARTERLY}', 'INTERNAL', true, '2020-01-01', true, false),
         (m_buf, 'T_CAR_BUF', 'CAR buffer', 'PERCENTAGE', 'NONE', '{QUARTERLY}', 'INTERNAL', true, '2020-01-01', true, false),
         (m_bad, 'T_BADNUM', 'Bad number', 'NUMERIC', 'SUM', '{QUARTERLY}', 'INTERNAL', false, '2020-01-01', true, false),
         (m_lcr, 'T_LCR', 'LCR', 'PERCENTAGE', 'NONE', '{QUARTERLY}', 'INTERNAL', true, '2020-01-01', true, false);

  -- Older inactive-by-version rule for CAR must lose to version 2.
  INSERT INTO public.metric_calculation_rules(regulatory_metric_id, version, expression, dependency_metric_codes, on_missing_dependency, is_active)
  VALUES (m_car, 1, 'T_TIER1 / T_RWA', '{T_TIER1,T_RWA}', 'NOT_AVAILABLE', true),
         (m_car, 2, 'T_TIER1 / T_RWA * 100', '{T_TIER1,T_RWA}', 'NOT_AVAILABLE', true),
         (m_buf, 1, 'T_CAR - 8', '{T_CAR}', 'NOT_AVAILABLE', true),
         (m_lcr, 1, 'T_LIQ / T_OUTFLOW * 100', '{T_LIQ,T_OUTFLOW}', 'NOT_AVAILABLE', true);

  INSERT INTO public.form_field_definitions(template_id, field_key, is_published, is_active, regulatory_metric_id)
  VALUES (tpl, 'tier1', true, true, m_t1), (tpl, 'rwa', true, true, m_rwa), (tpl, 'badnum', true, true, m_bad);

  INSERT INTO public.reporting_periods(id, entity_reporting_obligation_id, period_label, period_start, period_end, due_date, status)
  VALUES (per, obl, 'Q3 2026', '2026-07-01', '2026-09-30', '2026-10-30', 'OPEN');
  INSERT INTO public.return_filings(id, filing_reference, entity_id, entity_reporting_obligation_id, reporting_period_id, return_definition_id, status)
  VALUES (fil, 'RF-TEST-1', ent, obl, per, def, 'DRAFT');
  INSERT INTO public.return_filing_versions(id, return_filing_id, version_number, status, is_immutable)
  VALUES (ver, fil, 1, 'DRAFT', false);
  INSERT INTO public.form_responses(id, template_id, version_id, user_id, response_data, status, entity_type, entity_id)
  VALUES (resp, tpl, fv, usr, '{"tier1":"1,200","rwa":{"value":10000},"badnum":"abc","note":"x"}'::jsonb, 'draft',
          'return_filing_requirement', req);
  INSERT INTO public.return_filing_form_requirements(id, return_filing_version_id, form_template_id, form_version_id,
      is_required, sequence, form_response_id, completion_status)
  VALUES (req, ver, tpl, fv, true, 1, resp, 'COMPLETED');

  PERFORM public.returns_extract_metrics(ver);
  PERFORM public.returns_calculate_metrics(ver);

  FOR r IN SELECT m.code, mv.value_numeric, mv.availability, mv.source_kind, mv.availability_reason
             FROM public.return_metric_values mv JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
            WHERE mv.return_filing_version_id = ver ORDER BY m.code LOOP
    RAISE NOTICE '% = % (% / %) %', r.code, r.value_numeric, r.availability, r.source_kind, COALESCE(r.availability_reason, '');
  END LOOP;

  SELECT value_numeric = 1200 INTO v_ok FROM public.return_metric_values WHERE return_filing_version_id = ver AND regulatory_metric_id = m_t1;
  IF NOT COALESCE(v_ok, false) THEN RAISE EXCEPTION 'TIER1 not extracted from response_data'; END IF;
  SELECT value_numeric = 10000 INTO v_ok FROM public.return_metric_values WHERE return_filing_version_id = ver AND regulatory_metric_id = m_rwa;
  IF NOT COALESCE(v_ok, false) THEN RAISE EXCEPTION 'RWA (object form) not extracted'; END IF;
  SELECT value_numeric = 12 INTO v_ok FROM public.return_metric_values WHERE return_filing_version_id = ver AND regulatory_metric_id = m_car;
  IF NOT COALESCE(v_ok, false) THEN RAISE EXCEPTION 'CAR not calculated with the latest rule version'; END IF;
  SELECT value_numeric = 4 INTO v_ok FROM public.return_metric_values WHERE return_filing_version_id = ver AND regulatory_metric_id = m_buf;
  IF NOT COALESCE(v_ok, false) THEN RAISE EXCEPTION 'CAR buffer (ratio of a ratio) not calculated from this run'; END IF;
  SELECT availability = 'ERROR' INTO v_ok FROM public.return_metric_values WHERE return_filing_version_id = ver AND regulatory_metric_id = m_bad;
  IF NOT COALESCE(v_ok, false) THEN RAISE EXCEPTION 'non-numeric answer for a numeric metric not flagged'; END IF;
  SELECT count(*) INTO n FROM public.return_metric_values WHERE return_filing_version_id = ver AND regulatory_metric_id = m_lcr;
  IF n <> 0 THEN RAISE EXCEPTION 'LCR written although its inputs are not part of this return'; END IF;

  -- Answers stay editable while DRAFT ...
  UPDATE public.form_responses SET response_data = response_data || '{"note":"y"}' WHERE id = resp;
  -- ... and are locked once the version is submitted.
  UPDATE public.return_filing_versions SET status = 'SUBMITTED', is_immutable = true WHERE id = ver;
  BEGIN
    UPDATE public.form_responses SET response_data = '{"tier1":"9"}' WHERE id = resp;
    RAISE EXCEPTION 'sealed answers could be changed';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'lock OK: %', SQLERRM;
  END;
  BEGIN
    DELETE FROM public.form_responses WHERE id = resp;
    RAISE EXCEPTION 'sealed answers could be deleted';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'delete lock OK';
  END;
  -- Re-running extraction on a sealed version leaves its values untouched.
  SELECT count(*) INTO n FROM public.return_metric_values WHERE return_filing_version_id = ver;
  PERFORM public.returns_extract_metrics(ver);
  IF (SELECT count(*) FROM public.return_metric_values WHERE return_filing_version_id = ver) <> n THEN
    RAISE EXCEPTION 'extraction rewrote a sealed version';
  END IF;
  RAISE NOTICE 'ALL 0088 CHECKS PASSED';
END $$;
