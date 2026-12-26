-- A responsibility that has not started yet can be ended. It never took effect, so it never closes an area of work.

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
$function$;

CREATE OR REPLACE FUNCTION public.staff_portfolio_end(_portfolio_id uuid, _effective_to timestamp with time zone DEFAULT now())
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_actor uuid := auth.uid(); v_old jsonb;
BEGIN
  SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity DEFERRED;
  PERFORM public.regulatory_structure_assert_admin(v_actor);
 PERFORM public.staff_responsibility_actor_require((SELECT user_id FROM public.staff_portfolios WHERE id=_portfolio_id),(SELECT regulator_id FROM public.staff_portfolios WHERE id=_portfolio_id));
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-responsibility:'||(SELECT user_id::text FROM public.staff_portfolios WHERE id=_portfolio_id),0));
  SELECT to_jsonb(s) INTO v_old FROM public.staff_portfolios s WHERE s.id = _portfolio_id;
  IF v_old IS NULL THEN RAISE EXCEPTION 'NOT_FOUND: responsibility does not exist'; END IF;
  UPDATE public.staff_portfolios
     SET status = 'inactive', effective_to = greatest(coalesce(_effective_to, now()), effective_from), updated_at = now()
   WHERE id = _portfolio_id;
  PERFORM public.regulatory_structure_audit('UPDATE','staff_portfolio',_portfolio_id,v_old,
    to_jsonb((SELECT s FROM public.staff_portfolios s WHERE s.id = _portfolio_id)));
SET CONSTRAINTS public.staff_portfolio_continuity, public.staff_scope_continuity IMMEDIATE;
  RETURN jsonb_build_object('id', _portfolio_id);
END; $function$;

CREATE OR REPLACE FUNCTION public.staff_portfolio_started(p staff_portfolios)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT p.effective_from<=now() AND p.effective_from<COALESCE(p.effective_to,'infinity'::timestamptz)
     AND (p.coverage_mode='all'
          OR NOT EXISTS(SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id=p.id)
          OR EXISTS(SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id=p.id
                     AND COALESCE(s.effective_from,p.effective_from)<=now()
                     AND COALESCE(s.effective_from,p.effective_from)<=COALESCE(s.ended_at,'infinity'::timestamptz)));
$function$;
