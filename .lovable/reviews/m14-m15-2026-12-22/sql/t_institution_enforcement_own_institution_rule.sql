-- "Own institution" for enforcement follows the same rule as the institution's supervisory actions page:
-- an external user, limited to the institutions returned by external_user_entity_ids (current links and memberships).
CREATE OR REPLACE FUNCTION public.enforcement_institution_is_member(_uid uuid, _entity_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _uid IS NOT NULL AND public.has_external_role(_uid)
     AND _entity_id IN (SELECT public.external_user_entity_ids(_uid));
$fn$;
REVOKE ALL ON FUNCTION public.enforcement_institution_is_member(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.enforcement_institution_is_member(uuid, uuid) TO service_role;
