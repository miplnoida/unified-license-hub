-- P6 (D-ISO-15) - NOT APPLIED. Post-licence request creation reads the institution of a licence from licenses.holder_id only.
-- At licence issue (provision_application_entity) holder_id is the applicant's account, and the institution is linked through
-- entity_licenses (source LICENCE_ISSUANCE, is_primary) and licensees.license_id. The licence list offered to the Primary User
-- (entity_license_entitlements) already follows those links; the creation checks do not, so every request is refused with
-- LICENSE_ENTITY_MISMATCH. This change makes the creation checks resolve the institution the same way. No licence row is changed.

CREATE OR REPLACE FUNCTION public.license_institution_id(_license_id uuid)
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $fn$
  SELECT COALESCE(
    -- holder is already an institution record
    (SELECT l.id FROM public.licensees l JOIN public.licenses lic ON lic.holder_id = l.id
      WHERE lic.id = _license_id AND l.merged_into_entity_id IS NULL),
    -- current primary institution link recorded at issue
    (SELECT el.entity_id FROM public.entity_licenses el JOIN public.licensees l ON l.id = el.entity_id
      WHERE el.license_id = _license_id AND l.merged_into_entity_id IS NULL
        AND el.effective_from <= now() AND (el.effective_to IS NULL OR el.effective_to > now())
      ORDER BY el.is_primary DESC, el.effective_from DESC LIMIT 1),
    -- institution record created for this licence
    (SELECT l.id FROM public.licensees l
      WHERE l.license_id = _license_id AND l.merged_into_entity_id IS NULL ORDER BY l.created_at LIMIT 1),
    -- legacy: no institution record at all
    (SELECT lic.holder_id FROM public.licenses lic WHERE lic.id = _license_id)
  );
$fn$;
REVOKE ALL ON FUNCTION public.license_institution_id(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.license_institution_id(uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.resolve_post_license_intake_context(_license_id uuid, _service_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(entity_id uuid, license_id uuid, service_id uuid, sector_id uuid, sub_sector_id uuid, category_id uuid, regulator_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.license_institution_id(lic.id),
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
  IF _licensee_id IS NOT NULL AND public.license_institution_id(v_lic.id) IS DISTINCT FROM _licensee_id THEN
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
      FROM public.entity_license_entitlements(public.license_institution_id(v_lic.id)) e
     WHERE e.license_id = v_lic.id
       AND e.is_eligible_for_new_activity
  );
END $function$;
