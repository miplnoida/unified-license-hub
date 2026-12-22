CREATE OR REPLACE FUNCTION public.conduct_signal_create(_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid; _id uuid; _ref text; _title text; _src text; _sector uuid; _lic uuid; _reg uuid;
BEGIN
  _uid := public.conduct_signal_require(ARRAY['manage_complaints','run_conduct_analytics','manage_monitoring_rules']);

  _title := btrim(coalesce(_payload->>'title',''));
  _src   := btrim(coalesce(_payload->>'source_type',''));
  IF length(_title) < 5 THEN
    RAISE EXCEPTION 'A signal title of at least 5 characters is required' USING ERRCODE = '22023';
  END IF;
  IF _src NOT IN ('complaint','complaint_outcome','supervisory_observation','conduct_alert','regulatory_return','manual_intelligence') THEN
    RAISE EXCEPTION 'A valid source type is required' USING ERRCODE = '22023';
  END IF;
  IF length(btrim(coalesce(_payload->>'rationale',''))) < 10 THEN
    RAISE EXCEPTION 'A rationale of at least 10 characters is required' USING ERRCODE = '22023';
  END IF;

  _lic := nullif(_payload->>'licensee_id','')::uuid;
  _reg := nullif(_payload->>'regulator_id','')::uuid;
  SELECT coalesce(nullif(_payload->>'sector_id','')::uuid, l.sector_id) INTO _sector
    FROM public.licensees l WHERE l.id = _lic;
  _sector := coalesce(_sector, nullif(_payload->>'sector_id','')::uuid);

  IF NOT public.is_super_admin(_uid) THEN
    -- A signal must name an institution or a sector (the screen already requires it).
    IF _lic IS NULL AND _sector IS NULL THEN
      RAISE EXCEPTION 'scope_required: choose an institution or a sector for the signal' USING ERRCODE = '22023';
    END IF;
    -- DEF-E3-67: the scope is judged under whichever of the qualifying permissions the caller holds
    -- (the same three accepted above), not under 'manage_complaints' alone.
    IF NOT (public.regulatory_scope_allows(_uid, 'market_conduct', 'manage_complaints', _reg, _sector, NULL, _lic, _uid)
         OR public.regulatory_scope_allows(_uid, 'market_conduct', 'run_conduct_analytics', _reg, _sector, NULL, _lic, _uid)
         OR public.regulatory_scope_allows(_uid, 'market_conduct', 'manage_monitoring_rules', _reg, _sector, NULL, _lic, _uid)) THEN
      RAISE EXCEPTION 'not_authorized: signal out of regulatory scope' USING ERRCODE = '42501';
    END IF;
  END IF;

  _ref := public.conduct_signal_next_reference();

  INSERT INTO public.conduct_signals(
    reference, regulator_id, licensee_id, sector_id, product_id, channel_id,
    conduct_risk_category_id, title, summary, source_type, signal_category,
    severity, risk_score, systemic_potential, status, owner_id, rationale,
    metadata, created_by)
  VALUES (
    _ref, _reg, _lic, _sector,
    nullif(_payload->>'product_id','')::uuid,
    nullif(_payload->>'channel_id','')::uuid,
    nullif(_payload->>'conduct_risk_category_id','')::uuid,
    _title,
    nullif(btrim(coalesce(_payload->>'summary','')), ''),
    _src,
    nullif(btrim(coalesce(_payload->>'signal_category','')), ''),
    coalesce(nullif(_payload->>'severity',''), 'medium'),
    nullif(_payload->>'risk_score','')::numeric,
    coalesce(nullif(_payload->>'systemic_potential',''), 'unassessed'),
    'new',
    nullif(_payload->>'owner_id','')::uuid,
    btrim(_payload->>'rationale'),
    coalesce(_payload->'metadata', '{}'::jsonb),
    _uid)
  RETURNING id INTO _id;

  IF nullif(_payload->>'source_id','') IS NOT NULL THEN
    INSERT INTO public.conduct_signal_sources(signal_id, source_type, source_table, source_id, source_reference, note, linked_by)
    VALUES (_id, _src, nullif(_payload->>'source_table',''), (_payload->>'source_id')::uuid,
            nullif(_payload->>'source_reference',''), nullif(_payload->>'source_note',''), _uid);
  END IF;

  PERFORM public.conduct_signal_log(_id, 'CREATE', NULL, 'new', btrim(_payload->>'rationale'),
          jsonb_build_object('source_type', _src), _uid);
  PERFORM public.log_compliance_audit('CREATE', 'conduct_signal', _id, NULL,
          (SELECT to_jsonb(s) FROM public.conduct_signals s WHERE s.id = _id),
          'Conduct signal raised: ' || _ref);

  RETURN jsonb_build_object('id', _id, 'reference', _ref);
END; $function$

;
