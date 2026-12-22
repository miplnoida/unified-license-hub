CREATE OR REPLACE FUNCTION public.supervisory_assessment_policy_basis_check_internal(
  _entity_id uuid, _domain_code text, _as_of date, _methodology_id uuid DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE _d text := upper(btrim(COALESCE(_domain_code,''))); _asof date := COALESCE(_as_of, current_date);
        _ctx jsonb; _res jsonb; _mid uuid; _m record; _pm record; _cc record;
        _meth jsonb; _calc jsonb; _pkg text; _package jsonb;
BEGIN
  _ctx := public.supervisory_methodology_context_internal(_entity_id, _d, _asof);
  _mid := COALESCE(_methodology_id, NULLIF(_ctx->>'methodology_id','')::uuid);
  _res := public.supervisory_policy_profile_effective_internal(
            _d, NULLIF(_ctx->>'regulator_id','')::uuid, NULLIF(_ctx->>'sector_id','')::uuid, _asof);

  IF _res->>'status' <> 'RESOLVED' THEN
    RETURN jsonb_build_object('consistent', true, 'code', 'NO_PACKAGE_BASIS', 'package', NULL,
      'methodology_id', _mid, 'message', _res->>'reason');
  END IF;

  _pkg := (_res->'profile'->>'code') || ' ' || (_res->'profile'->>'profile_version');
  _package := jsonb_build_object('policy_profile_id', _res->'profile'->>'policy_profile_id',
                'code', _res->'profile'->>'code', 'version', _res->'profile'->>'profile_version');
  SELECT x INTO _meth FROM jsonb_array_elements(_res->'components') x WHERE x->>'component_type' = 'METHODOLOGY';
  SELECT x INTO _calc FROM jsonb_array_elements(_res->'components') x WHERE x->>'component_type' = 'CALCULATION_CONFIG';

  IF _mid IS NULL THEN
    RETURN jsonb_build_object('consistent', true, 'code', 'METHODOLOGY_UNRESOLVED', 'package', _package,
      'methodology_id', NULL, 'message', _ctx->>'reason');
  END IF;
  SELECT m.code, m.version INTO _m FROM public.supervisory_methodology m WHERE m.id = _mid;

  IF _meth IS NOT NULL AND NULLIF(_meth->>'component_id','')::uuid IS DISTINCT FROM _mid THEN
    SELECT m.code, m.version INTO _pm FROM public.supervisory_methodology m
     WHERE m.id = NULLIF(_meth->>'component_id','')::uuid;
    RETURN jsonb_build_object('consistent', false, 'code', 'POLICY_BASIS_METHODOLOGY_MISMATCH',
      'package', _package, 'methodology_id', _mid,
      'package_methodology_id', _meth->>'component_id',
      'message', 'The approved policy package ' || _pkg || ' is bound to methodology ' ||
        COALESCE(_pm.code, _meth->>'component_code', 'unknown') || ' v' || COALESCE(_pm.version, _meth->>'component_version', '?') ||
        ', but the methodology that applies to this institution is ' || COALESCE(_m.code,'unknown') || ' v' || COALESCE(_m.version,'?') ||
        '. No assessment can be created until an approved package is bound to the applicable methodology version.');
  END IF;

  IF _calc IS NOT NULL THEN
    SELECT c.methodology_id, c.config_version INTO _cc FROM public.supervisory_calculation_config c
     WHERE c.id = NULLIF(_calc->>'component_id','')::uuid;
    IF _cc.methodology_id IS DISTINCT FROM _mid THEN
      RETURN jsonb_build_object('consistent', false, 'code', 'POLICY_BASIS_CALCULATION_MISMATCH',
        'package', _package, 'methodology_id', _mid,
        'message', 'The approved policy package ' || _pkg || ' binds a calculation configuration (v' ||
          COALESCE(_cc.config_version::text, _calc->>'component_version', '?') ||
          ') that belongs to a different methodology version than ' || COALESCE(_m.code,'unknown') || ' v' || COALESCE(_m.version,'?') ||
          '. No assessment can be created until the package binds the calculation configuration of the applicable methodology version.');
    END IF;
  END IF;

  RETURN jsonb_build_object('consistent', true, 'code', 'CONSISTENT', 'package', _package,
    'methodology_id', _mid, 'methodology_code', _m.code, 'methodology_version', _m.version,
    'package_binds_methodology', _meth IS NOT NULL, 'package_binds_calculation', _calc IS NOT NULL,
    'message', NULL);
END $function$;

REVOKE ALL ON FUNCTION public.supervisory_assessment_policy_basis_check_internal(uuid, text, date, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.supervisory_assessment_policy_basis_check_internal(uuid, text, date, uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.supervisory_assessment_policy_snapshot_stamp_internal(_assessment_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _a public.supervisory_assessment; _ctx jsonb; _res jsonb; _comp jsonb; _prof jsonb;
        _id uuid; _hash text; _basis jsonb; _meth jsonb; _prog jsonb; _calc jsonb; _ov jsonb;
BEGIN
  SELECT * INTO _a FROM public.supervisory_assessment WHERE id = _assessment_id;
  IF _a.id IS NULL THEN RAISE EXCEPTION 'not_found: assessment' USING ERRCODE = '22023'; END IF;

  IF EXISTS (SELECT 1 FROM public.supervisory_assessment_policy_snapshot WHERE assessment_id = _assessment_id) THEN
    RETURN jsonb_build_object('stamped', false, 'reason_code','ALREADY_STAMPED');
  END IF;

  _ctx := public.supervisory_methodology_context_internal(_a.entity_id, _a.domain_code, current_date);
  _res := public.supervisory_policy_profile_effective_internal(
            _a.domain_code, NULLIF(_ctx->>'regulator_id','')::uuid,
            NULLIF(_ctx->>'sector_id','')::uuid, current_date);

  IF _res->>'status' <> 'RESOLVED' THEN
    IF (_res->>'reason_code') = 'NO_ACTIVE_PROFILE_CONFIGURED' THEN
      INSERT INTO public.supervisory_assessment_event(assessment_id, event_type, rationale, detail, actor_id)
      VALUES (_assessment_id, 'POLICY_BASIS_UNAVAILABLE',
        'No active regulator-owned policy profile is configured for this domain, so no policy basis snapshot was taken.',
        _res, auth.uid());
      RETURN jsonb_build_object('stamped', false, 'reason_code', _res->>'reason_code',
                                'reason', _res->>'reason');
    END IF;
    RAISE EXCEPTION 'policy_profile_%: %', lower(_res->>'status'), _res->>'reason' USING ERRCODE = '22023';
  END IF;

  _prof := _res->'profile';
  _comp := _res->'components';

  IF NOT (public.supervisory_policy_profile_compatibility((_prof->>'policy_profile_id')::uuid)->>'compatible')::boolean THEN
    RAISE EXCEPTION 'policy_profile_incompatible: the active policy profile % % does not pass cross-component compatibility validation',
      _prof->>'code', _prof->>'profile_version' USING ERRCODE = '22023';
  END IF;

  SELECT x INTO _meth FROM jsonb_array_elements(_comp) x WHERE x->>'component_type' = 'METHODOLOGY';
  SELECT x INTO _prog FROM jsonb_array_elements(_comp) x WHERE x->>'component_type' = 'ASSESSMENT_PROGRAMME';
  SELECT x INTO _calc FROM jsonb_array_elements(_comp) x WHERE x->>'component_type' = 'CALCULATION_CONFIG';

  -- DEF-M11-08: the assessment's methodology, the approved package and its calculation
  -- configuration must agree before the basis is pinned; otherwise creation is refused.
  _basis := public.supervisory_assessment_policy_basis_check_internal(
              _a.entity_id, _a.domain_code, current_date, _a.methodology_id);
  IF NOT COALESCE((_basis->>'consistent')::boolean, false) THEN
    RAISE EXCEPTION '%: %', lower(_basis->>'code'), _basis->>'message' USING ERRCODE = '22023';
  END IF;

  _hash := md5((_prof->>'policy_profile_id')||'|'||(_prof->>'profile_version')||'|'||
    COALESCE((SELECT string_agg((x->>'component_type')||':'||COALESCE(x->>'component_version','')||':'||
                                COALESCE(x->>'content_hash',''), ',' ORDER BY x->>'component_type')
                FROM jsonb_array_elements(_comp) x), ''));

  INSERT INTO public.supervisory_assessment_policy_snapshot(
    assessment_id, domain_code, policy_profile_id, policy_profile_code, policy_profile_version,
    policy_profile_origin, regulator_id, sector_id, resolved_as_of, resolved_by,
    methodology_id, methodology_code, methodology_version,
    programme_set_id, programme_code, programme_version,
    calculation_config_id, calculation_config_version,
    components, resolution, content_hash)
  VALUES (
    _assessment_id, _a.domain_code, (_prof->>'policy_profile_id')::uuid, _prof->>'code',
    _prof->>'profile_version', _prof->>'origin',
    NULLIF(_prof->>'regulator_id','')::uuid, NULLIF(_prof->>'sector_id','')::uuid,
    current_date, auth.uid(),
    NULLIF(_meth->>'component_id','')::uuid, _meth->>'component_code', _meth->>'component_version',
    NULLIF(_prog->>'component_id','')::uuid, _prog->>'component_code', _prog->>'component_version',
    NULLIF(_calc->>'component_id','')::uuid, _calc->>'component_version',
    _comp, _res - 'candidates', _hash)
  RETURNING id INTO _id;

  -- AML-CLOSE-02: the pinned sector overlay must admit the entity's sector.
  _ov := public.supervisory_assessment_sector_overlay_internal(_assessment_id);
  IF NOT COALESCE((_ov->>'applies')::boolean, false) THEN
    RAISE EXCEPTION 'validation_required: %', COALESCE(_ov->>'reason','the sector overlay does not apply to this entity')
      USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.supervisory_assessment_event(assessment_id, event_type, rationale, detail, actor_id)
  VALUES (_assessment_id, 'POLICY_BASIS_STAMPED',
    'The governing policy profile and every bound component version were recorded as the immutable policy basis of this assessment.',
    jsonb_build_object('snapshot_id', _id, 'policy_profile_id', _prof->>'policy_profile_id',
      'policy_profile_code', _prof->>'code', 'policy_profile_version', _prof->>'profile_version',
      'content_hash', _hash, 'components', _comp, 'sector_overlay', _ov), auth.uid());

  RETURN jsonb_build_object('stamped', true, 'snapshot_id', _id,
    'policy_profile_id', _prof->>'policy_profile_id',
    'policy_profile_version', _prof->>'profile_version', 'content_hash', _hash,
    'sector_overlay', _ov);
END $function$;

CREATE OR REPLACE FUNCTION public.supervisory_assessment_creation_eligibility(_entity_id uuid, _domain_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _d text := upper(btrim(COALESCE(_domain_code,'')));
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE='42501'; END IF;
  IF NOT public.supervisory_domain_valid(_d) THEN
    RAISE EXCEPTION 'unsupported supervisory domain %', _d USING ERRCODE='22023'; END IF;
  PERFORM public.supervisory_entity_scope_check(_uid, _entity_id);
  RETURN public.supervisory_assessment_creation_perimeter(_entity_id, _d)
    || jsonb_build_object('entity_id', _entity_id, 'domain_code', _d,
         'can_manage_perimeter', public.has_any_permission(_uid, ARRAY[
           'aml_supervision.approve','supervisory_spine.approve',
           'aml_supervision.manage_config','supervisory_spine.manage_config']),
         'policy_basis', public.supervisory_assessment_policy_basis_check_internal(_entity_id, _d, current_date, NULL));
END $function$;
