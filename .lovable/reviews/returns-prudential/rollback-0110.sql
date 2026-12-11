-- Fix 10 of 12 - rollback for 0110_group_consolidation_runs (and what to do about 0111).
-- WRITTEN, NOT RUN. Review before use. Restores the earlier routines and write rules exactly as saved in
-- before-fix10/. It KEEPS: the group_consolidation_runs table and its rows (history), the two new snapshot
-- columns (latest_run_id, method_basis) and any snapshot produced by a run. Snapshots produced by runs keep
-- their figures; a recompute after rollback overwrites them with the earlier method again.
-- It also KEEPS group_member_camels / group_member_breaches (0111): the earlier prudential_group_consolidated
-- calls them and the group profile cannot load without them.
begin;

-- 1. write guards off, earlier write rules back
drop trigger if exists trg_gcs_client_write_guard on public.group_consolidated_snapshots;
drop trigger if exists trg_grs_client_write_guard on public.group_risk_scores;
CREATE POLICY gcs_write ON public.group_consolidated_snapshots FOR ALL TO authenticated USING (can_manage_financial_group(auth.uid())) WITH CHECK (can_manage_financial_group(auth.uid()));
CREATE POLICY grs_write ON public.group_risk_scores FOR ALL TO authenticated USING (can_manage_financial_group(auth.uid())) WITH CHECK (can_manage_financial_group(auth.uid()));

-- 2. earlier routine bodies
-- group_member_ratios
CREATE OR REPLACE FUNCTION public.group_member_ratios(_group_id uuid, _period_key text)
 RETURNS TABLE(licensee_id uuid, ratio_key text, label text, display_format text, value numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT DISTINCT ON (m.licensee_id, rm.code)
         m.licensee_id,
         rm.code AS ratio_key,
         rm.name AS label,
         CASE WHEN rm.unit = '%' THEN 'percent' ELSE 'number' END AS display_format,
         mv.value_numeric AS value
  FROM public.financial_group_members m
  JOIN public.return_filings rf ON rf.entity_id = m.licensee_id
  JOIN public.reporting_periods rp ON rp.id = rf.reporting_period_id
   AND rp.period_label = _period_key
  JOIN public.return_filing_versions rfv ON rfv.return_filing_id = rf.id
   AND rfv.status IN ('ACCEPTED', 'SUBMITTED', 'UNDER_REVIEW')
  JOIN public.return_metric_values mv ON mv.return_filing_version_id = rfv.id
   AND mv.source_kind = 'CALCULATED'
   AND COALESCE(mv.availability, 'AVAILABLE') = 'AVAILABLE'
   AND mv.value_numeric IS NOT NULL
  JOIN public.regulatory_metrics rm ON rm.id = mv.regulatory_metric_id
  WHERE m.group_id = _group_id
    AND m.consolidation_treatment <> 'excluded'
    AND (m.end_date IS NULL OR m.end_date >= CURRENT_DATE)
  ORDER BY m.licensee_id, rm.code,
           CASE WHEN rfv.status = 'ACCEPTED' THEN 0 ELSE 1 END,
           rfv.version_number DESC,
           COALESCE(mv.calculated_at, mv.recorded_at) DESC;
$function$
;

-- group_data_coverage
CREATE OR REPLACE FUNCTION public.group_data_coverage(_group_id uuid, _period_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_total int := 0;
  v_missing jsonb := '[]'::jsonb;
  v_missing_count int := 0;
BEGIN
  SELECT COUNT(*) INTO v_total
    FROM public.financial_group_members m
   WHERE m.group_id = _group_id AND m.consolidation_treatment <> 'excluded'
     AND (m.end_date IS NULL OR m.end_date >= CURRENT_DATE);

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'licensee_id', m.licensee_id,
           'name', l.name,
           'reason', 'no_return_data_for_period')), '[]'::jsonb),
         COUNT(*)
    INTO v_missing, v_missing_count
    FROM public.financial_group_members m
    JOIN public.licensees l ON l.id = m.licensee_id
   WHERE m.group_id = _group_id AND m.consolidation_treatment <> 'excluded'
     AND (m.end_date IS NULL OR m.end_date >= CURRENT_DATE)
     AND NOT EXISTS (
       SELECT 1
         FROM public.group_member_ratios(_group_id, _period_key) r
        WHERE r.licensee_id = m.licensee_id);

  RETURN jsonb_build_object(
    'members_total', v_total,
    'members_missing', v_missing_count,
    'members_with_data', GREATEST(v_total - v_missing_count, 0),
    'excluded_members', v_missing,
    'data_state', CASE
      WHEN v_total = 0 OR v_missing_count >= v_total THEN 'NO_GROUP_DATA'
      WHEN v_missing_count > 0 THEN 'PARTIAL_GROUP_DATA'
      ELSE 'COMPLETE_GROUP_DATA' END);
