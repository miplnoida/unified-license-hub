-- Module 17: staff institution scope for documents uses the institution read rule (`can_read_licensee`).
-- The earlier rule (`can_current_user_access_licensee`) is the institution-membership rule and is never true for staff.
CREATE OR REPLACE FUNCTION public.dms_can_view_document(_group_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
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
               AND (COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
                    OR (g.confidentiality_classification = 'regulator_internal' AND public.dms_has('view_internal'))
                    OR (g.confidentiality_classification IN ('restricted','confidential','legal_privileged')
                        AND public.dms_has('view_restricted')))
               -- Institution scope: inside the officer's institutions, or (no institution yet / whole
               -- register) only with the document right meant for that.
               AND ((g.primary_entity_id IS NOT NULL AND public.can_read_licensee(auth.uid(), g.primary_entity_id))
                    OR (g.primary_entity_id IS NULL AND public.dms_has('view'))
                    OR public.dms_has('bulk_manage')))
           OR (g.primary_entity_id IS NOT NULL
               AND NOT public.is_doc_staff(auth.uid())
               AND COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
               AND public.can_current_user_access_licensee(g.primary_entity_id, NULL))
       END);
$function$;

DROP POLICY IF EXISTS doc_groups_select_own_or_staff ON public.document_groups;
CREATE POLICY doc_groups_select_own_or_staff ON public.document_groups FOR SELECT TO authenticated
  USING (
    CASE WHEN disposition_status = 'disposed'
      THEN public.is_super_admin(auth.uid()) OR public.dms_has('manage_retention')
      ELSE owner_id = auth.uid()
        OR (SELECT public.dms_staff_module_reader(auth.uid()))
        OR (public.is_doc_staff(auth.uid()) AND primary_entity_id IS NOT NULL
            AND public.can_read_licensee(auth.uid(), primary_entity_id))
    END);

