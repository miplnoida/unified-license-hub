-- Rollback for drizzle migration 0094_returns_prudential_security_hotfixes.
-- Restores the previous bodies of the five routines below and the previous assessment guard.
-- Deliberately NOT restored: execute rights of returns_extract_metrics and the prudential action sweeps
-- for authenticated (re-opening them would reintroduce RET-10 / PRU-26).

-- previous definition from supabase/migrations/20260821075110_b4e1e7b0-e8e8-4e5d-80b1-10cf1be55e0e.sql
CREATE OR REPLACE FUNCTION public.returns_can_view_filing_scope(_entity_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT public.is_super_admin(auth.uid())
      OR public.has_permission(auth.uid(),'returns_management','view')
      OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view');
$$;

-- previous definition from supabase/migrations/20260820110239_0a87db07-bc0e-4db0-8d31-fd9ca72ac0ca.sql
CREATE OR REPLACE FUNCTION public.returns_filing_detail(_filing_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $fn$
DECLARE f record; v_result jsonb; v_current uuid;
BEGIN
  SELECT * INTO f FROM public.return_filings WHERE id = _filing_id;
  IF f.id IS NULL THEN RAISE EXCEPTION 'Filing not found'; END IF;
  IF NOT (public.is_super_admin(auth.uid())
          OR public.has_permission(auth.uid(),'returns_management','view')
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
END $fn$;

-- previous definition from supabase/migrations/20260820095743_a294aca2-8683-4a10-9fe3-8bbab5cfc74f.sql
CREATE OR REPLACE FUNCTION public.returns_metric_series(
  _entity_id uuid, _metric_codes text[] DEFAULT NULL, _limit int DEFAULT 24)
RETURNS TABLE(metric_code text, metric_name text, unit text, period_label text,
              period_end date, value_numeric numeric, availability text, source_kind text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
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
          OR public.has_permission(auth.uid(),'returns_management','view')
          OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view'))
   ORDER BY m.code, p.period_end DESC
   LIMIT GREATEST(COALESCE(_limit, 24), 1) * 40;
$$;

-- previous definition from supabase/migrations/20260825140320_364c84f0-605f-4292-ad81-05554e86a5bf.sql
CREATE OR REPLACE FUNCTION public.returns_validate_filing(_version_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE v record; v_errors int; v_warnings int;
BEGIN
  SELECT v2.id, v2.return_filing_id, f.entity_id INTO v
    FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;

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
                            'can_submit', v_errors = 0);
END $function$;

-- previous definition from drizzle/migrations/0084_security_findings_direct_write_and_scope_closure.sql
CREATE OR REPLACE FUNCTION public.trg_prudential_assessments_direct_write_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF coalesce(NEW.status, 'draft') <> 'draft'
       OR NEW.submitted_at IS NOT NULL OR NEW.reviewed_by IS NOT NULL OR NEW.reviewed_at IS NOT NULL
       OR NEW.approved_by IS NOT NULL OR NEW.approved_at IS NOT NULL THEN
      RAISE EXCEPTION 'prudential_assessment_status_via_transition_only' USING ERRCODE = '42501';
    END IF;
  ELSE
    IF NEW.status IS DISTINCT FROM OLD.status
       OR NEW.submitted_at IS DISTINCT FROM OLD.submitted_at
       OR NEW.reviewed_by IS DISTINCT FROM OLD.reviewed_by
       OR NEW.reviewed_at IS DISTINCT FROM OLD.reviewed_at
       OR NEW.approved_by IS DISTINCT FROM OLD.approved_by
       OR NEW.approved_at IS DISTINCT FROM OLD.approved_at THEN
      RAISE EXCEPTION 'prudential_assessment_status_via_transition_only' USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END $function$;

REVOKE ALL ON FUNCTION public.returns_filing_detail(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_filing_detail(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.returns_metric_series(uuid, text[], int) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_metric_series(uuid, text[], int) TO authenticated;
