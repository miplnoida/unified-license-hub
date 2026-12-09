-- Prudential detection (PRU-12, PRU-13, PRU-17, PRU-18, PRU-28), 2026-12-07. No business rows are changed.
-- Rollback: .lovable/reviews/returns-prudential-fix/0095-detection.ROLLBACK.sql
--
-- PRU-13  The canonical engine handled only >= and <= ('between' never breached). One shared rule now
--         evaluates every comparator, with the same meaning as the legacy engine (the comparator states the
--         required condition; a breach is a failure of it).
-- PRU-12  Each daily run re-inserted identical breaches and re-notified them. A re-run now carries an
--         identical breach forward to the new run instead of inserting a copy.
-- PRU-17  Once a filing has an accepted version, a newer unaccepted version is not evaluated.
-- PRU-18  A new breach opens one escalation for a supervisory decision; supervisory actions are unique per
--         open source record.
-- PRU-28  Early-warning notices now fire for the engine's warn / amber level.

ALTER TABLE public.prudential_thresholds DROP CONSTRAINT IF EXISTS prudential_thresholds_comparator_check;
ALTER TABLE public.prudential_thresholds ADD CONSTRAINT prudential_thresholds_comparator_check
  CHECK (comparator = ANY (ARRAY['>=','<=','>','<','=','between','outside']));

CREATE OR REPLACE FUNCTION public.prudential_breach_level(
  _value numeric, _comparator text, _warn numeric, _breach numeric, _upper numeric)
RETURNS text LANGUAGE sql IMMUTABLE SET search_path = public AS $$
  -- The comparator expresses the REQUIRED condition; a limit fails when the value does not meet it.
  -- between: required limit <= value <= upper; outside: required value outside [limit, upper].
  WITH fails AS (
    SELECT lim, CASE
      WHEN _value IS NULL OR lim IS NULL THEN false
      WHEN _comparator = '>=' THEN _value < lim
      WHEN _comparator = '>'  THEN _value <= lim
      WHEN _comparator = '<=' THEN _value > lim
      WHEN _comparator = '<'  THEN _value >= lim
      WHEN _comparator = '='  THEN _value <> lim
      WHEN _comparator = 'between' THEN _upper IS NOT NULL AND (_value < lim OR _value > _upper)
      WHEN _comparator = 'outside' THEN _upper IS NOT NULL AND _value >= lim AND _value <= _upper
      ELSE false END AS failed
      FROM (VALUES (_breach), (_warn)) AS t(lim)
  )
  SELECT CASE
    WHEN (SELECT failed FROM fails WHERE lim IS NOT DISTINCT FROM _breach LIMIT 1) AND _breach IS NOT NULL THEN 'breach'
    WHEN (SELECT failed FROM fails WHERE lim IS NOT DISTINCT FROM _warn LIMIT 1) AND _warn IS NOT NULL THEN 'warn'
  END;
$$;
GRANT EXECUTE ON FUNCTION public.prudential_breach_level(numeric, text, numeric, numeric, numeric) TO authenticated, service_role;

