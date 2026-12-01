-- DEF-E3-19 — conditionally approved by owner 2026-12-01 11:52 IST.
-- Variation list for the licence page. Existing legacy-staff branch is kept verbatim.
-- New branch = canonical internal audience AND not an external role AND "view licences"
-- permission AND the canonical licence scope rule used by the licences table itself
-- (can_read_license: scoped permission by holder/sector). No role, permission, RLS policy,
-- record, or other function is changed. EXECUTE grants are unchanged (CREATE OR REPLACE).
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
