-- Undo for 0153.
DROP TRIGGER IF EXISTS trg_membership_revoked_end_access ON public.entity_user_memberships;
DROP FUNCTION IF EXISTS public.trg_membership_revoked_end_access();
DROP FUNCTION IF EXISTS public.entity_secondary_access_end_internal(uuid, uuid, uuid, text);
