-- PREPARED, NOT APPLIED. Package v13, item P02. Apply only after the owner's approval.
-- A legal referral can only be created in its starting state; it can no longer be inserted already returned or completed.
-- Rollback: ALTER POLICY legal_referrals_insert WITH CHECK without the status condition (reopens the finding; not recommended).

ALTER POLICY legal_referrals_insert ON public.application_legal_referrals
  WITH CHECK (
    referred_by = auth.uid()
    AND status = 'referred'
    AND returned_at IS NULL
    AND (public.is_super_admin(auth.uid())
         OR public.has_permission(auth.uid(), 'application_management', 'workflow_action')
         OR public.has_permission(auth.uid(), 'application_management', 'edit'))
  );