DROP FUNCTION IF EXISTS public.prudential_resolve_threshold(text, uuid, date);
CREATE FUNCTION public.prudential_resolve_threshold(
  _metric_code text, _sector_id uuid, _as_of date
) RETURNS TABLE (
  threshold_id uuid, label text, comparator text, warn_value numeric,
  breach_value numeric, unit text, threshold_version integer, upper_value numeric
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
  SELECT t.id, t.label,
         COALESCE(tv.comparator, t.comparator),
         COALESCE(tv.warn_value, t.warn_value),
         COALESCE(tv.breach_value, t.breach_value),
         COALESCE(tv.unit, t.unit),
         COALESCE(tv.version, t.current_version, 1),
         COALESCE(tv.upper_value, t.upper_value)
    FROM public.prudential_thresholds t
    LEFT JOIN public.prudential_threshold_versions tv
           ON tv.threshold_id = t.id
          AND (tv.effective_from IS NULL OR tv.effective_from <= _as_of)
          AND (tv.effective_to IS NULL OR tv.effective_to >= _as_of)
   WHERE t.is_active
     AND t.metric_key = _metric_code
     AND (t.sector_id IS NULL OR t.sector_id = _sector_id)
     AND (t.effective_from IS NULL OR t.effective_from <= _as_of)
     AND (t.effective_to IS NULL OR t.effective_to >= _as_of)
   ORDER BY (t.sector_id IS NULL), tv.effective_from DESC NULLS LAST, tv.version DESC NULLS LAST
   LIMIT 1;
$fn$;
REVOKE ALL ON FUNCTION public.prudential_resolve_threshold(text, uuid, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_resolve_threshold(text, uuid, date) TO authenticated, service_role;

-- PRU-17 accepted figures win; PRU-13 every comparator via prudential_breach_level; PRU-12 a re-run carries an identical breach forward instead of inserting a duplicate (no repeat notification); PRU-18 a new breach opens one escalation for supervisory decision.
-- (based on supabase/migrations/20260820185926_79e0ca0a-01de-4ef1-86df-2ff690a0b8e9.sql)
CREATE OR REPLACE FUNCTION public._prudential_canonical_detect_run(
  _return_filing_version_id uuid, _trigger_kind text DEFAULT 'manual', _actor uuid DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $fn$
DECLARE
  v record; v_run_id uuid; v_sector uuid; v_period_end date; v_actor uuid;
  m record; th record; rule record; v_level text;
  v_metrics int := 0; v_thresholds int := 0; v_breaches int := 0; v_warnings int := 0; v_ewi int := 0;
  v_distance numeric; v_prev numeric; v_change numeric; v_breach_periods int;
  v_evaluations jsonb := '[]'::jsonb; v_config jsonb; v_summary jsonb; v_existing uuid;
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
  -- PRU-17: once a filing has an accepted version, only the accepted figures are evaluated.
  IF v.version_status <> 'ACCEPTED' AND EXISTS (
       SELECT 1 FROM public.return_filings f0
        WHERE f0.id = v.filing_id AND f0.accepted_version_id IS NOT NULL AND f0.accepted_version_id <> v.version_id) THEN
    RETURN jsonb_build_object('success', false, 'skipped', true, 'filing_reference', v.filing_reference,
      'reason', 'This filing has an accepted version; detection uses the accepted figures');
  END IF;

  SELECT sector_id INTO v_sector FROM public.licensees WHERE id = v.entity_id;
  v_period_end := COALESCE(v.period_end, CURRENT_DATE);

  SELECT jsonb_build_object(
           'thresholds', COALESCE((
             SELECT jsonb_agg(jsonb_build_object('metric_key', t.metric_key, 'comparator', t.comparator,
                                                 'warn_value', t.warn_value, 'breach_value', t.breach_value,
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
     trigger_kind, triggered_by, status, config_snapshot)
  VALUES (v.entity_id, v.filing_id, v.version_id, v.reporting_period_id, v_period_end,
          COALESCE(_trigger_kind, 'manual'), v_actor, 'RUNNING', v_config)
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

    v_level := public.prudential_breach_level(m.value_numeric, th.comparator, th.warn_value, th.breach_value, th.upper_value);

    v_evaluations := v_evaluations || jsonb_build_object(
      'metric', m.metric_code, 'value', m.value_numeric, 'comparator', th.comparator,
      'warn_value', th.warn_value, 'breach_value', th.breach_value,
      'threshold_version', th.threshold_version, 'outcome', COALESCE(v_level, 'within_tolerance'));

    v_existing := NULL;
    IF v_level IS NOT NULL THEN
      SELECT b0.id INTO v_existing FROM public.return_threshold_breaches b0
       WHERE b0.return_filing_version_id = v.version_id
         AND b0.regulatory_metric_id = m.regulatory_metric_id
         AND b0.level = v_level
         AND b0.threshold_version IS NOT DISTINCT FROM th.threshold_version
         AND b0.detection_source = 'CANONICAL_ENGINE'
       ORDER BY b0.detected_at DESC LIMIT 1;
    END IF;

    IF v_level IS NOT NULL AND v_existing IS NOT NULL THEN
      UPDATE public.return_threshold_breaches SET detection_run_id = v_run_id WHERE id = v_existing;
    ELSIF v_level IS NOT NULL THEN
      INSERT INTO public.return_threshold_breaches
        (return_id, metric_key, level, value, threshold_value, comparator, detected_at, notified,
         risk_level, threshold_version, entity_id, return_filing_id, return_filing_version_id,
         reporting_period_id, regulatory_metric_id, detection_source, detection_run_id, evidence)
      VALUES (NULL, m.metric_code, v_level, m.value_numeric, th.breach_value, th.comparator, now(), false,
              CASE WHEN v_level = 'breach' THEN 'red' ELSE 'amber' END,
              th.threshold_version, v.entity_id, v.filing_id, v.version_id,
              v.reporting_period_id, m.regulatory_metric_id, 'CANONICAL_ENGINE', v_run_id,
              jsonb_build_object('engine_version', 'a2.canonical.v1', 'metric_code', m.metric_code,
                                 'metric_name', m.metric_name, 'metric_value_id', m.metric_value_id,
                                 'value', m.value_numeric, 'unit', COALESCE(th.unit, m.metric_unit),
                                 'comparator', th.comparator, 'warn_value', th.warn_value,
                                 'breach_value', th.breach_value, 'threshold_id', th.threshold_id,
                                 'threshold_label', th.label, 'threshold_version', th.threshold_version,
                                 'filing_reference', v.filing_reference, 'period_label', v.period_label,
                                 'period_end', v_period_end, 'source_kind', m.source_kind))
      ON CONFLICT DO NOTHING
      RETURNING id INTO v_existing;

      IF v_level = 'breach' THEN v_breaches := v_breaches + 1; ELSE v_warnings := v_warnings + 1; END IF;

      -- PRU-18: a new breach is put in front of supervisors once per institution, metric and period.
      IF v_level = 'breach' AND v_existing IS NOT NULL AND NOT EXISTS (
           SELECT 1 FROM public.prudential_escalations e
            WHERE e.entity_id = v.entity_id AND e.escalation_type = 'threshold_breach'
              AND e.status IN ('open','under_review')
              AND e.evidence->>'metric_code' = m.metric_code
              AND e.evidence->>'reporting_period_id' = v.reporting_period_id::text) THEN
        INSERT INTO public.prudential_escalations(entity_id, related_type, related_id, escalation_type,
            reason, evidence, status, priority)
        VALUES (v.entity_id, 'return', v.filing_id, 'threshold_breach',
                m.metric_name || ' breached its prudential limit in ' || COALESCE(v.period_label, 'the period')
                  || ': decide the supervisory response',
                jsonb_build_object('breach_id', v_existing, 'metric_code', m.metric_code,
                                   'value', m.value_numeric, 'breach_value', th.breach_value,
                                   'reporting_period_id', v.reporting_period_id,
                                   'filing_reference', v.filing_reference),
                'open', 'high');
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
                                     'engine_version', 'a2.canonical.v1'), now(),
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
                                       'engine_version', 'a2.canonical.v1'), now(),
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
           AND b.detection_run_id = (
             SELECT r.id FROM public.prudential_detection_runs r
              WHERE r.return_filing_version_id = b.return_filing_version_id
              ORDER BY r.started_at DESC NULLS LAST LIMIT 1);

        IF v_breach_periods >= COALESCE((rule.params->>'min_breaches')::int, 2) THEN
          INSERT INTO public.prudential_ewi_alerts
            (entity_id, rule_id, rule_code, rule_version, period_end, metric_key, severity, evidence, executed_at,
             detection_source, detection_run_id, return_filing_id, return_filing_version_id,
             reporting_period_id, regulatory_metric_id)
          VALUES (v.entity_id, rule.id, rule.code, rule.version, v_period_end, m.metric_code, rule.severity,
                  jsonb_build_object('rule_type', rule.rule_type, 'params', rule.params,
                                     'breach_periods', v_breach_periods,
                                     'filing_reference', v.filing_reference,
                                     'engine_version', 'a2.canonical.v1'), now(),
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
         result = jsonb_build_object('evaluations', v_evaluations), completed_at = now()
   WHERE id = v_run_id;

  v_summary := jsonb_build_object('entity_id', v.entity_id, 'filing_reference', v.filing_reference,
                                  'period_end', v_period_end, 'metrics_evaluated', v_metrics,
                                  'breaches', v_breaches, 'warnings', v_warnings, 'ewi', v_ewi,
                                  'trigger_kind', COALESCE(_trigger_kind, 'manual'),
                                  'engine_version', 'a2.canonical.v1');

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
                               'engine_version', 'a2.canonical.v1'));
  END IF;

  RETURN jsonb_build_object('success', true, 'run_id', v_run_id, 'entity_id', v.entity_id,
    'filing_reference', v.filing_reference, 'period_end', v_period_end,
    'metrics_evaluated', v_metrics, 'thresholds_resolved', v_thresholds,
    'breaches_created', v_breaches, 'warnings_created', v_warnings,
    'ewi_created', v_ewi, 'evaluations', v_evaluations);
END $fn$;

-- PRU-28: the engine writes level warn / risk amber; the early-warning notice matched only "warning".
-- (based on supabase/migrations/20260823111017_1ba029a4-55e5-43b8-845b-c47b2d2dc2cd.sql)
CREATE OR REPLACE FUNCTION public.trg_return_threshold_breach_notification()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE
  rf public.returns_filed%ROWTYPE;
  v_payload jsonb;
  v_group integer;
  v_entity uuid;
  v_licensee uuid;
  v_sector uuid;
  v_entity_name text;
  v_cta text;
BEGIN
  IF NEW.return_id IS NOT NULL THEN
    SELECT * INTO rf FROM public.returns_filed WHERE id = NEW.return_id;
  END IF;

  v_entity   := COALESCE(NEW.entity_id, rf.entity_id);
  v_licensee := COALESCE(rf.on_behalf_of_licensee_id, v_entity);
  v_sector   := rf.sector_id;

  IF v_sector IS NULL AND v_entity IS NOT NULL THEN
    SELECT l.sector_id, l.name INTO v_sector, v_entity_name
      FROM public.licensees l WHERE l.id = v_entity;
  ELSIF v_entity IS NOT NULL THEN
    SELECT l.name INTO v_entity_name FROM public.licensees l WHERE l.id = v_entity;
  END IF;

  v_cta := CASE
    WHEN NEW.return_filing_id IS NOT NULL THEN '/returns/filings/' || NEW.return_filing_id
    WHEN NEW.return_id IS NOT NULL THEN '/returns/' || NEW.return_id
    ELSE NULL
  END;

  v_payload := jsonb_build_object(
    'breach_id', NEW.id,
    'return_id', NEW.return_id,
    'return_filing_id', NEW.return_filing_id,
    'return_filing_version_id', NEW.return_filing_version_id,
    'reporting_period_id', NEW.reporting_period_id,
    'metric_key', NEW.metric_key,
    'level', NEW.level,
    'value', NEW.value,
    'threshold_value', NEW.threshold_value,
    'risk_level', NEW.risk_level,
    'entity_id', v_entity,
    'entity_name', v_entity_name,
    'licensee_id', v_licensee,
    'sector_id', v_sector,
    'cta_url', v_cta,
    'cta_label', 'Open return');

  PERFORM public.notification_enqueue_event('prudential_breach_detected', 'return',
    COALESCE(NEW.return_id, NEW.return_filing_id), v_payload, NEW.id::text);

  IF coalesce(NEW.risk_level,'') IN ('medium','low','amber') OR coalesce(NEW.level,'') IN ('warn','warning') THEN
    PERFORM public.notification_enqueue_event('prudential.early_warning_triggered', 'return',
      COALESCE(NEW.return_id, NEW.return_filing_id), v_payload, NEW.id::text);
  END IF;

  IF v_entity IS NOT NULL THEN
    SELECT count(*) INTO v_group FROM public.entity_relationships
     WHERE entity_id = v_entity AND coalesce(status,'active') = 'active';
    IF coalesce(v_group,0) > 0 THEN
      PERFORM public.notification_enqueue_event('prudential.group_contagion_alert', 'return',
        COALESCE(NEW.return_id, NEW.return_filing_id),
        v_payload || jsonb_build_object('related_entity_count', v_group), NEW.id::text);
    END IF;
  END IF;

  RETURN NEW;
END $$;

-- PRU-18: one open supervisory action per source record.
-- (based on supabase/migrations/20260823133432_3333f6a3-974b-4652-b9dc-7a54e5de06c5.sql)
CREATE OR REPLACE FUNCTION public.prudential_action_issue(_entity_id uuid, _action_type text, _title text, _description text DEFAULT NULL::text, _severity text DEFAULT 'medium'::text, _due_date date DEFAULT NULL::date, _assigned_to uuid DEFAULT NULL::uuid, _source_type text DEFAULT 'manual'::text, _source_id uuid DEFAULT NULL::uuid, _evidence_required boolean DEFAULT false, _entity_contact text DEFAULT NULL::text, _response_due_at timestamp with time zone DEFAULT NULL::timestamp with time zone, _breach_after_days integer DEFAULT NULL::integer, _entity_owner_user_id uuid DEFAULT NULL::uuid)
 RETURNS prudential_actions
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_row public.prudential_actions;
BEGIN
  PERFORM public.prudential_enforce('initiate_supervisory_action', _entity_id);
  IF _entity_id IS NULL OR _action_type IS NULL OR _title IS NULL THEN
    RAISE EXCEPTION 'entity, action type and title are required' USING ERRCODE='22023';
  END IF;
  PERFORM public.prudential_require_rationale(_description, 10, 'action description');
  IF _source_id IS NOT NULL AND EXISTS (
       SELECT 1 FROM public.prudential_actions a
        WHERE a.source_type = COALESCE(_source_type, 'manual') AND a.source_id = _source_id
          AND a.status NOT IN ('completed','waived','cancelled')) THEN
    RAISE EXCEPTION 'An open supervisory action already exists for this item' USING ERRCODE = '23505';
  END IF;
  INSERT INTO public.prudential_actions(
    entity_id, action_type, title, description, severity, due_date, assigned_to,
    source_type, source_id, evidence_required, entity_contact, response_due_at,
    breach_after_days, entity_owner_user_id, status, created_by)
  VALUES (_entity_id, _action_type, _title, _description, COALESCE(_severity,'medium'), _due_date, _assigned_to,
    COALESCE(_source_type,'manual'), _source_id, COALESCE(_evidence_required,false), _entity_contact, _response_due_at,
    COALESCE(_breach_after_days, 7), _entity_owner_user_id, 'open', auth.uid())
  RETURNING * INTO v_row;
  PERFORM public.prudential_audit_event('prudential_action_issued','prudential_action',v_row.id,
    NULL, to_jsonb(v_row), jsonb_build_object('entity_id',_entity_id,'source_type',_source_type,'source_id',_source_id), _description, 'CREATE');
  RETURN v_row;
END; $function$;

