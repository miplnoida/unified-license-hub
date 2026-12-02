-- S7 v3 - account administrators see only the accounts inside their management scope (DEF-E4-03). NOT APPLIED.
-- Needs S2 v3 (sec_user_regulators, sec_actor_covers_regulators, sec_actor_covers_entity).
-- Same strict scope policy as S2/S6/S13 (owner decision 2 Dec 2026):
--   institution account -> the actor must be assigned to EVERY regulator of that institution;
--   staff account       -> every regulator of the target must be inside the actor's active, in-date regulators;
--   an actor with no regulator, or a target with no resolvable regulator, is Super-Administrator-only.
-- Super Administrators already read all profiles through the existing rule; this adds no right for them.
-- Callable by signed-in users only for their own id, so it cannot be used to probe another administrator's scope.
CREATE OR REPLACE FUNCTION public.sec_can_view_user(_actor uuid, _target uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _actor IS NOT NULL AND _target IS NOT NULL AND _actor = auth.uid()
     AND public.has_permission(_actor, 'user_management', 'view')
     AND CASE WHEN (SELECT p.licensee_id FROM public.profiles p WHERE p.id = _target) IS NOT NULL
              THEN public.sec_actor_covers_entity(_actor, (SELECT p.licensee_id FROM public.profiles p WHERE p.id = _target))
              ELSE public.sec_actor_covers_regulators(_actor, public.sec_user_regulators(_target)) END;
$fn$;
REVOKE ALL ON FUNCTION public.sec_can_view_user(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sec_can_view_user(uuid, uuid) TO authenticated, service_role;

CREATE POLICY "User administrators can read profiles in scope" ON public.profiles
  FOR SELECT TO authenticated
  USING ((SELECT public.has_permission((SELECT auth.uid()), 'user_management', 'view'))
         AND public.sec_can_view_user((SELECT auth.uid()), id));
