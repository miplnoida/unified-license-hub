-- Fix 12 of 12 - Stress scenarios (PRU-22). Additive only: new tables and routines.
-- No existing table, routine, threshold, return, stress indicator or stress event changes.

-- 1. Tables ---------------------------------------------------------------------------------
CREATE TABLE public.prudential_stress_scenarios (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  scenario_key uuid NOT NULL DEFAULT gen_random_uuid(),
  version integer NOT NULL DEFAULT 1,
  name text NOT NULL,
  description text,
  regulator_id uuid NOT NULL REFERENCES public.regulators(id),
  sector_id uuid REFERENCES public.sectors(id),
  status text NOT NULL DEFAULT 'draft'
    CHECK (status IN ('draft','pending_approval','approved','returned','retired')),
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid,
  updated_at timestamptz NOT NULL DEFAULT now(),
  submitted_by uuid,
  submitted_at timestamptz,
  approved_by uuid,
  approved_at timestamptz,
  returned_by uuid,
  returned_at timestamptz,
  return_reason text,
  retired_by uuid,
  retired_at timestamptz,
  retire_reason text,
  UNIQUE (scenario_key, version)
);
CREATE UNIQUE INDEX uq_pss_one_approved ON public.prudential_stress_scenarios (scenario_key) WHERE status = 'approved';
CREATE UNIQUE INDEX uq_pss_one_open ON public.prudential_stress_scenarios (scenario_key)
  WHERE status IN ('draft','pending_approval','returned');
CREATE INDEX idx_pss_regulator ON public.prudential_stress_scenarios (regulator_id, status);
CREATE INDEX idx_pss_sector ON public.prudential_stress_scenarios (sector_id);

CREATE TABLE public.prudential_stress_scenario_shocks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  scenario_id uuid NOT NULL REFERENCES public.prudential_stress_scenarios(id) ON DELETE CASCADE,
  regulatory_metric_id uuid NOT NULL REFERENCES public.regulatory_metrics(id),
  metric_code text NOT NULL,
  shock_type text NOT NULL CHECK (shock_type IN ('percent','absolute')),
  shock_value numeric NOT NULL,
  CHECK (shock_type <> 'percent' OR shock_value >= -100),
  UNIQUE (scenario_id, regulatory_metric_id)
);
CREATE INDEX idx_psss_metric ON public.prudential_stress_scenario_shocks (regulatory_metric_id);

CREATE TABLE public.prudential_stress_scenario_contributors (
  scenario_id uuid NOT NULL REFERENCES public.prudential_stress_scenarios(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  first_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (scenario_id, user_id)
);

CREATE TABLE public.prudential_stress_scenario_runs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  entity_id uuid NOT NULL REFERENCES public.licensees(id),
  run_number integer NOT NULL,
  scenario_id uuid NOT NULL REFERENCES public.prudential_stress_scenarios(id),
  scenario_version integer NOT NULL,
  return_definition_id uuid NOT NULL,
  return_filing_id uuid NOT NULL,
  return_filing_version_id uuid NOT NULL,
  period_end date NOT NULL,
  sector_id uuid,
  threshold_date date NOT NULL,
  thresholds_changed boolean NOT NULL DEFAULT false,
  run_by uuid,
  run_at timestamptz NOT NULL DEFAULT now(),
  inputs jsonb NOT NULL,
  results jsonb NOT NULL,
  engine_version text NOT NULL,
  UNIQUE (entity_id, run_number)
);
CREATE INDEX idx_pssr_entity ON public.prudential_stress_scenario_runs (entity_id, run_number DESC);
CREATE INDEX idx_pssr_scenario ON public.prudential_stress_scenario_runs (scenario_id);

GRANT SELECT ON public.prudential_stress_scenarios, public.prudential_stress_scenario_shocks,
  public.prudential_stress_scenario_contributors, public.prudential_stress_scenario_runs TO authenticated;
GRANT ALL ON public.prudential_stress_scenarios, public.prudential_stress_scenario_shocks,
  public.prudential_stress_scenario_contributors, public.prudential_stress_scenario_runs TO service_role;

ALTER TABLE public.prudential_stress_scenarios ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.prudential_stress_scenario_shocks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.prudential_stress_scenario_contributors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.prudential_stress_scenario_runs ENABLE ROW LEVEL SECURITY;

