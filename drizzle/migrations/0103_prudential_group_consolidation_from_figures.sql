-- Group consolidation from members' accepted figures (PRU-21), 2026-12-08.
-- No existing snapshot, score or alert is changed. Rollback: .lovable/reviews/returns-prudential-fix/0103-group-consolidation.ROLLBACK.sql
--
-- PRU-21  Group "consolidated" ratios were averages of the members' ratios, the total of intragroup exposures
--         was taken off ratios (for example 12% minus 5,000,000), unaccepted submissions were used, and each
--         recompute overwrote the period's only snapshot. Now:
--           * only each member's latest ACCEPTED return for the period is used;
--           * reported amounts are added up (proportional members at their ownership share);
--           * eliminations are taken off reported amounts only, for amounts the methodology marks "eliminate";
--           * ratios are recalculated from the consolidated amounts with the same formulas as a single return;
--           * every recompute is kept as a run in group_consolidation_runs; the snapshot points to the latest run.

CREATE TABLE IF NOT EXISTS public.group_consolidation_runs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id uuid NOT NULL REFERENCES public.financial_groups(id) ON DELETE CASCADE,
  period_key text NOT NULL,
  methodology_version integer,
  member_count integer NOT NULL,
  members_used jsonb NOT NULL,
  ratios jsonb NOT NULL,
  eliminations jsonb NOT NULL,
  computed_by uuid,
  computed_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS group_consolidation_runs_group_period_idx
  ON public.group_consolidation_runs (group_id, period_key, computed_at DESC);
ALTER TABLE public.group_consolidation_runs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS group_consolidation_runs_read ON public.group_consolidation_runs;
CREATE POLICY group_consolidation_runs_read ON public.group_consolidation_runs
  FOR SELECT TO authenticated USING (public.can_read_financial_group(auth.uid(), group_id));
REVOKE INSERT, UPDATE, DELETE ON public.group_consolidation_runs FROM authenticated, anon;

ALTER TABLE public.group_consolidated_snapshots ADD COLUMN IF NOT EXISTS run_id uuid;

