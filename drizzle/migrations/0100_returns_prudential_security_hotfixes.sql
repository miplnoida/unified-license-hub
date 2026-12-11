-- Fix 1 of 12: returns and prudential security hotfixes (RET-09, RET-10, PRU-09, PRU-26). No business rows change.

-- RET-09: staff reading of returns needs an internal account with no external role.

CREATE OR REPLACE FUNCTION public.returns_can_view_filing_scope(_entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(auth.uid())
      OR (public.sec_is_internal_user(auth.uid())
          AND NOT public.has_external_role(auth.uid())
          AND public.has_permission(auth.uid(),'returns_management','view'))
      OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view');
$function$
;

CREATE OR REPLACE FUNCTION public.returns_filing_metrics_display(_filing_id uuid, _mode text DEFAULT 'AS_REPORTED'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid(); f record; v_mode text := upper(btrim(COALESCE(_mode,'AS_REPORTED')));
  v_target text; v_reg uuid; v_at date; v_rows jsonb := '[]'::jsonb; v_incomplete int := 0;
  r record; v_val numeric; v_status text; v_prov text; v_monprov text;
  v_cfg public.monetary_configs; v_conv jsonb;
BEGIN
  IF v_mode NOT IN ('AS_REPORTED','REGULATOR_BASE','CONSOLIDATED_REPORTING') THEN
    RAISE EXCEPTION 'RETURN_DISPLAY_MODE_INVALID' USING ERRCODE = '22023';
  END IF;

  SELECT fi.*, p.period_end INTO f
    FROM public.return_filings fi
    JOIN public.reporting_periods p ON p.id = fi.reporting_period_id
   WHERE fi.id = _filing_id;
  IF f.id IS NULL THEN
    RAISE EXCEPTION 'RETURN_FILING_NOT_FOUND' USING ERRCODE = 'P0002';
  END IF;

  IF NOT (public.is_super_admin(v_uid)
          OR (public.sec_is_internal_user(v_uid)
              AND NOT public.has_external_role(v_uid)
              AND public.has_permission(v_uid,'returns_management','view'))
          OR public.returns_can_view_filing_scope(f.entity_id)) THEN
    RAISE EXCEPTION 'RETURN_FILING_FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  -- Never re-resolve today's regulator body, officer assignment or currency
  -- for a filing that already carries its own provenance.
  v_reg := f.regulator_id;
  v_prov := CASE WHEN v_reg IS NULL THEN 'DATA_REMEDIATION_REQUIRED' ELSE 'FILING_SNAPSHOT' END;
  v_at := COALESCE(f.currency_as_of, f.period_end, CURRENT_DATE);
  v_monprov := 'NOT_REQUIRED';

  IF v_mode <> 'AS_REPORTED' AND v_reg IS NOT NULL THEN
    -- The monetary configuration of record is the one snapshotted on the
    -- filing, and it must belong to the filing's own regulator body.
    SELECT * INTO v_cfg FROM public.monetary_configs
     WHERE id = f.monetary_config_id AND regulator_id = v_reg;
    IF v_cfg.id IS NOT NULL THEN
      v_monprov := 'FILING_SNAPSHOT';
    ELSE
      BEGIN
        v_cfg := public.monetary_config_resolve_strict(v_reg);
        v_monprov := 'REGULATOR_CONFIG';
      EXCEPTION WHEN OTHERS THEN
        v_cfg := NULL; v_monprov := 'CONFIGURATION_REQUIRED';
      END;
    END IF;
  END IF;

  v_target := CASE
    WHEN v_mode = 'AS_REPORTED' THEN f.reporting_currency
    WHEN v_reg IS NULL OR v_cfg.id IS NULL THEN NULL
    WHEN v_mode = 'REGULATOR_BASE' THEN v_cfg.base_currency
    ELSE COALESCE(v_cfg.reporting_currency, v_cfg.base_currency) END;

  FOR r IN
    SELECT rm.code, rm.name, rm.unit, v.value_numeric
      FROM public.return_metric_values v
      JOIN public.return_filing_versions ver ON ver.id = v.return_filing_version_id
      JOIN public.regulatory_metrics rm ON rm.id = v.regulatory_metric_id
     WHERE ver.return_filing_id = _filing_id
     ORDER BY rm.code
  LOOP
    v_val := NULL; v_status := 'OK';
    IF r.value_numeric IS NULL THEN
      v_status := 'NOT_REPORTED';
    ELSIF v_target IS NULL OR f.reporting_currency IS NULL THEN
      v_status := 'UNCONVERTED';
    ELSIF v_target = f.reporting_currency THEN
      v_val := r.value_numeric;
    ELSE
      BEGIN
        v_conv := public.fx_convert(r.value_numeric, f.reporting_currency, v_target, v_at, v_reg, NULL);
        v_val := (v_conv->>'target_amount')::numeric;
      EXCEPTION WHEN OTHERS THEN
        v_val := NULL; v_status := 'UNCONVERTED';
      END;
      IF v_val IS NULL THEN v_status := 'UNCONVERTED'; END IF;
    END IF;

    IF v_status = 'UNCONVERTED' THEN v_incomplete := v_incomplete + 1; END IF;

    v_rows := v_rows || jsonb_build_object(
      'code', r.code, 'name', r.name, 'unit', r.unit,
      'as_reported', r.value_numeric,
      'as_reported_currency', f.reporting_currency,
      'display_currency', v_target,
      'display_value', v_val,
      'status', v_status);
  END LOOP;

  RETURN jsonb_build_object(
    'ok', true, 'filing_id', _filing_id, 'mode', v_mode,
    'filing_currency', f.reporting_currency,
    'regulator_id', v_reg,
    'regulator_source', f.regulator_source,
    'regulator_provenance', v_prov,
    'monetary_config_id', CASE WHEN v_cfg.id IS NOT NULL THEN v_cfg.id ELSE f.monetary_config_id END,
    'monetary_provenance', v_monprov,
    'display_currency', v_target,
    'fx_as_of', v_at,
    'mixed_currency', (v_target IS DISTINCT FROM f.reporting_currency),
    'incomplete_count', v_incomplete,
    'summable', (v_incomplete = 0 AND v_target IS NOT NULL),
    'metrics', v_rows);
END $function$
;

CREATE OR REPLACE FUNCTION public.returns_filing_detail(_filing_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE f record; v_result jsonb; v_current uuid;
BEGIN
  SELECT * INTO f FROM public.return_filings WHERE id = _filing_id;
  IF f.id IS NULL THEN RAISE EXCEPTION 'Filing not found'; END IF;
  IF NOT (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view'))
          OR public.entity_membership_capability(auth.uid(), f.entity_id, 'returns.view')) THEN
    RAISE EXCEPTION 'Not authorised to view this filing' USING ERRCODE='42501';
  END IF;

  SELECT ver.id INTO v_current
    FROM public.return_filing_versions ver
   WHERE ver.return_filing_id = f.id
   ORDER BY ver.version_number DESC LIMIT 1;

  SELECT jsonb_build_object(
    'filing', to_jsonb(f),
    'entity_name', (SELECT l.name FROM public.licensees l WHERE l.id = f.entity_id),
    'definition', (SELECT to_jsonb(d) FROM public.return_definitions d WHERE d.id = f.return_definition_id),
    'period', (SELECT to_jsonb(p) FROM public.reporting_periods p WHERE p.id = f.reporting_period_id),
    'versions', (SELECT COALESCE(jsonb_agg(to_jsonb(ver) ORDER BY ver.version_number DESC), '[]'::jsonb)
                   FROM public.return_filing_versions ver WHERE ver.return_filing_id = f.id),
    'forms', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                    'id', r.id, 'form_template_id', r.form_template_id,
                    'form_version_id', r.form_version_id, 'template_name', t.name,
                    'form_version', fv.version, 'is_required', r.is_required,
                    'sequence', r.sequence, 'tab_name', r.tab_name,
                    'form_response_id', r.form_response_id,
                    'completion_status', r.completion_status,
                    'return_filing_version_id', r.return_filing_version_id) ORDER BY r.sequence), '[]'::jsonb)
                 FROM public.return_filing_form_requirements r
                 LEFT JOIN public.form_templates t ON t.id = r.form_template_id
                 LEFT JOIN public.form_versions fv ON fv.id = r.form_version_id
                WHERE r.return_filing_version_id = v_current),
    'metrics', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                    'code', m.code, 'name', m.name, 'unit', m.unit,
                    'value_numeric', mv.value_numeric, 'value_text', mv.value_text,
                    'availability', mv.availability, 'availability_reason', mv.availability_reason,
                    'source_kind', mv.source_kind,
                    'calculation_inputs', mv.calculation_inputs) ORDER BY m.code), '[]'::jsonb)
                  FROM public.return_metric_values mv
                  JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
                 WHERE mv.return_filing_version_id = v_current),
    'findings', (SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.severity, r.detected_at), '[]'::jsonb)
                   FROM public.return_filing_validation_results r WHERE r.return_filing_id = f.id),
    'requests', (SELECT COALESCE(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC), '[]'::jsonb)
                   FROM public.return_filing_requests q WHERE q.return_filing_id = f.id)
  ) INTO v_result;
  RETURN v_result;
