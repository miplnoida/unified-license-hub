CREATE OR REPLACE FUNCTION public.prudential_action_visible_to_institution_user(_user uuid, _action_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
  SELECT _user IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.prudential_actions a
     WHERE a.id = _action_id
       AND a.action_type NOT IN ('enforcement_referral', 'monitoring')
       AND a.status <> 'cancelled'
       AND public.is_prudential_action_entity_user(_user, a.id)
  );
$fn$;

COMMENT ON FUNCTION public.prudential_action_visible_to_institution_user(uuid, uuid) IS
  'Same visibility test as my_supervisory_actions: own institution, not cancelled, not an internal monitoring or enforcement-referral action.';

REVOKE ALL ON FUNCTION public.prudential_action_visible_to_institution_user(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_action_visible_to_institution_user(uuid, uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.prudential_action_staff_can_read(_user uuid, _action_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
  SELECT _user IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.prudential_actions a
     WHERE a.id = _action_id
       AND (public.can_read_prudential_entity(_user, a.entity_id)
            OR public.can_read_examination_linked_action(_user, a.source_type, a.source_id))
  );
$fn$;

REVOKE ALL ON FUNCTION public.prudential_action_staff_can_read(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_action_staff_can_read(uuid, uuid) TO authenticated, service_role;

DROP POLICY IF EXISTS prudential_actions_read ON public.prudential_actions;
CREATE POLICY prudential_actions_read ON public.prudential_actions
  FOR SELECT TO authenticated
  USING (
    public.can_read_prudential_entity(auth.uid(), entity_id)
    OR public.can_read_examination_linked_action(auth.uid(), source_type, source_id)
  );

DROP POLICY IF EXISTS par_read ON public.prudential_action_responses;
CREATE POLICY par_read ON public.prudential_action_responses
  FOR SELECT TO authenticated
  USING (
    public.prudential_action_staff_can_read(auth.uid(), action_id)
    OR public.prudential_action_visible_to_institution_user(auth.uid(), action_id)
  );

DROP POLICY IF EXISTS pae_read ON public.prudential_action_events;
CREATE POLICY pae_read ON public.prudential_action_events
  FOR SELECT TO authenticated
  USING (
    public.prudential_action_staff_can_read(auth.uid(), action_id)
    OR (actor_id = auth.uid()
        AND public.prudential_action_visible_to_institution_user(auth.uid(), action_id))
  );