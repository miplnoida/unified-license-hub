-- Prudential stress scenarios (PRU-22), 2026-12-08. New tables and routines only; nothing existing is changed.
-- Rollback: .lovable/reviews/returns-prudential-fix/0105-stress-scenarios.ROLLBACK.sql
--
-- PRU-22  "Stress testing" only flagged reported values that crossed an indicator; supervisors could not ask
--         "what if". Now:
--           * a scenario is a set of shocks to reported amounts (percent or absolute change per metric code);
--           * a scenario is drafted by one officer and approved by a different one before it can be run;
--           * a run takes the institution's latest ACCEPTED return, applies the shocks in a sandbox (nothing in
--             the return is changed), recalculates ratios with the configured formulas and judges them against
--             the thresholds in force;
--           * every run is stored with its inputs, so results can be reproduced and compared.

CREATE TABLE IF NOT EXISTS public.prudential_stress_scenarios (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  description text,
  shocks jsonb NOT NULL DEFAULT '[]'::jsonb,
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'approved', 'retired')),
  created_by uuid,
  last_changed_by uuid,
  approved_by uuid,
  approved_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS public.prudential_stress_runs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  scenario_id uuid NOT NULL REFERENCES public.prudential_stress_scenarios(id),
  scenario_snapshot jsonb NOT NULL,
  entity_id uuid NOT NULL,
  return_filing_version_id uuid NOT NULL,
  period_label text,
  results jsonb NOT NULL,
  breaches integer NOT NULL DEFAULT 0,
  warnings integer NOT NULL DEFAULT 0,
  run_by uuid,
  run_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS prudential_stress_runs_entity_idx ON public.prudential_stress_runs (entity_id, run_at DESC);

ALTER TABLE public.prudential_stress_scenarios ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.prudential_stress_runs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS prudential_stress_scenarios_read ON public.prudential_stress_scenarios;
CREATE POLICY prudential_stress_scenarios_read ON public.prudential_stress_scenarios FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid()) OR public.has_permission(auth.uid(), 'prudential_supervision', 'view'));
DROP POLICY IF EXISTS prudential_stress_runs_read ON public.prudential_stress_runs;
CREATE POLICY prudential_stress_runs_read ON public.prudential_stress_runs FOR SELECT TO authenticated
  USING (public.can_read_prudential_entity(auth.uid(), entity_id));
REVOKE INSERT, UPDATE, DELETE ON public.prudential_stress_scenarios, public.prudential_stress_runs FROM authenticated, anon;
GRANT SELECT ON public.prudential_stress_scenarios, public.prudential_stress_runs TO authenticated;

CREATE OR REPLACE FUNCTION public.prudential_stress_scenario_save(_id uuid, _name text, _description text, _shocks jsonb)
RETURNS public.prudential_stress_scenarios LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v public.prudential_stress_scenarios; s jsonb;
BEGIN
  PERFORM public.enforce_permission('prudential_supervision', 'manage_config');
  IF length(btrim(COALESCE(_name, ''))) < 3 THEN RAISE EXCEPTION 'A scenario name is required' USING ERRCODE = '22023'; END IF;
  IF jsonb_typeof(_shocks) <> 'array' OR jsonb_array_length(_shocks) = 0 THEN
    RAISE EXCEPTION 'A scenario needs at least one shock' USING ERRCODE = '22023';
  END IF;
  FOR s IN SELECT * FROM jsonb_array_elements(_shocks) LOOP
    IF NOT EXISTS (SELECT 1 FROM public.regulatory_metrics m WHERE lower(m.code) = lower(s->>'metric_code')) THEN
      RAISE EXCEPTION 'Unknown metric code %', s->>'metric_code' USING ERRCODE = '22023';
    END IF;
    IF COALESCE(s->>'type', '') NOT IN ('pct', 'abs') OR jsonb_typeof(s->'value') <> 'number' THEN
      RAISE EXCEPTION 'Each shock needs type pct or abs and a numeric value' USING ERRCODE = '22023';
    END IF;
  END LOOP;

  IF _id IS NULL THEN
    INSERT INTO public.prudential_stress_scenarios(name, description, shocks, created_by, last_changed_by)
    VALUES (btrim(_name), _description, _shocks, auth.uid(), auth.uid()) RETURNING * INTO v;
  ELSE
    UPDATE public.prudential_stress_scenarios
       SET name = btrim(_name), description = _description, shocks = _shocks, status = 'draft',
           approved_by = NULL, approved_at = NULL, last_changed_by = auth.uid(), updated_at = now()
     WHERE id = _id AND status <> 'retired' RETURNING * INTO v;
    IF v.id IS NULL THEN RAISE EXCEPTION 'Scenario not found or retired'; END IF;
  END IF;
  PERFORM public.prudential_audit_event('stress_scenario_saved', 'prudential_stress_scenario', v.id, NULL, to_jsonb(v),
    '{}'::jsonb, NULL, 'UPDATE'::public.compliance_audit_action);
  RETURN v;
END $$;