END $function$
;

CREATE OR REPLACE FUNCTION public.returns_filing_queue(_status text DEFAULT NULL::text, _entity_id uuid DEFAULT NULL::uuid, _limit integer DEFAULT 200)
 RETURNS TABLE(filing_id uuid, filing_reference text, entity_id uuid, entity_name text, definition_code text, definition_name text, frequency text, period_label text, period_end date, due_date date, status text, current_version_number integer, current_version_id uuid, submitted_at timestamp with time zone, is_overdue boolean, days_late integer, blocking_errors bigint, open_requests bigint)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT f.id, f.filing_reference, f.entity_id, l.name, d.code, d.name, o.frequency,
         p.period_label, p.period_end, p.due_date, f.status, f.current_version_number,
         (SELECT v.id FROM public.return_filing_versions v
           WHERE v.return_filing_id = f.id ORDER BY v.version_number DESC LIMIT 1),
         f.submitted_at,
         (f.status NOT IN ('ACCEPTED','WITHDRAWN') AND p.due_date < CURRENT_DATE),
         GREATEST(0, (COALESCE(f.submitted_at::date, CURRENT_DATE) - p.due_date)),
         (SELECT count(*) FROM public.return_filing_validation_results r
           WHERE r.return_filing_id = f.id AND r.is_blocking),
         (SELECT count(*) FROM public.return_filing_requests rq
           WHERE rq.return_filing_id = f.id AND rq.status = 'OPEN')
    FROM public.return_filings f
    JOIN public.reporting_periods p ON p.id = f.reporting_period_id
    JOIN public.entity_reporting_obligations o ON o.id = f.entity_reporting_obligation_id
    JOIN public.return_definitions d ON d.id = f.return_definition_id
    LEFT JOIN public.licensees l ON l.id = f.entity_id
   WHERE (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view'))
          OR public.entity_membership_capability(auth.uid(), f.entity_id, 'returns.view'))
     AND (_status IS NULL OR f.status = _status)
     AND (_entity_id IS NULL OR f.entity_id = _entity_id)
   ORDER BY p.due_date DESC
   LIMIT LEAST(COALESCE(_limit, 200), 500);
