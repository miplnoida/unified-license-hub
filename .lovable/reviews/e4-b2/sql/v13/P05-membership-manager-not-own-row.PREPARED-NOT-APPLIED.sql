-- PREPARED, NOT APPLIED. Package v13, item P05. Apply only after the owner's approval.
-- A person with the membership-management permission cannot create or change their own institution membership (Super Administrator excepted). Reading own rows is unchanged (separate read rule).
-- Rollback: ALTER POLICY eum_manage back to the permission-only condition (reopens the finding).

ALTER POLICY eum_manage ON public.entity_user_memberships
  USING (
    public.sec_has_permission(auth.uid(), 'entity_membership', 'manage')
    AND (user_id <> auth.uid() OR public.is_super_admin(auth.uid()))
  )
  WITH CHECK (
    public.sec_has_permission(auth.uid(), 'entity_membership', 'manage')
    AND (user_id <> auth.uid() OR public.is_super_admin(auth.uid()))
  );
