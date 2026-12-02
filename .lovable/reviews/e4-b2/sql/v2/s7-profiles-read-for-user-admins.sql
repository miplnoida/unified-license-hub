-- S7 v2 - account administrators see only the accounts inside their management scope (DEF-E4-03). NOT APPLIED.
-- Needs S2 v2 (sec_user_regulators, sec_actor_covers_regulators). Super Administrators already read all profiles.
-- Callable by signed-in users only for their own id, so it cannot be used to probe other administrators' scope.
CREATE OR REPLACE FUNCTION public.sec_can_view_user(_actor uuid, _target uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT _actor IS NOT NULL AND _actor = auth.uid()
     AND public.has_permission(_actor, 'user_management', 'view')
     AND public.sec_actor_covers_regulators(_actor, public.sec_user_regulators(_target));
$fn$;
REVOKE ALL ON FUNCTION public.sec_can_view_user(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sec_can_view_user(uuid, uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.sec_user_regulators(uuid) TO service_role;

CREATE POLICY "User administrators can read profiles in scope" ON public.profiles
  FOR SELECT TO authenticated
  USING ((SELECT public.has_permission((SELECT auth.uid()), 'user_management', 'view'))
         AND public.sec_can_view_user((SELECT auth.uid()), id));
