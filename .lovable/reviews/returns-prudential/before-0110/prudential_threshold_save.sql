CREATE OR REPLACE FUNCTION public.prudential_threshold_save(_payload jsonb, _threshold_id uuid DEFAULT NULL::uuid, _reason text DEFAULT NULL::text)
 RETURNS prudential_thresholds
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before public.prudential_thresholds; v_after public.prudential_thresholds;
BEGIN
  PERFORM public.enforce_permission('prudential_supervision','manage_config');
  IF _threshold_id IS NOT NULL THEN
    SELECT * INTO v_before FROM public.prudential_thresholds WHERE id = _threshold_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'threshold % not found', _threshold_id USING ERRCODE='P0002'; END IF;
    UPDATE public.prudential_thresholds t
    SET return_config_id = COALESCE((_payload->>'return_config_id')::uuid, t.return_config_id),
        metric_key = COALESCE(_payload->>'metric_key', t.metric_key),
        label = COALESCE(_payload->>'label', t.label),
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
    VALUES ((_payload->>'return_config_id')::uuid, _payload->>'metric_key', _payload->>'label',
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
END; $function$

