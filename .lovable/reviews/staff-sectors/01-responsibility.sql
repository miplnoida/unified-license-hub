-- Existing responsibility structure is preserved; all/listed is now explicit.
ALTER TABLE public.staff_portfolios ADD COLUMN coverage_mode text;
UPDATE public.staff_portfolios p SET coverage_mode=CASE WHEN EXISTS(SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id=p.id) THEN 'listed' ELSE 'all' END;
ALTER TABLE public.staff_portfolios ALTER COLUMN coverage_mode SET DEFAULT 'all';
ALTER TABLE public.staff_portfolios ADD CONSTRAINT staff_portfolio_coverage_mode_check CHECK (coverage_mode IN ('all','listed'));
ALTER TABLE public.staff_portfolio_scopes ADD COLUMN effective_from timestamptz;
ALTER TABLE public.staff_portfolio_scopes ADD COLUMN effective_to timestamptz;
ALTER TABLE public.staff_portfolio_scopes ADD COLUMN notes text;
ALTER TABLE public.staff_portfolio_scopes ADD COLUMN ended_at timestamptz;
ALTER TABLE public.staff_portfolio_scopes ADD CONSTRAINT staff_scope_period_check CHECK(effective_to IS NULL OR effective_from IS NULL OR effective_to>effective_from);

CREATE OR REPLACE FUNCTION public.staff_responsibility_actor_require(_user uuid,_regulator uuid) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE actor uuid:=auth.uid();
BEGIN
 PERFORM public.regulatory_structure_assert_admin(actor);
 IF public.is_super_admin(actor) THEN RETURN; END IF;
 IF _user=actor THEN RAISE EXCEPTION 'own_portfolio_refused' USING ERRCODE='42501'; END IF;
 IF _regulator IS NULL OR NOT(_regulator=ANY(public.sec_user_regulators(actor))) THEN RAISE EXCEPTION 'portfolio_regulator_out_of_scope' USING ERRCODE='42501'; END IF;
END $$;
REVOKE ALL ON FUNCTION public.staff_responsibility_actor_require(uuid,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.staff_responsibility_actor_require(uuid,uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.staff_responsibility_serial_guard() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE p public.staff_portfolios; u uuid;
BEGIN
 IF TG_TABLE_NAME='staff_portfolios' THEN
  u:=NEW.user_id;
  PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||u::text,0));
  IF NEW.status='active' AND EXISTS(SELECT 1 FROM public.staff_portfolios x WHERE x.user_id=u AND x.regulator_id=NEW.regulator_id AND x.regulatory_function_id IS NOT DISTINCT FROM NEW.regulatory_function_id AND x.status='active' AND x.id<>NEW.id) AND (TG_OP='INSERT' OR OLD.status<>'active' OR OLD.user_id<>NEW.user_id OR OLD.regulator_id<>NEW.regulator_id OR OLD.regulatory_function_id IS DISTINCT FROM NEW.regulatory_function_id) THEN
   RAISE EXCEPTION 'An active responsibility already exists for this person, regulator and area of work.' USING ERRCODE='23505';
  END IF;
 ELSE
  SELECT * INTO p FROM public.staff_portfolios WHERE id=NEW.portfolio_id;
  PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||p.user_id::text,0));
  IF NEW.ended_at IS NULL AND EXISTS(SELECT 1 FROM public.staff_portfolio_scopes x WHERE x.portfolio_id=NEW.portfolio_id AND x.scope_kind=NEW.scope_kind AND x.sector_id IS NOT DISTINCT FROM NEW.sector_id AND x.sub_sector_id IS NOT DISTINCT FROM NEW.sub_sector_id AND x.entity_id IS NOT DISTINCT FROM NEW.entity_id AND x.ended_at IS NULL AND x.id<>NEW.id) AND (TG_OP='INSERT' OR OLD.ended_at IS NOT NULL) THEN RAISE EXCEPTION 'This coverage is already recorded.' USING ERRCODE='23505'; END IF;
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.staff_responsibility_serial_guard() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.staff_responsibility_serial_guard() TO service_role;
CREATE TRIGGER trg_staff_responsibility_serial BEFORE INSERT OR UPDATE ON public.staff_portfolios FOR EACH ROW EXECUTE FUNCTION public.staff_responsibility_serial_guard();
CREATE TRIGGER trg_staff_scope_serial BEFORE INSERT OR UPDATE ON public.staff_portfolio_scopes FOR EACH ROW EXECUTE FUNCTION public.staff_responsibility_serial_guard();

