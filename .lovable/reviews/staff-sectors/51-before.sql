CREATE OR REPLACE FUNCTION public.dms_can_view_document(_group_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.document_groups g
     WHERE g.id = _group_id
       AND auth.uid() IS NOT NULL
       AND CASE
         -- A disposed document is closed to everyone; only records staff see that it existed.
         WHEN g.disposition_status = 'disposed'
           THEN public.is_super_admin(auth.uid()) OR public.dms_has('manage_retention')
         ELSE
           public.is_super_admin(auth.uid())
           OR g.owner_id = auth.uid()
           OR (public.is_doc_staff(auth.uid())
               AND public.document_staff_right(auth.uid(), COALESCE(NULLIF(g.entity_type,''), CASE WHEN g.primary_entity_id IS NOT NULL THEN 'institution' END), g.entity_id::text)
               AND (COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
                    OR (g.confidentiality_classification = 'regulator_internal' AND public.dms_has('view_internal'))
                    OR (g.confidentiality_classification IN ('restricted','confidential','legal_privileged')
                        AND public.dms_has('view_restricted')))
               -- Institution scope: inside the officer's institutions, or (no institution yet / whole
               -- register) only with the document right meant for that.
               AND ((g.primary_entity_id IS NOT NULL AND public.can_read_licensee(auth.uid(), g.primary_entity_id)
                     AND (lower(COALESCE(g.source_module,'')) LIKE 'aml%' OR public.institution_in_scope(auth.uid(), g.primary_entity_id, 'case')))
                    OR (g.primary_entity_id IS NULL AND public.dms_has('view'))
                    OR public.dms_has('bulk_manage')))
           OR (g.primary_entity_id IS NOT NULL
               AND NOT public.is_doc_staff(auth.uid())
               AND COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
               AND public.can_current_user_access_licensee(g.primary_entity_id, NULL))
       END);
$function$
;