CREATE OR REPLACE FUNCTION public.prudential_stress_scenario_set_status(_id uuid, _status text)
RETURNS public.prudential_stress_scenarios LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v public.prudential_stress_scenarios;
BEGIN
  PERFORM public.enforce_permission('prudential_supervision', 'manage_config');
  IF _status NOT IN ('approved', 'retired') THEN RAISE EXCEPTION 'invalid_status' USING ERRCODE = '22023'; END IF;
  SELECT * INTO v FROM public.prudential_stress_scenarios WHERE id = _id FOR UPDATE;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Scenario not found'; END IF;
  IF _status = 'approved' THEN
    IF v.status <> 'draft' THEN RAISE EXCEPTION 'Only a draft scenario can be approved' USING ERRCODE = '22023'; END IF;
    IF v.last_changed_by = auth.uid() AND NOT public.is_super_admin(auth.uid()) THEN
      RAISE EXCEPTION 'The person who last changed this scenario cannot approve it' USING ERRCODE = '42501';
    END IF;
    UPDATE public.prudential_stress_scenarios SET status = 'approved', approved_by = auth.uid(), approved_at = now(), updated_at = now()
     WHERE id = _id RETURNING * INTO v;
  ELSE
    UPDATE public.prudential_stress_scenarios SET status = 'retired', updated_at = now() WHERE id = _id RETURNING * INTO v;
  END IF;
  PERFORM public.prudential_audit_event('stress_scenario_' || _status, 'prudential_stress_scenario', v.id, NULL, to_jsonb(v),
    '{}'::jsonb, NULL, 'WORKFLOW_TRANSITION'::public.compliance_audit_action);
  RETURN v;
END $$;

CREATE OR REPLACE FUNCTION public.prudential_stress_run(_scenario_id uuid, _entity_id uuid)
RETURNS public.prudential_stress_runs LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE sc public.prudential_stress_scenarios; ver record; v_sector uuid; run public.prudential_stress_runs;
        rule record; dep text; v_expr text; v_val numeric; v_dep numeric; v_missing boolean; v_progress boolean; v_pass int := 0;
        v_results jsonb; v_breaches int; v_warn int;
