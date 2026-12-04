CREATE OR REPLACE FUNCTION public.can_read_examination_in_domain(_user_id uuid, _entity_id uuid, _domain_code text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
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

-- Self-test (read-only): no AML/CFT view holder loses a record, nobody loses a prudential record,
-- and nobody without the AML/CFT view keeps an AML/CFT record.
DO $$
DECLARE bad int;
BEGIN
  SELECT count(*) INTO bad FROM profiles p, examinations e
   WHERE public.is_internal_staff(p.id)
     AND public.can_read_examination(p.id, e.entity_id)
     AND NOT public.can_read_examination_in_domain(p.id, e.entity_id, e.domain_code)
     AND (coalesce(e.domain_code,'PRUDENTIAL') = 'PRUDENTIAL'
          OR (e.domain_code = 'AML_CFT' AND public.has_permission(p.id,'aml_supervision','view')));
  IF bad > 0 THEN RAISE EXCEPTION 'P12 self-test: % legitimate reads would be lost', bad; END IF;
  SELECT count(*) INTO bad FROM profiles p, examinations e
   WHERE public.is_internal_staff(p.id) AND NOT public.is_super_admin(p.id)
     AND e.domain_code = 'AML_CFT' AND NOT public.has_permission(p.id,'aml_supervision','view')
     AND public.can_read_examination_in_domain(p.id, e.entity_id, e.domain_code);
  IF bad > 0 THEN RAISE EXCEPTION 'P12 self-test: % AML/CFT reads remain without the AML/CFT view', bad; END IF;
END $$;