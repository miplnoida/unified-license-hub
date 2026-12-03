CREATE OR REPLACE FUNCTION public.regulatory_scope_allows(_user_id uuid, _module text, _action text, _regulator_id uuid DEFAULT NULL::uuid, _sector_id uuid DEFAULT NULL::uuid, _sub_sector_id uuid DEFAULT NULL::uuid, _entity_id uuid DEFAULT NULL::uuid, _owner_id uuid DEFAULT NULL::uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.regulatory_scope_allows(_user_id, _module, _action, _regulator_id,
           _sector_id, _sub_sector_id, _entity_id, _owner_id, NULL::uuid);
$function$
;
CREATE OR REPLACE FUNCTION public.regulatory_scope_allows(_user_id uuid, _module text, _action text, _regulator_id uuid, _sector_id uuid, _sub_sector_id uuid, _entity_id uuid, _owner_id uuid, _function_override uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  g jsonb; fn uuid; scope jsonb;
  e_sector uuid; e_sub uuid; e_reg uuid;
  role_ok boolean := false;
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;

  -- 1. canonical RBAC permission
  IF NOT public.has_permission(_user_id, _module, _action) THEN RETURN false; END IF;

  -- the narrowing layers are evaluated against the TARGET regulatory function
  fn := COALESCE(_function_override, public.regulatory_function_for_module(_module));

  -- 2. record scope derived server-side; fail closed on conflict
  IF _entity_id IS NOT NULL THEN
    scope := public.entity_regulatory_scope(_entity_id);
    IF scope IS NULL THEN RETURN false; END IF;
    e_sector := NULLIF(scope ->> 'sector_id','')::uuid;
    e_sub := NULLIF(scope ->> 'sub_sector_id','')::uuid;
    e_reg := NULLIF(scope ->> 'regulator_id','')::uuid;

    IF _sector_id IS NOT NULL AND e_sector IS NOT NULL AND _sector_id <> e_sector THEN RETURN false; END IF;
    IF _sub_sector_id IS NOT NULL AND e_sub IS NOT NULL AND _sub_sector_id <> e_sub THEN RETURN false; END IF;
    IF _regulator_id IS NOT NULL AND e_reg IS NOT NULL AND _regulator_id <> e_reg THEN RETURN false; END IF;

    _sector_id := COALESCE(e_sector, _sector_id);
    _sub_sector_id := COALESCE(e_sub, _sub_sector_id);
    _regulator_id := COALESCE(e_reg, _regulator_id);
  END IF;

  IF _sector_id IS NULL AND _sub_sector_id IS NOT NULL THEN
    SELECT ss.sector_id INTO _sector_id FROM public.sub_sectors ss WHERE ss.id = _sub_sector_id;
  END IF;
  IF _regulator_id IS NULL AND _sector_id IS NOT NULL THEN
    SELECT s.regulator_id INTO _regulator_id FROM public.sectors s WHERE s.id = _sector_id;
  END IF;

  -- 3. role grant scope (independent grants)
  g := public.user_scope_grants_for(_user_id, _module, _action);
  IF NOT COALESCE((g ->> 'qualified')::boolean, false) THEN RETURN false; END IF;

  role_ok :=
    COALESCE((g ->> 'all')::boolean, false)
    OR (_regulator_id IS NOT NULL AND (g -> 'regulators') @> to_jsonb(_regulator_id))
    OR (_sector_id IS NOT NULL AND (g -> 'sectors') @> to_jsonb(_sector_id))
    OR (_sub_sector_id IS NOT NULL AND (g -> 'sub_sectors') @> to_jsonb(_sub_sector_id))
    OR (_entity_id IS NOT NULL AND (g -> 'institutions') @> to_jsonb(_entity_id))
    OR (COALESCE((g ->> 'own')::boolean, false) AND _owner_id IS NOT NULL AND _owner_id = _user_id)
    OR (COALESCE((g ->> 'assigned')::boolean, false) AND _entity_id IS NOT NULL
        AND public.user_has_entity_assignment(_user_id, _entity_id, fn))
    OR (COALESCE((g ->> 'team')::boolean, false) AND _entity_id IS NOT NULL
        AND public.user_team_covers_entity(_user_id, _entity_id, fn));

  IF NOT role_ok THEN RETURN false; END IF;

  -- 4. portfolio narrowing (target-function aware)
  IF NOT public.staff_portfolio_allows(_user_id, _regulator_id, fn,
        _sector_id, _sub_sector_id, _entity_id) THEN
    RETURN false;
  END IF;

  -- 5. mandate narrowing for regulator + TARGET function
  IF NOT public.regulator_mandate_supports(_regulator_id, fn, _sector_id, _sub_sector_id) THEN
    RETURN false;
  END IF;

  RETURN true;
END;
$function$
;
