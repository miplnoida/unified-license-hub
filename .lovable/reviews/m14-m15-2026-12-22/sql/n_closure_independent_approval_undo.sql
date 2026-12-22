CREATE OR REPLACE FUNCTION public.can_approve_conduct_closure(_closure_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.conduct_investigation_closures c
    WHERE c.id = _closure_id
      AND (
        public.is_trusted_service_request()
        OR has_role(auth.uid(),'super_admin'::app_role)
        OR has_role(auth.uid(),'admin'::app_role)
        OR c.approver_id = auth.uid()
        OR (c.approver_id IS NULL AND has_role(auth.uid(),'supervisor'::app_role))
      )
  )
$function$

;
