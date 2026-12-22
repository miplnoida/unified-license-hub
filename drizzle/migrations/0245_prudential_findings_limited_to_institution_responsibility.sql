-- Modules 12-13 final closure (2026-12-22): prudential findings and corrective actions are read only within institution responsibility.
CREATE OR REPLACE FUNCTION public.supervisory_finding_entity_scope_allows(_uid uuid, _entity_id uuid, _domain_code text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT upper(coalesce(_domain_code, 'PRUDENTIAL')) IN ('AML_CFT','AML','MARKET_CONDUCT','CONDUCT')
      OR public.is_super_admin(_uid)
      OR NOT public.is_internal_staff(_uid)
      OR public.has_permission(_uid, 'supervisory_spine', 'view')
      OR public.can_read_examination(_uid, _entity_id);
$$;
REVOKE ALL ON FUNCTION public.supervisory_finding_entity_scope_allows(uuid, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervisory_finding_entity_scope_allows(uuid, uuid, text) TO authenticated, service_role;

DROP POLICY IF EXISTS supervisory_finding_entity_scope_read ON public.supervisory_finding;
CREATE POLICY supervisory_finding_entity_scope_read ON public.supervisory_finding AS RESTRICTIVE FOR SELECT TO authenticated
  USING (public.supervisory_finding_entity_scope_allows(auth.uid(), entity_id, domain_code));

DROP POLICY IF EXISTS supervisory_remediation_entity_scope_read ON public.supervisory_remediation_action;
CREATE POLICY supervisory_remediation_entity_scope_read ON public.supervisory_remediation_action AS RESTRICTIVE FOR SELECT TO authenticated
  USING (public.supervisory_finding_entity_scope_allows(auth.uid(), entity_id, domain_code));