END $function$
;

-- group_consolidated_recompute
CREATE OR REPLACE FUNCTION public.group_consolidated_recompute(_group_id uuid, _period_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
$function$
;

-- prudential_group_consolidated
CREATE OR REPLACE FUNCTION public.prudential_group_consolidated(_group_id uuid, _period_key text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_period text;
  v_group jsonb;
  v_members jsonb;
  v_snapshot jsonb;
  v_score jsonb;
  v_alerts jsonb;
  v_heatmap jsonb;
  v_breaches jsonb;
  v_member_metrics jsonb;
  v_method jsonb;
BEGIN
  IF NOT public.can_read_financial_group(auth.uid(), _group_id) THEN
    RAISE EXCEPTION 'not authorised to view this financial group';
  END IF;

  v_period := COALESCE(_period_key,
    (SELECT w.period_label
       FROM public.financial_group_members m
       JOIN public.v_return_filing_workflow_state w ON w.entity_id = m.licensee_id
      WHERE m.group_id = _group_id
        AND w.status <> 'WITHDRAWN'
        AND w.period_label IS NOT NULL
      ORDER BY w.period_end DESC NULLS LAST LIMIT 1));

  SELECT to_jsonb(g) || jsonb_build_object('holding_entity_name', l.name)
    INTO v_group
  FROM public.financial_groups g
  LEFT JOIN public.licensees l ON l.id = g.holding_entity_id
  WHERE g.id = _group_id;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'member_id', m.id, 'licensee_id', m.licensee_id, 'name', l.name,
      'parent_member_id', m.parent_member_id, 'member_role', m.member_role,
      'ownership_percentage', m.ownership_percentage,
      'consolidation_treatment', m.consolidation_treatment,
      'effective_date', m.effective_date, 'end_date', m.end_date,
      'exclusion_rationale', m.exclusion_rationale,
      'ownership_variance_reason', m.ownership_variance_reason,
      'ownership_variance_note', m.ownership_variance_note,
      'notes', m.notes,
      'licensee_status', l.status, 'sector_id', l.sector_id,
      'sector_name', s.name,
      'systemic_importance', l.systemic_importance,
      'risk_score', rs.score, 'risk_band', rs.band
    ) ORDER BY CASE m.member_role WHEN 'ultimate_holding' THEN 0 ELSE 1 END, l.name), '[]'::jsonb)
    INTO v_members
  FROM public.financial_group_members m
  JOIN public.licensees l ON l.id = m.licensee_id
  LEFT JOIN public.sectors s ON s.id = l.sector_id
  LEFT JOIN public.entity_risk_scores rs ON rs.entity_id = m.licensee_id AND rs.is_current
  WHERE m.group_id = _group_id;

  SELECT to_jsonb(x) INTO v_snapshot FROM public.group_consolidated_snapshots x
   WHERE x.group_id = _group_id AND x.period_key = v_period;

  SELECT to_jsonb(x) INTO v_score FROM public.group_risk_scores x
   WHERE x.group_id = _group_id AND x.period_key = v_period;

  SELECT COALESCE(jsonb_agg(to_jsonb(a) ORDER BY a.created_at DESC), '[]'::jsonb) INTO v_alerts
    FROM public.group_ewi_alerts a WHERE a.group_id = _group_id;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'licensee_id', h.licensee_id, 'name', h.name,
      'ratings', h.ratings, 'overall_rating', h.overall_rating) ORDER BY h.name), '[]'::jsonb)
    INTO v_heatmap
    FROM public.group_member_camels(_group_id) h;

  SELECT COALESCE(jsonb_agg(to_jsonb(b)), '[]'::jsonb) INTO v_breaches
    FROM public.group_member_breaches(_group_id, v_period) b;

  SELECT COALESCE(jsonb_agg(to_jsonb(r)), '[]'::jsonb) INTO v_member_metrics
    FROM public.group_member_ratios(_group_id, v_period) r;

  SELECT to_jsonb(x) INTO v_method FROM public.group_consolidation_methods x
   WHERE x.group_id = _group_id AND x.is_active ORDER BY x.version DESC LIMIT 1;

  RETURN jsonb_build_object(
    'group', v_group,
    'period_key', v_period,
    'members', v_members,
    'snapshot', v_snapshot,
    'score', v_score,
    'alerts', v_alerts,
    'heatmap', v_heatmap,
    'breaches', v_breaches,
    'member_metrics', v_member_metrics,
    'methodology', v_method,
    'matrix', public.intragroup_exposure_matrix(_group_id, v_period));
