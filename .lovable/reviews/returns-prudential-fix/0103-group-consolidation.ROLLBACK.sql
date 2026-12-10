-- Rollback for 0103 (PRU-21): restores the previous group consolidation; drops the run history.

-- previous definition from supabase/migrations/20260806055647_570839f3-f9f6-45e1-8ddc-79f86bbc99f1.sql
CREATE OR REPLACE FUNCTION public.group_consolidated_recompute(_group_id uuid, _period_key text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_method public.group_consolidation_methods;
  v_matrix jsonb;
  v_ratios jsonb := '[]'::jsonb;
  v_elim jsonb;
  v_elim_total numeric := 0;
  v_members int := 0;
  v_base numeric;
  v_uplift numeric := 0;
  v_score numeric;
  v_band text;
  v_components jsonb;
  v_large int := 0;
  v_circ int := 0;
  v_high int := 0;
BEGIN
  IF NOT public.can_manage_financial_group(auth.uid()) THEN
    RAISE EXCEPTION 'not authorised to recompute group consolidation';
  END IF;

  SELECT * INTO v_method FROM public.group_consolidation_methods
   WHERE group_id = _group_id AND is_active ORDER BY version DESC LIMIT 1;

  SELECT COUNT(*) INTO v_members FROM public.financial_group_members
   WHERE group_id = _group_id AND consolidation_treatment <> 'excluded';

  v_matrix := public.intragroup_exposure_matrix(_group_id, _period_key);
  v_large := jsonb_array_length(v_matrix->'large_exposures');
  v_circ := jsonb_array_length(v_matrix->'circular_chains');

  -- eliminations restricted to configured exposure types
  SELECT COALESCE(SUM(amount),0) INTO v_elim_total
  FROM public.intragroup_exposures
  WHERE group_id = _group_id AND period_key = _period_key
    AND exposure_type = ANY (COALESCE(v_method.eliminate_exposure_types, ARRAY['loan','deposit','capital']::text[]));

  SELECT jsonb_build_object(
           'total', v_elim_total,
           'types', COALESCE(v_method.eliminate_exposure_types, ARRAY['loan','deposit','capital']::text[]),
           'by_type', COALESCE(v_matrix->'by_type', '{}'::jsonb))
    INTO v_elim;

  -- consolidated ratios
  WITH mr AS (
    SELECT r.*, m.consolidation_treatment, COALESCE(m.ownership_percentage, 100) AS own_pct
    FROM public.group_member_ratios(_group_id, _period_key) r
    JOIN public.financial_group_members m
      ON m.licensee_id = r.licensee_id AND m.group_id = _group_id
  ), rules AS (
    SELECT (x->>'ratio_key') AS ratio_key, COALESCE(x->>'method','') AS method,
           COALESCE((x->>'eliminate')::boolean, false) AS eliminate
    FROM jsonb_array_elements(COALESCE(v_method.ratio_rules, '[]'::jsonb)) x
  ), agg AS (
    SELECT mr.ratio_key,
           MAX(mr.label) AS label,
           MAX(mr.display_format) AS display_format,
           COUNT(mr.value) AS contributors,
           SUM(mr.value * CASE WHEN mr.consolidation_treatment = 'proportional' THEN mr.own_pct/100.0 ELSE 1 END) AS sum_value,
           CASE WHEN SUM(CASE WHEN mr.value IS NULL THEN 0 ELSE mr.own_pct END) > 0
                THEN SUM(COALESCE(mr.value,0) * mr.own_pct) / SUM(CASE WHEN mr.value IS NULL THEN 0 ELSE mr.own_pct END)
                ELSE NULL END AS wavg_value,
           COALESCE(MAX(ru.method), '') AS rule_method,
           COALESCE(BOOL_OR(ru.eliminate), false) AS rule_eliminate
    FROM mr LEFT JOIN rules ru ON ru.ratio_key = mr.ratio_key
    GROUP BY mr.ratio_key
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'ratio_key', ratio_key,
    'label', COALESCE(label, ratio_key),
    'display_format', display_format,
    'method', eff_method,
    'contributors', contributors,
    'gross_value', gross,
    'eliminated', CASE WHEN rule_eliminate THEN v_elim_total ELSE 0 END,
    'value', CASE WHEN rule_eliminate AND gross IS NOT NULL THEN gross - v_elim_total ELSE gross END
  ) ORDER BY ratio_key), '[]'::jsonb) INTO v_ratios
  FROM (
    SELECT a.*,
      CASE WHEN a.rule_method <> '' THEN a.rule_method
           WHEN a.display_format IN ('percent','ratio') THEN 'weighted_avg'
           ELSE 'sum' END AS eff_method,
      CASE WHEN (CASE WHEN a.rule_method <> '' THEN a.rule_method
                      WHEN a.display_format IN ('percent','ratio') THEN 'weighted_avg'
                      ELSE 'sum' END) = 'sum'
           THEN a.sum_value ELSE a.wavg_value END AS gross
    FROM agg a
  ) z;

  INSERT INTO public.group_consolidated_snapshots (group_id, period_key, ratios, eliminations, member_count, methodology_version, computed_at, computed_by)
  VALUES (_group_id, _period_key, v_ratios, v_elim, v_members, v_method.version, now(), auth.uid())
  ON CONFLICT (group_id, period_key) DO UPDATE
    SET ratios = EXCLUDED.ratios, eliminations = EXCLUDED.eliminations,
        member_count = EXCLUDED.member_count, methodology_version = EXCLUDED.methodology_version,
        computed_at = now(), computed_by = auth.uid();

  -- group score from member risk scores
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
    'base_available', v_base IS NOT NULL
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
          jsonb_build_object('period_key', _period_key, 'score', v_score, 'band', v_band));

  RETURN jsonb_build_object('ok', true, 'period_key', _period_key, 'ratios', v_ratios,
                            'eliminations', v_elim, 'score', v_score, 'band', v_band,
                            'components', v_components, 'matrix', v_matrix);
END;
$$;

ALTER TABLE public.group_consolidated_snapshots DROP COLUMN IF EXISTS run_id;
DROP TABLE IF EXISTS public.group_consolidation_runs;
