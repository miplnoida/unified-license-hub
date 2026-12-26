CREATE OR REPLACE FUNCTION public.staff_portfolio_replace(_portfolio_id uuid,_expected_updated_at timestamptz,_scope_items jsonb,_all boolean,_effective_from timestamptz,_effective_to timestamptz,_notes text,_team_id uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE p public.staff_portfolios; s public.staff_portfolio_scopes; item jsonb; sid uuid; subid uuid; eid uuid; foundid uuid; oldrow jsonb;
BEGIN
 SELECT * INTO p FROM public.staff_portfolios WHERE id=_portfolio_id;
 IF p.id IS NULL THEN RAISE EXCEPTION 'Responsibility does not exist.'; END IF;
 PERFORM public.staff_responsibility_actor_require(p.user_id,p.regulator_id);
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||p.user_id::text,0));
 SELECT * INTO p FROM public.staff_portfolios WHERE id=_portfolio_id FOR UPDATE;
 IF _expected_updated_at IS NULL OR p.updated_at<>_expected_updated_at THEN RAISE EXCEPTION 'Responsibilities changed. Reload and try again.' USING ERRCODE='40001'; END IF;
 IF p.regulatory_function_id=(SELECT id FROM public.regulatory_functions WHERE module_key='aml_supervision') THEN RAISE EXCEPTION 'AML/CFT responsibilities are unchanged in this enhancement.'; END IF;
 IF jsonb_typeof(_scope_items) IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'Coverage must be a list.'; END IF;
 IF _all AND jsonb_array_length(_scope_items)>0 THEN RAISE EXCEPTION 'All-sector coverage must not include listed scopes.'; END IF;
 IF _effective_to IS NOT NULL AND _effective_to<=COALESCE(_effective_from,p.effective_from) THEN RAISE EXCEPTION 'The end date must be after the start date.'; END IF;
 IF _team_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.regulatory_teams t WHERE t.id=_team_id AND t.regulator_id=p.regulator_id AND t.status='active' AND public.regulatory_team_membership_active(p.user_id,t.id)) THEN RAISE EXCEPTION 'The person must belong to an active compatible unit.'; END IF;
 FOR s IN SELECT * FROM public.staff_portfolio_scopes WHERE portfolio_id=p.id AND ended_at IS NULL LOOP
  IF _all OR NOT EXISTS(SELECT 1 FROM jsonb_array_elements(_scope_items) i WHERE i->>'scope_kind'=s.scope_kind AND nullif(i->>'sector_id','')::uuid IS NOT DISTINCT FROM s.sector_id AND nullif(i->>'sub_sector_id','')::uuid IS NOT DISTINCT FROM s.sub_sector_id AND nullif(i->>'entity_id','')::uuid IS NOT DISTINCT FROM s.entity_id) THEN
   oldrow:=to_jsonb(s); UPDATE public.staff_portfolio_scopes SET ended_at=now() WHERE id=s.id;
   PERFORM public.regulatory_structure_audit('END','staff_portfolio_scope',s.id,oldrow,(SELECT to_jsonb(x) FROM public.staff_portfolio_scopes x WHERE x.id=s.id));
  END IF;
 END LOOP;
 FOR item IN SELECT * FROM jsonb_array_elements(_scope_items) LOOP
  sid:=nullif(item->>'sector_id','')::uuid; subid:=nullif(item->>'sub_sector_id','')::uuid; eid:=nullif(item->>'entity_id','')::uuid;
  IF item->>'scope_kind'='sub_sector' THEN SELECT sector_id INTO sid FROM public.sub_sectors WHERE id=subid; END IF;
  IF item->>'scope_kind'='entity' THEN sid:=NULL;subid:=NULL; END IF;
  SELECT id INTO foundid FROM public.staff_portfolio_scopes WHERE portfolio_id=p.id AND ended_at IS NULL AND scope_kind=item->>'scope_kind' AND sector_id IS NOT DISTINCT FROM sid AND sub_sector_id IS NOT DISTINCT FROM subid AND entity_id IS NOT DISTINCT FROM eid;
  IF foundid IS NULL THEN
   INSERT INTO public.staff_portfolio_scopes(portfolio_id,scope_kind,sector_id,sub_sector_id,entity_id,created_by) VALUES(p.id,item->>'scope_kind',sid,subid,eid,auth.uid()) RETURNING * INTO s;
   PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio_scope',s.id,NULL,to_jsonb(s));
  END IF;
 END LOOP;
 oldrow:=to_jsonb(p);
 UPDATE public.staff_portfolios SET coverage_mode=CASE WHEN _all THEN 'all' ELSE 'listed' END,effective_from=COALESCE(_effective_from,effective_from),effective_to=_effective_to,notes=_notes,team_id=_team_id,updated_at=clock_timestamp() WHERE id=p.id RETURNING * INTO p;
 PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio',p.id,oldrow,to_jsonb(p));
 RETURN jsonb_build_object('ok',true,'id',p.id);
