-- An expired sector responsibility can be given again; before, the save answered success and recorded nothing.
CREATE OR REPLACE FUNCTION public.staff_sector_responsibilities_change(_user_id uuid, _sector_id uuid, _function_ids uuid[], _replace boolean DEFAULT false, _effective_from timestamp with time zone DEFAULT NULL::timestamp with time zone, _effective_to timestamp with time zone DEFAULT NULL::timestamp with time zone, _notes text DEFAULT NULL::text, _team_id uuid DEFAULT NULL::uuid, _expected jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE reg uuid; v_problem text; fn uuid; pid uuid; s public.staff_portfolio_scopes; p public.staff_portfolios; v_current jsonb; oldrow jsonb;
BEGIN
  SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity DEFERRED;
 PERFORM public.regulatory_structure_assert_admin(auth.uid());
 PERFORM public.regulatory_structure_assert_staff(_user_id);
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||_user_id::text,0));
 SELECT x.regulator_id,x.problem INTO reg,v_problem FROM public.staff_sector_regulator_internal(_user_id,_sector_id) x;
 IF reg IS NULL THEN RAISE EXCEPTION '%',COALESCE(v_problem,'No regulator applies to this responsibility.') USING ERRCODE='22023'; END IF;
 PERFORM public.staff_responsibility_actor_require(_user_id,reg);
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||_user_id::text,0));
 SELECT COALESCE(jsonb_agg(jsonb_build_object('id',x.id,'updated_at',x.updated_at) ORDER BY x.id),'[]') INTO v_current FROM public.staff_portfolios x WHERE x.user_id=_user_id AND x.regulator_id=reg;
 IF _expected IS NULL OR _expected<>v_current THEN RAISE EXCEPTION 'Responsibilities changed. Reload and try again.' USING ERRCODE='40001'; END IF;
 IF _function_ids IS NULL THEN RAISE EXCEPTION 'Select the areas of work.'; END IF;
 IF _effective_to IS NOT NULL AND _effective_to<=COALESCE(_effective_from,now()) THEN RAISE EXCEPTION 'The end date must be after the start date.'; END IF;
 IF _team_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.regulatory_teams t WHERE t.id=_team_id AND t.regulator_id=reg AND t.status='active' AND public.regulatory_team_membership_active(_user_id,t.id)) THEN RAISE EXCEPTION 'The person must belong to an active unit under this regulator.'; END IF;
 FOREACH fn IN ARRAY _function_ids LOOP
  IF NOT EXISTS(SELECT 1 FROM public.regulatory_functions WHERE id=fn AND status='active' AND module_key IS DISTINCT FROM 'aml_supervision') THEN RAISE EXCEPTION 'Select a supported active area of work.'; END IF;
 END LOOP;
 IF _replace THEN
  FOR s IN SELECT ss.* FROM public.staff_portfolio_scopes ss JOIN public.staff_portfolios pp ON pp.id=ss.portfolio_id WHERE pp.user_id=_user_id AND pp.regulator_id=reg AND pp.status='active' AND ss.scope_kind='sector' AND ss.sector_id=_sector_id AND ss.ended_at IS NULL AND NOT(pp.regulatory_function_id=ANY(_function_ids)) AND pp.regulatory_function_id NOT IN(SELECT id FROM public.regulatory_functions WHERE module_key='aml_supervision') LOOP
   oldrow:=to_jsonb(s);
   UPDATE public.staff_portfolio_scopes SET ended_at=now() WHERE id=s.id;
   UPDATE public.staff_portfolios SET coverage_mode='listed',updated_at=clock_timestamp() WHERE id=s.portfolio_id;
   PERFORM public.regulatory_structure_audit('END','staff_portfolio_scope',s.id,oldrow,(SELECT to_jsonb(x) FROM public.staff_portfolio_scopes x WHERE x.id=s.id));
  END LOOP;
 END IF;
 FOREACH fn IN ARRAY _function_ids LOOP
  SELECT * INTO p FROM public.staff_portfolios WHERE user_id=_user_id AND regulator_id=reg AND regulatory_function_id=fn AND status='active' ORDER BY created_at,id LIMIT 1;
  IF p.id IS NULL THEN
   INSERT INTO public.staff_portfolios(user_id,regulator_id,regulatory_function_id,team_id,coverage_mode,effective_from,status,created_by) VALUES(_user_id,reg,fn,_team_id,'listed',now(),'active',auth.uid()) RETURNING * INTO p;
   PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio',p.id,NULL,to_jsonb(p));
  ELSIF p.coverage_mode='all' THEN
   RAISE EXCEPTION 'This person already has all-sector coverage. Edit the whole responsibility explicitly instead.';
  END IF;
  IF p.effective_from>COALESCE(_effective_from,now()) OR (p.effective_to IS NOT NULL AND (p.effective_to<=now() OR _effective_to IS NULL OR _effective_to>p.effective_to)) THEN RAISE EXCEPTION 'Edit the whole responsibility dates first; this sector is outside its period.'; END IF;
  SELECT * INTO s FROM public.staff_portfolio_scopes WHERE portfolio_id=p.id AND scope_kind='sector' AND sector_id=_sector_id AND ended_at IS NULL ORDER BY created_at,id LIMIT 1;
  -- A period that has run out is history: close it at its own end date, then record the new period.
  IF s.id IS NOT NULL AND s.effective_to IS NOT NULL AND s.effective_to<=now() THEN
   oldrow:=to_jsonb(s);
   UPDATE public.staff_portfolio_scopes SET ended_at=s.effective_to WHERE id=s.id RETURNING * INTO s;
   PERFORM public.regulatory_structure_audit('END','staff_portfolio_scope',s.id,oldrow,to_jsonb(s));
   s:=NULL;
  END IF;
  IF s.id IS NULL THEN
   INSERT INTO public.staff_portfolio_scopes(portfolio_id,scope_kind,sector_id,effective_from,effective_to,notes,created_by) VALUES(p.id,'sector',_sector_id,COALESCE(_effective_from,now()),_effective_to,_notes,auth.uid()) RETURNING * INTO s;
   PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio_scope',s.id,NULL,to_jsonb(s));
  ELSIF _replace THEN
   oldrow:=to_jsonb(s);
   UPDATE public.staff_portfolio_scopes SET effective_from=COALESCE(_effective_from,effective_from),effective_to=COALESCE(_effective_to,effective_to),notes=COALESCE(_notes,notes) WHERE id=s.id RETURNING * INTO s;
   PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio_scope',s.id,oldrow,to_jsonb(s));
  ELSIF _effective_from IS NOT NULL OR _effective_to IS NOT NULL THEN
   RAISE EXCEPTION 'This person already holds this responsibility. Change its dates with Edit areas of work instead.' USING ERRCODE='22023';
  END IF;
  UPDATE public.staff_portfolios SET updated_at=clock_timestamp() WHERE id=p.id;
 END LOOP;
SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity IMMEDIATE;
 RETURN jsonb_build_object('ok',true);
END $function$;
CREATE OR REPLACE FUNCTION public.staff_portfolio_scope_add(_portfolio_id uuid, _scope_kind text, _sector_id uuid DEFAULT NULL::uuid, _sub_sector_id uuid DEFAULT NULL::uuid, _entity_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_actor uuid := auth.uid(); v_id uuid;
BEGIN
  PERFORM public.regulatory_structure_assert_admin(v_actor);
 PERFORM public.staff_responsibility_actor_require((SELECT user_id FROM public.staff_portfolios WHERE id=_portfolio_id),(SELECT regulator_id FROM public.staff_portfolios WHERE id=_portfolio_id));
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||(SELECT user_id::text FROM public.staff_portfolios WHERE id=_portfolio_id),0));
  IF NOT EXISTS (SELECT 1 FROM public.staff_portfolios WHERE id = _portfolio_id AND status = 'active') THEN
    RAISE EXCEPTION 'BAD_INPUT: the responsibility does not exist or is no longer active';
  END IF;
  IF _scope_kind = 'sector' THEN
    IF _sector_id IS NULL THEN RAISE EXCEPTION 'BAD_INPUT: a sector must be selected'; END IF;
    _sub_sector_id := NULL; _entity_id := NULL;
    IF NOT EXISTS (SELECT 1 FROM public.sectors WHERE id = _sector_id) THEN
      RAISE EXCEPTION 'BAD_INPUT: unknown sector';
    END IF;
  ELSIF _scope_kind = 'sub_sector' THEN
    IF _sub_sector_id IS NULL THEN RAISE EXCEPTION 'BAD_INPUT: a sub-sector must be selected'; END IF;
    _entity_id := NULL;
    SELECT ss.sector_id INTO _sector_id FROM public.sub_sectors ss WHERE ss.id = _sub_sector_id;
    IF _sector_id IS NULL THEN RAISE EXCEPTION 'BAD_INPUT: unknown sub-sector'; END IF;
  ELSIF _scope_kind = 'entity' THEN
    IF _entity_id IS NULL THEN RAISE EXCEPTION 'BAD_INPUT: an entity must be selected'; END IF;
    IF NOT EXISTS (SELECT 1 FROM public.licensees WHERE id = _entity_id) THEN
      RAISE EXCEPTION 'BAD_INPUT: unknown entity';
    END IF;
    -- An entity scope names only the entity (the scope validator forbids sector/sub-sector).
    _sector_id := NULL; _sub_sector_id := NULL;
  ELSE
    RAISE EXCEPTION 'BAD_INPUT: unknown scope kind %', _scope_kind;
  END IF;

  IF EXISTS (SELECT 1 FROM public.staff_portfolio_scopes
              WHERE portfolio_id = _portfolio_id AND scope_kind = _scope_kind AND ended_at IS NULL AND (effective_to IS NULL OR effective_to > now())
                AND coalesce(sector_id,'00000000-0000-0000-0000-000000000000'::uuid)
                    = coalesce(_sector_id,'00000000-0000-0000-0000-000000000000'::uuid)
                AND coalesce(sub_sector_id,'00000000-0000-0000-0000-000000000000'::uuid)
                    = coalesce(_sub_sector_id,'00000000-0000-0000-0000-000000000000'::uuid)
                AND coalesce(entity_id,'00000000-0000-0000-0000-000000000000'::uuid)
                    = coalesce(_entity_id,'00000000-0000-0000-0000-000000000000'::uuid)) THEN
    RAISE EXCEPTION 'BAD_INPUT: this coverage is already recorded';
  END IF;

  INSERT INTO public.staff_portfolio_scopes (portfolio_id, scope_kind, sector_id, sub_sector_id,
                                             entity_id, created_by)
  VALUES (_portfolio_id, _scope_kind, _sector_id, _sub_sector_id, _entity_id, v_actor)
  RETURNING id INTO v_id;
  UPDATE public.staff_portfolios SET coverage_mode='listed',updated_at=clock_timestamp() WHERE id=_portfolio_id;
  PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio_scope',v_id,NULL,
    to_jsonb((SELECT s FROM public.staff_portfolio_scopes s WHERE s.id = v_id)));
  RETURN jsonb_build_object('id', v_id);
END; $function$;