END;
$function$
;

-- tg_gcm_validate
CREATE OR REPLACE FUNCTION public.tg_gcm_validate()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r jsonb; t text;
BEGIN
  IF jsonb_typeof(COALESCE(NEW.ratio_rules, '[]'::jsonb)) <> 'array' THEN
    RAISE EXCEPTION 'METHODOLOGY_RULES_NOT_ARRAY: ratio rules must be a list' USING ERRCODE = '22023';
  END IF;

  FOR r IN SELECT x FROM jsonb_array_elements(COALESCE(NEW.ratio_rules, '[]'::jsonb)) x LOOP
    IF jsonb_typeof(r) <> 'object' THEN
      RAISE EXCEPTION 'METHODOLOGY_RULE_NOT_OBJECT: each ratio rule must be an object' USING ERRCODE = '22023';
    END IF;
    IF COALESCE(btrim(r->>'ratio_key'), '') = '' THEN
      RAISE EXCEPTION 'METHODOLOGY_RULE_RATIO_KEY_REQUIRED: each ratio rule requires a ratio key' USING ERRCODE = '22023';
    END IF;
    IF COALESCE(r->>'method', 'sum') NOT IN ('sum', 'weighted_avg') THEN
      RAISE EXCEPTION 'METHODOLOGY_RULE_METHOD_UNSUPPORTED: aggregation method % is not supported by the consolidation engine (use sum or weighted_avg)', r->>'method'
        USING ERRCODE = '22023';
    END IF;
    IF r ? 'eliminate' AND jsonb_typeof(r->'eliminate') <> 'boolean' THEN
      RAISE EXCEPTION 'METHODOLOGY_RULE_ELIMINATE_INVALID: eliminate must be true or false' USING ERRCODE = '22023';
    END IF;
  END LOOP;

  FOREACH t IN ARRAY COALESCE(NEW.eliminate_exposure_types, ARRAY[]::text[]) LOOP
    IF t NOT IN ('loan', 'deposit', 'capital', 'guarantee', 'other') THEN
      RAISE EXCEPTION 'METHODOLOGY_EXPOSURE_TYPE_INVALID: % is not a supported exposure type', t
        USING ERRCODE = '22023';
    END IF;
  END LOOP;

  IF NEW.large_exposure_pct IS NULL OR NEW.large_exposure_pct < 0 OR NEW.large_exposure_pct > 100 THEN
    RAISE EXCEPTION 'METHODOLOGY_LARGE_EXPOSURE_PCT_INVALID: the large exposure threshold must be between 0 and 100'
      USING ERRCODE = '22023';
  END IF;

  RETURN NEW;
END; $function$
;

-- 3. Fix 10 internal routines no longer used
drop function if exists public.group_consolidation_compute(uuid, text);
drop function if exists public.group_member_accepted_values(uuid, text);
drop function if exists public.group_member_currency_fallback(uuid, date, uuid);
-- group_period_end stays: group_member_breaches (0111) uses it.

-- 4. check before committing
-- select polname from pg_policy where polname in ('gcs_write','grs_write');   -- 2 rows
-- select count(*) from public.group_consolidation_runs;                         -- unchanged
commit;