CREATE OR REPLACE FUNCTION public.staff_sector_responsibilities_change(_user_id uuid,_sector_id uuid,_function_ids uuid[],_replace boolean DEFAULT false,_effective_from timestamptz DEFAULT NULL,_effective_to timestamptz DEFAULT NULL,_notes text DEFAULT NULL,_team_id uuid DEFAULT NULL,_expected jsonb DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE reg uuid; fn uuid; pid uuid; s public.staff_portfolio_scopes; p public.staff_portfolios; v_current jsonb; oldrow jsonb;
BEGIN
 PERFORM public.regulatory_structure_assert_admin(auth.uid());
 PERFORM public.regulatory_structure_assert_staff(_user_id);
 SELECT regulator_id INTO reg FROM public.sectors WHERE id=_sector_id AND status='active';
 IF reg IS NULL THEN RAISE EXCEPTION 'No regulator is configured for this active sector.'; END IF;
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
  SELECT * INTO s FROM public.staff_portfolio_scopes WHERE portfolio_id=p.id AND scope_kind='sector' AND sector_id=_sector_id AND ended_at IS NULL ORDER BY created_at,id LIMIT 1;
  IF s.id IS NULL THEN
   INSERT INTO public.staff_portfolio_scopes(portfolio_id,scope_kind,sector_id,effective_from,effective_to,notes,created_by) VALUES(p.id,'sector',_sector_id,COALESCE(_effective_from,now()),_effective_to,_notes,auth.uid()) RETURNING * INTO s;
   PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio_scope',s.id,NULL,to_jsonb(s));
  ELSIF _replace THEN
   oldrow:=to_jsonb(s);
   UPDATE public.staff_portfolio_scopes SET effective_from=COALESCE(_effective_from,effective_from),effective_to=_effective_to,notes=COALESCE(_notes,notes) WHERE id=s.id RETURNING * INTO s;
   PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio_scope',s.id,oldrow,to_jsonb(s));
  END IF;
  UPDATE public.staff_portfolios SET updated_at=clock_timestamp() WHERE id=p.id;
 END LOOP;
 RETURN jsonb_build_object('ok',true);
END $$;
REVOKE ALL ON FUNCTION public.staff_sector_responsibilities_change(uuid,uuid,uuid[],boolean,timestamptz,timestamptz,text,uuid,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.staff_sector_responsibilities_change(uuid,uuid,uuid[],boolean,timestamptz,timestamptz,text,uuid,jsonb) TO authenticated,service_role;

CREATE OR REPLACE FUNCTION public.staff_portfolio_scope_remove(_scope_id uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE s public.staff_portfolio_scopes; p public.staff_portfolios;
BEGIN
 SELECT * INTO s FROM public.staff_portfolio_scopes WHERE id=_scope_id;
 IF s.id IS NULL THEN RAISE EXCEPTION 'Coverage does not exist.'; END IF;
 SELECT * INTO p FROM public.staff_portfolios WHERE id=s.portfolio_id;
 PERFORM public.staff_responsibility_actor_require(p.user_id,p.regulator_id);
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||p.user_id::text,0));
 UPDATE public.staff_portfolio_scopes SET ended_at=COALESCE(ended_at,now()) WHERE id=_scope_id;
 UPDATE public.staff_portfolios SET coverage_mode='listed',updated_at=clock_timestamp() WHERE id=p.id;
 PERFORM public.regulatory_structure_audit('END','staff_portfolio_scope',s.id,to_jsonb(s),(SELECT to_jsonb(x) FROM public.staff_portfolio_scopes x WHERE x.id=s.id));
 RETURN jsonb_build_object('id',s.id);
END $$;

CREATE OR REPLACE FUNCTION public.staff_portfolio_end(_portfolio_id uuid, _effective_to timestamp with time zone DEFAULT now())
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_actor uuid := auth.uid(); v_old jsonb;
BEGIN
  PERFORM public.regulatory_structure_assert_admin(v_actor);
 PERFORM public.staff_responsibility_actor_require((SELECT user_id FROM public.staff_portfolios WHERE id=_portfolio_id),(SELECT regulator_id FROM public.staff_portfolios WHERE id=_portfolio_id));
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||(SELECT user_id::text FROM public.staff_portfolios WHERE id=_portfolio_id),0));
  SELECT to_jsonb(s) INTO v_old FROM public.staff_portfolios s WHERE s.id = _portfolio_id;
  IF v_old IS NULL THEN RAISE EXCEPTION 'NOT_FOUND: responsibility does not exist'; END IF;
  UPDATE public.staff_portfolios
     SET status = 'inactive', effective_to = coalesce(_effective_to, now()), updated_at = now()
   WHERE id = _portfolio_id;
  PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio',_portfolio_id,v_old,
    to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = _portfolio_id)));
  RETURN jsonb_build_object('id', _portfolio_id);
