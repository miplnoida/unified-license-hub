-- Only monetary values of the official accepted version (otherwise latest working version) are converted. Ratios and earlier versions never masquerade as currency.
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
       AND rm.data_type = 'CURRENCY'
       AND ver.id = COALESCE(f.accepted_version_id,
         (SELECT latest.id FROM public.return_filing_versions latest
           WHERE latest.return_filing_id = f.id ORDER BY latest.version_number DESC LIMIT 1))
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
END $function$;
