-- Rollback: DROP POLICY ai_insights_executive_author_only ON public.ai_insights;
CREATE POLICY ai_insights_executive_author_only ON public.ai_insights
  AS RESTRICTIVE FOR SELECT TO authenticated
  USING (module IS DISTINCT FROM 'executive'
         OR generated_by = (SELECT auth.uid())
         OR (SELECT public.is_super_admin(auth.uid())));