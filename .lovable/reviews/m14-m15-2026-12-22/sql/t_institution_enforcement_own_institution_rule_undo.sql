-- Undo: previous membership-only rule.
CREATE OR REPLACE FUNCTION public.enforcement_institution_is_member(_uid uuid, _entity_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT EXISTS (
    SELECT 1 FROM public.entity_user_memberships m
     WHERE m.user_id = _uid AND m.entity_id = _entity_id AND m.status = 'APPROVED'
       AND public.entity_membership_current(m.status, m.effective_from, m.effective_to));
$fn$;
