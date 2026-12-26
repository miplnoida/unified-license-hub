-- A sector may have no regulator of its own (Real Estate). An administrator then names the regulator explicitly by
-- saving the sector on a responsibility held under that regulator. The rule lives in the row checks, so every save
-- routine is covered and a direct request cannot get around the screen.

CREATE OR REPLACE FUNCTION public.staff_sector_placement_require(_user uuid,_regulator uuid,_function uuid,_sector uuid,_portfolio uuid)
RETURNS void LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $function$
DECLARE v_owner uuid; v_name text;
BEGIN
 IF _sector IS NULL THEN RETURN; END IF;
 SELECT s.regulator_id,s.name INTO v_owner,v_name FROM public.sectors s WHERE s.id=_sector;
 IF NOT FOUND THEN RAISE EXCEPTION 'Select a valid sector.' USING ERRCODE='22023'; END IF;
 IF v_owner IS NOT NULL THEN
  IF v_owner=_regulator THEN RETURN; END IF;
  -- Another regulator's sector: only where a recorded duty of this regulator names that very sector.
  IF EXISTS(SELECT 1 FROM public.regulator_mandates m WHERE m.regulator_id=_regulator AND m.regulatory_function_id=_function AND m.status='active' AND m.sector_id=_sector
             AND m.effective_from<=now() AND (m.effective_to IS NULL OR m.effective_to>now())) THEN RETURN; END IF;
  RAISE EXCEPTION 'SECTOR_OUTSIDE_REGULATOR: % belongs to another regulator. Record it under that regulator instead. Nothing was saved.',v_name USING ERRCODE='22023';
 END IF;
 IF NOT EXISTS(SELECT 1 FROM public.regulators r WHERE r.id=_regulator AND lower(r.status)='active') THEN
  RAISE EXCEPTION 'SECTOR_REGULATOR_INACTIVE: % has no regulator of its own, and the chosen regulator is not active. Nothing was saved.',v_name USING ERRCODE='22023';
 END IF;
 -- Licensing & Authorisation: the regulator of the responsibility is the administrator's explicit choice.
 IF EXISTS(SELECT 1 FROM public.regulatory_functions f WHERE f.id=_function AND f.module_key='license_management') THEN RETURN; END IF;
 -- Any other area of work: only the person's own recorded regulator, or the same area already held for this sector.
 IF EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=_user AND p.regulator_id=_regulator) THEN RETURN; END IF;
 IF EXISTS(SELECT 1 FROM public.staff_portfolios p JOIN public.staff_portfolio_scopes c ON c.portfolio_id=p.id
            WHERE p.user_id=_user AND p.regulator_id=_regulator AND p.regulatory_function_id=_function AND p.id<>_portfolio AND p.status='active' AND (p.effective_to IS NULL OR p.effective_to>now())
              AND c.sector_id=_sector AND c.ended_at IS NULL AND (c.effective_to IS NULL OR c.effective_to>now())) THEN RETURN; END IF;
 RAISE EXCEPTION 'SECTOR_AREA_NOT_ALLOWED: % has no regulator of its own, so only Licensing & Authorisation can be recorded for it under this regulator. Nothing was saved.',v_name USING ERRCODE='22023';