-- 2. Readers (staff only; an institution link never opens these) -------------------------------
CREATE FUNCTION public.prudential_stress_scenario_can_read(_user uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _user IS NOT NULL AND (
    public.is_super_admin(_user)
    OR (public.is_internal_staff(_user) AND (
          public.has_permission(_user,'prudential_supervision','manage_config')
          OR public.has_permission(_user,'prudential_supervision','edit')
          OR public.has_permission(_user,'prudential_supervision','view'))));
$fn$;

CREATE FUNCTION public.prudential_stress_run_can_read(_user uuid, _entity_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _user IS NOT NULL AND (
    public.is_super_admin(_user)
    OR (public.is_internal_staff(_user) AND public.can_read_prudential_entity(_user, _entity_id)));
$fn$;

CREATE POLICY pss_read ON public.prudential_stress_scenarios FOR SELECT TO authenticated
  USING (public.prudential_stress_scenario_can_read(auth.uid()));
CREATE POLICY psss_read ON public.prudential_stress_scenario_shocks FOR SELECT TO authenticated
  USING (public.prudential_stress_scenario_can_read(auth.uid()));
CREATE POLICY pssc_read ON public.prudential_stress_scenario_contributors FOR SELECT TO authenticated
  USING (public.prudential_stress_scenario_can_read(auth.uid()));
CREATE POLICY pssr_read ON public.prudential_stress_scenario_runs FOR SELECT TO authenticated
  USING (public.prudential_stress_run_can_read(auth.uid(), entity_id));

-- 3. Write guards --------------------------------------------------------------------------------
CREATE FUNCTION public.tg_prudential_stress_scenario_client_write_guard()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $fn$
BEGIN
  IF current_user IN ('authenticated', 'anon') THEN
    RAISE EXCEPTION 'STRESS_SCENARIO_DIRECT_WRITE_REFUSED: stress scenarios and their runs are written only by the scenario routines'
      USING ERRCODE = '42501';
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END $fn$;

CREATE FUNCTION public.tg_prudential_stress_run_immutable()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $fn$
BEGIN
  RAISE EXCEPTION 'STRESS_RUN_IMMUTABLE: a stored scenario run cannot be changed or deleted' USING ERRCODE = '42501';
END $fn$;

CREATE TRIGGER trg_pss_client_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.prudential_stress_scenarios
  FOR EACH ROW EXECUTE FUNCTION public.tg_prudential_stress_scenario_client_write_guard();
CREATE TRIGGER trg_psss_client_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.prudential_stress_scenario_shocks
  FOR EACH ROW EXECUTE FUNCTION public.tg_prudential_stress_scenario_client_write_guard();
CREATE TRIGGER trg_pssc_client_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.prudential_stress_scenario_contributors
  FOR EACH ROW EXECUTE FUNCTION public.tg_prudential_stress_scenario_client_write_guard();
CREATE TRIGGER trg_pssr_client_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.prudential_stress_scenario_runs
  FOR EACH ROW EXECUTE FUNCTION public.tg_prudential_stress_scenario_client_write_guard();
CREATE TRIGGER trg_pssr_immutable BEFORE UPDATE OR DELETE ON public.prudential_stress_scenario_runs
  FOR EACH ROW EXECUTE FUNCTION public.tg_prudential_stress_run_immutable();

-- 4. Calculator (reads nothing; same rules as returns_calculate_metrics) ---------------------------
CREATE FUNCTION public.prudential_stress_eval_internal(_values jsonb, _collected text[], _formulas jsonb)
RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path TO 'public' AS $fn$
DECLARE
  v_vals jsonb := COALESCE(_values, '{}'::jsonb);
  v_formulas jsonb := COALESCE(_formulas, '[]'::jsonb);
  v_collected text[] := COALESCE(_collected, '{}');
  v_out jsonb := '{}'::jsonb;
  v_scope text[]; v_next text[]; v_done text[] := '{}'; v_progress boolean;
  rule record; dep text; v_expr text; v_missing boolean; v_missing_dep text; v_val numeric; v_dep_val numeric;
BEGIN
  -- Rules in scope: every input is collected by the return or produced by another rule in scope.
  SELECT COALESCE(array_agg(f.code), '{}') INTO v_scope
    FROM jsonb_to_recordset(v_formulas) AS f(code text);
  LOOP
    SELECT COALESCE(array_agg(f.code), '{}') INTO v_next
      FROM jsonb_to_recordset(v_formulas) AS f(code text, deps text[])
     WHERE f.code = ANY(v_scope)
       AND NOT EXISTS (SELECT 1 FROM unnest(f.deps) d
                        WHERE d <> ALL(v_collected) AND d <> ALL(v_scope));
    EXIT WHEN cardinality(v_next) = cardinality(v_scope);
    v_scope := v_next;
  END LOOP;

  -- Dependency order: a rule runs once every calculated input it uses has been run.
  LOOP
    v_progress := false;
    FOR rule IN
      SELECT f.code, f.rule_id, f.deps, f.expression, f.on_missing
        FROM jsonb_to_recordset(v_formulas)
               AS f(code text, rule_id uuid, deps text[], expression text, on_missing text)
       WHERE f.code = ANY(v_scope)
         AND f.code <> ALL(v_done)
         AND NOT EXISTS (SELECT 1 FROM unnest(f.deps) d
                          WHERE d = ANY(v_scope) AND d <> ALL(v_done))
       ORDER BY f.code
    LOOP
      v_progress := true;
      v_done := v_done || rule.code;
      v_expr := rule.expression; v_missing := false; v_missing_dep := NULL;
      FOREACH dep IN ARRAY rule.deps LOOP
        v_dep_val := (v_vals ->> dep)::numeric;
        IF v_dep_val IS NULL THEN v_missing := true; v_missing_dep := dep; EXIT; END IF;
        v_expr := regexp_replace(v_expr, '\m' || dep || '\M', '(' || v_dep_val::text || ')', 'gi');
      END LOOP;

      IF v_missing THEN
        v_vals := v_vals - rule.code;
        v_out := v_out || jsonb_build_object(rule.code, jsonb_build_object(
          'availability', CASE WHEN rule.on_missing = 'ERROR' THEN 'ERROR' ELSE 'NOT_AVAILABLE' END,
          'reason', 'A required input measurement was not reported for this period',
          'missing_input', v_missing_dep, 'rule_id', rule.rule_id));
        CONTINUE;
      END IF;

      IF v_expr !~ '^[0-9+\-*/(). ]+$' THEN
        v_vals := v_vals - rule.code;
        v_out := v_out || jsonb_build_object(rule.code, jsonb_build_object(
          'availability', 'ERROR', 'reason', 'The formula could not be resolved safely', 'rule_id', rule.rule_id));
        CONTINUE;
      END IF;

      BEGIN
        v_val := public.returns_eval_arithmetic(v_expr);
      EXCEPTION WHEN OTHERS THEN
        v_val := NULL;
      END;

      IF v_val IS NULL THEN
        v_vals := v_vals - rule.code;
        v_out := v_out || jsonb_build_object(rule.code, jsonb_build_object(
          'availability', 'ERROR', 'reason', 'The formula could not be evaluated for this period',
          'resolved', v_expr, 'rule_id', rule.rule_id));
      ELSE
        v_vals := jsonb_set(v_vals, ARRAY[rule.code], to_jsonb(v_val));
        v_out := v_out || jsonb_build_object(rule.code, jsonb_build_object(
          'availability', 'AVAILABLE', 'value', v_val, 'resolved', v_expr, 'rule_id', rule.rule_id));
      END IF;
    END LOOP;
    EXIT WHEN NOT v_progress;
  END LOOP;

  -- Whatever is left depends on itself through other calculated measurements.
  FOR rule IN
    SELECT f.code, f.rule_id FROM jsonb_to_recordset(v_formulas) AS f(code text, rule_id uuid)
     WHERE f.code = ANY(v_scope) AND f.code <> ALL(v_done)
  LOOP
    v_vals := v_vals - rule.code;
    v_out := v_out || jsonb_build_object(rule.code, jsonb_build_object(
      'availability', 'ERROR',
      'reason', 'The calculation rule for this measurement depends on itself (circular rule)',
      'rule_id', rule.rule_id));
  END LOOP;

  RETURN jsonb_build_object('values', v_vals, 'calculated', v_out);
END $fn$;

CREATE FUNCTION public.prudential_stress_outcome_internal(_value numeric, _threshold jsonb)
RETURNS text LANGUAGE sql STABLE SET search_path TO 'public' AS $fn$
  SELECT CASE
    WHEN _threshold IS NULL OR jsonb_typeof(_threshold) <> 'object' THEN NULL
    WHEN _value IS NULL THEN 'not_available'
    ELSE COALESCE(public.prudential_threshold_level(
           _threshold->>'comparator', _value,
           (_threshold->>'warn_value')::numeric, (_threshold->>'breach_value')::numeric,
           (_threshold->>'upper_value')::numeric), 'within')
  END;
$fn$;

CREATE FUNCTION public.prudential_stress_compute_internal(_inputs jsonb)
RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path TO 'public' AS $fn$
DECLARE
  v_base jsonb; v_shocked jsonb;
  v_collected text[];
  v_formulas jsonb := COALESCE(_inputs->'formulas', '[]'::jsonb);
  v_th jsonb := COALESCE(_inputs->'thresholds', '{}'::jsonb);
  v_shocks jsonb := COALESCE(_inputs->'shocks', '[]'::jsonb);
  s record; r record; v_new numeric;
  v_b jsonb; v_s jsonb; v_t jsonb; v_bc jsonb; v_sc jsonb;
  v_bo text; v_so text;
  v_amounts jsonb := '[]'::jsonb; v_ratios jsonb := '[]'::jsonb; v_skipped jsonb := '[]'::jsonb;
  v_base_breach int := 0; v_base_warn int := 0; v_shock_breach int := 0; v_shock_warn int := 0;
  v_worse jsonb := '[]'::jsonb;
BEGIN
  SELECT COALESCE(jsonb_object_agg(x.code, x.value), '{}'::jsonb) INTO v_base
    FROM jsonb_to_recordset(COALESCE(_inputs->'values', '[]'::jsonb)) AS x(code text, value numeric)
   WHERE x.value IS NOT NULL;
  v_shocked := v_base;
  SELECT COALESCE(array_agg(c), '{}') INTO v_collected
    FROM jsonb_array_elements_text(COALESCE(_inputs->'collected', '[]'::jsonb)) c;

  FOR s IN
    SELECT x.code, x.shock_type, x.shock_value
      FROM jsonb_to_recordset(v_shocks) AS x(code text, shock_type text, shock_value numeric)
     ORDER BY x.code
  LOOP
    IF NOT (v_base ? s.code) THEN
      v_skipped := v_skipped || jsonb_build_object('code', s.code, 'shock_type', s.shock_type,
                                                   'shock_value', s.shock_value, 'reason', 'not_reported');
      CONTINUE;
    END IF;
    v_new := CASE s.shock_type
               WHEN 'percent' THEN (v_base->>s.code)::numeric * (1 + s.shock_value / 100)
               ELSE (v_base->>s.code)::numeric + s.shock_value END;
    v_shocked := jsonb_set(v_shocked, ARRAY[s.code], to_jsonb(v_new));
  END LOOP;

  v_b := public.prudential_stress_eval_internal(v_base, v_collected, v_formulas);
  v_s := public.prudential_stress_eval_internal(v_shocked, v_collected, v_formulas);

  FOR r IN
    SELECT x.code, x.name, x.unit, x.value,
           sh.shock_type, sh.shock_value
      FROM jsonb_to_recordset(COALESCE(_inputs->'values', '[]'::jsonb)) AS x(code text, name text, unit text, value numeric)
      LEFT JOIN jsonb_to_recordset(v_shocks) AS sh(code text, shock_type text, shock_value numeric) ON sh.code = x.code
     WHERE x.value IS NOT NULL
     ORDER BY x.code
  LOOP
    v_t := v_th -> r.code;
    v_bo := public.prudential_stress_outcome_internal(r.value, v_t);
    v_so := public.prudential_stress_outcome_internal((v_shocked->>r.code)::numeric, v_t);
    v_amounts := v_amounts || jsonb_build_object(
      'code', r.code, 'name', r.name, 'unit', r.unit,
      'reported', r.value, 'shock_type', r.shock_type, 'shock_value', r.shock_value,
      'shocked', (v_shocked->>r.code)::numeric,
      'threshold', v_t, 'baseline_outcome', v_bo, 'shocked_outcome', v_so);
    IF v_bo = 'breach' THEN v_base_breach := v_base_breach + 1; ELSIF v_bo = 'warn' THEN v_base_warn := v_base_warn + 1; END IF;
    IF v_so = 'breach' THEN v_shock_breach := v_shock_breach + 1; ELSIF v_so = 'warn' THEN v_shock_warn := v_shock_warn + 1; END IF;
    IF v_so IN ('breach','warn') AND v_so IS DISTINCT FROM v_bo AND v_bo IS DISTINCT FROM 'breach' THEN
      v_worse := v_worse || to_jsonb(r.code);
    END IF;
  END LOOP;

  FOR r IN
    SELECT f.code, f.name, f.unit, f.expression
      FROM jsonb_to_recordset(v_formulas) AS f(code text, name text, unit text, expression text)
     WHERE (v_b->'calculated') ? f.code
     ORDER BY f.code
  LOOP
    v_t := v_th -> r.code;
    v_bc := v_b->'calculated'->r.code;
    v_sc := v_s->'calculated'->r.code;
    v_bo := public.prudential_stress_outcome_internal((v_bc->>'value')::numeric, v_t);
    v_so := public.prudential_stress_outcome_internal((v_sc->>'value')::numeric, v_t);
    v_ratios := v_ratios || jsonb_build_object(
      'code', r.code, 'name', r.name, 'unit', r.unit, 'expression', r.expression,
      'baseline', v_bc, 'shocked', v_sc,
      'threshold', v_t, 'baseline_outcome', v_bo, 'shocked_outcome', v_so);
    IF v_bo = 'breach' THEN v_base_breach := v_base_breach + 1; ELSIF v_bo = 'warn' THEN v_base_warn := v_base_warn + 1; END IF;
    IF v_so = 'breach' THEN v_shock_breach := v_shock_breach + 1; ELSIF v_so = 'warn' THEN v_shock_warn := v_shock_warn + 1; END IF;
    IF v_so IN ('breach','warn') AND v_so IS DISTINCT FROM v_bo AND v_bo IS DISTINCT FROM 'breach' THEN
      v_worse := v_worse || to_jsonb(r.code);
    END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'amounts', v_amounts,
    'ratios', v_ratios,
    'shocks_not_applied', v_skipped,
    'thresholds_changed', COALESCE((_inputs->>'thresholds_changed')::boolean, false),
    'summary', jsonb_build_object(
      'baseline_breaches', v_base_breach, 'baseline_warnings', v_base_warn,
      'shocked_breaches', v_shock_breach, 'shocked_warnings', v_shock_warn,
      'worsened', v_worse));
END $fn$;

-- 5. Inputs ----------------------------------------------------------------------------------------
CREATE FUNCTION public.prudential_stress_threshold_at_internal(_code text, _sector uuid, _as_of date)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT jsonb_build_object(
           'threshold_id', th.threshold_id, 'label', th.label, 'unit', th.unit,
           'comparator', th.comparator, 'warn_value', th.warn_value, 'breach_value', th.breach_value,
           'version', th.threshold_version,
           'version_id', v.version_id, 'upper_value', v.upper_value)
    FROM public.prudential_resolve_threshold(_code, _sector, _as_of) th
    LEFT JOIN LATERAL (
      -- same version resolution as detection uses for the upper bound
      SELECT tv.id AS version_id, COALESCE(tv.upper_value, t.upper_value) AS upper_value
        FROM public.prudential_thresholds t
        LEFT JOIN public.prudential_threshold_versions tv
               ON tv.threshold_id = t.id
              AND (tv.effective_from IS NULL OR tv.effective_from <= _as_of)
              AND (tv.effective_to IS NULL OR tv.effective_to >= _as_of)
       WHERE t.id = th.threshold_id
       ORDER BY tv.effective_from DESC NULLS LAST, tv.version DESC NULLS LAST
       LIMIT 1
    ) v ON true
   WHERE th.threshold_id IS NOT NULL;
$fn$;

CREATE FUNCTION public.prudential_stress_return_candidates_internal(_entity_id uuid)
RETURNS TABLE(return_definition_id uuid, return_filing_id uuid, filing_reference text, version_id uuid,
              version_number integer, accepted_at timestamptz, period_end date, period_label text,
              reporting_period_id uuid, reporting_currency text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT DISTINCT ON (f.return_definition_id)
         f.return_definition_id, f.id, f.filing_reference, av.id, av.version_number, av.accepted_at,
         rp.period_end, rp.period_label, f.reporting_period_id, f.reporting_currency
    FROM public.return_filings f
    JOIN public.reporting_periods rp ON rp.id = f.reporting_period_id
    JOIN LATERAL (
      SELECT v.id, v.version_number, v.accepted_at
        FROM public.return_filing_versions v
       WHERE v.return_filing_id = f.id AND v.status = 'ACCEPTED'
       ORDER BY v.version_number DESC LIMIT 1
    ) av ON true
   WHERE f.entity_id = _entity_id AND f.status <> 'WITHDRAWN' AND f.return_definition_id IS NOT NULL
   ORDER BY f.return_definition_id, rp.period_end DESC, av.accepted_at DESC NULLS LAST, av.version_number DESC, f.id;
$fn$;

CREATE FUNCTION public.prudential_stress_shocked_reported_internal(_version_id uuid, _scenario_id uuid)
RETURNS integer LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT count(*)::int
    FROM public.prudential_stress_scenario_shocks s
    JOIN public.return_metric_values mv ON mv.regulatory_metric_id = s.regulatory_metric_id
   WHERE s.scenario_id = _scenario_id
     AND mv.return_filing_version_id = _version_id
     AND mv.availability = 'AVAILABLE' AND mv.value_numeric IS NOT NULL
     AND mv.source_kind <> 'CALCULATED';
$fn$;

CREATE FUNCTION public.prudential_stress_run_inputs_internal(_entity_id uuid, _scenario_id uuid, _return_definition_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE
  sc public.prudential_stress_scenarios; c record;
  v_sector uuid; v_today date := public.returns_local_today();
  v_shocks jsonb; v_values jsonb; v_collected jsonb; v_formulas jsonb;
  v_th jsonb := '{}'::jsonb; v_th_pe jsonb := '{}'::jsonb; v_changed boolean := false;
  v_code text; v_a jsonb; v_b jsonb;
BEGIN
  SELECT * INTO sc FROM public.prudential_stress_scenarios WHERE id = _scenario_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'SCENARIO_NOT_FOUND: scenario not found' USING ERRCODE = 'P0002'; END IF;
  SELECT * INTO c FROM public.prudential_stress_return_candidates_internal(_entity_id) x
   WHERE x.return_definition_id = _return_definition_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'NO_ACCEPTED_RETURN: this institution has no accepted return of that type' USING ERRCODE = 'P0001';
  END IF;
  SELECT l.sector_id INTO v_sector FROM public.licensees l WHERE l.id = _entity_id;

  SELECT COALESCE(jsonb_agg(jsonb_build_object('code', m.code, 'metric_id', m.id, 'name', m.name,
           'shock_type', s.shock_type, 'shock_value', s.shock_value) ORDER BY m.code), '[]'::jsonb)
    INTO v_shocks
    FROM public.prudential_stress_scenario_shocks s
    JOIN public.regulatory_metrics m ON m.id = s.regulatory_metric_id
   WHERE s.scenario_id = _scenario_id;

  SELECT COALESCE(jsonb_agg(jsonb_build_object('code', m.code, 'metric_id', m.id, 'name', m.name, 'unit', m.unit,
           'data_type', m.data_type, 'value', mv.value_numeric, 'source_kind', mv.source_kind) ORDER BY m.code), '[]'::jsonb)
    INTO v_values
    FROM public.return_metric_values mv
    JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
   WHERE mv.return_filing_version_id = c.version_id
     AND mv.availability = 'AVAILABLE' AND mv.value_numeric IS NOT NULL
     AND mv.source_kind <> 'CALCULATED';

  -- Measurements this return collects (same rule as returns_calculate_metrics).
  SELECT COALESCE(jsonb_agg(DISTINCT x.code), '[]'::jsonb) INTO v_collected
    FROM (
      SELECT m.code
        FROM public.return_filing_form_requirements r
        JOIN public.form_fields ff ON ff.version_id = r.form_version_id
        JOIN public.form_field_definitions fd
          ON (fd.id = ff.form_field_definition_id
              OR (ff.form_field_definition_id IS NULL
                  AND fd.template_id = r.form_template_id AND fd.field_key = ff.field_name))
        JOIN public.regulatory_metrics m ON m.id = fd.regulatory_metric_id
       WHERE r.return_filing_version_id = c.version_id
      UNION
      SELECT m.code
        FROM public.return_metric_values mv
        JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
       WHERE mv.return_filing_version_id = c.version_id AND mv.source_kind <> 'CALCULATED'
    ) x;

  -- One formula per measurement: the latest active version, effective on the period end.
  SELECT COALESCE(jsonb_agg(jsonb_build_object('code', f.code, 'metric_id', f.metric_id, 'name', f.name, 'unit', f.unit,
           'rule_id', f.id, 'rule_version', f.version, 'expression', f.expression,
           'deps', to_jsonb(f.deps), 'on_missing', f.on_missing) ORDER BY f.code), '[]'::jsonb)
    INTO v_formulas
    FROM (
      SELECT DISTINCT ON (mcr.regulatory_metric_id)
             mcr.id, mcr.version, mcr.regulatory_metric_id AS metric_id, rm.code, rm.name, rm.unit,
             mcr.dependency_metric_codes AS deps, mcr.expression, mcr.on_missing_dependency AS on_missing
        FROM public.metric_calculation_rules mcr
        JOIN public.regulatory_metrics rm ON rm.id = mcr.regulatory_metric_id
       WHERE mcr.is_active AND rm.is_active
         AND rm.effective_from <= c.period_end
         AND (rm.effective_to IS NULL OR rm.effective_to >= c.period_end)
       ORDER BY mcr.regulatory_metric_id, mcr.version DESC
    ) f;

  FOR v_code IN
    SELECT x->>'code' FROM jsonb_array_elements(v_values) x
    UNION
    SELECT x->>'code' FROM jsonb_array_elements(v_formulas) x
  LOOP
    v_a := public.prudential_stress_threshold_at_internal(v_code, v_sector, v_today);
    v_b := public.prudential_stress_threshold_at_internal(v_code, v_sector, c.period_end);
    IF v_a IS NOT NULL THEN v_th := v_th || jsonb_build_object(v_code, v_a); END IF;
    IF v_b IS NOT NULL THEN v_th_pe := v_th_pe || jsonb_build_object(v_code, v_b); END IF;
    IF (v_a - 'label' - 'unit') IS DISTINCT FROM (v_b - 'label' - 'unit') THEN v_changed := true; END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'scenario', jsonb_build_object('id', sc.id, 'scenario_key', sc.scenario_key, 'version', sc.version,
        'name', sc.name, 'description', sc.description, 'regulator_id', sc.regulator_id, 'sector_id', sc.sector_id,
        'approved_by', sc.approved_by, 'approved_at', sc.approved_at),
    'shocks', v_shocks,
    'entity_id', _entity_id, 'sector_id', v_sector,
    'return', jsonb_build_object('return_definition_id', c.return_definition_id, 'return_filing_id', c.return_filing_id,
        'filing_reference', c.filing_reference, 'version_id', c.version_id, 'version_number', c.version_number,
        'accepted_at', c.accepted_at, 'period_end', c.period_end, 'period_label', c.period_label,
        'reporting_currency', c.reporting_currency),
    'values', v_values, 'collected', v_collected, 'formulas', v_formulas,
    'threshold_date', v_today, 'thresholds', v_th,
    'thresholds_at_period_end', v_th_pe, 'thresholds_changed', v_changed);
END $fn$;

-- 6. Scenario commands -----------------------------------------------------------------------------
CREATE FUNCTION public.prudential_stress_scenario_require_manage(_regulator_id uuid)
RETURNS uuid LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_uid uuid := auth.uid();
BEGIN
  PERFORM public.enforce_permission('prudential_supervision','manage_config');
  IF NOT public.is_super_admin(v_uid)
     AND NOT public.user_has_regulator_authority(v_uid, 'prudential_supervision', 'manage_config', _regulator_id) THEN
    RAISE EXCEPTION 'REGULATOR_OUT_OF_SCOPE: you do not manage prudential configuration for this regulator'
      USING ERRCODE = '42501';
  END IF;
  RETURN v_uid;
END $fn$;

CREATE FUNCTION public.prudential_stress_scenario_save(_payload jsonb, _scenario_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE
  v_uid uuid; cur public.prudential_stress_scenarios; tgt public.prudential_stress_scenarios;
  v_before jsonb; v_name text := NULLIF(btrim(_payload->>'name'), '');
  v_reg uuid; v_sector uuid; v_new boolean := false;
  s record; m record; v_seen text[] := '{}';
BEGIN
  IF _scenario_id IS NOT NULL THEN
    SELECT * INTO cur FROM public.prudential_stress_scenarios WHERE id = _scenario_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'SCENARIO_NOT_FOUND: scenario not found' USING ERRCODE = 'P0002'; END IF;
    v_reg := cur.regulator_id;
  ELSE
    v_reg := NULLIF(_payload->>'regulator_id', '')::uuid;
    IF v_reg IS NULL THEN RAISE EXCEPTION 'REGULATOR_REQUIRED: choose the regulator this scenario belongs to' USING ERRCODE = 'P0001'; END IF;
  END IF;
  v_uid := public.prudential_stress_scenario_require_manage(v_reg);

  IF v_name IS NULL THEN RAISE EXCEPTION 'NAME_REQUIRED: a scenario needs a name' USING ERRCODE = 'P0001'; END IF;
  v_sector := CASE WHEN _payload ? 'sector_id' THEN NULLIF(_payload->>'sector_id', '')::uuid ELSE cur.sector_id END;
  IF v_sector IS NOT NULL AND NOT EXISTS (
       SELECT 1 FROM public.sectors x WHERE x.id = v_sector AND (x.regulator_id IS NULL OR x.regulator_id = v_reg)) THEN
    RAISE EXCEPTION 'SECTOR_NOT_OF_REGULATOR: that sector does not belong to the scenario''s regulator' USING ERRCODE = 'P0001';
  END IF;

  IF _scenario_id IS NULL THEN
    INSERT INTO public.prudential_stress_scenarios(name, description, regulator_id, sector_id, status, created_by, updated_by)
    VALUES (v_name, NULLIF(btrim(_payload->>'description'), ''), v_reg, v_sector, 'draft', v_uid, v_uid)
    RETURNING * INTO tgt;
    v_new := true;
  ELSIF cur.status IN ('draft','returned') THEN
    v_before := to_jsonb(cur);
    UPDATE public.prudential_stress_scenarios x
       SET name = v_name,
           description = CASE WHEN _payload ? 'description' THEN NULLIF(btrim(_payload->>'description'), '') ELSE x.description END,
           sector_id = v_sector, status = 'draft', updated_by = v_uid, updated_at = now()
     WHERE x.id = cur.id RETURNING * INTO tgt;
  ELSIF cur.status = 'approved' THEN
    IF EXISTS (SELECT 1 FROM public.prudential_stress_scenarios x
                WHERE x.scenario_key = cur.scenario_key AND x.status IN ('draft','pending_approval','returned')) THEN
      RAISE EXCEPTION 'OPEN_VERSION_EXISTS: this scenario already has an unapproved version; change that one' USING ERRCODE = 'P0001';
    END IF;
    INSERT INTO public.prudential_stress_scenarios(scenario_key, version, name, description, regulator_id, sector_id, status, created_by, updated_by)
    VALUES (cur.scenario_key,
            (SELECT max(x.version) + 1 FROM public.prudential_stress_scenarios x WHERE x.scenario_key = cur.scenario_key),
            v_name,
            CASE WHEN _payload ? 'description' THEN NULLIF(btrim(_payload->>'description'), '') ELSE cur.description END,
            v_reg, v_sector, 'draft', v_uid, v_uid)
    RETURNING * INTO tgt;
    v_new := true;
  ELSE
    RAISE EXCEPTION 'SCENARIO_LOCKED: a scenario that is % cannot be changed', replace(cur.status, '_', ' ') USING ERRCODE = 'P0001';
  END IF;

  IF _payload ? 'shocks' OR v_new THEN
    DELETE FROM public.prudential_stress_scenario_shocks WHERE scenario_id = tgt.id;
    FOR s IN
      SELECT x.metric_code, x.shock_type, x.shock_value
        FROM jsonb_to_recordset(CASE WHEN _payload ? 'shocks' THEN _payload->'shocks'
               ELSE (SELECT COALESCE(jsonb_agg(jsonb_build_object('metric_code', o.metric_code, 'shock_type', o.shock_type, 'shock_value', o.shock_value)), '[]'::jsonb)
                       FROM public.prudential_stress_scenario_shocks o WHERE o.scenario_id = cur.id) END)
             AS x(metric_code text, shock_type text, shock_value numeric)
    LOOP
      SELECT rm.id, rm.code, rm.is_active, rm.is_calculated INTO m
        FROM public.regulatory_metrics rm WHERE rm.code = s.metric_code;
      IF NOT FOUND OR NOT m.is_active THEN
        RAISE EXCEPTION 'SHOCK_METRIC_UNKNOWN: "%" is not an active measurement', s.metric_code USING ERRCODE = 'P0001';
      END IF;
      IF m.is_calculated OR EXISTS (SELECT 1 FROM public.metric_calculation_rules r
                                     WHERE r.regulatory_metric_id = m.id AND r.is_active) THEN
        RAISE EXCEPTION 'SHOCK_ON_CALCULATED: "%" is a calculated ratio; shock the reported amounts it is calculated from', s.metric_code
          USING ERRCODE = 'P0001';
      END IF;
      IF s.shock_type IS NULL OR s.shock_type NOT IN ('percent','absolute') THEN
        RAISE EXCEPTION 'SHOCK_TYPE_INVALID: a shock is a percent or an absolute change' USING ERRCODE = 'P0001';
      END IF;
      IF s.shock_value IS NULL THEN
        RAISE EXCEPTION 'SHOCK_VALUE_REQUIRED: enter the size of the change for "%"', s.metric_code USING ERRCODE = 'P0001';
      END IF;
      IF s.shock_type = 'percent' AND s.shock_value < -100 THEN
        RAISE EXCEPTION 'SHOCK_PERCENT_RANGE: a percent change cannot be below -100' USING ERRCODE = 'P0001';
      END IF;
      IF m.code = ANY(v_seen) THEN
        RAISE EXCEPTION 'SHOCK_DUPLICATE: "%" is listed more than once', s.metric_code USING ERRCODE = 'P0001';
      END IF;
      v_seen := v_seen || m.code;
      INSERT INTO public.prudential_stress_scenario_shocks(scenario_id, regulatory_metric_id, metric_code, shock_type, shock_value)
      VALUES (tgt.id, m.id, m.code, s.shock_type, s.shock_value);
    END LOOP;
  END IF;

  INSERT INTO public.prudential_stress_scenario_contributors(scenario_id, user_id)
  VALUES (tgt.id, v_uid) ON CONFLICT DO NOTHING;

  PERFORM public.prudential_audit_event('prudential_stress_scenario_saved', 'prudential_stress_scenario', tgt.id,
    v_before,
    to_jsonb(tgt) || jsonb_build_object('shocks', (SELECT COALESCE(jsonb_agg(jsonb_build_object('metric_code', o.metric_code,
        'shock_type', o.shock_type, 'shock_value', o.shock_value) ORDER BY o.metric_code), '[]'::jsonb)
        FROM public.prudential_stress_scenario_shocks o WHERE o.scenario_id = tgt.id)),
    jsonb_build_object('config', 'stress_scenario', 'version', tgt.version), NULL,
    CASE WHEN v_new THEN 'CREATE'::public.compliance_audit_action ELSE 'UPDATE'::public.compliance_audit_action END);
  RETURN to_jsonb(tgt);
END $fn$;

CREATE FUNCTION public.prudential_stress_scenario_submit(_scenario_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_uid uuid; cur public.prudential_stress_scenarios; tgt public.prudential_stress_scenarios;
BEGIN
  SELECT * INTO cur FROM public.prudential_stress_scenarios WHERE id = _scenario_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'SCENARIO_NOT_FOUND: scenario not found' USING ERRCODE = 'P0002'; END IF;
  v_uid := public.prudential_stress_scenario_require_manage(cur.regulator_id);
  IF cur.status NOT IN ('draft','returned') THEN
    RAISE EXCEPTION 'SCENARIO_NOT_DRAFT: only a draft can be submitted for approval' USING ERRCODE = 'P0001';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.prudential_stress_scenario_shocks s WHERE s.scenario_id = cur.id) THEN
    RAISE EXCEPTION 'NO_SHOCKS: add at least one shock before submitting' USING ERRCODE = 'P0001';
  END IF;
  UPDATE public.prudential_stress_scenarios x
     SET status = 'pending_approval', submitted_by = v_uid, submitted_at = now(), updated_at = now()
   WHERE x.id = cur.id RETURNING * INTO tgt;
  PERFORM public.prudential_audit_event('prudential_stress_scenario_submitted', 'prudential_stress_scenario', tgt.id,
    to_jsonb(cur), to_jsonb(tgt), jsonb_build_object('config', 'stress_scenario', 'version', tgt.version), NULL,
    'WORKFLOW_TRANSITION'::public.compliance_audit_action);
  RETURN to_jsonb(tgt);
END $fn$;

CREATE FUNCTION public.prudential_stress_scenario_decide(_scenario_id uuid, _decision text, _reason text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_uid uuid; cur public.prudential_stress_scenarios; tgt public.prudential_stress_scenarios;
        v_reason text := NULLIF(btrim(COALESCE(_reason, '')), '');
BEGIN
  SELECT * INTO cur FROM public.prudential_stress_scenarios WHERE id = _scenario_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'SCENARIO_NOT_FOUND: scenario not found' USING ERRCODE = 'P0002'; END IF;
  v_uid := public.prudential_stress_scenario_require_manage(cur.regulator_id);
  IF _decision IS NULL OR _decision NOT IN ('approve','return') THEN
    RAISE EXCEPTION 'DECISION_INVALID: the decision is approve or return' USING ERRCODE = 'P0001';
  END IF;
  IF cur.status <> 'pending_approval' THEN
    RAISE EXCEPTION 'SCENARIO_NOT_PENDING: only a scenario pending approval can be approved or returned' USING ERRCODE = 'P0001';
  END IF;
  -- No exemption, Super Administrator included.
  IF v_uid = cur.submitted_by OR v_uid = cur.created_by
     OR EXISTS (SELECT 1 FROM public.prudential_stress_scenario_contributors c
                 WHERE c.scenario_id = cur.id AND c.user_id = v_uid) THEN
    RAISE EXCEPTION 'SAME_PERSON: you created, changed or submitted this scenario, so another officer must approve or return it'
      USING ERRCODE = 'P0001';
  END IF;

  IF _decision = 'return' THEN
    IF v_reason IS NULL OR length(v_reason) < 10 THEN
      RAISE EXCEPTION 'RETURN_REASON_REQUIRED: give a reason of at least 10 characters' USING ERRCODE = 'P0001';
    END IF;
    UPDATE public.prudential_stress_scenarios x
       SET status = 'returned', returned_by = v_uid, returned_at = now(), return_reason = v_reason, updated_at = now()
     WHERE x.id = cur.id RETURNING * INTO tgt;
  ELSE
    UPDATE public.prudential_stress_scenarios x
       SET status = 'retired', retired_by = v_uid, retired_at = now(),
           retire_reason = 'Replaced by version ' || cur.version, updated_at = now()
     WHERE x.scenario_key = cur.scenario_key AND x.status = 'approved';
    UPDATE public.prudential_stress_scenarios x
       SET status = 'approved', approved_by = v_uid, approved_at = now(), updated_at = now()
     WHERE x.id = cur.id RETURNING * INTO tgt;
  END IF;

  PERFORM public.prudential_audit_event(
    CASE WHEN _decision = 'approve' THEN 'prudential_stress_scenario_approved' ELSE 'prudential_stress_scenario_returned' END,
    'prudential_stress_scenario', tgt.id, to_jsonb(cur), to_jsonb(tgt),
    jsonb_build_object('config', 'stress_scenario', 'version', tgt.version), v_reason,
    CASE WHEN _decision = 'approve' THEN 'APPROVE'::public.compliance_audit_action ELSE 'REJECT'::public.compliance_audit_action END);
  RETURN to_jsonb(tgt);
END $fn$;

CREATE FUNCTION public.prudential_stress_scenario_retire(_scenario_id uuid, _reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_uid uuid; cur public.prudential_stress_scenarios; tgt public.prudential_stress_scenarios;
        v_reason text := NULLIF(btrim(COALESCE(_reason, '')), '');
BEGIN
  SELECT * INTO cur FROM public.prudential_stress_scenarios WHERE id = _scenario_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'SCENARIO_NOT_FOUND: scenario not found' USING ERRCODE = 'P0002'; END IF;
  v_uid := public.prudential_stress_scenario_require_manage(cur.regulator_id);
  IF cur.status <> 'approved' THEN
    RAISE EXCEPTION 'SCENARIO_NOT_APPROVED: only an approved scenario can be retired' USING ERRCODE = 'P0001';
  END IF;
  IF v_reason IS NULL OR length(v_reason) < 10 THEN
    RAISE EXCEPTION 'RETIRE_REASON_REQUIRED: give a reason of at least 10 characters' USING ERRCODE = 'P0001';
  END IF;
  UPDATE public.prudential_stress_scenarios x
     SET status = 'retired', retired_by = v_uid, retired_at = now(), retire_reason = v_reason, updated_at = now()
   WHERE x.id = cur.id RETURNING * INTO tgt;
  PERFORM public.prudential_audit_event('prudential_stress_scenario_retired', 'prudential_stress_scenario', tgt.id,
    to_jsonb(cur), to_jsonb(tgt), jsonb_build_object('config', 'stress_scenario', 'version', tgt.version), v_reason,
    'UPDATE'::public.compliance_audit_action);
  RETURN to_jsonb(tgt);
END $fn$;

-- 7. Run ----------------------------------------------------------------------------------------------
CREATE FUNCTION public.prudential_stress_scenario_run(_entity_id uuid, _scenario_id uuid, _return_definition_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE
  v_uid uuid := auth.uid(); sc public.prudential_stress_scenarios;
  v_sector uuid; v_def uuid := _return_definition_id; v_types int; c record;
  v_inputs jsonb; v_results jsonb; v_no int; v_run public.prudential_stress_scenario_runs;
BEGIN
  PERFORM public.enforce_permission('prudential_supervision','edit');
  IF NOT EXISTS (SELECT 1 FROM public.licensees l WHERE l.id = _entity_id) THEN
    RAISE EXCEPTION 'INSTITUTION_NOT_FOUND: institution not found' USING ERRCODE = 'P0002';
  END IF;
  SELECT l.sector_id INTO v_sector FROM public.licensees l WHERE l.id = _entity_id;
  IF NOT public.has_scoped_permission(v_uid, 'prudential_supervision', 'edit', _entity_id, v_sector, NULL::uuid)
     OR NOT public.can_read_prudential_entity(v_uid, _entity_id) THEN
    RAISE EXCEPTION 'OUT_OF_SCOPE: this institution is outside your supervisory scope' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO sc FROM public.prudential_stress_scenarios WHERE id = _scenario_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'SCENARIO_NOT_FOUND: scenario not found' USING ERRCODE = 'P0002'; END IF;
  IF sc.status <> 'approved' THEN
    RAISE EXCEPTION 'SCENARIO_NOT_APPROVED: only an approved scenario can be run' USING ERRCODE = 'P0001';
  END IF;
  IF NOT (sc.regulator_id = ANY(public.sec_entity_regulators(_entity_id))) THEN
    RAISE EXCEPTION 'REGULATOR_MISMATCH: this scenario belongs to a different regulator from the institution' USING ERRCODE = 'P0001';
  END IF;
  IF sc.sector_id IS NOT NULL AND sc.sector_id IS DISTINCT FROM v_sector THEN
    RAISE EXCEPTION 'SECTOR_MISMATCH: this scenario is for a different sector from the institution' USING ERRCODE = 'P0001';
  END IF;

  SELECT count(*) INTO v_types FROM public.prudential_stress_return_candidates_internal(_entity_id);
  IF v_types = 0 THEN
    RAISE EXCEPTION 'NO_ACCEPTED_RETURN: this institution has no accepted return' USING ERRCODE = 'P0001';
  END IF;
  IF v_def IS NULL THEN
    IF v_types > 1 THEN
      RAISE EXCEPTION 'RETURN_TYPE_REQUIRED: this institution files more than one type of return; choose one' USING ERRCODE = 'P0001';
    END IF;
    SELECT x.return_definition_id INTO v_def FROM public.prudential_stress_return_candidates_internal(_entity_id) x;
  END IF;
  SELECT * INTO c FROM public.prudential_stress_return_candidates_internal(_entity_id) x WHERE x.return_definition_id = v_def;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'NO_ACCEPTED_RETURN: this institution has no accepted return of that type' USING ERRCODE = 'P0001';
  END IF;
  IF public.prudential_stress_shocked_reported_internal(c.version_id, sc.id) = 0 THEN
    RAISE EXCEPTION 'NO_SHOCKED_MEASUREMENT_REPORTED: that return reports none of the measurements this scenario shocks' USING ERRCODE = 'P0001';
  END IF;

  v_inputs := public.prudential_stress_run_inputs_internal(_entity_id, sc.id, v_def);
  v_results := public.prudential_stress_compute_internal(v_inputs);

  PERFORM pg_advisory_xact_lock(hashtextextended('prudential_stress_run:' || _entity_id::text, 0));
  SELECT COALESCE(max(r.run_number), 0) + 1 INTO v_no
    FROM public.prudential_stress_scenario_runs r WHERE r.entity_id = _entity_id;

  INSERT INTO public.prudential_stress_scenario_runs(
    entity_id, run_number, scenario_id, scenario_version, return_definition_id, return_filing_id,
    return_filing_version_id, period_end, sector_id, threshold_date, thresholds_changed, run_by,
    inputs, results, engine_version)
  VALUES (_entity_id, v_no, sc.id, sc.version, v_def, c.return_filing_id, c.version_id, c.period_end, v_sector,
    (v_inputs->>'threshold_date')::date, COALESCE((v_inputs->>'thresholds_changed')::boolean, false), v_uid,
    v_inputs, v_results, 'stress-scenario-1')
  RETURNING * INTO v_run;

  PERFORM public.prudential_audit_event('prudential_stress_scenario_run', 'prudential_stress_scenario_run', v_run.id,
    NULL, jsonb_build_object('run_number', v_run.run_number, 'scenario_id', sc.id, 'scenario_version', sc.version,
      'return_filing_version_id', c.version_id, 'summary', v_results->'summary'),
    jsonb_build_object('entity_id', _entity_id), NULL, 'CREATE'::public.compliance_audit_action);
  RETURN to_jsonb(v_run);
END $fn$;

-- 8. Reads ---------------------------------------------------------------------------------------------
CREATE FUNCTION public.prudential_stress_scenarios_list(_regulator_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF NOT public.prudential_stress_scenario_can_read(v_uid) THEN
    RAISE EXCEPTION 'permission denied: stress scenarios' USING ERRCODE = '42501';
  END IF;
  RETURN (
    SELECT COALESCE(jsonb_agg(to_jsonb(s) || jsonb_build_object(
        'regulator_name', rg.name, 'sector_name', sec.name,
        'created_by_name', pc.full_name, 'submitted_by_name', ps.full_name,
        'approved_by_name', pa.full_name, 'returned_by_name', pr.full_name, 'retired_by_name', pt.full_name,
        'caller_involved', (v_uid = s.created_by OR v_uid = s.submitted_by OR EXISTS (
            SELECT 1 FROM public.prudential_stress_scenario_contributors c WHERE c.scenario_id = s.id AND c.user_id = v_uid)),
        'has_open_version', EXISTS (SELECT 1 FROM public.prudential_stress_scenarios o
            WHERE o.scenario_key = s.scenario_key AND o.id <> s.id AND o.status IN ('draft','pending_approval','returned')),
        'shocks', (SELECT COALESCE(jsonb_agg(jsonb_build_object('metric_code', k.metric_code, 'metric_name', m.name,
            'unit', m.unit, 'shock_type', k.shock_type, 'shock_value', k.shock_value) ORDER BY k.metric_code), '[]'::jsonb)
            FROM public.prudential_stress_scenario_shocks k
            JOIN public.regulatory_metrics m ON m.id = k.regulatory_metric_id
           WHERE k.scenario_id = s.id))
      ORDER BY s.name, s.version DESC), '[]'::jsonb)
      FROM public.prudential_stress_scenarios s
      LEFT JOIN public.regulators rg ON rg.id = s.regulator_id
      LEFT JOIN public.sectors sec ON sec.id = s.sector_id
      LEFT JOIN public.profiles pc ON pc.id = s.created_by
      LEFT JOIN public.profiles ps ON ps.id = s.submitted_by
      LEFT JOIN public.profiles pa ON pa.id = s.approved_by
      LEFT JOIN public.profiles pr ON pr.id = s.returned_by
      LEFT JOIN public.profiles pt ON pt.id = s.retired_by
     WHERE _regulator_id IS NULL OR s.regulator_id = _regulator_id);
END $fn$;

CREATE FUNCTION public.prudential_stress_shockable_metrics()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
BEGIN
  IF NOT public.prudential_stress_scenario_can_read(auth.uid()) THEN
    RAISE EXCEPTION 'permission denied: stress scenarios' USING ERRCODE = '42501';
  END IF;
  RETURN (
    SELECT COALESCE(jsonb_agg(jsonb_build_object('code', m.code, 'name', m.name, 'unit', m.unit, 'data_type', m.data_type)
             ORDER BY m.name), '[]'::jsonb)
      FROM public.regulatory_metrics m
     WHERE m.is_active AND NOT m.is_calculated
       AND NOT EXISTS (SELECT 1 FROM public.metric_calculation_rules r WHERE r.regulatory_metric_id = m.id AND r.is_active));
END $fn$;

CREATE FUNCTION public.prudential_stress_scenarios_for_entity(_entity_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_sector uuid;
BEGIN
  IF NOT public.prudential_stress_run_can_read(auth.uid(), _entity_id) THEN
    RAISE EXCEPTION 'permission denied: stress scenario runs' USING ERRCODE = '42501';
  END IF;
  SELECT l.sector_id INTO v_sector FROM public.licensees l WHERE l.id = _entity_id;
  RETURN (
    SELECT COALESCE(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'version', s.version,
             'description', s.description,
             'shocks', (SELECT COALESCE(jsonb_agg(jsonb_build_object('metric_code', k.metric_code, 'metric_name', m.name,
                 'unit', m.unit, 'shock_type', k.shock_type, 'shock_value', k.shock_value) ORDER BY k.metric_code), '[]'::jsonb)
                 FROM public.prudential_stress_scenario_shocks k
                 JOIN public.regulatory_metrics m ON m.id = k.regulatory_metric_id
                WHERE k.scenario_id = s.id)) ORDER BY s.name), '[]'::jsonb)
      FROM public.prudential_stress_scenarios s
     WHERE s.status = 'approved'
       AND s.regulator_id = ANY(public.sec_entity_regulators(_entity_id))
       AND (s.sector_id IS NULL OR s.sector_id = v_sector));
END $fn$;

CREATE FUNCTION public.prudential_stress_run_return_options(_entity_id uuid, _scenario_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
BEGIN
  IF NOT public.prudential_stress_run_can_read(auth.uid(), _entity_id) THEN
    RAISE EXCEPTION 'permission denied: stress scenario runs' USING ERRCODE = '42501';
  END IF;
  RETURN (
    SELECT COALESCE(jsonb_agg(jsonb_build_object('return_definition_id', c.return_definition_id,
             'code', d.code, 'name', d.name, 'period_end', c.period_end, 'period_label', c.period_label,
             'filing_reference', c.filing_reference, 'version_number', c.version_number,
             'shocked_reported', public.prudential_stress_shocked_reported_internal(c.version_id, _scenario_id))
             ORDER BY d.name), '[]'::jsonb)
      FROM public.prudential_stress_return_candidates_internal(_entity_id) c
      LEFT JOIN public.return_definitions d ON d.id = c.return_definition_id
     WHERE public.prudential_stress_shocked_reported_internal(c.version_id, _scenario_id) > 0);
END $fn$;

CREATE FUNCTION public.prudential_stress_scenario_runs_list(_entity_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
BEGIN
  IF NOT public.prudential_stress_run_can_read(auth.uid(), _entity_id) THEN
    RAISE EXCEPTION 'permission denied: stress scenario runs' USING ERRCODE = '42501';
  END IF;
  RETURN (
    SELECT COALESCE(jsonb_agg(jsonb_build_object('id', r.id, 'run_number', r.run_number, 'run_at', r.run_at,
             'run_by', r.run_by, 'run_by_name', p.full_name,
             'scenario_name', r.inputs->'scenario'->>'name', 'scenario_version', r.scenario_version,
             'return_name', d.name, 'filing_reference', r.inputs->'return'->>'filing_reference',
             'period_end', r.period_end, 'threshold_date', r.threshold_date,
             'thresholds_changed', r.thresholds_changed, 'summary', r.results->'summary')
             ORDER BY r.run_number DESC), '[]'::jsonb)
      FROM public.prudential_stress_scenario_runs r
      LEFT JOIN public.profiles p ON p.id = r.run_by
      LEFT JOIN public.return_definitions d ON d.id = r.return_definition_id
     WHERE r.entity_id = _entity_id);
END $fn$;

CREATE FUNCTION public.prudential_stress_run_get(_run_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE r public.prudential_stress_scenario_runs;
BEGIN
  SELECT * INTO r FROM public.prudential_stress_scenario_runs WHERE id = _run_id;
  IF NOT FOUND OR NOT public.prudential_stress_run_can_read(auth.uid(), r.entity_id) THEN
    RAISE EXCEPTION 'permission denied: stress scenario runs' USING ERRCODE = '42501';
  END IF;
  RETURN to_jsonb(r) || jsonb_build_object(
    'run_by_name', (SELECT p.full_name FROM public.profiles p WHERE p.id = r.run_by),
    'return_name', (SELECT d.name FROM public.return_definitions d WHERE d.id = r.return_definition_id));
END $fn$;

CREATE FUNCTION public.prudential_stress_run_verify(_run_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE r public.prudential_stress_scenario_runs; v_again jsonb;
BEGIN
  SELECT * INTO r FROM public.prudential_stress_scenario_runs WHERE id = _run_id;
  IF NOT FOUND OR NOT public.prudential_stress_run_can_read(auth.uid(), r.entity_id) THEN
    RAISE EXCEPTION 'permission denied: stress scenario runs' USING ERRCODE = '42501';
  END IF;
  v_again := public.prudential_stress_compute_internal(r.inputs);
  RETURN jsonb_build_object('run_id', r.id, 'run_number', r.run_number, 'matches', v_again = r.results,
    'engine_version', r.engine_version,
    'differences', CASE WHEN v_again = r.results THEN '[]'::jsonb ELSE (
        SELECT COALESCE(jsonb_agg(k), '[]'::jsonb)
          FROM jsonb_object_keys(r.results) k
         WHERE (r.results->k) IS DISTINCT FROM (v_again->k)) END);
END $fn$;

-- 9. Who may call what ---------------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.prudential_stress_eval_internal(jsonb, text[], jsonb) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_stress_outcome_internal(numeric, jsonb) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_stress_compute_internal(jsonb) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_stress_threshold_at_internal(text, uuid, date) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_stress_return_candidates_internal(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_stress_shocked_reported_internal(uuid, uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_stress_run_inputs_internal(uuid, uuid, uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_stress_scenario_require_manage(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.prudential_stress_eval_internal(jsonb, text[], jsonb),
  public.prudential_stress_outcome_internal(numeric, jsonb),
  public.prudential_stress_compute_internal(jsonb),
  public.prudential_stress_threshold_at_internal(text, uuid, date),
  public.prudential_stress_return_candidates_internal(uuid),
  public.prudential_stress_shocked_reported_internal(uuid, uuid),
  public.prudential_stress_run_inputs_internal(uuid, uuid, uuid),
  public.prudential_stress_scenario_require_manage(uuid) TO service_role;

REVOKE ALL ON FUNCTION public.prudential_stress_scenario_can_read(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_run_can_read(uuid, uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_scenario_save(jsonb, uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_scenario_submit(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_scenario_decide(uuid, text, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_scenario_retire(uuid, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_scenario_run(uuid, uuid, uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_scenarios_list(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_shockable_metrics() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_scenarios_for_entity(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_run_return_options(uuid, uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_scenario_runs_list(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_run_get(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.prudential_stress_run_verify(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_stress_scenario_can_read(uuid),
  public.prudential_stress_run_can_read(uuid, uuid),
  public.prudential_stress_scenario_save(jsonb, uuid),
  public.prudential_stress_scenario_submit(uuid),
  public.prudential_stress_scenario_decide(uuid, text, text),
  public.prudential_stress_scenario_retire(uuid, text),
  public.prudential_stress_scenario_run(uuid, uuid, uuid),
  public.prudential_stress_scenarios_list(uuid),
  public.prudential_stress_shockable_metrics(),
  public.prudential_stress_scenarios_for_entity(uuid),
  public.prudential_stress_run_return_options(uuid, uuid),
  public.prudential_stress_scenario_runs_list(uuid),
  public.prudential_stress_run_get(uuid),
  public.prudential_stress_run_verify(uuid) TO authenticated, service_role;

COMMENT ON TABLE public.prudential_stress_scenario_runs IS
  'PRU-22: one row per scenario run with every input it used (scenario copy, reported values, formulas, thresholds). Immutable; never feeds breaches, alerts, stress events, actions or the risk of record.';