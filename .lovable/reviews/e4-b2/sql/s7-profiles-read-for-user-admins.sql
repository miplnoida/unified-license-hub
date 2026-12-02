-- S7 - account administrators can see the accounts list (DEF-E4-03). NOT APPLIED.
CREATE POLICY "User administrators can read profiles" ON public.profiles
  FOR SELECT TO authenticated
  USING ((SELECT public.has_permission((SELECT auth.uid()), 'user_management', 'view')));