END $function$;
REVOKE ALL ON FUNCTION public.staff_sector_placement_require(uuid,uuid,uuid,uuid,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.staff_sector_placement_require(uuid,uuid,uuid,uuid,uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.regulatory_validate_portfolio_scope()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE parent_sector uuid; p record;
BEGIN
  IF NEW.scope_kind = 'sector' THEN
    IF NEW.sector_id IS NULL THEN RAISE EXCEPTION 'sector scope requires sector_id'; END IF;
    IF NEW.sub_sector_id IS NOT NULL OR NEW.entity_id IS NOT NULL THEN
      RAISE EXCEPTION 'sector scope must not mix sub_sector_id/entity_id';
    END IF;
  ELSIF NEW.scope_kind = 'sub_sector' THEN
    IF NEW.sub_sector_id IS NULL THEN RAISE EXCEPTION 'sub_sector scope requires sub_sector_id'; END IF;
    IF NEW.entity_id IS NOT NULL THEN RAISE EXCEPTION 'sub_sector scope must not set entity_id'; END IF;
    SELECT ss.sector_id INTO parent_sector FROM public.sub_sectors ss WHERE ss.id = NEW.sub_sector_id;
    IF parent_sector IS NULL THEN RAISE EXCEPTION 'sub_sector % does not exist', NEW.sub_sector_id; END IF;
    IF NEW.sector_id IS NOT NULL AND NEW.sector_id <> parent_sector THEN
      RAISE EXCEPTION 'sub_sector scope sector_id must be the parent sector';
    END IF;
    NEW.sector_id := parent_sector;
  ELSIF NEW.scope_kind = 'entity' THEN
    IF NEW.entity_id IS NULL THEN RAISE EXCEPTION 'entity scope requires entity_id'; END IF;
    IF NEW.sector_id IS NOT NULL OR NEW.sub_sector_id IS NOT NULL THEN
      RAISE EXCEPTION 'entity scope must not set sector_id/sub_sector_id';
    END IF;
  END IF;
  -- New or re-pointed coverage only: ending or re-dating what is already recorded is never blocked here.
  IF NEW.sector_id IS NOT NULL AND NEW.ended_at IS NULL AND (TG_OP='INSERT' OR NEW.sector_id IS DISTINCT FROM OLD.sector_id OR NEW.portfolio_id IS DISTINCT FROM OLD.portfolio_id OR OLD.ended_at IS NOT NULL) THEN
    SELECT x.user_id,x.regulator_id,x.regulatory_function_id INTO p FROM public.staff_portfolios x WHERE x.id=NEW.portfolio_id;
    IF FOUND AND p.regulatory_function_id IS DISTINCT FROM (SELECT f.id FROM public.regulatory_functions f WHERE f.module_key='aml_supervision') THEN
      PERFORM public.staff_sector_placement_require(p.user_id,p.regulator_id,p.regulatory_function_id,NEW.sector_id,NEW.portfolio_id);
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.regulatory_validate_portfolio()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE t record; c record;
BEGIN
  IF NEW.team_id IS NOT NULL THEN
    SELECT regulator_id, regulatory_function_id INTO t
    FROM public.regulatory_teams WHERE id = NEW.team_id;
    IF t.regulator_id <> NEW.regulator_id THEN
      RAISE EXCEPTION 'portfolio team belongs to a different regulator';
    END IF;
    IF t.regulatory_function_id IS NOT NULL AND NEW.regulatory_function_id IS NOT NULL
       AND t.regulatory_function_id <> NEW.regulatory_function_id THEN
      RAISE EXCEPTION 'portfolio team regulatory function is incompatible';
    END IF;
  END IF;
  IF NEW.effective_to IS NOT NULL AND (NEW.effective_to < NEW.effective_from OR (NEW.effective_to = NEW.effective_from AND NEW.status = 'active')) THEN
    RAISE EXCEPTION 'portfolio effective_to must be after effective_from';
  END IF;
  -- Moving a saved responsibility is checked like adding it, so it cannot carry a sector where it could not be added.
  IF TG_OP='UPDATE' AND (NEW.regulator_id IS DISTINCT FROM OLD.regulator_id OR NEW.regulatory_function_id IS DISTINCT FROM OLD.regulatory_function_id OR NEW.user_id IS DISTINCT FROM OLD.user_id) THEN
    FOR c IN SELECT DISTINCT s.sector_id FROM public.staff_portfolio_scopes s WHERE s.portfolio_id=NEW.id AND s.ended_at IS NULL AND s.sector_id IS NOT NULL LOOP
      PERFORM public.staff_sector_placement_require(NEW.user_id,NEW.regulator_id,NEW.regulatory_function_id,c.sector_id,NEW.id);
    END LOOP;
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.staff_sector_regulator_internal(_user uuid, _sector_id uuid, OUT regulator_id uuid, OUT source text, OUT problem text)
 RETURNS record
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
 IF cardinality(regs)>1 THEN problem:='This sector has no regulator, and this person works for more than one, so the responsibility cannot be placed here. Edit the person''s Licensing & Authorisation responsibility under the right regulator and add the sector there. Nothing was saved.'; RETURN; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.regulators r WHERE r.id=regs[1] AND lower(r.status)='active') THEN problem:='This sector has no regulator, and this person''s regulator is not active. Nothing was saved.'; RETURN; END IF;
 -- Never inferred from the person's other sectors: only their own recorded regulator counts.
 IF NOT EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=_user AND p.regulator_id=regs[1]) THEN problem:='This sector has no regulator, and it is not worked out from the person''s other sectors. Edit the person''s Licensing & Authorisation responsibility under the right regulator and add the sector there. Nothing was saved.'; RETURN; END IF;
 regulator_id:=regs[1]; source:='person';
END $function$;