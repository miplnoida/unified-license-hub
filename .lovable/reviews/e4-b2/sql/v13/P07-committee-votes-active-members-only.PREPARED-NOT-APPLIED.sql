-- PREPARED, NOT APPLIED. Package v13, item P07. Apply only after the owner's approval.
-- A deactivated committee member can no longer read or change committee votes (creating a vote already required an active member).
-- Rollback: ALTER POLICY back without m.is_active (reopens the finding).

ALTER POLICY fp_committee_votes_read ON public.fp_committee_votes
  USING (
    public.is_super_admin(auth.uid())
    OR public.has_permission(auth.uid(), 'fit_and_proper', 'view_all_entities')
    OR EXISTS (SELECT 1 FROM public.fp_committee_members m
                WHERE m.committee_id = fp_committee_votes.committee_id
                  AND m.user_id = auth.uid() AND m.is_active)
  );

ALTER POLICY fp_committee_votes_update ON public.fp_committee_votes
  USING (EXISTS (SELECT 1 FROM public.fp_committee_members m
                  WHERE m.id = fp_committee_votes.member_id AND m.user_id = auth.uid() AND m.is_active))
  WITH CHECK (EXISTS (SELECT 1 FROM public.fp_committee_members m
                  WHERE m.id = fp_committee_votes.member_id AND m.user_id = auth.uid() AND m.is_active));