BEGIN
  PERFORM public.enforce_permission('prudential_supervision', 'edit');
  IF NOT public.can_read_prudential_entity(auth.uid(), _entity_id) THEN
    RAISE EXCEPTION 'not_authorised_for_entity' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO sc FROM public.prudential_stress_scenarios WHERE id = _scenario_id;
  IF sc.id IS NULL OR sc.status <> 'approved' THEN
    RAISE EXCEPTION 'Only an approved scenario can be run' USING ERRCODE = '22023';
  END IF;

  SELECT v.id, rp.period_label, rp.period_end INTO ver
    FROM public.return_filings f
    JOIN public.return_filing_versions v ON v.id = f.accepted_version_id OR (f.accepted_version_id IS NULL AND v.return_filing_id = f.id AND v.status = 'ACCEPTED')
    LEFT JOIN public.reporting_periods rp ON rp.id = f.reporting_period_id
   WHERE f.entity_id = _entity_id AND v.status = 'ACCEPTED'
     AND EXISTS (SELECT 1 FROM public.return_metric_values mv WHERE mv.return_filing_version_id = v.id)
   ORDER BY rp.period_end DESC NULLS LAST, v.version_number DESC LIMIT 1;
  IF ver.id IS NULL THEN RAISE EXCEPTION 'The institution has no accepted return with figures to stress' USING ERRCODE = '22023'; END IF;
  SELECT sector_id INTO v_sector FROM public.licensees WHERE id = _entity_id;

  CREATE TEMP TABLE IF NOT EXISTS _stress_val (code text, metric_id uuid, label text, base numeric, stressed numeric, source text) ON COMMIT DROP;
  TRUNCATE _stress_val;

  -- Reported amounts, before and after the shocks.
  INSERT INTO _stress_val
  SELECT m.code, m.id, m.name, mv.value_numeric,
         CASE WHEN s.shock IS NULL THEN mv.value_numeric
              WHEN s.shock->>'type' = 'pct' THEN mv.value_numeric * (1 + (s.shock->>'value')::numeric / 100.0)
              ELSE mv.value_numeric + (s.shock->>'value')::numeric END,
         CASE WHEN s.shock IS NULL THEN 'reported' ELSE 'shocked' END
    FROM public.return_metric_values mv
    JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
    LEFT JOIN LATERAL (SELECT x AS shock FROM jsonb_array_elements(sc.shocks) x
                        WHERE lower(x->>'metric_code') = lower(m.code) LIMIT 1) s ON true
   WHERE mv.return_filing_version_id = ver.id AND mv.source_kind <> 'CALCULATED'
     AND mv.availability = 'AVAILABLE' AND mv.value_numeric IS NOT NULL;

  -- Ratios recalculated from both sets of amounts with the configured formulas.
  LOOP
    v_pass := v_pass + 1; v_progress := false;
    FOR rule IN
      SELECT DISTINCT ON (mcr.regulatory_metric_id) mcr.*, rm.code, rm.name
        FROM public.metric_calculation_rules mcr
        JOIN public.regulatory_metrics rm ON rm.id = mcr.regulatory_metric_id
       WHERE mcr.is_active AND rm.is_active
         AND NOT EXISTS (SELECT 1 FROM _stress_val g WHERE g.metric_id = rm.id)
         AND (ver.period_end IS NULL OR (rm.effective_from <= ver.period_end AND (rm.effective_to IS NULL OR rm.effective_to >= ver.period_end)))
       ORDER BY mcr.regulatory_metric_id, mcr.version DESC
    LOOP
      IF EXISTS (SELECT 1 FROM unnest(COALESCE(rule.dependency_metric_codes, '{}'::text[])) d(code)
                  WHERE NOT EXISTS (SELECT 1 FROM _stress_val g WHERE lower(g.code) = lower(d.code))) THEN
        CONTINUE;
      END IF;
      v_progress := true;
      INSERT INTO _stress_val VALUES (rule.code, rule.regulatory_metric_id, rule.name, NULL, NULL, 'formula');
      FOR i IN 1..2 LOOP
        v_expr := rule.expression; v_missing := false; v_val := NULL;
        FOREACH dep IN ARRAY COALESCE(rule.dependency_metric_codes, '{}'::text[]) LOOP
          SELECT CASE WHEN i = 1 THEN g.base ELSE g.stressed END INTO v_dep FROM _stress_val g WHERE lower(g.code) = lower(dep);
          IF v_dep IS NULL THEN v_missing := true; EXIT; END IF;
          v_expr := regexp_replace(v_expr, '\m' || dep || '\M', '(' || v_dep::text || ')', 'gi');
        END LOOP;
        IF NOT v_missing THEN
          IF v_expr !~ '^[0-9+\-*/(). ]+$' THEN
            RAISE EXCEPTION 'Formula for metric % could not be resolved safely', rule.code;
          END IF;
          v_expr := regexp_replace(v_expr, '(?<![0-9.])([0-9]+)(?![0-9.])', '\1.0', 'g');
          BEGIN EXECUTE format('SELECT (%s)::numeric', v_expr) INTO v_val;
          EXCEPTION WHEN OTHERS THEN v_val := NULL; END;
        END IF;
        IF i = 1 THEN UPDATE _stress_val SET base = v_val WHERE metric_id = rule.regulatory_metric_id;
        ELSE UPDATE _stress_val SET stressed = v_val WHERE metric_id = rule.regulatory_metric_id; END IF;
      END LOOP;
    END LOOP;
    EXIT WHEN NOT v_progress OR v_pass >= 25;
  END LOOP;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'metric_code', g.code, 'label', g.label, 'source', g.source,
      'base_value', g.base, 'stressed_value', g.stressed,
      'threshold_label', t.label, 'comparator', t.comparator, 'warn_value', t.warn_value,
      'breach_value', t.breach_value, 'upper_value', t.upper_value,
      'base_level', CASE WHEN t.threshold_id IS NOT NULL AND g.base IS NOT NULL
                         THEN COALESCE(public.prudential_breach_level(g.base, t.comparator, t.warn_value, t.breach_value, t.upper_value), 'ok') END,
      'stressed_level', CASE WHEN t.threshold_id IS NOT NULL AND g.stressed IS NOT NULL
                         THEN COALESCE(public.prudential_breach_level(g.stressed, t.comparator, t.warn_value, t.breach_value, t.upper_value), 'ok') END
    ) ORDER BY g.source DESC, g.code), '[]'::jsonb)
    INTO v_results
    FROM _stress_val g
    LEFT JOIN LATERAL public.prudential_resolve_threshold(g.code, v_sector, COALESCE(ver.period_end, CURRENT_DATE)) t ON true;

  SELECT count(*) FILTER (WHERE x->>'stressed_level' = 'breach'), count(*) FILTER (WHERE x->>'stressed_level' = 'warn')
    INTO v_breaches, v_warn FROM jsonb_array_elements(v_results) x;

  INSERT INTO public.prudential_stress_runs(scenario_id, scenario_snapshot, entity_id, return_filing_version_id,
    period_label, results, breaches, warnings, run_by)
  VALUES (sc.id, jsonb_build_object('name', sc.name, 'shocks', sc.shocks, 'approved_by', sc.approved_by, 'approved_at', sc.approved_at),
    _entity_id, ver.id, ver.period_label, v_results, v_breaches, v_warn, auth.uid())
  RETURNING * INTO run;

  PERFORM public.prudential_audit_event('stress_scenario_run', 'prudential_stress_run', run.id, NULL,
    jsonb_build_object('breaches', v_breaches, 'warnings', v_warn),
    jsonb_build_object('entity_id', _entity_id, 'scenario_id', sc.id, 'version_id', ver.id), NULL,
    'CREATE'::public.compliance_audit_action);
  RETURN run;
END $$;

REVOKE ALL ON FUNCTION public.prudential_stress_scenario_save(uuid, text, text, jsonb) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_scenario_set_status(uuid, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_run(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_stress_scenario_save(uuid, text, text, jsonb) TO authenticated;
GRANT EXECUTE ON FUNCTION public.prudential_stress_scenario_set_status(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.prudential_stress_run(uuid, uuid) TO authenticated;
