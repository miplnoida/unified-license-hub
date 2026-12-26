CREATE OR REPLACE FUNCTION public.supervisory_finding_owner_eligible(_officer uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _officer IS NOT NULL
     AND public.is_internal_staff(_officer)
     AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _officer AND p.status = 'active')
     AND public.has_any_permission(_officer, ARRAY['supervisory_spine.approve','prudential_supervision.initiate_supervisory_action'])
     AND public.supervisory_entity_scope_permits(_officer, _entity_id);
$function$
;
