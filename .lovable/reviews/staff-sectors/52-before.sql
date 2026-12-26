DROP POLICY doc_groups_update_own_or_staff ON public.document_groups;
CREATE POLICY doc_groups_update_own_or_staff ON public.document_groups FOR UPDATE TO authenticated USING ((owner_id = auth.uid()) OR is_doc_staff(auth.uid())) WITH CHECK ((owner_id = auth.uid()) OR is_doc_staff(auth.uid()));
DROP POLICY doc_versions_update_via_group ON public.document_versions;
CREATE POLICY doc_versions_update_via_group ON public.document_versions FOR UPDATE TO authenticated USING (EXISTS (SELECT 1 FROM document_groups g WHERE g.id=document_versions.group_id AND (g.owner_id=auth.uid() OR is_doc_staff(auth.uid())))) WITH CHECK (EXISTS (SELECT 1 FROM document_groups g WHERE g.id=document_versions.group_id AND (g.owner_id=auth.uid() OR is_doc_staff(auth.uid()))));
