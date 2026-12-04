-- PREPARED, NOT APPLIED. Final package v14, item P12. Apply only after the owner's approval.
-- Examination and finding records are read only by staff who hold the view permission of the record's supervision domain.
-- Live distribution on 4 Dec 2026: PRUDENTIAL 15, AML_CFT 15, no domain 1.
-- Mapping to confirm before applying (business decision):
--   PRUDENTIAL  -> prudential_supervision.view  or inspection_management.view
--   AML_CFT     -> aml_supervision.view
--   CONDUCT     -> market_conduct.view
--   no domain   -> treated as PRUDENTIAL (today's behaviour)
-- IMPACT: staff holding only prudential or inspection permissions stop seeing the 15 AML/CFT examinations and their findings.
-- AML/CFT freeze: this changes who can read AML/CFT examinations (no functional change); it needs the owner's release from the freeze.
-- Rollback: re-create both read rules with can_read_examination(auth.uid(), entity_id) as before (reopens findings 7c4bdb04 and 26d548c6).

CREATE OR REPLACE FUNCTION public.can_read_examination_in_domain(_user_id uuid, _entity_id uuid, _domain_code text)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $$
  SELECT public.can_read_examination(_user_id, _entity_id)
     AND (
       public.is_super_admin(_user_id)
       OR CASE upper(coalesce(_domain_code, 'PRUDENTIAL'))
            WHEN 'AML_CFT' THEN public.has_permission(_user_id, 'aml_supervision', 'view')
            WHEN 'CONDUCT' THEN public.has_permission(_user_id, 'market_conduct', 'view')
            ELSE public.has_permission(_user_id, 'prudential_supervision', 'view')
              OR public.has_permission(_user_id, 'inspection_management', 'view')
          END
     );
$$;
REVOKE EXECUTE ON FUNCTION public.can_read_examination_in_domain(uuid, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_read_examination_in_domain(uuid, uuid, text) TO authenticated, service_role;

ALTER POLICY examinations_read ON public.examinations
  USING (
    public.can_read_examination_in_domain(auth.uid(), entity_id, domain_code)
    OR (public.has_external_role(auth.uid()) AND public.can_current_user_access_licensee(entity_id) AND public.examination_has_issued_report(id))
  );

ALTER POLICY exam_findings_read ON public.examination_findings
  USING (EXISTS (SELECT 1 FROM public.examinations e
                  WHERE e.id = examination_findings.examination_id
                    AND public.can_read_examination_in_domain(auth.uid(), e.entity_id, e.domain_code)));