END; $function$;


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
              WHERE portfolio_id = _portfolio_id AND scope_kind = _scope_kind AND ended_at IS NULL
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


CREATE OR REPLACE FUNCTION public.staff_portfolio_upsert(_user_id uuid, _regulator_id uuid, _regulatory_function_id uuid, _team_id uuid DEFAULT NULL::uuid, _effective_from timestamp with time zone DEFAULT now(), _effective_to timestamp with time zone DEFAULT NULL::timestamp with time zone, _status text DEFAULT 'active'::text, _notes text DEFAULT NULL::text, _id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_actor uuid := auth.uid(); v_id uuid; v_old jsonb;
BEGIN
  PERFORM public.regulatory_structure_assert_admin(v_actor);
  PERFORM public.regulatory_structure_assert_staff(_user_id);
  PERFORM public.staff_responsibility_actor_require(_user_id,_regulator_id);
  PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||_user_id::text,0));
  IF _status NOT IN ('active','inactive','requires_admin_review') THEN
    RAISE EXCEPTION 'BAD_INPUT: unknown status %', _status;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.regulators WHERE id = _regulator_id) THEN
    RAISE EXCEPTION 'BAD_INPUT: unknown regulator';
  END IF;
  IF _regulatory_function_id IS NULL OR NOT EXISTS (
       SELECT 1 FROM public.regulatory_functions
        WHERE id = _regulatory_function_id AND status = 'active') THEN
    RAISE EXCEPTION 'BAD_INPUT: an active regulatory function must be selected';
  END IF;
  IF _team_id IS NOT NULL THEN
    IF NOT EXISTS (SELECT 1 FROM public.regulatory_teams
                    WHERE id = _team_id AND regulator_id = _regulator_id AND status = 'active') THEN
      RAISE EXCEPTION 'BAD_INPUT: the team does not belong to this regulator or is inactive';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.regulatory_team_members
                    WHERE team_id = _team_id AND user_id = _user_id AND status = 'active') THEN
      RAISE EXCEPTION 'BAD_INPUT: the person must be an active member of the selected team';
    END IF;
  END IF;
  IF _effective_to IS NOT NULL AND _effective_to < _effective_from THEN
    RAISE EXCEPTION 'BAD_INPUT: the end date cannot precede the start date';
  END IF;

  IF _id IS NULL THEN
    IF EXISTS (SELECT 1 FROM public.staff_portfolios
                WHERE user_id = _user_id AND regulator_id = _regulator_id
                  AND regulatory_function_id = _regulatory_function_id AND status = 'active') THEN
      RAISE EXCEPTION 'BAD_INPUT: this person already holds an active responsibility for that function';
    END IF;
    INSERT INTO public.staff_portfolios (user_id, regulator_id, regulatory_function_id, team_id,
                                         effective_from, effective_to, status, notes, created_by)
    VALUES (_user_id, _regulator_id, _regulatory_function_id, _team_id,
            _effective_from, _effective_to, _status, _notes, v_actor)
    RETURNING id INTO v_id;
    PERFORM public.regulatory_structure_audit('CREATE','staff_portfolio',v_id,NULL,
      to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = v_id)));
  ELSE
    SELECT to_jsonb(s) INTO v_old FROM public.staff_portfolios s WHERE s.id = _id;
    IF v_old IS NULL THEN RAISE EXCEPTION 'NOT_FOUND: responsibility does not exist'; END IF;
    UPDATE public.staff_portfolios
       SET user_id = _user_id, regulator_id = _regulator_id,
           regulatory_function_id = _regulatory_function_id, team_id = _team_id,
           effective_from = _effective_from, effective_to = _effective_to,
           status = _status, notes = _notes, updated_at = now()
     WHERE id = _id;
    v_id := _id;
    PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio',v_id,v_old,
      to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = v_id)));
  END IF;

  RETURN jsonb_build_object('id', v_id);
