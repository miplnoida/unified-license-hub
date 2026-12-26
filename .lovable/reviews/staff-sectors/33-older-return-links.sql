-- Institution users could never file an older return: their list of institutions was read in the wrong shape and the check stopped with an error.

CREATE OR REPLACE FUNCTION public.legacy_return_can_file(_uid uuid, _entity_id uuid, _on_behalf uuid DEFAULT NULL::uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _uid IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_uid) THEN RETURN true; END IF;
  IF public.has_permission(_uid, 'returns_management', 'submit') AND public.module_entity_in_scope(_uid, COALESCE(_entity_id, _on_behalf), ARRAY['returns_management']) THEN RETURN true; END IF;
  IF _entity_id IS NOT NULL AND _entity_id IN (SELECT public.external_user_entity_ids(_uid))
     AND public.returns_entitlement_ok(_uid, _entity_id) THEN RETURN true; END IF;
  IF _on_behalf IS NOT NULL AND _on_behalf IN (SELECT public.ppoc_mapped_licensee_ids(_uid))
     AND public.returns_entitlement_ok(_uid, _on_behalf) THEN RETURN true; END IF;
  IF _entity_id IS NOT NULL AND _entity_id IN (SELECT public.ppoc_mapped_licensee_ids(_uid))
     AND public.returns_entitlement_ok(_uid, _entity_id) THEN RETURN true; END IF;
  RETURN false;
END; $function$;