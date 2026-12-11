-- Fix 10 of 12 - Group consolidation (PRU-21).
-- No existing snapshot, score, alert or methodology row is changed by this migration.

-- 1. Runs: every recompute is kept --------------------------------------------------------------
CREATE TABLE public.group_consolidation_runs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id uuid NOT NULL REFERENCES public.financial_groups(id) ON DELETE CASCADE,
  period_key text NOT NULL,
  period_end date,
  run_number integer NOT NULL,
  methodology_version integer,
  method_basis text NOT NULL DEFAULT 'consolidated_amounts_v1',
  members jsonb NOT NULL DEFAULT '[]'::jsonb,
  amounts jsonb NOT NULL DEFAULT '[]'::jsonb,
  ratios jsonb NOT NULL DEFAULT '[]'::jsonb,
  eliminations jsonb NOT NULL DEFAULT '{}'::jsonb,
  warnings jsonb NOT NULL DEFAULT '[]'::jsonb,
  data_state text,
  excluded_members jsonb NOT NULL DEFAULT '[]'::jsonb,
  member_count integer NOT NULL DEFAULT 0,
  score numeric,
  band text,
  score_components jsonb,
  computed_at timestamptz NOT NULL DEFAULT now(),
  computed_by uuid,
  CONSTRAINT gcr_unique UNIQUE (group_id, period_key, run_number),
  CONSTRAINT gcr_basis_check CHECK (method_basis IN ('consolidated_amounts_v1', 'legacy_member_ratio_average'))
);
CREATE INDEX idx_gcr_group_period ON public.group_consolidation_runs (group_id, period_key, run_number DESC);

GRANT SELECT ON public.group_consolidation_runs TO authenticated;
GRANT ALL ON public.group_consolidation_runs TO service_role;
ALTER TABLE public.group_consolidation_runs ENABLE ROW LEVEL SECURITY;
CREATE POLICY gcr_read ON public.group_consolidation_runs FOR SELECT TO authenticated
  USING (public.can_read_financial_group(auth.uid(), group_id));

COMMENT ON TABLE public.group_consolidation_runs IS
  'PRU-21: one row per group consolidation recompute. Written only by group_consolidated_recompute; never updated.';

ALTER TABLE public.group_consolidated_snapshots
  ADD COLUMN latest_run_id uuid REFERENCES public.group_consolidation_runs(id) ON DELETE SET NULL,
  ADD COLUMN method_basis text;
CREATE INDEX idx_gcs_latest_run ON public.group_consolidated_snapshots (latest_run_id);
COMMENT ON COLUMN public.group_consolidated_snapshots.latest_run_id IS
  'PRU-21: the run this snapshot shows. NULL = calculated with the earlier method (averages of member ratios).';

-- 2. Only the recompute routine writes results ----------------------------------------------------
CREATE OR REPLACE FUNCTION public.tg_group_result_client_write_guard()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $fn$
BEGIN
  IF current_user IN ('authenticated', 'anon') THEN
    RAISE EXCEPTION 'GROUP_RESULT_DIRECT_WRITE_REFUSED: consolidation results are written only by the recompute routine'
      USING ERRCODE = '42501';
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END $fn$;

CREATE OR REPLACE FUNCTION public.tg_group_consolidation_run_immutable()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $fn$
BEGIN
  RAISE EXCEPTION 'GROUP_RUN_IMMUTABLE: a consolidation run cannot be changed' USING ERRCODE = '42501';
END $fn$;

CREATE TRIGGER trg_gcr_client_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.group_consolidation_runs
  FOR EACH ROW EXECUTE FUNCTION public.tg_group_result_client_write_guard();
CREATE TRIGGER trg_gcr_immutable BEFORE UPDATE ON public.group_consolidation_runs
  FOR EACH ROW EXECUTE FUNCTION public.tg_group_consolidation_run_immutable();
CREATE TRIGGER trg_gcs_client_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.group_consolidated_snapshots
  FOR EACH ROW EXECUTE FUNCTION public.tg_group_result_client_write_guard();
CREATE TRIGGER trg_grs_client_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.group_risk_scores
  FOR EACH ROW EXECUTE FUNCTION public.tg_group_result_client_write_guard();

DROP POLICY IF EXISTS gcs_write ON public.group_consolidated_snapshots;
DROP POLICY IF EXISTS grs_write ON public.group_risk_scores;

-- 3. Period end and member figures ---------------------------------------------------------------
-- The end date a group period label stands for (the same date prudential_group_periods lists).
CREATE OR REPLACE FUNCTION public.group_period_end(_group_id uuid, _period_key text)
RETURNS date LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT max(p.period_end)
    FROM public.financial_group_members m
    JOIN public.return_filings f ON f.entity_id = m.licensee_id AND f.status <> 'WITHDRAWN'
    JOIN public.reporting_periods p ON p.id = f.reporting_period_id
   WHERE m.group_id = _group_id AND p.period_label = _period_key;
$fn$;

CREATE OR REPLACE FUNCTION public.group_member_currency_fallback(_entity_id uuid, _as_of date, _return_definition_id uuid)
RETURNS text LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v jsonb;
BEGIN
  BEGIN
    v := public.entity_reporting_currency_resolve(_entity_id, _as_of, _return_definition_id, NULL);
  EXCEPTION WHEN OTHERS THEN
    RETURN NULL;
  END;
  RETURN NULLIF(btrim(COALESCE(v->>'currency', '')), '');
END $fn$;

