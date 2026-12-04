-- PREPARED, NOT APPLIED. Package v13, item P04. Apply only after the owner's approval.
-- A new AI insight is always created as pending review with no reviewer; its creator cannot insert it as already accepted.
-- Rollback: ALTER POLICY back to the permission-only check (reopens the finding).

ALTER POLICY ai_insights_insert ON public.ai_insights
  WITH CHECK (
    (public.is_super_admin(auth.uid()) OR public.has_permission(auth.uid(), 'report_management', 'create'))
    AND review_status = 'pending' AND reviewer_id IS NULL AND reviewed_at IS NULL
  );

ALTER POLICY ai_insights_insert_prudential ON public.ai_insights
  WITH CHECK (
    module = 'prudential' AND public.has_permission(auth.uid(), 'prudential_supervision', 'view')
    AND review_status = 'pending' AND reviewer_id IS NULL AND reviewed_at IS NULL
  );
