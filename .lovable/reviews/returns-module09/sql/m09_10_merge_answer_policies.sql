-- Same access, one policy per command: avoids evaluating overlapping permissive policies.
DROP POLICY "Admins read all responses" ON public.form_responses;
DROP POLICY "Internal staff read license_action form responses" ON public.form_responses;
DROP POLICY "Users manage own responses" ON public.form_responses;
DROP POLICY "Return preparers read return answers" ON public.form_responses;
DROP POLICY "Return preparers save return answers" ON public.form_responses;
CREATE POLICY "Read permitted form responses" ON public.form_responses FOR SELECT TO authenticated
USING (
  user_id = (select auth.uid())
  OR (select public.has_role((select auth.uid()), 'super_admin'::public.app_role))
  OR (select public.has_role((select auth.uid()), 'admin'::public.app_role))
  OR (select public.has_role((select auth.uid()), 'supervisor'::public.app_role))
  OR (select public.has_role((select auth.uid()), 'analyst'::public.app_role))
  OR (entity_type = 'license_action' AND (
      (select public.has_role((select auth.uid()), 'licensing_officer'::public.app_role))
      OR (select public.has_role((select auth.uid()), 'legal_compliance'::public.app_role))))
  OR (entity_type = 'return_filing_requirement' AND public.returns_can_prepare_requirement(entity_id))
);
CREATE POLICY "Insert own form responses" ON public.form_responses FOR INSERT TO authenticated
WITH CHECK (user_id = (select auth.uid()));
CREATE POLICY "Update permitted form responses" ON public.form_responses FOR UPDATE TO authenticated
USING (user_id = (select auth.uid()) OR (entity_type = 'return_filing_requirement' AND public.returns_can_prepare_requirement(entity_id)))
WITH CHECK (user_id = (select auth.uid()) OR (entity_type = 'return_filing_requirement' AND public.returns_can_prepare_requirement(entity_id)));
CREATE POLICY "Delete own form responses" ON public.form_responses FOR DELETE TO authenticated
USING (user_id = (select auth.uid()));
