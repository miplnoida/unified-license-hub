-- Register entries change only through the document commands, which check the right for each action. Any member of staff who
-- could read an entry could also rewrite it directly (name, sensitivity, review outcome) or mark a stored version deleted.
-- Owners keep their own entries; no screen changes another person's entry directly.
DROP POLICY doc_groups_update_own_or_staff ON public.document_groups;
CREATE POLICY doc_groups_update_own_or_staff ON public.document_groups FOR UPDATE TO authenticated
 USING (owner_id = (SELECT auth.uid()) OR (SELECT public.is_super_admin((SELECT auth.uid()))))
 WITH CHECK (owner_id = (SELECT auth.uid()) OR (SELECT public.is_super_admin((SELECT auth.uid()))));
DROP POLICY doc_versions_update_via_group ON public.document_versions;
CREATE POLICY doc_versions_update_via_group ON public.document_versions FOR UPDATE TO authenticated
 USING (EXISTS (SELECT 1 FROM public.document_groups g WHERE g.id = document_versions.group_id AND (g.owner_id = (SELECT auth.uid()) OR (SELECT public.dms_has('delete')))))
 WITH CHECK (EXISTS (SELECT 1 FROM public.document_groups g WHERE g.id = document_versions.group_id AND (g.owner_id = (SELECT auth.uid()) OR (SELECT public.dms_has('delete')))));
