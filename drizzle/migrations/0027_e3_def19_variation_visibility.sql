CREATE OR REPLACE FUNCTION public.license_variation_case(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'variation', to_jsonb(v),
           'items', COALESCE((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.created_at)
                                FROM public.license_variation_items i WHERE i.variation_id = v.id), '[]'::jsonb)
         ) ORDER BY v.requested_at DESC), '[]'::jsonb)
    FROM public.license_variations v
   WHERE v.license_id = _license_id
     AND (public.is_internal_staff_user(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'license_management','view')
              AND public.can_read_license(auth.uid(), _license_id)));
$function$;