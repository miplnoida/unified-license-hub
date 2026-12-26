-- A sector is a master record and may have no regulator. An officer can still be given one: the officer's own
-- authorised organisation is used when it is the only one that applies, otherwise the assignment is refused.
-- sectors.regulator_id, application routing, forms, fees and workflows are never read as defaults or written.
CREATE OR REPLACE FUNCTION public.staff_sector_regulator_internal(_user uuid,_sector_id uuid,OUT regulator_id uuid,OUT source text,OUT problem text) LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
DECLARE s public.sectors; regs uuid[];
BEGIN
 SELECT * INTO s FROM public.sectors WHERE id=_sector_id AND status='active';
 IF s.id IS NULL THEN problem:='Select an active sector.'; RETURN; END IF;
 IF s.regulator_id IS NOT NULL THEN regulator_id:=s.regulator_id; source:='sector'; RETURN; END IF;
 -- Coverage of this very sector already recorded for the person fixes the organisation.
 SELECT array_agg(DISTINCT p.regulator_id) INTO regs FROM public.staff_portfolios p JOIN public.staff_portfolio_scopes c ON c.portfolio_id=p.id
  WHERE p.user_id=_user AND p.status='active' AND (p.effective_to IS NULL OR p.effective_to>now()) AND c.ended_at IS NULL AND (c.effective_to IS NULL OR c.effective_to>now())
    AND (c.sector_id=_sector_id OR c.sub_sector_id IN (SELECT x.id FROM public.sub_sectors x WHERE x.sector_id=_sector_id));
 IF COALESCE(cardinality(regs),0)=1 THEN regulator_id:=regs[1]; source:='existing_responsibility'; RETURN; END IF;
 regs:=public.sec_user_regulators(_user);
 IF cardinality(regs)=0 THEN problem:='This sector has no regulator, and this person is not linked to one. Set the person''s regulator in User Management, then try again.'; RETURN; END IF;
 IF cardinality(regs)>1 THEN problem:='This sector has no regulator, and this person works for more than one, so the responsibility cannot be placed. Nothing was saved.'; RETURN; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.regulators r WHERE r.id=regs[1] AND lower(r.status)='active') THEN problem:='This sector has no regulator, and this person''s regulator is not active. Nothing was saved.'; RETURN; END IF;
 regulator_id:=regs[1]; source:='person';
END $$;

-- What the assignment screen shows and sends its version check against. Same rule as the save.
CREATE OR REPLACE FUNCTION public.staff_sector_regulator_context(_user_id uuid,_sector_id uuid) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
DECLARE x record;
BEGIN
 PERFORM public.regulatory_structure_assert_admin(auth.uid());
 SELECT * INTO x FROM public.staff_sector_regulator_internal(_user_id,_sector_id);
 IF x.regulator_id IS NOT NULL AND NOT public.is_super_admin(auth.uid()) AND NOT(x.regulator_id=ANY(public.sec_user_regulators(auth.uid()))) THEN
  RETURN jsonb_build_object('regulator_id',NULL,'regulator_name',NULL,'problem','You can record responsibilities only for your own regulator.');
 END IF;
 RETURN jsonb_build_object('regulator_id',x.regulator_id,'regulator_name',(SELECT r.name FROM public.regulators r WHERE r.id=x.regulator_id),'source',x.source,'problem',x.problem);
