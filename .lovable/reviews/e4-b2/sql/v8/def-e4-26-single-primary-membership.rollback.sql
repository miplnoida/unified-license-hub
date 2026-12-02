-- Rollback of DEF-E4-26 membership rule.
DROP TRIGGER IF EXISTS trg_single_primary_membership ON public.entity_user_memberships;
DROP FUNCTION IF EXISTS public.trg_single_primary_membership();
