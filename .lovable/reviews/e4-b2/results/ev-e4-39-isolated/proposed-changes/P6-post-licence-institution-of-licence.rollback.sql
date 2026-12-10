-- Rollback of P6: restores both routines exactly as they are today and removes the helper.
CREATE OR REPLACE FUNCTION public.resolve_post_license_intake_context(_license_id uuid, _service_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(entity_id uuid, license_id uuid, service_id uuid, sector_id uuid, sub_sector_id uuid, category_id uuid, regulator_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT lic.holder_id,
         lic.id,
         _service_id,
         lic.sector_id,
         lic.sub_sector_id,
         lic.category_id,
         COALESCE(svc.regulator_id, lic.regulator_id)
    FROM public.licenses lic
    LEFT JOIN public.services svc ON svc.id = _service_id
   WHERE lic.id = _license_id;
$function$;

CREATE OR REPLACE FUNCTION public.can_act_on_specific_license(_license_id uuid, _licensee_id uuid DEFAULT NULL::uuid, _sector_id uuid DEFAULT NULL::uuid, _sub_sector_id uuid DEFAULT NULL::uuid, _category_id uuid DEFAULT NULL::uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_lic public.licenses;
BEGIN
  IF _license_id IS NULL THEN
    RETURN false;
  END IF;

  SELECT * INTO v_lic FROM public.licenses WHERE id = _license_id;
  IF v_lic.id IS NULL THEN
    RETURN false;
  END IF;

  -- The licence must belong to the entity the caller claims to be acting for.
  IF _licensee_id IS NOT NULL AND v_lic.holder_id IS DISTINCT FROM _licensee_id THEN
    RETURN false;
  END IF;

  -- Supplied taxonomy must match the licence exactly (no widening by tampering).
  IF _sector_id IS NOT NULL AND v_lic.sector_id IS DISTINCT FROM _sector_id THEN
    RETURN false;
  END IF;
  IF _sub_sector_id IS NOT NULL AND v_lic.sub_sector_id IS NOT NULL
     AND v_lic.sub_sector_id IS DISTINCT FROM _sub_sector_id THEN
    RETURN false;
  END IF;
  IF _category_id IS NOT NULL AND v_lic.category_id IS NOT NULL
     AND v_lic.category_id IS DISTINCT FROM _category_id THEN
    RETURN false;
  END IF;

  -- Caller access + licence eligibility, via the single canonical resolver.
  RETURN EXISTS (
    SELECT 1
      FROM public.entity_license_entitlements(v_lic.holder_id) e
     WHERE e.license_id = v_lic.id
       AND e.is_eligible_for_new_activity
  );
END $function$;
DROP FUNCTION IF EXISTS public.license_institution_id(uuid);
