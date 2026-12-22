-- Who may be made responsible for a prudential/conduct finding: internal staff with authority to issue findings and responsibility for the institution.
CREATE OR REPLACE FUNCTION public.supervisory_finding_owner_eligible(_officer uuid, _entity_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT _officer IS NOT NULL
     AND public.is_internal_staff(_officer)
     AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _officer AND p.status = 'active')
     AND public.has_any_permission(_officer, ARRAY['supervisory_spine.approve','prudential_supervision.initiate_supervisory_action'])
     AND public.supervisory_entity_scope_permits(_officer, _entity_id);
$$;
REVOKE ALL ON FUNCTION public.supervisory_finding_owner_eligible(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.supervisory_finding_owner_eligible(uuid, uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.supervisory_finding_owner_candidates(_finding_id uuid)
RETURNS TABLE(user_id uuid, full_name text) LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT p.id, COALESCE(p.full_name, p.email)
    FROM public.supervisory_finding f
    JOIN public.profiles p ON public.supervisory_finding_owner_eligible(p.id, f.entity_id)
   WHERE f.id = _finding_id
     AND upper(coalesce(f.domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML')
     AND public.supervisory_finding_can_read(f)
     AND NOT public.is_super_admin(p.id)
   ORDER BY 2;
$$;
REVOKE ALL ON FUNCTION public.supervisory_finding_owner_candidates(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervisory_finding_owner_candidates(uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.supervisory_finding_owner_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF NEW.owner_id IS DISTINCT FROM OLD.owner_id AND NEW.owner_id IS NOT NULL
     AND auth.uid() IS NOT NULL
     AND upper(coalesce(NEW.domain_code,'PRUDENTIAL')) NOT IN ('AML_CFT','AML')
     AND NOT public.supervisory_finding_owner_eligible(NEW.owner_id, NEW.entity_id) THEN
    RAISE EXCEPTION 'owner_not_eligible: the responsible officer must be able to issue findings and be responsible for this institution' USING ERRCODE='22023';
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_supervisory_finding_owner_guard ON public.supervisory_finding;
CREATE TRIGGER trg_supervisory_finding_owner_guard BEFORE UPDATE OF owner_id ON public.supervisory_finding
FOR EACH ROW EXECUTE FUNCTION public.supervisory_finding_owner_guard();
