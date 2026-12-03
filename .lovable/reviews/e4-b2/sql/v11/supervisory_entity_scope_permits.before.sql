CREATE OR REPLACE FUNCTION public.supervisory_entity_scope_permits(_uid uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _entity_id IS NULL
      OR public.is_super_admin(_uid)
      OR public.has_permission(_uid, 'supervisory_spine', 'view_all_entities')
      OR public.has_permission(_uid, 'prudential_supervision', 'view_all_entities')
      OR public.user_has_entity_assignment(_uid, _entity_id);
$function$
;