CREATE OR REPLACE FUNCTION public.group_consolidated_recompute(_group_id uuid, _period_key text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_method public.group_consolidation_methods;
  v_matrix jsonb;
  v_ratios jsonb := '[]'::jsonb;
  v_elim jsonb;
  v_elim_total numeric := 0;
  v_elim_types text[];
  v_members int := 0;
  v_used jsonb;
  v_run uuid;
  v_base numeric;
  v_uplift numeric := 0;
  v_score numeric;
  v_band text;
  v_components jsonb;
  v_large int := 0;
  v_circ int := 0;
  v_high int := 0;
  rule record; dep text; v_expr text; v_val numeric; v_dep numeric; v_missing boolean;
  v_progress boolean; v_pass int := 0;
BEGIN
  IF NOT public.can_manage_financial_group(auth.uid()) THEN
    RAISE EXCEPTION 'not authorised to recompute group consolidation';
  END IF;

  SELECT * INTO v_method FROM public.group_consolidation_methods
   WHERE group_id = _group_id AND is_active ORDER BY version DESC LIMIT 1;
  v_elim_types := COALESCE(v_method.eliminate_exposure_types, ARRAY['loan','deposit','capital']::text[]);

  SELECT COUNT(*) INTO v_members FROM public.financial_group_members
   WHERE group_id = _group_id AND consolidation_treatment <> 'excluded';

  v_matrix := public.intragroup_exposure_matrix(_group_id, _period_key);
  v_large := jsonb_array_length(v_matrix->'large_exposures');
  v_circ := jsonb_array_length(v_matrix->'circular_chains');

  SELECT COALESCE(SUM(amount),0) INTO v_elim_total
  FROM public.intragroup_exposures
  WHERE group_id = _group_id AND period_key = _period_key AND exposure_type = ANY (v_elim_types);

  v_elim := jsonb_build_object('total', v_elim_total, 'types', v_elim_types,
                               'by_type', COALESCE(v_matrix->'by_type', '{}'::jsonb),
                               'applied_to', 'reported amounts marked eliminate in the methodology');

  -- Each member's latest accepted return for the period.
  CREATE TEMP TABLE IF NOT EXISTS _grp_ver (licensee_id uuid, version_id uuid, factor numeric) ON COMMIT DROP;
  CREATE TEMP TABLE IF NOT EXISTS _grp_val (code text, metric_id uuid, label text, unit text,
    value numeric, contributors int, gross numeric, eliminated numeric, method text) ON COMMIT DROP;
  TRUNCATE _grp_ver; TRUNCATE _grp_val;

  INSERT INTO _grp_ver
  SELECT DISTINCT ON (m.licensee_id) m.licensee_id, rfv.id,
         CASE WHEN m.consolidation_treatment = 'proportional' THEN COALESCE(m.ownership_percentage, 100) / 100.0 ELSE 1 END
    FROM public.financial_group_members m
    JOIN public.return_filings rf ON rf.entity_id = m.licensee_id
    JOIN public.reporting_periods rp ON rp.id = rf.reporting_period_id AND rp.period_label = _period_key
    JOIN public.return_filing_versions rfv ON rfv.return_filing_id = rf.id AND rfv.status = 'ACCEPTED'
   WHERE m.group_id = _group_id AND m.consolidation_treatment <> 'excluded'
     AND (m.end_date IS NULL OR m.end_date >= CURRENT_DATE)
   ORDER BY m.licensee_id, rfv.version_number DESC;

  SELECT COALESCE(jsonb_agg(jsonb_build_object('licensee_id', licensee_id, 'version_id', version_id, 'factor', factor)), '[]'::jsonb)
    INTO v_used FROM _grp_ver;

  -- Reported amounts: summed, then eliminations taken off amounts marked "eliminate".
  INSERT INTO _grp_val
  SELECT rm.code, rm.id, rm.name, rm.unit, NULL, COUNT(*), SUM(mv.value_numeric * gv.factor), 0, 'sum'
    FROM _grp_ver gv
    JOIN public.return_metric_values mv ON mv.return_filing_version_id = gv.version_id
     AND mv.source_kind <> 'CALCULATED' AND mv.availability = 'AVAILABLE' AND mv.value_numeric IS NOT NULL
    JOIN public.regulatory_metrics rm ON rm.id = mv.regulatory_metric_id
   GROUP BY rm.code, rm.id, rm.name, rm.unit;

  UPDATE _grp_val g SET eliminated = v_elim_total
   WHERE EXISTS (SELECT 1 FROM jsonb_array_elements(COALESCE(v_method.ratio_rules, '[]'::jsonb)) x
                  WHERE lower(x->>'ratio_key') = lower(g.code) AND COALESCE((x->>'eliminate')::boolean, false));
  UPDATE _grp_val SET value = gross - eliminated;

  -- Ratios: the single-return formulas, applied to the consolidated amounts.
  LOOP
    v_pass := v_pass + 1; v_progress := false;
    FOR rule IN
      SELECT DISTINCT ON (mcr.regulatory_metric_id) mcr.*, rm.code, rm.name, rm.unit
        FROM public.metric_calculation_rules mcr
        JOIN public.regulatory_metrics rm ON rm.id = mcr.regulatory_metric_id
       WHERE mcr.is_active AND rm.is_active
         AND NOT EXISTS (SELECT 1 FROM _grp_val g WHERE g.metric_id = rm.id)
       ORDER BY mcr.regulatory_metric_id, mcr.version DESC
    LOOP
      IF EXISTS (SELECT 1 FROM unnest(COALESCE(rule.dependency_metric_codes, '{}'::text[])) d(code)
                  WHERE NOT EXISTS (SELECT 1 FROM _grp_val g WHERE lower(g.code) = lower(d.code))) THEN
        CONTINUE;
      END IF;
      v_progress := true; v_expr := rule.expression; v_missing := false;
      FOREACH dep IN ARRAY COALESCE(rule.dependency_metric_codes, '{}'::text[]) LOOP
        SELECT g.value INTO v_dep FROM _grp_val g WHERE lower(g.code) = lower(dep);
        IF v_dep IS NULL THEN v_missing := true; EXIT; END IF;
        v_expr := regexp_replace(v_expr, '\m' || dep || '\M', '(' || v_dep::text || ')', 'gi');
      END LOOP;
      v_val := NULL;
      IF NOT v_missing THEN
        IF v_expr !~ '^[0-9+\-*/(). ]+$' THEN
          RAISE EXCEPTION 'Formula for metric % could not be resolved safely', rule.code;
        END IF;
        v_expr := regexp_replace(v_expr, '(?<![0-9.])([0-9]+)(?![0-9.])', '\1.0', 'g');
        BEGIN
          EXECUTE format('SELECT (%s)::numeric', v_expr) INTO v_val;
        EXCEPTION WHEN OTHERS THEN v_val := NULL;
        END;
      END IF;
      INSERT INTO _grp_val VALUES (rule.code, rule.regulatory_metric_id, rule.name, rule.unit, v_val,
        (SELECT COUNT(*) FROM _grp_ver), v_val, 0, 'formula');
    END LOOP;
    EXIT WHEN NOT v_progress OR v_pass >= 25;
  END LOOP;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'ratio_key', code, 'label', COALESCE(label, code),
      'display_format', CASE WHEN unit = '%' THEN 'percent' ELSE 'number' END,
      'method', method, 'contributors', contributors,
      'gross_value', gross, 'eliminated', eliminated, 'value', value,
      'state', CASE WHEN value IS NULL THEN 'CALCULATION_ERROR' ELSE 'CALCULATED' END
    ) ORDER BY code), '[]'::jsonb) INTO v_ratios FROM _grp_val;

  INSERT INTO public.group_consolidation_runs (group_id, period_key, methodology_version, member_count,
    members_used, ratios, eliminations, computed_by)
  VALUES (_group_id, _period_key, v_method.version, v_members, v_used, v_ratios, v_elim, auth.uid())
  RETURNING id INTO v_run;

  INSERT INTO public.group_consolidated_snapshots (group_id, period_key, ratios, eliminations, member_count, methodology_version, computed_at, computed_by, run_id)
  VALUES (_group_id, _period_key, v_ratios, v_elim, v_members, v_method.version, now(), auth.uid(), v_run)
  ON CONFLICT (group_id, period_key) DO UPDATE
    SET ratios = EXCLUDED.ratios, eliminations = EXCLUDED.eliminations,
        member_count = EXCLUDED.member_count, methodology_version = EXCLUDED.methodology_version,
        computed_at = now(), computed_by = auth.uid(), run_id = EXCLUDED.run_id;

  -- group score from member risk scores (unchanged)
  SELECT AVG(s.score) INTO v_base
  FROM public.financial_group_members m
  JOIN public.entity_risk_scores s ON s.entity_id = m.licensee_id AND s.is_current
  WHERE m.group_id = _group_id AND m.consolidation_treatment <> 'excluded';

  SELECT COUNT(*) INTO v_high
  FROM public.financial_group_members m
  JOIN public.entity_risk_scores s ON s.entity_id = m.licensee_id AND s.is_current
  WHERE m.group_id = _group_id AND s.band IN ('high','critical');

  v_uplift := LEAST(15, 5 * v_large + CASE WHEN v_circ > 0 THEN 10 ELSE 0 END);
  v_score := LEAST(100, ROUND(COALESCE(v_base, 0) + v_uplift, 2));
  v_band := CASE WHEN v_score >= 75 THEN 'critical' WHEN v_score >= 50 THEN 'high'
                 WHEN v_score >= 25 THEN 'medium' ELSE 'low' END;

  v_components := jsonb_build_object(
    'member_score_average', v_base,
    'members_scored', (SELECT COUNT(*) FROM public.financial_group_members m
                        JOIN public.entity_risk_scores s ON s.entity_id = m.licensee_id AND s.is_current
                       WHERE m.group_id = _group_id),
    'members_total', v_members,
    'members_high_or_critical', v_high,
    'large_exposures', v_large,
    'circular_chains', v_circ,
    'contagion_uplift', v_uplift,
    'base_available', v_base IS NOT NULL,
    'consolidation_run_id', v_run
  );

  INSERT INTO public.group_risk_scores (group_id, period_key, score, band, components, is_current, computed_at, computed_by)
  VALUES (_group_id, _period_key, v_score, v_band, v_components, true, now(), auth.uid())
  ON CONFLICT (group_id, period_key) DO UPDATE
    SET score = EXCLUDED.score, band = EXCLUDED.band, components = EXCLUDED.components,
        is_current = true, computed_at = now(), computed_by = auth.uid();

  UPDATE public.group_risk_scores SET is_current = false
   WHERE group_id = _group_id AND period_key <> _period_key AND is_current;

  PERFORM public.group_ewi_evaluate(_group_id, _period_key);

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (auth.uid(), 'GROUP_CONSOLIDATED_RECOMPUTED', 'financial_group', _group_id::text,
          jsonb_build_object('period_key', _period_key, 'score', v_score, 'band', v_band, 'run_id', v_run,
                             'members_used', jsonb_array_length(v_used)));

  RETURN jsonb_build_object('ok', true, 'period_key', _period_key, 'run_id', v_run, 'ratios', v_ratios,
                            'eliminations', v_elim, 'members_used', v_used, 'score', v_score, 'band', v_band,
                            'components', v_components, 'matrix', v_matrix);
END;
$$;
REVOKE ALL ON FUNCTION public.group_consolidated_recompute(uuid, text) FROM anon, PUBLIC;
GRANT EXECUTE ON FUNCTION public.group_consolidated_recompute(uuid, text) TO authenticated;
