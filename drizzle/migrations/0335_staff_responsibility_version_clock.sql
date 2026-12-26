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
 NEW.updated_at:=clock_timestamp();
 RETURN NEW;
END $$;