END $$;
REVOKE ALL ON FUNCTION public.staff_sector_regulator_internal(uuid,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.staff_sector_regulator_internal(uuid,uuid) TO service_role;
REVOKE ALL ON FUNCTION public.staff_sector_regulator_context(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.staff_sector_regulator_context(uuid,uuid) TO authenticated,service_role;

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
  IF s.id IS NULL THEN
   INSERT INTO public.staff_portfolio_scopes(portfolio_id,scope_kind,sector_id,effective_from,effective_to,notes,created_by) VALUES(p.id,'sector',_sector_id,COALESCE(_effective_from,now()),_effective_to,_notes,auth.uid()) RETURNING * INTO s;
   PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio_scope',s.id,NULL,to_jsonb(s));
  ELSIF _replace THEN
   oldrow:=to_jsonb(s);
   UPDATE public.staff_portfolio_scopes SET effective_from=COALESCE(_effective_from,effective_from),effective_to=COALESCE(_effective_to,effective_to),notes=COALESCE(_notes,notes) WHERE id=s.id RETURNING * INTO s;
   PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio_scope',s.id,oldrow,to_jsonb(s));
  END IF;
  UPDATE public.staff_portfolios SET updated_at=clock_timestamp() WHERE id=p.id;
 END LOOP;
SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity IMMEDIATE;
 RETURN jsonb_build_object('ok',true);
END $function$;

CREATE OR REPLACE FUNCTION public.staff_responsibility_removal_preview(_user_id uuid, _sector_id uuid DEFAULT NULL::uuid, _function_ids uuid[] DEFAULT NULL::uuid[], _portfolio_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE exp jsonb; reg uuid; d text;
BEGIN
 PERFORM public.regulatory_structure_assert_admin(auth.uid());
 BEGIN
  PERFORM set_config('app.responsibility_preview','on',true); PERFORM set_config('app.responsibility_preview_rows','[]',true);
  IF _portfolio_id IS NOT NULL THEN PERFORM public.staff_portfolio_end(_portfolio_id,now());
  ELSE
   SELECT x.regulator_id INTO reg FROM public.staff_sector_regulator_internal(_user_id,_sector_id) x;
   SELECT COALESCE(jsonb_agg(jsonb_build_object('id',x.id,'updated_at',x.updated_at) ORDER BY x.id),'[]') INTO exp FROM public.staff_portfolios x WHERE x.user_id=_user_id AND x.regulator_id=reg;
   PERFORM public.staff_sector_responsibilities_change(_user_id,_sector_id,COALESCE(_function_ids,'{}'),true,NULL,NULL,NULL,NULL,exp);
  END IF;
  RAISE EXCEPTION 'responsibility_preview_done' USING ERRCODE='P0099',DETAIL=COALESCE(NULLIF(current_setting('app.responsibility_preview_rows',true),''),'[]');
 EXCEPTION WHEN SQLSTATE 'P0099' THEN GET STACKED DIAGNOSTICS d=PG_EXCEPTION_DETAIL;
 END;
 RETURN jsonb_build_object('items',d::jsonb,'blocked',EXISTS(SELECT 1 FROM jsonb_array_elements(d::jsonb) i WHERE NOT (i->>'has_successor')::boolean));
END $function$;

CREATE OR REPLACE FUNCTION public.staff_responsibilities_batch_save(_user_id uuid, _items jsonb, _dry_run boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_item jsonb;
  v_results jsonb := '[]'::jsonb;
  v_errors jsonb := '[]'::jsonb;
  v_seen uuid[] := '{}';
  v_fn uuid; v_reg uuid; v_team uuid; v_kind text; v_vals uuid[]; v_mode text;
  v_from timestamptz; v_to timestamptz; v_notes text;
  v_existing_id uuid; v_fn_name text; v_val uuid; v_sec uuid; v_sub uuid;
  v_pid uuid; v_old jsonb; v_scope_id uuid; v_created int; v_updated int;
BEGIN
  SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity DEFERRED;
  PERFORM public.regulatory_structure_assert_admin(v_actor);
  PERFORM public.regulatory_structure_assert_staff(_user_id);
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||_user_id::text,0));

  IF _items IS NULL OR jsonb_typeof(_items) <> 'array' OR jsonb_array_length(_items) = 0 THEN
    RAISE EXCEPTION 'BAD_INPUT: at least one area of work must be selected';
  END IF;

  -- ---------- PASS 1: validate everything before any write ----------
  FOR v_item IN SELECT * FROM jsonb_array_elements(_items) LOOP
    v_fn   := nullif(v_item->>'regulatory_function_id','')::uuid;
    v_reg  := nullif(v_item->>'regulator_id','')::uuid;
    v_team := nullif(v_item->>'team_id','')::uuid;
 PERFORM public.staff_responsibility_actor_require(_user_id,v_reg);
    v_kind := coalesce(nullif(v_item->>'applies_to',''),'all');
    v_mode := lower(coalesce(nullif(v_item->>'mode',''),'create'));
    v_vals := CASE WHEN v_item ? 'values' AND jsonb_typeof(v_item->'values') = 'array'
                   THEN (SELECT coalesce(array_agg((x)::uuid), '{}'::uuid[])
                           FROM jsonb_array_elements_text(v_item->'values') x)
                   ELSE '{}'::uuid[] END;
    v_fn_name := (SELECT name FROM public.regulatory_functions WHERE id = v_fn);

    IF v_fn IS NULL OR NOT EXISTS (SELECT 1 FROM public.regulatory_functions
                                    WHERE id = v_fn AND status = 'active') THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'code','INVALID_FUNCTION','message','An active area of work must be selected.');
      CONTINUE;
    END IF;

    IF v_fn = ANY (v_seen) THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','DUPLICATE_FUNCTION_IN_BATCH',
        'message','The same area of work was submitted twice.');
      CONTINUE;
    END IF;
    v_seen := v_seen || v_fn;

    IF v_mode NOT IN ('create','update','skip') THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','INVALID_MODE','message','Unknown instruction.');
      CONTINUE;
    END IF;

    IF v_kind NOT IN ('all','sector','sub_sector','entity') THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','INVALID_SCOPE_KIND','message','Unknown coverage type.');
      CONTINUE;
    END IF;

    IF v_kind <> 'all' AND coalesce(array_length(v_vals,1),0) = 0 THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','COVERAGE_REQUIRED',
        'message','Select at least one item for the chosen coverage.');
      CONTINUE;
    END IF;

    IF v_reg IS NULL OR NOT EXISTS (SELECT 1 FROM public.regulators WHERE id = v_reg) THEN
      v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'code','REGULATOR_COVERAGE_NOT_CONFIGURED',
        'message','REGULATOR COVERAGE NOT CONFIGURED');
      CONTINUE;
    END IF;

    IF v_team IS NOT NULL THEN
      IF NOT EXISTS (SELECT 1 FROM public.regulatory_teams
                      WHERE id = v_team AND regulator_id = v_reg AND status = 'active') THEN
        v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
          'function_name', v_fn_name, 'code','TEAM_NOT_COMPATIBLE',
          'message','The selected team does not belong to this regulator or is inactive.');
        CONTINUE;
      END IF;
      IF NOT public.regulatory_team_membership_active(_user_id, v_team) THEN
        v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
          'function_name', v_fn_name, 'code','NOT_TEAM_MEMBER',
          'message','The person must be an active member of the selected team.');
        CONTINUE;
      END IF;
    END IF;

    -- coverage values must exist
    IF v_kind = 'sector' THEN
      FOREACH v_val IN ARRAY v_vals LOOP
        IF NOT EXISTS (SELECT 1 FROM public.sectors WHERE id = v_val) THEN
          v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
            'function_name', v_fn_name, 'code','UNKNOWN_SECTOR','message','Unknown sector selected.');
        END IF;
      END LOOP;
    ELSIF v_kind = 'sub_sector' THEN
      FOREACH v_val IN ARRAY v_vals LOOP
        IF NOT EXISTS (SELECT 1 FROM public.sub_sectors WHERE id = v_val) THEN
          v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
            'function_name', v_fn_name, 'code','UNKNOWN_SUB_SECTOR','message','Unknown sub-sector selected.');
        END IF;
      END LOOP;
    ELSIF v_kind = 'entity' THEN
      FOREACH v_val IN ARRAY v_vals LOOP
        IF NOT EXISTS (SELECT 1 FROM public.licensees WHERE id = v_val) THEN
          v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn,
            'function_name', v_fn_name, 'code','UNKNOWN_ENTITY','message','Unknown entity selected.');
        END IF;
      END LOOP;
    END IF;

    -- A sector with no regulator may only be recorded under the person's own single organisation.
    IF v_kind IN ('sector','sub_sector') THEN
      FOREACH v_val IN ARRAY v_vals LOOP
        v_sec := CASE WHEN v_kind = 'sector' THEN v_val ELSE (SELECT ss.sector_id FROM public.sub_sectors ss WHERE ss.id = v_val) END;
        IF EXISTS (SELECT 1 FROM public.sectors s WHERE s.id = v_sec AND s.regulator_id IS NULL)
           AND (SELECT x.regulator_id FROM public.staff_sector_regulator_internal(_user_id, v_sec) x) IS DISTINCT FROM v_reg THEN
          v_errors := v_errors || jsonb_build_object('regulatory_function_id', v_fn, 'function_name', v_fn_name, 'code','SECTOR_REGULATOR_UNRESOLVED',
            'message', COALESCE((SELECT x.problem FROM public.staff_sector_regulator_internal(_user_id, v_sec) x),
                                'This sector has no regulator and the one given is not this person''s. Nothing was saved.'));
        END IF;
      END LOOP;
    END IF;

    SELECT sp.id INTO v_existing_id FROM public.staff_portfolios sp
     WHERE sp.user_id = _user_id AND sp.regulator_id = v_reg
       AND sp.regulatory_function_id = v_fn AND sp.status = 'active' LIMIT 1;

    IF v_existing_id IS NOT NULL AND v_mode = 'create' THEN
      -- Never a duplicate insert: treated as an explicit skip.
      v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'action','skipped_existing', 'portfolio_id', v_existing_id);
    ELSIF v_existing_id IS NULL AND v_mode = 'update' THEN
      v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'action','planned_create');
    ELSE
      v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name,
        'action', CASE WHEN v_mode = 'skip' THEN 'skipped'
                       WHEN v_existing_id IS NULL THEN 'planned_create'
                       ELSE 'planned_update' END,
        'portfolio_id', v_existing_id);
    END IF;
  END LOOP;

  IF jsonb_array_length(v_errors) > 0 THEN
    RETURN jsonb_build_object('ok', false, 'committed', false,
                              'errors', v_errors, 'results', v_results);
  END IF;
  IF _dry_run THEN
    RETURN jsonb_build_object('ok', true, 'committed', false,
                              'errors', v_errors, 'results', v_results);
  END IF;

  -- ---------- PASS 2: apply, all-or-nothing ----------
  v_created := 0; v_updated := 0; v_results := '[]'::jsonb;
  FOR v_item IN SELECT * FROM jsonb_array_elements(_items) LOOP
    v_fn   := nullif(v_item->>'regulatory_function_id','')::uuid;
    v_reg  := nullif(v_item->>'regulator_id','')::uuid;
    v_team := nullif(v_item->>'team_id','')::uuid;
 PERFORM public.staff_responsibility_actor_require(_user_id,v_reg);
    v_kind := coalesce(nullif(v_item->>'applies_to',''),'all');
    v_mode := lower(coalesce(nullif(v_item->>'mode',''),'create'));
    v_from := coalesce(nullif(v_item->>'effective_from','')::timestamptz, now());
    v_to   := nullif(v_item->>'effective_to','')::timestamptz;
    v_notes := nullif(v_item->>'notes','');
    v_fn_name := (SELECT name FROM public.regulatory_functions WHERE id = v_fn);
    v_vals := CASE WHEN v_item ? 'values' AND jsonb_typeof(v_item->'values') = 'array'
                   THEN (SELECT coalesce(array_agg((x)::uuid), '{}'::uuid[])
                           FROM jsonb_array_elements_text(v_item->'values') x)
                   ELSE '{}'::uuid[] END;

    IF v_to IS NOT NULL AND v_to < v_from THEN
      RAISE EXCEPTION 'BAD_INPUT: the end date cannot precede the start date';
    END IF;

    SELECT sp.id INTO v_existing_id FROM public.staff_portfolios sp
     WHERE sp.user_id = _user_id AND sp.regulator_id = v_reg
       AND sp.regulatory_function_id = v_fn AND sp.status = 'active' LIMIT 1;

    IF v_mode = 'skip' OR (v_existing_id IS NOT NULL AND v_mode = 'create') THEN
      v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
        'function_name', v_fn_name, 'action','skipped_existing', 'portfolio_id', v_existing_id);
      CONTINUE;
    END IF;

    IF v_existing_id IS NOT NULL AND v_mode='update' AND (NOT (v_item ? 'expected_updated_at') OR (v_item->>'expected_updated_at')::timestamptz IS DISTINCT FROM (SELECT updated_at FROM public.staff_portfolios WHERE id=v_existing_id)) THEN RAISE EXCEPTION 'Responsibilities changed. Reload and try again.' USING ERRCODE='40001'; END IF;
    IF v_existing_id IS NULL THEN
      INSERT INTO public.staff_portfolios (user_id, regulator_id, regulatory_function_id, team_id,
                                           effective_from, effective_to, status, notes, created_by)
      VALUES (_user_id, v_reg, v_fn, v_team, v_from, v_to, 'active', v_notes, v_actor)
      RETURNING id INTO v_pid;
      PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio',v_pid,NULL,
        to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = v_pid)));
      v_created := v_created + 1;
    ELSE
      v_pid := v_existing_id;
      SELECT to_jsonb(s) INTO v_old FROM public.staff_portfolios s WHERE s.id = v_pid;
      UPDATE public.staff_portfolios
         SET team_id = v_team, effective_from = v_from, effective_to = v_to,
             notes = v_notes, updated_at = now()
       WHERE id = v_pid;
      PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio',v_pid,v_old,
        to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = v_pid)));
      v_updated := v_updated + 1;
    END IF;

    UPDATE public.staff_portfolios SET coverage_mode=CASE WHEN v_kind='all' THEN 'all' ELSE 'listed' END WHERE id=v_pid;
    -- Coverage: remove what is no longer selected, add what is new, never duplicate.
    FOR v_old IN
      SELECT to_jsonb(s) FROM public.staff_portfolio_scopes s WHERE s.portfolio_id = v_pid AND s.ended_at IS NULL
    LOOP
      v_scope_id := (v_old->>'id')::uuid;
      v_val := coalesce(
        CASE (v_old->>'scope_kind')
          WHEN 'sector' THEN nullif(v_old->>'sector_id','')::uuid
          WHEN 'sub_sector' THEN nullif(v_old->>'sub_sector_id','')::uuid
          ELSE nullif(v_old->>'entity_id','')::uuid END,
        '00000000-0000-0000-0000-000000000000'::uuid);
      IF v_kind = 'all' OR (v_old->>'scope_kind') <> v_kind OR NOT (v_val = ANY (v_vals)) THEN
        IF v_fn=(SELECT id FROM public.regulatory_functions WHERE module_key='aml_supervision') THEN DELETE FROM public.staff_portfolio_scopes WHERE id=v_scope_id; ELSE UPDATE public.staff_portfolio_scopes SET ended_at=now() WHERE id=v_scope_id; END IF;
        PERFORM public.regulatory_structure_audit('DELETE','staff_portfolio_scope',v_scope_id,v_old,NULL);
      END IF;
    END LOOP;

    IF v_kind <> 'all' THEN
      FOREACH v_val IN ARRAY v_vals LOOP
        v_sec := NULL; v_sub := NULL;
        IF v_kind = 'sector' THEN v_sec := v_val;
        ELSIF v_kind = 'sub_sector' THEN
          v_sub := v_val;
          SELECT ss.sector_id INTO v_sec FROM public.sub_sectors ss WHERE ss.id = v_val;
        ELSE
          v_sec := NULL; v_sub := NULL;
        END IF;

        IF EXISTS (
          SELECT 1 FROM public.staff_portfolio_scopes
           WHERE portfolio_id = v_pid AND scope_kind = v_kind AND ended_at IS NULL
             AND coalesce(sector_id,'00000000-0000-0000-0000-000000000000'::uuid)
                 = coalesce(v_sec,'00000000-0000-0000-0000-000000000000'::uuid)
             AND coalesce(sub_sector_id,'00000000-0000-0000-0000-000000000000'::uuid)
                 = coalesce(v_sub,'00000000-0000-0000-0000-000000000000'::uuid)
             AND coalesce(entity_id,'00000000-0000-0000-0000-000000000000'::uuid)
                 = coalesce(CASE WHEN v_kind = 'entity' THEN v_val END,
                            '00000000-0000-0000-0000-000000000000'::uuid)
        ) THEN CONTINUE; END IF;

        INSERT INTO public.staff_portfolio_scopes (portfolio_id, scope_kind, sector_id, sub_sector_id,
                                                   entity_id, created_by)
        VALUES (v_pid, v_kind, v_sec, v_sub,
                CASE WHEN v_kind = 'entity' THEN v_val END, v_actor)
        RETURNING id INTO v_scope_id;
        PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio_scope',v_scope_id,NULL,
          to_jsonb((SELECT s FROM public.staff_portfolio_scopes s WHERE s.id = v_scope_id)));
      END LOOP;
    END IF;

    v_results := v_results || jsonb_build_object('regulatory_function_id', v_fn,
      'function_name', v_fn_name, 'portfolio_id', v_pid,
      'action', CASE WHEN v_existing_id IS NULL THEN 'created' ELSE 'updated' END);
  END LOOP;

SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity IMMEDIATE;
  RETURN jsonb_build_object('ok', true, 'committed', true, 'errors', '[]'::jsonb,
                            'created', v_created, 'updated', v_updated, 'results', v_results);
END; $function$;

CREATE OR REPLACE FUNCTION public.application_within_responsibility(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE a public.applications; sec uuid; sub uuid; reg uuid; fn uuid; ent uuid;
BEGIN
 IF _user IS NULL THEN RETURN false; END IF;
 IF public.is_super_admin(_user) THEN RETURN true; END IF;
 IF NOT public.is_internal_staff(_user) OR public.has_external_role(_user) THEN RETURN true; END IF;
 SELECT * INTO a FROM public.applications WHERE id=_application_id;
 IF a.id IS NULL THEN RETURN false; END IF;
 IF a.applicant_id=_user THEN RETURN true; END IF;
 fn:=(SELECT id FROM public.regulatory_functions WHERE module_key='license_management' AND status='active');
 IF fn IS NULL THEN RETURN false; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=fn) AND public.staff_portfolio_started(p)) THEN RETURN true; END IF;
 SELECT COALESCE(public.safe_uuid(a.data->>'sector_id'),lic.sector_id,l.sector_id),COALESCE(public.safe_uuid(a.data->>'sub_sector_id'),lic.sub_sector_id,l.sub_sector_id),COALESCE(a.regulator_id,lic.regulator_id),COALESCE(a.entity_id,l.id) INTO sec,sub,reg,ent FROM public.applications x LEFT JOIN public.licenses lic ON lic.application_id=x.id LEFT JOIN public.licensees l ON l.id=public.entity_for_license(lic.id) WHERE x.id=a.id ORDER BY lic.created_at DESC NULLS LAST,lic.id LIMIT 1;
 IF reg IS NULL AND sec IS NOT NULL THEN SELECT regulator_id INTO reg FROM public.sectors WHERE id=sec; END IF;
 -- Neither the application nor its sector names a regulator: only someone given that very sector, sub-sector or institution covers it.
 IF reg IS NULL THEN RETURN EXISTS(SELECT 1 FROM public.staff_portfolios p JOIN public.staff_portfolio_scopes s ON s.portfolio_id=p.id WHERE p.user_id=_user AND p.status='active' AND p.coverage_mode='listed'
   AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=fn) AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now()) AND s.ended_at IS NULL
   AND COALESCE(s.effective_from,p.effective_from)<=now() AND (s.effective_to IS NULL OR s.effective_to>now())
   AND ((s.scope_kind='sector' AND s.sector_id=sec) OR (s.scope_kind='sub_sector' AND s.sub_sector_id=sub) OR (s.scope_kind='entity' AND s.entity_id=ent))); END IF;
 IF sec IS NULL AND NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND p.status='active' AND p.coverage_mode='all' AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now()) AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=fn) AND p.regulator_id=reg) THEN RETURN false; END IF;
 RETURN public.staff_portfolio_allows(_user,reg,fn,sec,sub,ent);
END $function$;