-- Each non-excluded member's figures from the latest ACCEPTED version of each of its returns whose
-- reporting period ends on the group period's end date. One row per member and measurement.
CREATE OR REPLACE FUNCTION public.group_member_accepted_values(_group_id uuid, _period_key text)
RETURNS TABLE(licensee_id uuid, consolidation_treatment text, weight numeric, metric_id uuid, code text,
              label text, data_type text, unit text, source_kind text, value numeric,
              return_filing_id uuid, version_id uuid, version_number integer, accepted_at timestamptz,
              currency text, reported_in_returns integer)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  WITH pe AS (SELECT public.group_period_end(_group_id, _period_key) AS period_end),
  src AS (
    SELECT m.licensee_id, m.consolidation_treatment,
           CASE WHEN m.consolidation_treatment = 'proportional'
                THEN COALESCE(m.ownership_percentage, 100) / 100.0 ELSE 1 END AS weight,
           rm.id AS metric_id, rm.code, rm.name AS label, rm.data_type, rm.unit,
           mv.source_kind, mv.value_numeric AS value,
           f.id AS return_filing_id, av.id AS version_id, av.version_number, av.accepted_at,
           COALESCE(NULLIF(btrim(f.reporting_currency), ''),
                    public.group_member_currency_fallback(f.entity_id, pe.period_end, f.return_definition_id)) AS currency
      FROM pe
      JOIN public.financial_group_members m ON m.group_id = _group_id
       AND m.consolidation_treatment <> 'excluded'
       AND (m.end_date IS NULL OR m.end_date >= CURRENT_DATE)
      JOIN public.return_filings f ON f.entity_id = m.licensee_id AND f.status <> 'WITHDRAWN'
      JOIN public.reporting_periods rp ON rp.id = f.reporting_period_id AND rp.period_end = pe.period_end
      JOIN LATERAL (
        SELECT v.id, v.version_number, v.accepted_at
          FROM public.return_filing_versions v
         WHERE v.return_filing_id = f.id AND v.status = 'ACCEPTED'
         ORDER BY v.version_number DESC LIMIT 1
      ) av ON true
      JOIN public.return_metric_values mv ON mv.return_filing_version_id = av.id
       AND COALESCE(mv.availability, 'AVAILABLE') = 'AVAILABLE'
       AND mv.value_numeric IS NOT NULL
      JOIN public.regulatory_metrics rm ON rm.id = mv.regulatory_metric_id
  ), counted AS (
    SELECT s.*, (count(*) OVER (PARTITION BY s.licensee_id, s.metric_id))::int AS reported_in_returns
      FROM src s
  )
  SELECT DISTINCT ON (c.licensee_id, c.metric_id)
         c.licensee_id, c.consolidation_treatment, c.weight, c.metric_id, c.code, c.label, c.data_type, c.unit,
         c.source_kind, c.value, c.return_filing_id, c.version_id, c.version_number, c.accepted_at,
         c.currency, c.reported_in_returns
    FROM counted c
   ORDER BY c.licensee_id, c.metric_id, c.accepted_at DESC NULLS LAST, c.version_number DESC, c.version_id;
$fn$;

