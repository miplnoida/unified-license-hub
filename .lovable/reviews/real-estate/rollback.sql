-- Undo of 0407 (explicit regulator for a sector that has none). Restores the previous rules; no record is changed.
-- Saved Real Estate entries stay as they are. Run it as a new migration.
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
 IF cardinality(regs)>1 THEN problem:='This sector has no regulator, and this person works for more than one, so the responsibility cannot be placed. Nothing was saved.'; RETURN; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.regulators r WHERE r.id=regs[1] AND lower(r.status)='active') THEN problem:='This sector has no regulator, and this person''s regulator is not active. Nothing was saved.'; RETURN; END IF;
 regulator_id:=regs[1]; source:='person';
END $function$
;
CREATE OR REPLACE FUNCTION public.regulatory_validate_portfolio_scope()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE parent_sector uuid;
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
  RETURN NEW;
END;
$function$
;
CREATE OR REPLACE FUNCTION public.regulatory_validate_portfolio()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE t record;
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
  RETURN NEW;
END;
$function$
;
DROP FUNCTION IF EXISTS public.staff_sector_placement_require(uuid,uuid,uuid,uuid,uuid);
