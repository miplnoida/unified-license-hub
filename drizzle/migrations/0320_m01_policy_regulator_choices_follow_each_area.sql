CREATE OR REPLACE FUNCTION public.supervisory_policy_profile_register_options()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _scope jsonb; _regs jsonb; _extra jsonb; _d record; _n int;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE = '42501'; END IF;
  _scope := public.supervisory_authorised_regulator_options('AML_CFT', NULL);
  _regs := COALESCE(_scope->'regulators', '[]'::jsonb);

  -- Other supervision areas with their own policy rights: add the regulators the
  -- caller is authorised for there. Display only; every command re-checks authority.
  FOR _d IN
    SELECT domain_code, manage_config_permission, policy_approval_permission
      FROM public.supervisory_domain_authority
     WHERE domain_code <> 'AML_CFT'
  LOOP
    IF _d.manage_config_permission IS NOT NULL THEN
      _extra := public.supervisory_authorised_regulator_options(_d.domain_code, _d.manage_config_permission)->'regulators';
      _regs := _regs || COALESCE(_extra, '[]'::jsonb);
    END IF;
    IF _d.policy_approval_permission IS NOT NULL THEN
      _extra := public.supervisory_authorised_regulator_options(_d.domain_code, _d.policy_approval_permission)->'regulators';
      _regs := _regs || COALESCE(_extra, '[]'::jsonb);
    END IF;
  END LOOP;

  SELECT COALESCE(jsonb_agg(x ORDER BY x->>'name'), '[]'::jsonb) INTO _regs
    FROM (SELECT DISTINCT ON (e->>'id') e AS x FROM jsonb_array_elements(_regs) e ORDER BY e->>'id') s;
  _n := jsonb_array_length(_regs);

  RETURN jsonb_build_object(
    'domains', (SELECT COALESCE(jsonb_agg(jsonb_build_object('domain_code', domain_code,
                        'policy_approval_permission', policy_approval_permission)
                        ORDER BY domain_code), '[]'::jsonb)
                  FROM public.supervisory_domain_authority),
    'statuses', jsonb_build_array('DRAFT','REVIEW','APPROVED','ACTIVE','SUPERSEDED','RETIRED'),
    'origins', jsonb_build_array('MIPL_REFERENCE','REGULATOR_ADOPTED','REGULATOR_AUTHORED'),
    'component_types', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                          'component_type', component_type, 'label', label,
                          'description', description, 'is_available', is_available,
                          'default_requirement', default_requirement) ORDER BY sort_order), '[]'::jsonb)
                          FROM public.supervisory_policy_component_type),
    'regulators', _regs,
    'selectable_regulator_count', _n,
    'cross_regulator_allowed', COALESCE((_scope->>'cross_regulator_allowed')::boolean, false),
    'active_regulator', CASE WHEN _n = 1 THEN _regs->0 ELSE NULL END,
    'regulator_scope_reason', CASE WHEN _n = 0 THEN _scope->>'reason' ELSE NULL END);
END $function$;