$function$
;

CREATE OR REPLACE FUNCTION public.returns_metric_series(_entity_id uuid, _metric_codes text[] DEFAULT NULL::text[], _limit integer DEFAULT 24)
 RETURNS TABLE(metric_code text, metric_name text, unit text, period_label text, period_end date, value_numeric numeric, availability text, source_kind text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT m.code, m.name, m.unit, p.period_label, p.period_end,
         mv.value_numeric, mv.availability, mv.source_kind
    FROM public.return_metric_values mv
    JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
    JOIN public.reporting_periods p ON p.id = mv.reporting_period_id
    JOIN public.return_filing_versions v ON v.id = mv.return_filing_version_id
   WHERE mv.entity_id = _entity_id
     AND v.status IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','SUPERSEDED')
     AND (_metric_codes IS NULL OR m.code = ANY(_metric_codes))
     AND (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view'))
          OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view'))
   ORDER BY m.code, p.period_end DESC
   LIMIT GREATEST(COALESCE(_limit, 24), 1) * 40;
$function$
;

CREATE OR REPLACE FUNCTION public.returns_entity_calendar(_entity_id uuid)
 RETURNS TABLE(obligation_id uuid, period_id uuid, definition_code text, definition_name text, frequency text, period_label text, period_start date, period_end date, due_date date, period_status text, filing_id uuid, filing_reference text, filing_status text, current_version_id uuid, is_overdue boolean, days_remaining integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT o.id, p.id, d.code, d.name, o.frequency, p.period_label, p.period_start,
         p.period_end, p.due_date, p.status, f.id, f.filing_reference, f.status,
         (SELECT v.id FROM public.return_filing_versions v
           WHERE v.return_filing_id = f.id ORDER BY v.version_number DESC LIMIT 1),
         (p.due_date < CURRENT_DATE AND COALESCE(f.status,'DRAFT') NOT IN ('ACCEPTED','SUBMITTED','UNDER_REVIEW')),
         (p.due_date - CURRENT_DATE)
    FROM public.entity_reporting_obligations o
    JOIN public.reporting_periods p ON p.entity_reporting_obligation_id = o.id
    JOIN public.return_definitions d ON d.id = o.return_definition_id
    LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
   WHERE o.entity_id = _entity_id
     AND o.status = 'ACTIVE'
     AND (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view'))
          OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view'))
   ORDER BY p.due_date DESC
   LIMIT 300;
$function$
;

CREATE OR REPLACE FUNCTION public.returns_new_return_options(_entity_id uuid)
 RETURNS TABLE(sector_id uuid, sector_name text, reporting_year integer, definition_id uuid, definition_code text, definition_name text, frequency text, obligation_id uuid, period_id uuid, period_label text, period_start date, period_end date, due_date date, period_status text, filing_id uuid, filing_reference text, filing_status text, current_version_id uuid, is_overdue boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH allowed AS (
    SELECT (public.is_super_admin(auth.uid())
            OR (public.sec_is_internal_user(auth.uid())
                AND NOT public.has_external_role(auth.uid())
                AND public.has_permission(auth.uid(),'returns_management','view'))
            OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view')) AS ok
  ),
  eligible AS (
    -- Canonical licence entitlement resolver: only sectors of licences that
    -- currently permit new regulated activity, resolved through the alias map.
    SELECT DISTINCT
      e.sector_id,
      public.sector_effective_id(e.sector_id) AS effective_sector_id,
      e.sub_sector_id
    FROM public.entity_license_entitlements(_entity_id) e
    WHERE e.is_eligible_for_new_activity
      AND e.sector_id IS NOT NULL
  ),
  obligations AS (
    SELECT o.id AS obligation_id,
           o.return_definition_id,
           o.frequency,
           r.sector_id AS rule_sector_id,
           r.sub_sector_id AS rule_sub_sector_id
      FROM public.entity_reporting_obligations o
      LEFT JOIN public.reporting_obligation_rules r ON r.id = o.source_rule_id
     WHERE o.entity_id = _entity_id
       AND o.status = 'ACTIVE'
  ),
  scoped AS (
    -- Obligations carrying a sector rule must match an eligible licensed sector.
    SELECT ob.obligation_id, ob.return_definition_id, ob.frequency,
           el.sector_id, ob.rule_sub_sector_id AS sub_sector_id
      FROM obligations ob
      JOIN eligible el
        ON public.sector_effective_id(ob.rule_sector_id) = el.effective_sector_id
     WHERE ob.rule_sector_id IS NOT NULL
    UNION ALL
    -- Legacy obligations without a sector rule are attributed to the entity's
    -- eligible licensed sector(s) so nothing currently filable disappears.
    SELECT ob.obligation_id, ob.return_definition_id, ob.frequency,
           el.sector_id, NULL::uuid
      FROM obligations ob
      CROSS JOIN eligible el
     WHERE ob.rule_sector_id IS NULL
  )
  SELECT s.sector_id,
         sec.name,
         EXTRACT(YEAR FROM p.period_end)::int,
         d.id, d.code, d.name,
         COALESCE(s.frequency, d.frequency),
         s.obligation_id,
         p.id, p.period_label, p.period_start, p.period_end, p.due_date, p.status,
         f.id, f.filing_reference, f.status,
         (SELECT v.id FROM public.return_filing_versions v
           WHERE v.return_filing_id = f.id ORDER BY v.version_number DESC LIMIT 1),
         (p.due_date < CURRENT_DATE
          AND COALESCE(f.status,'DRAFT') NOT IN ('ACCEPTED','SUBMITTED','UNDER_REVIEW'))
    FROM scoped s
    JOIN public.return_definitions d ON d.id = s.return_definition_id
    JOIN public.reporting_periods p ON p.entity_reporting_obligation_id = s.obligation_id
    LEFT JOIN public.sectors sec ON sec.id = s.sector_id
    LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
   WHERE (SELECT ok FROM allowed)
     AND COALESCE(p.status,'OPEN') <> 'WAIVED'
     AND public.returns_entitlement_ok(auth.uid(), _entity_id, s.sector_id, s.sub_sector_id)
   ORDER BY 3 DESC, d.name, p.period_start;
$function$
;

ALTER POLICY return_filing_evidence_read ON public.return_filing_evidence
  USING (public.is_super_admin(auth.uid()) OR public.returns_can_view_filing_scope(entity_id));

ALTER POLICY return_filing_extensions_read ON public.return_filing_extensions
  USING (public.is_super_admin(auth.uid()) OR public.returns_can_view_filing_scope(entity_id));

ALTER POLICY return_overdue_events_read ON public.return_overdue_events
  USING (public.is_super_admin(auth.uid()) OR public.returns_can_view_filing_scope(entity_id));

-- RET-10: validation recalculates only unsealed versions, for an authorised preparer or reviewer.
CREATE OR REPLACE FUNCTION public.returns_validate_filing(_version_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v record; v_errors int; v_warnings int; v_rows int; v_uid uuid := auth.uid();
BEGIN
  SELECT v2.id, v2.status, v2.return_filing_id, f.entity_id INTO v
    FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;

  -- Sealed versions are never recalculated: return what is on record.
  IF v.status NOT IN ('DRAFT','CORRECTION_REQUESTED') THEN
    IF NOT public.returns_can_view_filing_scope(v.entity_id) THEN
      RAISE EXCEPTION 'Not authorised to view this filing' USING ERRCODE = '42501';
    END IF;
    SELECT count(*) FILTER (WHERE severity = 'ERROR'), count(*) FILTER (WHERE severity = 'WARNING'), count(*)
      INTO v_errors, v_warnings, v_rows
      FROM public.return_filing_validation_results WHERE return_filing_version_id = _version_id;
    RETURN jsonb_build_object('errors', v_errors, 'warnings', v_warnings,
                              'can_submit', v_errors = 0,
                              'sealed', true, 'results_on_record', v_rows > 0);
  END IF;

  -- Unsealed versions: only someone who may file, prepare or review this institution's return.
  IF NOT (public.is_super_admin(v_uid)
          OR public.returns_can_file(v.entity_id)
          OR public.returns_can_prepare(v.entity_id)
          OR (public.sec_is_internal_user(v_uid)
              AND NOT public.has_external_role(v_uid)
              AND public.has_permission(v_uid,'returns_management','review'))) THEN
    RAISE EXCEPTION 'Not authorised to validate this filing' USING ERRCODE = '42501';
  END IF;

  DELETE FROM public.return_filing_validation_results WHERE return_filing_version_id = _version_id;

  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope,
    form_template_id, message, is_blocking)
  SELECT v.return_filing_id, _version_id, 'ERROR', 'REQUIRED_FORM_INCOMPLETE', 'FORM',
         r.form_template_id,
         'A required part of this return has not been completed: ' || COALESCE(t.name, 'form'), true
    FROM public.return_filing_form_requirements r
    LEFT JOIN public.form_templates t ON t.id = r.form_template_id
   WHERE r.return_filing_version_id = _version_id
     AND r.is_required AND (r.form_response_id IS NULL OR r.completion_status <> 'COMPLETED');

  -- Configured financial rules (e.g. balance sheet accounting equation)
  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope,
    form_template_id, message, is_blocking)
  SELECT v.return_filing_id, _version_id, e.severity, e.rule_code, 'FORM',
         e.form_template_id,
         replace(replace(replace(e.message_template,
           '{lhs}', to_char(e.lhs, 'FM999,999,999,999,990.00')),
           '{rhs}', to_char(e.rhs, 'FM999,999,999,999,990.00')),
           '{diff}', to_char(abs(e.lhs - e.rhs), 'FM999,999,999,999,990.00')),
         e.is_blocking
    FROM (
      SELECT rule.rule_code, rule.severity, rule.is_blocking, rule.message_template,
             r.form_template_id,
             COALESCE(public.returns_parse_numeric(resp.response_data->>rule.lhs_field), 0) AS lhs,
             COALESCE((
               SELECT sum(COALESCE(public.returns_parse_numeric(resp.response_data->>fk), 0))
                 FROM unnest(rule.rhs_fields) AS fk
             ), 0) AS rhs,
             rule.tolerance
        FROM public.return_filing_form_requirements r
        JOIN public.return_form_validation_rules rule
          ON rule.form_template_id = r.form_template_id AND rule.is_active
        JOIN public.form_responses resp ON resp.id = r.form_response_id
       WHERE r.return_filing_version_id = _version_id
    ) e
   WHERE abs(e.lhs - e.rhs) > e.tolerance;

  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope,
    regulatory_metric_id, message, is_blocking)
  SELECT v.return_filing_id, _version_id, 'WARNING', 'METRIC_NOT_AVAILABLE', 'METRIC',
         mv.regulatory_metric_id,
         'A measurement could not be determined for this period: ' || m.name, false
    FROM public.return_metric_values mv
    JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
   WHERE mv.return_filing_version_id = _version_id AND mv.availability <> 'AVAILABLE';

  SELECT count(*) FILTER (WHERE severity = 'ERROR'), count(*) FILTER (WHERE severity = 'WARNING')
    INTO v_errors, v_warnings
    FROM public.return_filing_validation_results WHERE return_filing_version_id = _version_id;

  RETURN jsonb_build_object('errors', v_errors, 'warnings', v_warnings,
                            'can_submit', v_errors = 0,
                            'sealed', false, 'results_on_record', true);
END $function$
;

-- RET-10 / PRU-26: routines without a caller check are service-role only.
REVOKE EXECUTE ON FUNCTION public.returns_extract_metrics(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_extract_metrics(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.mark_prudential_actions_overdue() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.mark_prudential_actions_overdue() TO service_role;
REVOKE EXECUTE ON FUNCTION public.mark_prudential_actions_breached() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.mark_prudential_actions_breached() TO service_role;

-- PRU-09: ratings, suggestion, evidence binding and content change only inside the owner-rights routines.
CREATE OR REPLACE FUNCTION public.trg_prudential_assessments_content_write_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF NEW.overall_rating IS NOT NULL
       OR COALESCE(NEW.ratings, '{}'::jsonb) <> '{}'::jsonb
       OR NEW.auto_suggested_rating IS NOT NULL
       OR NEW.override_reason IS NOT NULL
       OR COALESCE(NEW.evidence_refs, '[]'::jsonb) <> '[]'::jsonb
       OR COALESCE(NEW.signal_snapshot, '{}'::jsonb) <> '{}'::jsonb
       OR NEW.return_id IS NOT NULL
       OR NEW.return_filing_id IS NOT NULL
       OR NEW.return_filing_version_id IS NOT NULL
       OR NEW.reporting_period_id IS NOT NULL
       OR NEW.supervisory_assessment_id IS NOT NULL
       OR NEW.rationale IS NOT NULL
       OR NEW.conclusion IS NOT NULL
       OR NEW.recommended_response IS NOT NULL
       OR NEW.review_notes IS NOT NULL THEN
      RAISE EXCEPTION 'prudential_assessment_content_via_routine_only' USING ERRCODE = '42501';
    END IF;
  ELSE
    IF NEW.overall_rating IS DISTINCT FROM OLD.overall_rating
       OR NEW.ratings IS DISTINCT FROM OLD.ratings
       OR NEW.auto_suggested_rating IS DISTINCT FROM OLD.auto_suggested_rating
       OR NEW.override_reason IS DISTINCT FROM OLD.override_reason
       OR NEW.evidence_refs IS DISTINCT FROM OLD.evidence_refs
       OR NEW.signal_snapshot IS DISTINCT FROM OLD.signal_snapshot
       OR NEW.return_id IS DISTINCT FROM OLD.return_id
       OR NEW.return_filing_id IS DISTINCT FROM OLD.return_filing_id
       OR NEW.return_filing_version_id IS DISTINCT FROM OLD.return_filing_version_id
       OR NEW.reporting_period_id IS DISTINCT FROM OLD.reporting_period_id
       OR NEW.supervisory_assessment_id IS DISTINCT FROM OLD.supervisory_assessment_id
       OR NEW.entity_id IS DISTINCT FROM OLD.entity_id
       OR NEW.period_start IS DISTINCT FROM OLD.period_start
       OR NEW.period_end IS DISTINCT FROM OLD.period_end
       OR NEW.rationale IS DISTINCT FROM OLD.rationale
       OR NEW.conclusion IS DISTINCT FROM OLD.conclusion
       OR NEW.recommended_response IS DISTINCT FROM OLD.recommended_response
       OR NEW.review_notes IS DISTINCT FROM OLD.review_notes THEN
      RAISE EXCEPTION 'prudential_assessment_content_via_routine_only' USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END $function$;

DROP TRIGGER IF EXISTS trg_prudential_assessments_content_write_guard ON public.prudential_assessments;
CREATE TRIGGER trg_prudential_assessments_content_write_guard
  BEFORE INSERT OR UPDATE ON public.prudential_assessments
  FOR EACH ROW EXECUTE FUNCTION public.trg_prudential_assessments_content_write_guard();

-- PRU-26: overdue and breach status is maintained by one daily job (1 run per day), never by a signed-in caller.
DO $cron$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'prudential-action-status-daily') THEN
      PERFORM cron.unschedule('prudential-action-status-daily');
    END IF;
    PERFORM cron.schedule('prudential-action-status-daily', '10 0 * * *',
      'select public.mark_prudential_actions_overdue(); select public.mark_prudential_actions_breached();');
  END IF;
END
$cron$;