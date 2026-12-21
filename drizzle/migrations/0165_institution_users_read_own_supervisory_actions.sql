-- DEF-E3-127 (owner approved 2026-12-21): the institution page for supervisory actions was
-- always empty because the read rule accepted staff only.
CREATE OR REPLACE FUNCTION public.prudential_action_issued_to_caller(_entity_id uuid, _entity_owner_user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT auth.uid() IS NOT NULL AND (
    _entity_owner_user_id = auth.uid()
    OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                WHERE eua.entity_id = _entity_id AND eua.user_id = auth.uid()
                  AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))
    OR EXISTS (SELECT 1 FROM public.entity_user_memberships m
                WHERE m.entity_id = _entity_id AND m.user_id = auth.uid()
                  AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))
  );
$function$;
REVOKE ALL ON FUNCTION public.prudential_action_issued_to_caller(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_action_issued_to_caller(uuid, uuid) TO authenticated, service_role;

DROP POLICY prudential_actions_read ON public.prudential_actions;
CREATE POLICY prudential_actions_read ON public.prudential_actions
  FOR SELECT TO authenticated
  USING (
    public.can_read_prudential_entity(auth.uid(), entity_id)
    OR public.can_read_examination_linked_action(auth.uid(), source_type, source_id)
    OR public.prudential_action_issued_to_caller(entity_id, entity_owner_user_id)
  );

-- The same people may answer: a current approved membership counts, as a current link already did.
CREATE OR REPLACE FUNCTION public.is_prudential_action_entity_user(_user uuid, _action_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.prudential_actions a
     WHERE a.id = _action_id
       AND (
         a.entity_owner_user_id = _user
         OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                     WHERE (eua.entity_id = a.entity_id AND eua.user_id = _user) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))
         OR EXISTS (SELECT 1 FROM public.entity_user_memberships m
                     WHERE m.entity_id = a.entity_id AND m.user_id = _user
                       AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))
         OR EXISTS (SELECT 1 FROM public.profiles p
                     WHERE p.id = _user AND p.licensee_id = a.entity_id)
       )
  );
$function$;