-- Member ratios shown beside the consolidated figures: accepted versions only, matched by period end.
CREATE OR REPLACE FUNCTION public.group_member_ratios(_group_id uuid, _period_key text)
 RETURNS TABLE(licensee_id uuid, ratio_key text, label text, display_format text, value numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT a.licensee_id,
         a.code AS ratio_key,
         a.label,
         CASE WHEN a.unit = '%' THEN 'percent' ELSE 'number' END AS display_format,
         a.value
    FROM public.group_member_accepted_values(_group_id, _period_key) a
   WHERE a.source_kind = 'CALCULATED';
$function$;

-- Coverage: which summed members have accepted figures for the period.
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
  v_end date := public.group_period_end(_group_id, _period_key);
BEGIN
  SELECT COUNT(*) INTO v_total
    FROM public.financial_group_members m
   WHERE m.group_id = _group_id AND m.consolidation_treatment IN ('full', 'proportional')
     AND (m.end_date IS NULL OR m.end_date >= CURRENT_DATE);

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'licensee_id', m.licensee_id,
           'name', l.name,
           'reason', CASE WHEN v_end IS NULL OR NOT EXISTS (
                            SELECT 1 FROM public.return_filings f
                              JOIN public.reporting_periods rp ON rp.id = f.reporting_period_id
                             WHERE f.entity_id = m.licensee_id AND f.status <> 'WITHDRAWN'
                               AND rp.period_end = v_end)
                          THEN 'no_reporting_period_for_end_date'
                          ELSE 'no_accepted_return' END,
           'period_end', v_end) ORDER BY l.name), '[]'::jsonb),
         COUNT(*)
    INTO v_missing, v_missing_count
    FROM public.financial_group_members m
    JOIN public.licensees l ON l.id = m.licensee_id
   WHERE m.group_id = _group_id AND m.consolidation_treatment IN ('full', 'proportional')
     AND (m.end_date IS NULL OR m.end_date >= CURRENT_DATE)
     AND NOT EXISTS (
       SELECT 1
         FROM public.group_member_accepted_values(_group_id, _period_key) r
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
END $function$;

-- 4. The consolidation itself ---------------------------------------------------------------------
-- Amounts are summed (proportional members at their share), eliminations are taken off marked
-- amounts only, and ratios are recalculated from the consolidated amounts with the formula rules and
-- arithmetic a single return uses. Nothing is written here.
CREATE OR REPLACE FUNCTION public.group_consolidation_compute(_group_id uuid, _period_key text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE
  v_end date := public.group_period_end(_group_id, _period_key);
  v_method public.group_consolidation_methods;
  v_rules jsonb;
  v_cov jsonb;
  v_vals jsonb;            -- accepted figures of summed members
  v_members jsonb := '[]'::jsonb;
  v_warnings jsonb := '[]'::jsonb;
  v_amounts jsonb := '[]'::jsonb;
  v_ratios jsonb := '[]'::jsonb;
  v_elim_lines jsonb := '[]'::jsonb;
  v_elim_skipped jsonb := '[]'::jsonb;
  v_value jsonb := '{}'::jsonb;     -- code -> consolidated value
  v_unavail jsonb := '{}'::jsonb;   -- code -> {reason, members}
  v_contrib jsonb := '{}'::jsonb;   -- code -> sorted array of member ids
  v_names jsonb := '{}'::jsonb;     -- member id -> name
  v_weights jsonb := '{}'::jsonb;   -- member id -> weight
  v_cands jsonb; v_reported text[]; v_scope uuid[]; v_next uuid[]; v_scope_codes text[];
  v_done text[] := '{}'; v_progress boolean;
  a record; rule record; dep text; x record;
  v_gross numeric; v_elim numeric; v_types text[]; v_cur text; v_rule jsonb;
  v_expr text; v_val numeric; v_inputs jsonb; v_reason text; v_missing jsonb; v_set jsonb; v_first jsonb;
  v_uneven boolean; v_blocked jsonb; v_labels jsonb := '{}'::jsonb; v_other_ends jsonb;
BEGIN
  SELECT * INTO v_method FROM public.group_consolidation_methods
   WHERE group_id = _group_id AND is_active ORDER BY version DESC LIMIT 1;
  v_rules := COALESCE(v_method.ratio_rules, '[]'::jsonb);
  v_cov := public.group_data_coverage(_group_id, _period_key);

  IF v_end IS NULL THEN
    v_warnings := v_warnings || jsonb_build_object('code', 'PERIOD_END_UNRESOLVED',
      'message', 'No member has a return for this period, so its end date could not be resolved.');
  ELSE
    SELECT jsonb_agg(DISTINCT p.period_end ORDER BY p.period_end) INTO v_other_ends
      FROM public.financial_group_members m
      JOIN public.return_filings f ON f.entity_id = m.licensee_id AND f.status <> 'WITHDRAWN'
      JOIN public.reporting_periods p ON p.id = f.reporting_period_id
     WHERE m.group_id = _group_id AND p.period_label = _period_key AND p.period_end <> v_end;
    IF v_other_ends IS NOT NULL THEN
      v_warnings := v_warnings || jsonb_build_object('code', 'PERIOD_LABEL_SEVERAL_END_DATES',
        'message', 'This period label covers more than one end date; the latest was used.',
        'used', v_end, 'other_end_dates', v_other_ends);
    END IF;
  END IF;

  SELECT COALESCE(jsonb_agg(to_jsonb(v)), '[]'::jsonb) INTO v_vals
    FROM public.group_member_accepted_values(_group_id, _period_key) v
   WHERE v.consolidation_treatment IN ('full', 'proportional');

  -- Members: who is summed, with what, and who is left out and why.
  FOR x IN
    SELECT m.licensee_id, l.name, m.consolidation_treatment AS treatment, m.ownership_percentage,
           CASE WHEN m.consolidation_treatment = 'proportional'
                THEN COALESCE(m.ownership_percentage, 100) / 100.0 ELSE 1 END AS weight,
           (m.end_date IS NULL OR m.end_date >= CURRENT_DATE) AS active
      FROM public.financial_group_members m
      JOIN public.licensees l ON l.id = m.licensee_id
     WHERE m.group_id = _group_id
     ORDER BY l.name
  LOOP
    v_names := v_names || jsonb_build_object(x.licensee_id::text, x.name);
    v_weights := v_weights || jsonb_build_object(x.licensee_id::text, x.weight);
    v_members := v_members || jsonb_build_object(
      'licensee_id', x.licensee_id, 'name', x.name, 'treatment', x.treatment,
      'ownership_percentage', x.ownership_percentage, 'weight', x.weight,
      'status', CASE
        WHEN NOT x.active THEN 'membership_ended'
        WHEN x.treatment = 'excluded' THEN 'excluded'
        WHEN x.treatment = 'equity' THEN 'equity_not_consolidated'
        WHEN EXISTS (SELECT 1 FROM jsonb_array_elements(v_vals) e WHERE (e->>'licensee_id')::uuid = x.licensee_id) THEN 'summed'
        ELSE COALESCE((SELECT e->>'reason' FROM jsonb_array_elements(v_cov->'excluded_members') e
                        WHERE (e->>'licensee_id')::uuid = x.licensee_id), 'no_accepted_return') END,
      'returns', COALESCE((
        SELECT jsonb_agg(DISTINCT jsonb_build_object(
                 'return_filing_id', e->>'return_filing_id', 'version_id', e->>'version_id',
                 'version_number', (e->>'version_number')::int, 'accepted_at', e->>'accepted_at',
                 'currency', e->>'currency'))
          FROM jsonb_array_elements(v_vals) e
         WHERE (e->>'licensee_id')::uuid = x.licensee_id), '[]'::jsonb));
    IF x.active AND x.treatment = 'proportional' AND x.ownership_percentage IS NULL THEN
      v_warnings := v_warnings || jsonb_build_object('code', 'PROPORTIONAL_SHARE_MISSING',
        'message', 'A proportional member has no ownership percentage and was counted in full.',
        'members', jsonb_build_array(x.name));
    END IF;
  END LOOP;

  FOR x IN SELECT e->>'name' AS name, e->>'reason' AS reason FROM jsonb_array_elements(v_cov->'excluded_members') e LOOP
    v_warnings := v_warnings || jsonb_build_object('code',
      CASE WHEN x.reason = 'no_reporting_period_for_end_date' THEN 'MEMBER_NO_PERIOD_FOR_END_DATE' ELSE 'MEMBER_NO_ACCEPTED_RETURN' END,
      'message', CASE WHEN x.reason = 'no_reporting_period_for_end_date'
                      THEN 'Member skipped: no reporting period ending ' || COALESCE(v_end::text, 'on the group period end date') || '.'
                      ELSE 'Member skipped: no accepted return for the period ending ' || COALESCE(v_end::text, '') || '.' END,
      'members', jsonb_build_array(x.name));
  END LOOP;

  FOR x IN
    SELECT DISTINCT e->>'code' AS code, v_names->>(e->>'licensee_id') AS name
      FROM jsonb_array_elements(v_vals) e WHERE (e->>'reported_in_returns')::int > 1
  LOOP
    v_warnings := v_warnings || jsonb_build_object('code', 'MEASUREMENT_IN_SEVERAL_RETURNS',
      'message', 'A measurement appears in more than one accepted return of the same member; the most recently accepted was used.',
      'measurement', x.code, 'members', jsonb_build_array(x.name));
  END LOOP;

  -- Formula rules: one per measurement, the latest active version, effective on the period end
  -- (the selection returns_calculate_metrics makes for a single return).
  SELECT COALESCE(jsonb_agg(to_jsonb(c)), '[]'::jsonb) INTO v_cands
    FROM (
      SELECT DISTINCT ON (mcr.regulatory_metric_id)
             mcr.id, mcr.regulatory_metric_id AS metric_id, rm.code, rm.name AS label, rm.unit,
             mcr.dependency_metric_codes AS deps, mcr.expression
        FROM public.metric_calculation_rules mcr
        JOIN public.regulatory_metrics rm ON rm.id = mcr.regulatory_metric_id
       WHERE mcr.is_active AND rm.is_active
         AND rm.effective_from <= COALESCE(v_end, CURRENT_DATE)
         AND (rm.effective_to IS NULL OR rm.effective_to >= COALESCE(v_end, CURRENT_DATE))
       ORDER BY mcr.regulatory_metric_id, mcr.version DESC
    ) c;

  SELECT COALESCE(array_agg(DISTINCT e->>'code'), '{}') INTO v_reported
    FROM jsonb_array_elements(v_vals) e WHERE e->>'source_kind' <> 'CALCULATED';

  SELECT COALESCE(array_agg(c.id), '{}') INTO v_scope FROM jsonb_to_recordset(v_cands) AS c(id uuid);
  LOOP
    SELECT COALESCE(array_agg(c.id), '{}') INTO v_next
      FROM jsonb_to_recordset(v_cands) AS c(id uuid, code text, deps text[])
     WHERE c.id = ANY(v_scope)
       AND NOT EXISTS (
         SELECT 1 FROM unnest(c.deps) d
          WHERE d <> ALL(v_reported)
            AND NOT EXISTS (
              SELECT 1 FROM jsonb_to_recordset(v_cands) AS c2(id uuid, code text)
               WHERE c2.id = ANY(v_scope) AND c2.code = d));
    EXIT WHEN cardinality(v_next) = cardinality(v_scope);
    v_scope := v_next;
  END LOOP;
  SELECT COALESCE(array_agg(c.code), '{}') INTO v_scope_codes
    FROM jsonb_to_recordset(v_cands) AS c(id uuid, code text) WHERE c.id = ANY(v_scope);

  -- Amounts: reported numeric measurements that are not produced by a formula in scope.
  FOR a IN
    SELECT r.code, max(r.label) AS label, max(r.data_type) AS data_type, max(r.unit) AS unit,
           sum(r.value * r.weight) AS gross,
           jsonb_agg(jsonb_build_object('licensee_id', r.licensee_id, 'name', v_names->>r.licensee_id,
                       'value', r.value, 'weight', r.weight, 'currency', r.currency,
                       'version_id', r.version_id) ORDER BY v_names->>r.licensee_id) AS contributors,
           jsonb_agg(DISTINCT r.licensee_id ORDER BY r.licensee_id) AS member_ids,
           jsonb_agg(DISTINCT COALESCE(r.currency, 'not recorded')) AS currencies,
           bool_or(r.currency IS NULL) AS currency_missing
      FROM (
        SELECT e->>'code' AS code, e->>'label' AS label, e->>'data_type' AS data_type, e->>'unit' AS unit,
               (e->>'value')::numeric AS value, (e->>'weight')::numeric AS weight,
               e->>'licensee_id' AS licensee_id, e->>'currency' AS currency, e->>'version_id' AS version_id
          FROM jsonb_array_elements(v_vals) e
         WHERE e->>'source_kind' <> 'CALCULATED'
           AND e->>'code' <> ALL(v_scope_codes)
      ) r
     GROUP BY r.code
     ORDER BY r.code
  LOOP
    v_labels := v_labels || jsonb_build_object(a.code, a.label);
    IF a.data_type = 'PERCENTAGE' THEN
      v_ratios := v_ratios || jsonb_build_object(
        'ratio_key', a.code, 'label', a.label, 'display_format', 'percent', 'status', 'NOT_CONSOLIDATED',
        'value', NULL, 'reason', 'Reported directly by members; there is no formula to recalculate it from consolidated amounts.',
        'contributors', a.member_ids);
      CONTINUE;
    END IF;

    v_contrib := v_contrib || jsonb_build_object(a.code, a.member_ids);
    SELECT r INTO v_rule FROM jsonb_array_elements(v_rules) r
     WHERE upper(r->>'ratio_key') = upper(a.code) AND COALESCE((r->>'eliminate')::boolean, false) LIMIT 1;

    IF a.data_type = 'CURRENCY' AND (jsonb_array_length(a.currencies) > 1 OR a.currency_missing) THEN
      v_blocked := jsonb_build_object(
        'reason', CASE WHEN jsonb_array_length(a.currencies) > 1
                       THEN 'Not available: members report in different currencies'
                       ELSE 'Not available: a member''s reporting currency is not recorded' END,
        'members', (SELECT jsonb_agg(jsonb_build_object('name', c->>'name', 'currency', COALESCE(c->>'currency', 'not recorded')))
                      FROM jsonb_array_elements(a.contributors) c));
      v_unavail := v_unavail || jsonb_build_object(a.code, v_blocked);
      v_amounts := v_amounts || jsonb_build_object(
        'code', a.code, 'label', a.label, 'data_type', a.data_type, 'status', 'NOT_AVAILABLE',
        'reason', v_blocked->>'reason', 'reason_members', v_blocked->'members',
        'gross', NULL, 'eliminated', NULL, 'value', NULL, 'currency', NULL,
        'eliminate', v_rule IS NOT NULL, 'contributors', a.contributors);
      CONTINUE;
    END IF;

    v_cur := CASE WHEN a.data_type = 'CURRENCY' THEN a.currencies->>0 END;
    v_gross := a.gross; v_elim := 0; v_types := '{}';
    IF v_rule IS NOT NULL THEN
      SELECT COALESCE(array_agg(t), '{}') INTO v_types
        FROM jsonb_array_elements_text(CASE WHEN jsonb_typeof(v_rule->'exposure_types') = 'array'
                                            THEN v_rule->'exposure_types' ELSE '[]'::jsonb END) t;
      IF cardinality(v_types) = 0 THEN
        v_warnings := v_warnings || jsonb_build_object('code', 'ELIMINATION_NO_EXPOSURE_TYPES',
          'message', 'This amount is marked for elimination but lists no exposure types, so nothing was taken off.',
          'measurement', a.code);
      ELSE
        FOR x IN
          SELECT ie.id, ie.exposure_type, ie.amount, ie.currency, ie.from_entity_id, ie.to_entity_id,
                 (v_weights->>(ie.from_entity_id::text))::numeric AS wf,
                 (v_weights->>(ie.to_entity_id::text))::numeric AS wt,
                 EXISTS (SELECT 1 FROM jsonb_array_elements(v_members) mm
                          WHERE mm->>'licensee_id' = ie.from_entity_id::text AND mm->>'status' = 'summed')
                 AND EXISTS (SELECT 1 FROM jsonb_array_elements(v_members) mm
                              WHERE mm->>'licensee_id' = ie.to_entity_id::text AND mm->>'status' = 'summed') AS both_summed
            FROM public.intragroup_exposures ie
           WHERE ie.group_id = _group_id AND ie.period_key = _period_key
             AND ie.exposure_type = ANY (v_types)
           ORDER BY ie.id
        LOOP
          IF NOT x.both_summed THEN
            v_elim_skipped := v_elim_skipped || jsonb_build_object('exposure_id', x.id, 'measurement', a.code,
              'reason', 'one party is not a summed member');
          ELSIF v_cur IS NOT NULL AND upper(COALESCE(x.currency, '')) <> upper(v_cur) THEN
            v_elim_skipped := v_elim_skipped || jsonb_build_object('exposure_id', x.id, 'measurement', a.code,
              'reason', 'exposure recorded in ' || COALESCE(x.currency, 'no currency') || ', amount is in ' || v_cur);
            v_warnings := v_warnings || jsonb_build_object('code', 'EXPOSURE_CURRENCY_DIFFERS',
              'message', 'An intragroup exposure is recorded in a different currency from the amount and was not taken off.',
              'measurement', a.code, 'members', jsonb_build_array(v_names->>(x.from_entity_id::text), v_names->>(x.to_entity_id::text)));
          ELSE
            v_elim := v_elim + x.amount * LEAST(COALESCE(x.wf, 1), COALESCE(x.wt, 1));
          END IF;
        END LOOP;
      END IF;
      v_elim_lines := v_elim_lines || jsonb_build_object('measurement', a.code, 'exposure_types', to_jsonb(v_types), 'eliminated', v_elim);
    END IF;

    v_value := v_value || jsonb_build_object(a.code, v_gross - v_elim);
    v_amounts := v_amounts || jsonb_build_object(
      'code', a.code, 'label', a.label, 'data_type', a.data_type, 'status', 'AVAILABLE',
      'gross', v_gross, 'eliminated', v_elim, 'value', v_gross - v_elim, 'currency', v_cur,
      'eliminate', v_rule IS NOT NULL, 'exposure_types', to_jsonb(v_types), 'contributors', a.contributors);
  END LOOP;

  -- Methodology rules that mark something other than a consolidated amount.
  FOR x IN
    SELECT r->>'ratio_key' AS code FROM jsonb_array_elements(v_rules) r
     WHERE COALESCE((r->>'eliminate')::boolean, false)
       AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v_amounts) am WHERE upper(am->>'code') = upper(r->>'ratio_key'))
  LOOP
    v_warnings := v_warnings || jsonb_build_object('code', 'ELIMINATION_RULE_IGNORED',
      'message', 'The methodology marks this code for elimination, but it is not a reported amount in this run (a ratio, an unknown code or not reported). Nothing was taken off.',
      'measurement', x.code);
  END LOOP;

  -- Ratios: recalculated from the consolidated amounts, in dependency order.
  LOOP
    v_progress := false;
    FOR rule IN
      SELECT c.id, c.metric_id, c.code, c.label, c.unit, c.deps, c.expression
        FROM jsonb_to_recordset(v_cands)
               AS c(id uuid, metric_id uuid, code text, label text, unit text, deps text[], expression text)
       WHERE c.id = ANY(v_scope)
         AND c.code <> ALL(v_done)
         AND NOT EXISTS (SELECT 1 FROM unnest(c.deps) d
                          WHERE d = ANY(v_scope_codes) AND d <> ALL(v_done))
       ORDER BY c.code
    LOOP
      v_progress := true;
      v_done := v_done || rule.code;
      v_labels := v_labels || jsonb_build_object(rule.code, rule.label);
      v_expr := rule.expression; v_inputs := '[]'::jsonb; v_reason := NULL; v_blocked := NULL;
      v_missing := '[]'::jsonb; v_first := NULL; v_uneven := false;

      FOREACH dep IN ARRAY rule.deps LOOP
        v_inputs := v_inputs || jsonb_build_object('code', dep, 'label', COALESCE(v_labels->>dep, dep), 'value', v_value->dep);
        IF v_unavail ? dep AND v_blocked IS NULL THEN v_blocked := v_unavail->dep; END IF;
        v_set := COALESCE(v_contrib->dep, '[]'::jsonb);
        IF v_first IS NULL THEN v_first := v_set; ELSIF v_first <> v_set THEN v_uneven := true; END IF;
      END LOOP;

      IF v_blocked IS NOT NULL THEN
        v_unavail := v_unavail || jsonb_build_object(rule.code, v_blocked);
        v_ratios := v_ratios || jsonb_build_object(
          'ratio_key', rule.code, 'label', rule.label,
          'display_format', CASE WHEN rule.unit = '%' THEN 'percent' ELSE 'number' END,
          'status', 'NOT_AVAILABLE', 'value', NULL, 'reason', v_blocked->>'reason',
          'reason_members', v_blocked->'members', 'expression', rule.expression, 'inputs', v_inputs);
        CONTINUE;
      END IF;

      IF v_uneven THEN
        SELECT COALESCE(jsonb_agg(jsonb_build_object('input', d.dep, 'label', COALESCE(v_labels->>d.dep, d.dep),
                 'members', (SELECT COALESCE(jsonb_agg(v_names->>u.id ORDER BY v_names->>u.id), '[]'::jsonb)
                               FROM (SELECT DISTINCT jsonb_array_elements_text(v_contrib->dd) AS id
                                       FROM unnest(rule.deps) dd) u
                              WHERE NOT (COALESCE(v_contrib->d.dep, '[]'::jsonb) ? u.id)))), '[]'::jsonb)
          INTO v_missing
          FROM unnest(rule.deps) AS d(dep);
        v_blocked := jsonb_build_object('reason', 'Not available: the inputs were not reported by the same members',
                                        'missing', v_missing);
        v_unavail := v_unavail || jsonb_build_object(rule.code, v_blocked);
        v_ratios := v_ratios || jsonb_build_object(
          'ratio_key', rule.code, 'label', rule.label,
          'display_format', CASE WHEN rule.unit = '%' THEN 'percent' ELSE 'number' END,
          'status', 'NOT_AVAILABLE', 'value', NULL, 'reason', v_blocked->>'reason',
          'missing', v_missing, 'expression', rule.expression, 'inputs', v_inputs);
        CONTINUE;
      END IF;

      v_val := NULL;
      FOREACH dep IN ARRAY rule.deps LOOP
        IF v_value->dep IS NULL OR jsonb_typeof(v_value->dep) <> 'number' THEN v_reason := 'A required input is not available for this period'; EXIT; END IF;
        v_expr := regexp_replace(v_expr, '\m' || dep || '\M', '(' || (v_value->>dep) || ')', 'gi');
      END LOOP;
      IF v_reason IS NULL THEN
        IF v_expr !~ '^[0-9+\-*/(). ]+$' THEN
          v_reason := 'The formula could not be resolved safely';
        ELSE
          BEGIN
            v_val := public.returns_eval_arithmetic(v_expr);
          EXCEPTION WHEN OTHERS THEN
            v_val := NULL;
          END;
          IF v_val IS NULL THEN v_reason := 'The formula could not be evaluated for this period'; END IF;
        END IF;
      END IF;

      IF v_val IS NULL THEN
        v_unavail := v_unavail || jsonb_build_object(rule.code, jsonb_build_object('reason', 'Not available: ' || v_reason));
      ELSE
        v_value := v_value || jsonb_build_object(rule.code, v_val);
        v_contrib := v_contrib || jsonb_build_object(rule.code, COALESCE(v_first, '[]'::jsonb));
      END IF;
      v_ratios := v_ratios || jsonb_build_object(
        'ratio_key', rule.code, 'label', rule.label,
        'display_format', CASE WHEN rule.unit = '%' THEN 'percent' ELSE 'number' END,
        'status', CASE WHEN v_val IS NULL THEN 'ERROR' ELSE 'AVAILABLE' END,
        'value', v_val, 'reason', v_reason, 'expression', rule.expression, 'resolved', v_expr,
        'inputs', v_inputs, 'contributors', COALESCE(v_first, '[]'::jsonb),
        'calculation_rule_id', rule.id);
    END LOOP;
    EXIT WHEN NOT v_progress;
  END LOOP;

  FOR rule IN
    SELECT c.code, c.label, c.unit, c.expression
      FROM jsonb_to_recordset(v_cands) AS c(id uuid, code text, label text, unit text, expression text)
     WHERE c.id = ANY(v_scope) AND c.code <> ALL(v_done)
  LOOP
    v_ratios := v_ratios || jsonb_build_object(
      'ratio_key', rule.code, 'label', rule.label,
      'display_format', CASE WHEN rule.unit = '%' THEN 'percent' ELSE 'number' END,
      'status', 'ERROR', 'value', NULL,
      'reason', 'The calculation rule for this measurement depends on itself (circular rule)',
      'expression', rule.expression);
  END LOOP;

  RETURN jsonb_build_object(
    'period_key', _period_key, 'period_end', v_end,
    'methodology_version', v_method.version,
    'members', v_members,
    'member_count', (SELECT count(*) FROM jsonb_array_elements(v_members) mm WHERE mm->>'status' = 'summed'),
    'amounts', v_amounts,
    'ratios', COALESCE((SELECT jsonb_agg(r ORDER BY r->>'ratio_key') FROM jsonb_array_elements(v_ratios) r), '[]'::jsonb),
    'eliminations', jsonb_build_object('by_amount', v_elim_lines, 'exposures_not_taken_off', v_elim_skipped),
    'warnings', v_warnings,
    'data_state', v_cov->>'data_state',
    'excluded_members', COALESCE(v_cov->'excluded_members', '[]'::jsonb));
