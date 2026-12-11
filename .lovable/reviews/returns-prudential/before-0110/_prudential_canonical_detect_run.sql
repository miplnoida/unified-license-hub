CREATE OR REPLACE FUNCTION public._prudential_canonical_detect_run(_return_filing_version_id uuid, _trigger_kind text DEFAULT 'manual'::text, _actor uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v record; v_run_id uuid; v_sector uuid; v_period_end date; v_actor uuid;
  m record; th record; rule record; v_level text;
  v_metrics int := 0; v_thresholds int := 0; v_breaches int := 0; v_warnings int := 0; v_ewi int := 0;
  v_distance numeric; v_prev numeric; v_change numeric; v_breach_periods int;
  v_evaluations jsonb := '[]'::jsonb; v_config jsonb; v_summary jsonb;
  v_upper numeric; v_outcome text; v_carried int := 0; v_not_evaluated int := 0;
  v_prev_run uuid; v_existing uuid; v_breach_id uuid; v_esc uuid; v_reason text;
BEGIN
  v_actor := COALESCE(_actor, auth.uid());

  SELECT rfv.id AS version_id, rfv.version_number, rfv.status AS version_status,
         rf.id AS filing_id, rf.filing_reference, rf.status AS filing_status,
         rf.entity_id, rf.reporting_period_id, rp.period_end, rp.period_label
    INTO v
    FROM public.return_filing_versions rfv
    JOIN public.return_filings rf ON rf.id = rfv.return_filing_id
    LEFT JOIN public.reporting_periods rp ON rp.id = rf.reporting_period_id
   WHERE rfv.id = _return_filing_version_id;

  IF v.version_id IS NULL THEN
    RAISE EXCEPTION 'A2: canonical filing version % not found', _return_filing_version_id;
  END IF;
  IF COALESCE(v.version_status, '') NOT IN ('ACCEPTED', 'SUBMITTED', 'UNDER_REVIEW') THEN
    RAISE EXCEPTION 'A2: detection requires a submitted or accepted filing version (found %)', v.version_status;
  END IF;

  -- PRU-17: once a filing has an accepted version, only that version is evaluated.
  IF v.version_status <> 'ACCEPTED' AND EXISTS (
       SELECT 1 FROM public.return_filing_versions x
        WHERE x.return_filing_id = v.filing_id AND x.status = 'ACCEPTED') THEN
    RAISE EXCEPTION 'A2: this filing has an accepted version; only the accepted version is evaluated'
      USING ERRCODE = '22023';
  END IF;

  -- PRU-12: the latest completed run of this version, read before the new run is recorded.
  SELECT r.id INTO v_prev_run
    FROM public.prudential_detection_runs r
   WHERE r.return_filing_version_id = v.version_id AND r.status = 'COMPLETED'
   ORDER BY r.started_at DESC NULLS LAST LIMIT 1;

  SELECT sector_id INTO v_sector FROM public.licensees WHERE id = v.entity_id;
  v_period_end := COALESCE(v.period_end, CURRENT_DATE);

  SELECT jsonb_build_object(
           'thresholds', COALESCE((
             SELECT jsonb_agg(jsonb_build_object('metric_key', t.metric_key, 'comparator', t.comparator,
                                                 'warn_value', t.warn_value, 'breach_value', t.breach_value,
                                                 'upper_value', t.upper_value,
                                                 'version', t.current_version))
               FROM public.prudential_thresholds t WHERE t.is_active), '[]'::jsonb),
           'ewi_rules', COALESCE((
             SELECT jsonb_agg(jsonb_build_object('code', r.code, 'rule_type', r.rule_type,
                                                 'params', r.params, 'version', r.version, 'severity', r.severity))
               FROM public.prudential_ewi_rules r
              WHERE r.is_active AND r.rule_type IN ('canonical_threshold_approach','canonical_repeated_breach','canonical_deterioration')), '[]'::jsonb)
         ) INTO v_config;

  INSERT INTO public.prudential_detection_runs
    (entity_id, return_filing_id, return_filing_version_id, reporting_period_id, period_end,
     trigger_kind, triggered_by, status, config_snapshot, engine_version, started_at)
  VALUES (v.entity_id, v.filing_id, v.version_id, v.reporting_period_id, v_period_end,
          COALESCE(_trigger_kind, 'manual'), v_actor, 'RUNNING', v_config, 'a2.canonical.v2', clock_timestamp())
  RETURNING id INTO v_run_id;

  FOR m IN
    SELECT mv.id AS metric_value_id, mv.regulatory_metric_id, mv.value_numeric, mv.source_kind,
           rm.code AS metric_code, rm.name AS metric_name, rm.unit AS metric_unit
      FROM public.return_metric_values mv
      JOIN public.regulatory_metrics rm ON rm.id = mv.regulatory_metric_id
     WHERE mv.return_filing_version_id = v.version_id
       AND COALESCE(mv.availability, 'AVAILABLE') = 'AVAILABLE'
       AND mv.value_numeric IS NOT NULL
     ORDER BY rm.code
  LOOP
    v_metrics := v_metrics + 1;
    SELECT * INTO th FROM public.prudential_resolve_threshold(m.metric_code, v_sector, v_period_end);

    IF th.threshold_id IS NULL THEN
      v_evaluations := v_evaluations || jsonb_build_object('metric', m.metric_code, 'value', m.value_numeric,
                                                          'outcome', 'no_threshold_configured');
      CONTINUE;
    END IF;

    v_thresholds := v_thresholds + 1;
    v_level := NULL;

    -- Upper bound of the resolved threshold (same version resolution as prudential_resolve_threshold).
    SELECT COALESCE(tv.upper_value, t.upper_value) INTO v_upper
      FROM public.prudential_thresholds t
      LEFT JOIN public.prudential_threshold_versions tv
             ON tv.threshold_id = t.id
            AND (tv.effective_from IS NULL OR tv.effective_from <= v_period_end)
            AND (tv.effective_to IS NULL OR tv.effective_to >= v_period_end)
     WHERE t.id = th.threshold_id
     ORDER BY tv.effective_from DESC NULLS LAST, tv.version DESC NULLS LAST
     LIMIT 1;

    -- PRU-13: one shared rule for every comparator.
    v_outcome := public.prudential_threshold_level(th.comparator, m.value_numeric, th.warn_value, th.breach_value, v_upper);
    IF v_outcome IN ('breach', 'warn') THEN
      v_level := v_outcome;
    ELSIF v_outcome = 'not_evaluated_missing_upper' THEN
      v_not_evaluated := v_not_evaluated + 1;
    END IF;

    v_evaluations := v_evaluations || jsonb_build_object(
      'metric', m.metric_code, 'value', m.value_numeric, 'comparator', th.comparator,
      'warn_value', th.warn_value, 'breach_value', th.breach_value, 'upper_value', v_upper,
      'threshold_version', th.threshold_version,
      'outcome', CASE WHEN v_outcome = 'not_evaluated_missing_upper'
                      THEN 'not evaluated: threshold missing upper value'
                      ELSE COALESCE(v_level, 'within_tolerance') END);

    IF v_level IS NOT NULL THEN
      -- PRU-12: an identical breach already current for this version is carried forward by a link row only.
      v_existing := NULL;
      IF v_prev_run IS NOT NULL THEN
        SELECT b.id INTO v_existing
          FROM public.return_threshold_breaches b
         WHERE b.return_filing_version_id = v.version_id
           AND b.detection_source = 'CANONICAL_ENGINE'
           AND b.regulatory_metric_id = m.regulatory_metric_id
           AND b.level = v_level
           AND b.value IS NOT DISTINCT FROM m.value_numeric
           AND b.threshold_value IS NOT DISTINCT FROM th.breach_value
           AND b.comparator IS NOT DISTINCT FROM th.comparator
           AND b.threshold_version IS NOT DISTINCT FROM th.threshold_version
           AND (b.detection_run_id = v_prev_run
                OR EXISTS (SELECT 1 FROM public.prudential_breach_run_links k
                            WHERE k.breach_id = b.id AND k.run_id = v_prev_run))
         ORDER BY b.detected_at
         LIMIT 1;
      END IF;

      IF v_existing IS NOT NULL THEN
        INSERT INTO public.prudential_breach_run_links (breach_id, run_id)
        VALUES (v_existing, v_run_id)
        ON CONFLICT (breach_id, run_id) DO NOTHING;
        v_carried := v_carried + 1;
      ELSE
        v_breach_id := NULL;
        INSERT INTO public.return_threshold_breaches
          (return_id, metric_key, level, value, threshold_value, comparator, detected_at, notified,
           risk_level, threshold_version, entity_id, return_filing_id, return_filing_version_id,
           reporting_period_id, regulatory_metric_id, detection_source, detection_run_id, evidence)
        VALUES (NULL, m.metric_code, v_level, m.value_numeric, th.breach_value, th.comparator, now(), false,
                CASE WHEN v_level = 'breach' THEN 'red' ELSE 'amber' END,
                th.threshold_version, v.entity_id, v.filing_id, v.version_id,
                v.reporting_period_id, m.regulatory_metric_id, 'CANONICAL_ENGINE', v_run_id,
                jsonb_build_object('engine_version', 'a2.canonical.v2', 'metric_code', m.metric_code,
                                   'metric_name', m.metric_name, 'metric_value_id', m.metric_value_id,
                                   'value', m.value_numeric, 'unit', COALESCE(th.unit, m.metric_unit),
                                   'comparator', th.comparator, 'warn_value', th.warn_value,
                                   'breach_value', th.breach_value, 'upper_value', v_upper, 'threshold_id', th.threshold_id,
                                   'threshold_label', th.label, 'threshold_version', th.threshold_version,
                                   'filing_reference', v.filing_reference, 'period_label', v.period_label,
                                   'period_end', v_period_end, 'source_kind', m.source_kind))
        ON CONFLICT DO NOTHING
        RETURNING id INTO v_breach_id;

        IF v_breach_id IS NOT NULL THEN
          INSERT INTO public.prudential_breach_run_links (breach_id, run_id)
          VALUES (v_breach_id, v_run_id)
          ON CONFLICT (breach_id, run_id) DO NOTHING;

          IF v_level = 'breach' THEN v_breaches := v_breaches + 1; ELSE v_warnings := v_warnings + 1; END IF;

          -- PRU-18: a new breach opens exactly one escalation for a supervisory decision.
          IF v_level = 'breach' AND NOT EXISTS (
               SELECT 1 FROM public.prudential_escalations pe
                WHERE pe.entity_id = v.entity_id
                  AND pe.related_type = 'breach' AND pe.escalation_type = 'threshold_breach'
                  AND pe.status IN ('open', 'under_review')
                  AND (pe.evidence->>'reporting_period_id') IS NOT DISTINCT FROM v.reporting_period_id::text
                  AND (pe.evidence->>'regulatory_metric_id') = m.regulatory_metric_id::text) THEN
            v_reason := format('%s for %s is %s against a required %s %s (filing %s, period %s). A supervisory decision is required.',
                               COALESCE(m.metric_name, m.metric_code), COALESCE(v.period_label, v_period_end::text),
                               m.value_numeric, th.comparator,
                               CASE WHEN th.comparator IN ('between', 'outside')
                                    THEN th.breach_value::text || ' to ' || v_upper::text
                                    ELSE th.breach_value::text END,
                               COALESCE(v.filing_reference, v.filing_id::text),
                               COALESCE(v.period_label, v_period_end::text));
            v_esc := NULL;
            INSERT INTO public.prudential_escalations(
              entity_id, escalation_type, reason, related_type, related_id, priority, evidence, status, created_by)
            VALUES (v.entity_id, 'threshold_breach', v_reason, 'breach', v_breach_id, 'high',
                    jsonb_strip_nulls(jsonb_build_object(
                      'source', 'prudential_canonical_detect', 'breach_id', v_breach_id,
                      'detection_run_id', v_run_id, 'regulatory_metric_id', m.regulatory_metric_id,
                      'metric_code', m.metric_code, 'metric_name', m.metric_name,
                      'value', m.value_numeric, 'comparator', th.comparator,
                      'breach_value', th.breach_value, 'upper_value', v_upper,
                      'threshold_version', th.threshold_version,
                      'return_filing_id', v.filing_id, 'return_filing_version_id', v.version_id,
                      'filing_reference', v.filing_reference,
                      'reporting_period_id', v.reporting_period_id, 'period_label', v.period_label,
                      'period_end', v_period_end)),
                    'open', v_actor)
            RETURNING id INTO v_esc;

            PERFORM public.prudential_audit_event('prudential_escalation_raised', 'prudential_escalation', v_esc,
              NULL, NULL,
              jsonb_build_object('entity_id', v.entity_id, 'related_type', 'breach',
                                 'related_id', v_breach_id, 'automatic', true),
              v_reason, 'CREATE');
          END IF;
        END IF;
      END IF;
    END IF;

    FOR rule IN
      SELECT * FROM public.prudential_ewi_rules
       WHERE is_active
         AND rule_type IN ('canonical_threshold_approach', 'canonical_repeated_breach', 'canonical_deterioration')
         AND (sector_id IS NULL OR sector_id = v_sector)
    LOOP
      IF rule.rule_type = 'canonical_threshold_approach' THEN
        CONTINUE WHEN v_level = 'breach' OR th.breach_value IS NULL OR th.breach_value = 0;
        v_distance := ABS(m.value_numeric - th.breach_value) / ABS(th.breach_value) * 100;
        IF v_distance <= COALESCE((rule.params->>'buffer_pct')::numeric, 20) THEN
          INSERT INTO public.prudential_ewi_alerts
            (entity_id, rule_id, rule_code, rule_version, period_end, metric_key, severity, evidence, executed_at,
             detection_source, detection_run_id, return_filing_id, return_filing_version_id,
             reporting_period_id, regulatory_metric_id)
          VALUES (v.entity_id, rule.id, rule.code, rule.version, v_period_end, m.metric_code, rule.severity,
                  jsonb_build_object('rule_type', rule.rule_type, 'params', rule.params,
                                     'value', m.value_numeric, 'breach_value', th.breach_value,
                                     'comparator', th.comparator,
                                     'distance_to_breach_pct', ROUND(v_distance * 100) / 100,
                                     'threshold_version', th.threshold_version,
                                     'filing_reference', v.filing_reference, 'period_label', v.period_label,
                                     'engine_version', 'a2.canonical.v2'), now(),
                  'CANONICAL_ENGINE', v_run_id, v.filing_id, v.version_id,
                  v.reporting_period_id, m.regulatory_metric_id)
          ON CONFLICT (entity_id, rule_id, period_end, metric_key)
          DO UPDATE SET evidence = EXCLUDED.evidence, executed_at = now(),
                        detection_run_id = EXCLUDED.detection_run_id,
                        return_filing_version_id = EXCLUDED.return_filing_version_id,
                        updated_at = now();
          v_ewi := v_ewi + 1;
        END IF;

      ELSIF rule.rule_type = 'canonical_deterioration' THEN
        SELECT mv.value_numeric INTO v_prev
          FROM public.return_metric_values mv
          JOIN public.reporting_periods rp2 ON rp2.id = mv.reporting_period_id
          JOIN public.return_filing_versions v2 ON v2.id = mv.return_filing_version_id
          JOIN public.return_filings f2 ON f2.id = v2.return_filing_id
         WHERE mv.entity_id = v.entity_id
           AND mv.regulatory_metric_id = m.regulatory_metric_id
           AND mv.value_numeric IS NOT NULL
           AND rp2.period_end < v_period_end
           AND f2.status = 'ACCEPTED'
         ORDER BY rp2.period_end DESC, mv.recorded_at DESC
         LIMIT 1;

        IF v_prev IS NOT NULL AND v_prev <> 0 THEN
          v_change := CASE WHEN th.comparator = '>=' THEN (v_prev - m.value_numeric) / ABS(v_prev) * 100
                                                     ELSE (m.value_numeric - v_prev) / ABS(v_prev) * 100 END;
          IF v_change >= COALESCE((rule.params->>'min_change_pct')::numeric, 15) THEN
            INSERT INTO public.prudential_ewi_alerts
              (entity_id, rule_id, rule_code, rule_version, period_end, metric_key, severity, evidence, executed_at,
               detection_source, detection_run_id, return_filing_id, return_filing_version_id,
               reporting_period_id, regulatory_metric_id)
            VALUES (v.entity_id, rule.id, rule.code, rule.version, v_period_end, m.metric_code, rule.severity,
                    jsonb_build_object('rule_type', rule.rule_type, 'params', rule.params,
                                       'current', m.value_numeric, 'previous', v_prev,
                                       'adverse_change_pct', ROUND(v_change * 100) / 100,
                                       'comparator', th.comparator,
                                       'filing_reference', v.filing_reference,
                                       'engine_version', 'a2.canonical.v2'), now(),
                    'CANONICAL_ENGINE', v_run_id, v.filing_id, v.version_id,
                    v.reporting_period_id, m.regulatory_metric_id)
            ON CONFLICT (entity_id, rule_id, period_end, metric_key)
            DO UPDATE SET evidence = EXCLUDED.evidence, executed_at = now(),
                          detection_run_id = EXCLUDED.detection_run_id,
                          return_filing_version_id = EXCLUDED.return_filing_version_id,
                          updated_at = now();
            v_ewi := v_ewi + 1;
          END IF;
        END IF;

      ELSIF rule.rule_type = 'canonical_repeated_breach' THEN
        SELECT COUNT(DISTINCT b.reporting_period_id) INTO v_breach_periods
          FROM public.return_threshold_breaches b
          JOIN public.reporting_periods rp3 ON rp3.id = b.reporting_period_id
          JOIN public.return_filings f3 ON f3.id = b.return_filing_id
         WHERE b.entity_id = v.entity_id
           AND b.regulatory_metric_id = m.regulatory_metric_id
           AND b.level = 'breach'
           AND b.detection_source = 'CANONICAL_ENGINE'
           AND COALESCE(f3.status, '') <> 'WITHDRAWN'
           AND rp3.period_end <= v_period_end
           AND EXISTS (
             SELECT 1
               FROM (SELECT r.id FROM public.prudential_detection_runs r
                      WHERE r.return_filing_version_id = b.return_filing_version_id
                      ORDER BY r.started_at DESC NULLS LAST LIMIT 1) lr
              WHERE b.detection_run_id = lr.id
                 OR EXISTS (SELECT 1 FROM public.prudential_breach_run_links k
                             WHERE k.breach_id = b.id AND k.run_id = lr.id));

        IF v_breach_periods >= COALESCE((rule.params->>'min_breaches')::int, 2) THEN
          INSERT INTO public.prudential_ewi_alerts
            (entity_id, rule_id, rule_code, rule_version, period_end, metric_key, severity, evidence, executed_at,
             detection_source, detection_run_id, return_filing_id, return_filing_version_id,
             reporting_period_id, regulatory_metric_id)
          VALUES (v.entity_id, rule.id, rule.code, rule.version, v_period_end, m.metric_code, rule.severity,
                  jsonb_build_object('rule_type', rule.rule_type, 'params', rule.params,
                                     'breach_periods', v_breach_periods,
                                     'filing_reference', v.filing_reference,
                                     'engine_version', 'a2.canonical.v2'), now(),
                  'CANONICAL_ENGINE', v_run_id, v.filing_id, v.version_id,
                  v.reporting_period_id, m.regulatory_metric_id)
          ON CONFLICT (entity_id, rule_id, period_end, metric_key)
          DO UPDATE SET evidence = EXCLUDED.evidence, executed_at = now(),
                        detection_run_id = EXCLUDED.detection_run_id,
                        updated_at = now();
          v_ewi := v_ewi + 1;
        END IF;
      END IF;
    END LOOP;
  END LOOP;

  UPDATE public.prudential_detection_runs
     SET status = 'COMPLETED', metrics_evaluated = v_metrics, thresholds_resolved = v_thresholds,
         breaches_created = v_breaches, warnings_created = v_warnings, ewi_created = v_ewi,
         result = jsonb_build_object('evaluations', v_evaluations, 'carried_forward', v_carried,
                                     'not_evaluated', v_not_evaluated),
         completed_at = clock_timestamp()
   WHERE id = v_run_id;

  v_summary := jsonb_build_object('entity_id', v.entity_id, 'filing_reference', v.filing_reference,
                                  'period_end', v_period_end, 'metrics_evaluated', v_metrics,
                                  'breaches', v_breaches, 'warnings', v_warnings, 'ewi', v_ewi,
                                  'carried_forward', v_carried, 'not_evaluated', v_not_evaluated,
                                  'trigger_kind', COALESCE(_trigger_kind, 'manual'),
                                  'engine_version', 'a2.canonical.v2');

  IF v_actor IS NOT NULL THEN
    PERFORM public.log_compliance_audit_as_actor(
      v_actor, 'INTEGRATION_EVENT'::public.compliance_audit_action,
      'prudential_detection_run', v_run_id::text, NULL, v_summary,
      'A2 canonical prudential detection run', NULL, NULL, NULL,
      jsonb_build_object('trigger_kind', COALESCE(_trigger_kind, 'manual')));
  ELSE
    INSERT INTO public.compliance_audit_logs
      (user_id, user_role, action_type, object_type, object_id, after_value, justification, metadata)
    VALUES (NULL, 'SYSTEM', 'INTEGRATION_EVENT'::public.compliance_audit_action,
            'prudential_detection_run', v_run_id::text, v_summary,
            'A2 canonical prudential detection run (system trigger)',
            jsonb_build_object('trigger_kind', COALESCE(_trigger_kind, 'manual'),
                               'engine_version', 'a2.canonical.v2'));
  END IF;

  RETURN jsonb_build_object('success', true, 'run_id', v_run_id, 'entity_id', v.entity_id,
    'filing_reference', v.filing_reference, 'period_end', v_period_end,
    'metrics_evaluated', v_metrics, 'thresholds_resolved', v_thresholds,
    'breaches_created', v_breaches, 'warnings_created', v_warnings,
    'ewi_created', v_ewi, 'carried_forward', v_carried, 'not_evaluated', v_not_evaluated,
    'evaluations', v_evaluations);
END $function$

