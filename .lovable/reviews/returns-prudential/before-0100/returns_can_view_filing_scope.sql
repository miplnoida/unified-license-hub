CREATE OR REPLACE FUNCTION public.returns_can_view_filing_scope(_entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(auth.uid())
      OR public.has_permission(auth.uid(),'returns_management','view')
      OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view');
$function$
;