END $fn$;

REVOKE ALL ON FUNCTION public.group_period_end(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.group_member_currency_fallback(uuid, date, uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.group_member_accepted_values(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.group_consolidation_compute(uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.group_period_end(uuid, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.group_member_currency_fallback(uuid, date, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.group_member_accepted_values(uuid, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.group_consolidation_compute(uuid, text) TO service_role;

-- 5. Methodology rules may list the exposure types taken off each marked amount --------------------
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
    IF r ? 'exposure_types' THEN
      IF jsonb_typeof(r->'exposure_types') <> 'array' THEN
        RAISE EXCEPTION 'METHODOLOGY_RULE_EXPOSURE_TYPES_INVALID: exposure types must be a list' USING ERRCODE = '22023';
      END IF;
      FOR t IN SELECT jsonb_array_elements_text(r->'exposure_types') LOOP
        IF t NOT IN ('loan', 'deposit', 'capital', 'guarantee', 'other') THEN
          RAISE EXCEPTION 'METHODOLOGY_EXPOSURE_TYPE_INVALID: % is not a supported exposure type', t
            USING ERRCODE = '22023';
        END IF;
      END LOOP;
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
END; $function$;

-- 6. Recompute: every run is kept; the snapshot shows and points to the latest run ----------------
CREATE OR REPLACE FUNCTION public.group_consolidated_recompute(_group_id uuid, _period_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_c jsonb;
  v_matrix jsonb;
  v_ratios jsonb := '[]'::jsonb;
  v_elim jsonb;
  v_members int := 0;
  v_base numeric;
  v_uplift numeric := 0;
  v_score numeric;
  v_band text;
  v_components jsonb;
  v_large int := 0;
  v_circ int := 0;
  v_high int := 0;
  v_run_number int;
  v_run_id uuid;
  v_old public.group_consolidated_snapshots;
BEGIN
  IF NOT public.can_manage_financial_group(auth.uid()) THEN
    RAISE EXCEPTION 'not authorised to recompute group consolidation';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.financial_groups g WHERE g.id = _group_id) THEN
    RAISE EXCEPTION 'GROUP_NOT_FOUND: financial group not found' USING ERRCODE = 'P0002';
  END IF;
  IF COALESCE(btrim(_period_key), '') = '' THEN
    RAISE EXCEPTION 'PERIOD_REQUIRED: a period is required' USING ERRCODE = '22023';
  END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended('group_consolidation_run:' || _group_id::text || ':' || _period_key, 0));

  v_c := public.group_consolidation_compute(_group_id, _period_key);
  v_members := COALESCE((v_c->>'member_count')::int, 0);
  v_elim := v_c->'eliminations';

  v_matrix := public.intragroup_exposure_matrix(_group_id, _period_key);
  v_large := jsonb_array_length(v_matrix->'large_exposures');
  v_circ := jsonb_array_length(v_matrix->'circular_chains');

  -- the snapshot keeps the earlier line shape for the ratio lines of the run
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'ratio_key', r->>'ratio_key',
    'label', COALESCE(r->>'label', r->>'ratio_key'),
    'display_format', r->>'display_format',
    'method', 'recalculated',
    'contributors', jsonb_array_length(COALESCE(r->'contributors', '[]'::jsonb)),
    'gross_value', r->'value',
    'eliminated', 0,
    'value', r->'value',
    'status', r->>'status',
    'reason', r->>'reason'
  ) ORDER BY r->>'ratio_key'), '[]'::jsonb) INTO v_ratios
  FROM jsonb_array_elements(v_c->'ratios') r;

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
    'members_total', (SELECT COUNT(*) FROM public.financial_group_members m
                       WHERE m.group_id = _group_id AND m.consolidation_treatment <> 'excluded'),
    'members_high_or_critical', v_high,
    'large_exposures', v_large,
    'circular_chains', v_circ,
    'contagion_uplift', v_uplift,
    'base_available', v_base IS NOT NULL
  );

  -- a snapshot calculated with the earlier method is kept as run 0 before it is replaced
  SELECT * INTO v_old FROM public.group_consolidated_snapshots
   WHERE group_id = _group_id AND period_key = _period_key;
  IF v_old.id IS NOT NULL AND v_old.latest_run_id IS NULL
     AND NOT EXISTS (SELECT 1 FROM public.group_consolidation_runs r
                      WHERE r.group_id = _group_id AND r.period_key = _period_key AND r.run_number = 0) THEN
    INSERT INTO public.group_consolidation_runs (
      group_id, period_key, run_number, methodology_version, method_basis, ratios, eliminations,
      data_state, excluded_members, member_count, computed_at, computed_by)
    VALUES (_group_id, _period_key, 0, v_old.methodology_version, 'legacy_member_ratio_average',
            v_old.ratios, v_old.eliminations, v_old.data_state, v_old.excluded_members, v_old.member_count,
            v_old.computed_at, v_old.computed_by);
  END IF;

  SELECT COALESCE(max(r.run_number), 0) + 1 INTO v_run_number
    FROM public.group_consolidation_runs r
   WHERE r.group_id = _group_id AND r.period_key = _period_key;

  INSERT INTO public.group_consolidation_runs (
    group_id, period_key, period_end, run_number, methodology_version, method_basis,
    members, amounts, ratios, eliminations, warnings, data_state, excluded_members, member_count,
    score, band, score_components, computed_at, computed_by)
  VALUES (_group_id, _period_key, (v_c->>'period_end')::date, v_run_number, (v_c->>'methodology_version')::int,
          'consolidated_amounts_v1', v_c->'members', v_c->'amounts', v_c->'ratios', v_elim, v_c->'warnings',
          v_c->>'data_state', COALESCE(v_c->'excluded_members', '[]'::jsonb), v_members,
          v_score, v_band, v_components, now(), auth.uid())
  RETURNING id INTO v_run_id;

  INSERT INTO public.group_consolidated_snapshots (group_id, period_key, ratios, eliminations, member_count, methodology_version, computed_at, computed_by, latest_run_id, method_basis)
  VALUES (_group_id, _period_key, v_ratios, v_elim, v_members, (v_c->>'methodology_version')::int, now(), auth.uid(), v_run_id, 'consolidated_amounts_v1')
  ON CONFLICT (group_id, period_key) DO UPDATE
    SET ratios = EXCLUDED.ratios, eliminations = EXCLUDED.eliminations,
        member_count = EXCLUDED.member_count, methodology_version = EXCLUDED.methodology_version,
        computed_at = now(), computed_by = auth.uid(),
        latest_run_id = EXCLUDED.latest_run_id, method_basis = EXCLUDED.method_basis;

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
          jsonb_build_object('period_key', _period_key, 'score', v_score, 'band', v_band,
                             'run_id', v_run_id, 'run_number', v_run_number,
                             'method_basis', 'consolidated_amounts_v1'));

  RETURN jsonb_build_object('ok', true, 'period_key', _period_key, 'ratios', v_ratios,
                            'eliminations', v_elim, 'score', v_score, 'band', v_band,
                            'components', v_components, 'matrix', v_matrix,
                            'run_id', v_run_id, 'run_number', v_run_number,
                            'amounts', v_c->'amounts', 'warnings', v_c->'warnings');
END;
$function$;

-- 7. The group profile payload also carries the latest run and the run list ----------------------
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
  v_run jsonb;
  v_runs jsonb;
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

  SELECT to_jsonb(r) INTO v_run FROM public.group_consolidation_runs r
   WHERE r.id = (v_snapshot->>'latest_run_id')::uuid;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'id', r.id, 'period_key', r.period_key, 'period_end', r.period_end, 'run_number', r.run_number,
      'method_basis', r.method_basis, 'methodology_version', r.methodology_version,
      'member_count', r.member_count, 'data_state', r.data_state,
      'amount_lines', jsonb_array_length(r.amounts), 'ratio_lines', jsonb_array_length(r.ratios),
      'warning_count', jsonb_array_length(r.warnings),
      'score', r.score, 'band', r.band,
      'computed_at', r.computed_at, 'computed_by', r.computed_by, 'computed_by_name', p.full_name
    ) ORDER BY r.computed_at DESC, r.run_number DESC), '[]'::jsonb)
    INTO v_runs
    FROM public.group_consolidation_runs r
    LEFT JOIN public.profiles p ON p.id = r.computed_by
   WHERE r.group_id = _group_id;

  RETURN jsonb_build_object(
    'group', v_group,
    'period_key', v_period,
    'members', v_members,
    'snapshot', v_snapshot,
    'run', v_run,
    'runs', v_runs,
    'score', v_score,
    'alerts', v_alerts,
    'heatmap', v_heatmap,
    'breaches', v_breaches,
    'member_metrics', v_member_metrics,
    'methodology', v_method,
    'matrix', public.intragroup_exposure_matrix(_group_id, v_period));
END;
$function$;