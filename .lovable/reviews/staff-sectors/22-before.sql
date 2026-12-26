CREATE OR REPLACE FUNCTION public.supervisory_monitoring_scope_admits(_uid uuid, _domain_code text, _entity_id uuid, _regulator_id uuid, _sector_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _fn uuid;
  _m  text;
BEGIN
  -- _regulator_id / _sector_id are retained for signature stability only;
  -- classification is always derived server-side by the canonical contract.
  IF _uid IS NULL OR _entity_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_uid) THEN RETURN true; END IF;

  _fn := public.supervisory_domain_regulatory_function(_domain_code);

  FOREACH _m IN ARRAY public.supervisory_domain_modules(_domain_code) LOOP
    IF public.regulatory_scope_allows(
         _uid, _m, 'view', NULL, NULL, NULL, _entity_id, NULL,
         COALESCE(_fn, public.regulatory_function_for_module(_m))) THEN
      RETURN true;
    END IF;
  END LOOP;

  RETURN false;
END $function$;