END; $function$;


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
        UPDATE public.staff_portfolio_scopes SET ended_at=now() WHERE id=v_scope_id;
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

  RETURN jsonb_build_object('ok', true, 'committed', true, 'errors', '[]'::jsonb,
                            'created', v_created, 'updated', v_updated, 'results', v_results);
END; $function$;


CREATE OR REPLACE FUNCTION public.staff_portfolio_allows(_user_id uuid,_regulator_id uuid,_function_id uuid,_sector_id uuid,_sub_sector_id uuid,_entity_id uuid) RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
DECLARE applicable boolean;
BEGIN
 IF _function_id=(SELECT id FROM public.regulatory_functions WHERE module_key='aml_supervision') THEN

  IF _user_id IS NULL THEN RETURN false; END IF;

  -- "applicable" = active, in-date, and either scoped to this regulatory
  -- function or deliberately function-neutral (regulatory_function_id IS NULL).
  SELECT EXISTS (
    SELECT 1 FROM public.staff_portfolios sp
    WHERE sp.user_id = _user_id AND sp.status = 'active'
      AND sp.effective_from <= now()
      AND (sp.effective_to IS NULL OR sp.effective_to > now())
      AND (sp.regulatory_function_id IS NULL
           OR _function_id IS NULL
           OR sp.regulatory_function_id = _function_id)
  ) INTO applicable;

  -- No applicable portfolio for this function: portfolios do not restrict.
  IF NOT applicable THEN RETURN true; END IF;

  RETURN EXISTS (
    SELECT 1 FROM public.staff_portfolios sp
    WHERE sp.user_id = _user_id AND sp.status = 'active'
      AND sp.effective_from <= now()
      AND (sp.effective_to IS NULL OR sp.effective_to > now())
      AND (sp.regulatory_function_id IS NULL
           OR _function_id IS NULL
           OR sp.regulatory_function_id = _function_id)
      AND (_regulator_id IS NULL OR sp.regulator_id = _regulator_id)
      AND (
        NOT EXISTS (SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id = sp.id)
        OR EXISTS (
          SELECT 1 FROM public.staff_portfolio_scopes s
          WHERE s.portfolio_id = sp.id
            AND (
              (s.scope_kind = 'sector'     AND _sector_id     IS NOT NULL AND s.sector_id     = _sector_id)
              OR (s.scope_kind = 'sub_sector' AND _sub_sector_id IS NOT NULL AND s.sub_sector_id = _sub_sector_id)
              OR (s.scope_kind = 'entity'     AND _entity_id     IS NOT NULL AND s.entity_id     = _entity_id)
            )
        )
      )
  );

 END IF;
 IF _user_id IS NULL THEN RETURN false; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user_id AND (p.regulatory_function_id IS NULL OR _function_id IS NULL OR p.regulatory_function_id=_function_id)) THEN RETURN true; END IF;
 -- Future-only first responsibility keeps the legacy no-portfolio behaviour.
 IF NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user_id AND (p.regulatory_function_id IS NULL OR _function_id IS NULL OR p.regulatory_function_id=_function_id) AND (p.effective_from<=now() OR p.status<>'active')) THEN RETURN true; END IF;
 RETURN EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user_id AND p.status='active' AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now()) AND (p.regulatory_function_id IS NULL OR _function_id IS NULL OR p.regulatory_function_id=_function_id) AND (_regulator_id IS NULL OR p.regulator_id=_regulator_id) AND (p.coverage_mode='all' OR EXISTS(SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id=p.id AND s.ended_at IS NULL AND COALESCE(s.effective_from,p.effective_from)<=now() AND (COALESCE(s.effective_to,p.effective_to) IS NULL OR COALESCE(s.effective_to,p.effective_to)>now()) AND ((s.scope_kind='sector' AND s.sector_id=_sector_id) OR (s.scope_kind='sub_sector' AND s.sub_sector_id=_sub_sector_id) OR(s.scope_kind='entity' AND s.entity_id=_entity_id)))));
END $$;