END $$;
REVOKE ALL ON FUNCTION public.staff_portfolio_replace(uuid,timestamptz,jsonb,boolean,timestamptz,timestamptz,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.staff_portfolio_replace(uuid,timestamptz,jsonb,boolean,timestamptz,timestamptz,text,uuid) TO authenticated,service_role;

CREATE OR REPLACE FUNCTION public.staff_work_allocation_aml_legacy(_user_id uuid, _regulator_id uuid DEFAULT NULL::uuid, _regulatory_function_id uuid DEFAULT NULL::uuid, _entity_id uuid DEFAULT NULL::uuid, _sector_id uuid DEFAULT NULL::uuid, _sub_sector_id uuid DEFAULT NULL::uuid, _service_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_policy jsonb;
  v_mode text;
  v_named text;
  v_team boolean := false;
  v_portfolio boolean := false;
  v_named_owner boolean := false;
  v_reasons jsonb := '[]'::jsonb;
  v_allowed boolean := false;
BEGIN
  IF _user_id IS NULL OR NOT public.is_internal_staff(_user_id) THEN
    RETURN jsonb_build_object('can_take', false, 'reasons',
      jsonb_build_array('actor_not_internal_staff'));
  END IF;

  v_policy := public.resolve_work_allocation_policy(_regulator_id, _regulatory_function_id,
                                                    _sector_id, _sub_sector_id, _service_id);
  v_mode := v_policy->>'allocation_mode';
  v_named := v_policy->>'named_relationship_policy';

  -- Team coverage via the officer's active team memberships and team mandates.
  SELECT EXISTS (
    SELECT 1
      FROM public.regulatory_team_members m
      JOIN public.regulatory_teams t ON t.id = m.team_id
     WHERE m.user_id = _user_id
       AND m.status = 'active'
       AND (m.effective_to IS NULL OR m.effective_to > now())
       AND t.status = 'active'
       AND (_regulator_id IS NULL OR t.regulator_id = _regulator_id)
       AND (_regulatory_function_id IS NULL
            OR t.regulatory_function_id IS NULL
            OR t.regulatory_function_id = _regulatory_function_id
            OR EXISTS (SELECT 1 FROM public.regulatory_team_mandates tm
                        JOIN public.regulator_mandates rm ON rm.id = tm.regulator_mandate_id
                       WHERE tm.team_id = t.id
                         AND (tm.effective_to IS NULL OR tm.effective_to > now())
                         AND rm.regulatory_function_id = _regulatory_function_id
                         AND rm.status = 'active'))
  ) INTO v_team;

  -- Portfolio coverage: sector / sub-sector / named entity scope.
  SELECT EXISTS (
    SELECT 1
      FROM public.staff_portfolios sp
      LEFT JOIN public.staff_portfolio_scopes ss ON ss.portfolio_id = sp.id
     WHERE sp.user_id = _user_id
       AND sp.status = 'active'
       AND (sp.effective_to IS NULL OR sp.effective_to > now())
       AND (_regulator_id IS NULL OR sp.regulator_id = _regulator_id)
       AND (_regulatory_function_id IS NULL OR sp.regulatory_function_id IS NULL
            OR sp.regulatory_function_id = _regulatory_function_id)
       AND (
         ss.id IS NULL
         OR (ss.entity_id IS NOT NULL AND ss.entity_id = _entity_id)
         OR (ss.sub_sector_id IS NOT NULL AND ss.sub_sector_id = _sub_sector_id)
         OR (ss.sector_id IS NOT NULL AND ss.sector_id = _sector_id)
       )
  ) INTO v_portfolio;

  -- Named entity supervision ownership (canonical register, unchanged).
  IF _entity_id IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1 FROM public.entity_supervision_assignments a
       WHERE a.entity_id = _entity_id
         AND a.status = 'active'
         AND (a.effective_to IS NULL OR a.effective_to > now())
         AND (a.lead_supervisor_user_id = _user_id
              OR a.alternate_supervisor_user_id = _user_id)
    ) INTO v_named_owner;
  END IF;

  v_allowed := CASE v_mode
    WHEN 'TEAM_POOL'   THEN v_team
    WHEN 'PORTFOLIO'   THEN v_portfolio
    WHEN 'NAMED_ENTITY' THEN v_named_owner
    WHEN 'CASE_ONLY'   THEN true          -- case assignment alone governs; module RPC decides
    ELSE (v_team OR v_portfolio OR v_named_owner)   -- HYBRID
  END;

  IF v_named = 'REQUIRED' AND _entity_id IS NOT NULL AND NOT v_named_owner THEN
    v_allowed := false;
    v_reasons := v_reasons || jsonb_build_array('named_relationship_required');
  END IF;

  IF NOT v_allowed AND v_reasons = '[]'::jsonb THEN
    v_reasons := v_reasons || jsonb_build_array('no_coverage_for_allocation_mode:' || v_mode);
  END IF;

  RETURN jsonb_build_object(
    'can_take', v_allowed,
    'allocation_mode', v_mode,
    'named_relationship_policy', v_named,
    'routing_mode', v_policy->>'routing_mode',
    'team_coverage', v_team,
    'portfolio_coverage', v_portfolio,
    'named_owner', v_named_owner,
    'policy_source', v_policy->>'source',
    'reasons', v_reasons,
    'note', 'coverage only — not a permission or decision authority');
END;
$function$

;
REVOKE ALL ON FUNCTION public.staff_work_allocation_aml_legacy(uuid,uuid,uuid,uuid,uuid,uuid,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.staff_work_allocation_aml_legacy(uuid,uuid,uuid,uuid,uuid,uuid,uuid) TO service_role;
CREATE OR REPLACE FUNCTION public.work_allocation_can_take(_user_id uuid, _regulator_id uuid DEFAULT NULL::uuid, _regulatory_function_id uuid DEFAULT NULL::uuid, _entity_id uuid DEFAULT NULL::uuid, _sector_id uuid DEFAULT NULL::uuid, _sub_sector_id uuid DEFAULT NULL::uuid, _service_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_policy jsonb;
  v_mode text;
  v_named text;
  v_team boolean := false;
  v_portfolio boolean := false;
  v_named_owner boolean := false;
  v_reasons jsonb := '[]'::jsonb;
  v_allowed boolean := false;
BEGIN
 IF _regulatory_function_id=(SELECT id FROM public.regulatory_functions WHERE module_key='aml_supervision') THEN RETURN public.staff_work_allocation_aml_legacy(_user_id,_regulator_id,_regulatory_function_id,_entity_id,_sector_id,_sub_sector_id,_service_id); END IF;
  IF _user_id IS NULL OR NOT public.is_internal_staff(_user_id) THEN
    RETURN jsonb_build_object('can_take', false, 'reasons',
      jsonb_build_array('actor_not_internal_staff'));
  END IF;

  v_policy := public.resolve_work_allocation_policy(_regulator_id, _regulatory_function_id,
                                                    _sector_id, _sub_sector_id, _service_id);
  v_mode := v_policy->>'allocation_mode';
  v_named := v_policy->>'named_relationship_policy';

  -- Team coverage via the officer's active team memberships and team mandates.
  SELECT EXISTS (
    SELECT 1
      FROM public.regulatory_team_members m
      JOIN public.regulatory_teams t ON t.id = m.team_id
     WHERE m.user_id = _user_id
       AND m.status = 'active'
       AND (m.effective_to IS NULL OR m.effective_to > now())
       AND t.status = 'active'
       AND (_regulator_id IS NULL OR t.regulator_id = _regulator_id)
       AND (_regulatory_function_id IS NULL
            OR t.regulatory_function_id IS NULL
            OR t.regulatory_function_id = _regulatory_function_id
            OR EXISTS (SELECT 1 FROM public.regulatory_team_mandates tm
                        JOIN public.regulator_mandates rm ON rm.id = tm.regulator_mandate_id
                       WHERE tm.team_id = t.id
                         AND (tm.effective_to IS NULL OR tm.effective_to > now())
                         AND rm.regulatory_function_id = _regulatory_function_id
                         AND rm.status = 'active'))
  ) INTO v_team;

  -- Exact scope_kind matching; a sub-sector never grants its whole parent sector.
  SELECT EXISTS(SELECT 1 FROM public.staff_portfolios sp WHERE sp.user_id=_user_id AND sp.status='active' AND sp.effective_from<=now() AND (sp.effective_to IS NULL OR sp.effective_to>now()) AND (_regulator_id IS NULL OR sp.regulator_id=_regulator_id) AND (_regulatory_function_id IS NULL OR sp.regulatory_function_id IS NULL OR sp.regulatory_function_id=_regulatory_function_id)) AND public.staff_portfolio_allows(_user_id,_regulator_id,_regulatory_function_id,_sector_id,_sub_sector_id,_entity_id) INTO v_portfolio;

  -- Named entity supervision ownership (canonical register, unchanged).
  IF _entity_id IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1 FROM public.entity_supervision_assignments a
       WHERE a.entity_id = _entity_id
         AND a.status = 'active'
         AND (a.effective_to IS NULL OR a.effective_to > now())
         AND (a.lead_supervisor_user_id = _user_id
              OR a.alternate_supervisor_user_id = _user_id)
    ) INTO v_named_owner;
  END IF;

  v_allowed := CASE v_mode
    WHEN 'TEAM_POOL'   THEN v_team
    WHEN 'PORTFOLIO'   THEN v_portfolio
    WHEN 'NAMED_ENTITY' THEN v_named_owner
    WHEN 'CASE_ONLY'   THEN true          -- case assignment alone governs; module RPC decides
    ELSE (v_team OR v_portfolio OR v_named_owner)   -- HYBRID
  END;

  IF v_named = 'REQUIRED' AND _entity_id IS NOT NULL AND NOT v_named_owner THEN
    v_allowed := false;
    v_reasons := v_reasons || jsonb_build_array('named_relationship_required');
  END IF;

  IF NOT v_allowed AND v_reasons = '[]'::jsonb THEN
    v_reasons := v_reasons || jsonb_build_array('no_coverage_for_allocation_mode:' || v_mode);
  END IF;

  RETURN jsonb_build_object(
    'can_take', v_allowed,
    'allocation_mode', v_mode,
    'named_relationship_policy', v_named,
    'routing_mode', v_policy->>'routing_mode',
    'team_coverage', v_team,
    'portfolio_coverage', v_portfolio,
    'named_owner', v_named_owner,
    'policy_source', v_policy->>'source',
    'reasons', v_reasons,
    'note', 'coverage only — not a permission or decision authority');
END;
$function$

;
