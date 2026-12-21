-- DEF-M10-02: threshold saves were checked only on screen. The governed save now refuses
-- incomplete or contradictory risk bands, unknown sectors and a second active threshold for the
-- same measurement, sector and return configuration. Authority and audit are unchanged.
CREATE OR REPLACE FUNCTION public.prudential_threshold_save(_payload jsonb, _threshold_id uuid DEFAULT NULL::uuid, _reason text DEFAULT NULL::text)
 RETURNS prudential_thresholds
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before public.prudential_thresholds; v_after public.prudential_thresholds;
  v_key text; v_label text; v_cmp text; v_warn numeric; v_breach numeric; v_upper numeric;
  v_sector uuid; v_config uuid; v_active boolean; v_from date; v_to date;
BEGIN
  PERFORM public.enforce_permission('prudential_supervision','manage_config');
  IF _threshold_id IS NOT NULL THEN
    SELECT * INTO v_before FROM public.prudential_thresholds WHERE id = _threshold_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'threshold % not found', _threshold_id USING ERRCODE='P0002'; END IF;
  END IF;

  -- Values as they will be stored (same merge rule as the write below).
  v_key    := btrim(COALESCE(_payload->>'metric_key', v_before.metric_key, ''));
  v_label  := btrim(COALESCE(_payload->>'label', v_before.label, ''));
  v_cmp    := COALESCE(_payload->>'comparator', v_before.comparator);
  v_warn   := COALESCE((_payload->>'warn_value')::numeric, v_before.warn_value);
  v_breach := COALESCE((_payload->>'breach_value')::numeric, v_before.breach_value);
  v_upper  := COALESCE((_payload->>'upper_value')::numeric, v_before.upper_value);
  v_sector := COALESCE((_payload->>'sector_id')::uuid, v_before.sector_id);
  v_config := COALESCE((_payload->>'return_config_id')::uuid, v_before.return_config_id);
  v_active := COALESCE((_payload->>'is_active')::boolean, v_before.is_active, true);
  v_from   := COALESCE((_payload->>'effective_from')::date, v_before.effective_from);
  v_to     := COALESCE((_payload->>'effective_to')::date, v_before.effective_to);

  IF v_key = '' THEN
    RAISE EXCEPTION 'THRESHOLD_INVALID: a measurement key is required' USING ERRCODE='22023';
  END IF;
  IF v_label = '' THEN
    RAISE EXCEPTION 'THRESHOLD_INVALID: a label is required' USING ERRCODE='22023';
  END IF;
  IF v_cmp IS NULL OR v_cmp NOT IN ('>=','<=','between') THEN
    RAISE EXCEPTION 'THRESHOLD_INVALID: the rule must be "at least", "at most" or "between"' USING ERRCODE='22023';
  END IF;
  IF v_breach IS NULL THEN
    RAISE EXCEPTION 'THRESHOLD_INVALID: a breach value is required' USING ERRCODE='22023';
  END IF;
  IF v_cmp = '>=' AND v_warn IS NOT NULL AND v_warn < v_breach THEN
    RAISE EXCEPTION 'THRESHOLD_INVALID: for an "at least" rule the warning value cannot be below the breach value' USING ERRCODE='22023';
  END IF;
  IF v_cmp = '<=' AND v_warn IS NOT NULL AND v_warn > v_breach THEN
    RAISE EXCEPTION 'THRESHOLD_INVALID: for an "at most" rule the warning value cannot be above the breach value' USING ERRCODE='22023';
  END IF;
  IF v_cmp = 'between' THEN
    IF v_upper IS NULL THEN
      RAISE EXCEPTION 'THRESHOLD_INVALID: a "between" rule needs an upper value' USING ERRCODE='22023';
    END IF;
    IF v_upper <= v_breach OR (v_warn IS NOT NULL AND (v_warn < v_breach OR v_warn > v_upper)) THEN
      RAISE EXCEPTION 'THRESHOLD_INVALID: the upper value must be above the breach value, with the warning value between them' USING ERRCODE='22023';
    END IF;
  END IF;
  IF v_from IS NOT NULL AND v_to IS NOT NULL AND v_to < v_from THEN
    RAISE EXCEPTION 'THRESHOLD_INVALID: the end date cannot be before the start date' USING ERRCODE='22023';
  END IF;
  IF v_sector IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.sectors s WHERE s.id = v_sector) THEN
    RAISE EXCEPTION 'THRESHOLD_INVALID: the selected sector does not exist' USING ERRCODE='22023';
  END IF;
  IF v_active AND EXISTS (
       SELECT 1 FROM public.prudential_thresholds t
        WHERE t.is_active
          AND t.metric_key = v_key
          AND t.sector_id IS NOT DISTINCT FROM v_sector
          AND t.return_config_id IS NOT DISTINCT FROM v_config
          AND (_threshold_id IS NULL OR t.id <> _threshold_id)) THEN
    RAISE EXCEPTION 'THRESHOLD_DUPLICATE: an active threshold already exists for this measurement, sector and return configuration'
      USING ERRCODE='23505';
  END IF;

  IF _threshold_id IS NOT NULL THEN
    UPDATE public.prudential_thresholds t
    SET return_config_id = COALESCE((_payload->>'return_config_id')::uuid, t.return_config_id),
        metric_key = v_key,
        label = v_label,
        comparator = COALESCE(_payload->>'comparator', t.comparator),
        warn_value = COALESCE((_payload->>'warn_value')::numeric, t.warn_value),
        breach_value = COALESCE((_payload->>'breach_value')::numeric, t.breach_value),
        upper_value = COALESCE((_payload->>'upper_value')::numeric, t.upper_value),
        unit = COALESCE(_payload->>'unit', t.unit),
        is_active = COALESCE((_payload->>'is_active')::boolean, t.is_active),
        effective_from = COALESCE((_payload->>'effective_from')::date, t.effective_from),
        effective_to = COALESCE((_payload->>'effective_to')::date, t.effective_to),
        sector_id = COALESCE((_payload->>'sector_id')::uuid, t.sector_id),
        return_type_id = COALESCE((_payload->>'return_type_id')::uuid, t.return_type_id),
        taxonomy_code = COALESCE(_payload->>'taxonomy_code', t.taxonomy_code),
        updated_at = now()
    WHERE t.id = _threshold_id RETURNING * INTO v_after;
  ELSE
    INSERT INTO public.prudential_thresholds(return_config_id, metric_key, label, comparator, warn_value, breach_value,
      upper_value, unit, is_active, effective_from, effective_to, sector_id, return_type_id, taxonomy_code)
    VALUES ((_payload->>'return_config_id')::uuid, v_key, v_label,
      _payload->>'comparator', (_payload->>'warn_value')::numeric, (_payload->>'breach_value')::numeric,
      (_payload->>'upper_value')::numeric, _payload->>'unit', COALESCE((_payload->>'is_active')::boolean, true),
      (_payload->>'effective_from')::date, (_payload->>'effective_to')::date, (_payload->>'sector_id')::uuid,
      (_payload->>'return_type_id')::uuid, _payload->>'taxonomy_code')
    RETURNING * INTO v_after;
  END IF;
  PERFORM public.prudential_audit_event('prudential_threshold_saved','prudential_threshold',v_after.id,
    to_jsonb(v_before), to_jsonb(v_after), jsonb_build_object('config','threshold'), _reason,
    CASE WHEN _threshold_id IS NULL THEN 'CREATE'::public.compliance_audit_action ELSE 'UPDATE'::public.compliance_audit_action END);
  RETURN v_after;
END; $function$;