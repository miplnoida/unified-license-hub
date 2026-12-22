CREATE OR REPLACE FUNCTION public.supervisory_finding_entity_scope_allows(_uid uuid, _entity_id uuid, _domain_code text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT upper(coalesce(_domain_code, 'PRUDENTIAL')) IN ('AML_CFT','AML','MARKET_CONDUCT','CONDUCT')
      OR public.is_super_admin(_uid)
      OR NOT public.is_internal_staff(_uid)
      OR public.can_read_examination(_uid, _entity_id);
$$;