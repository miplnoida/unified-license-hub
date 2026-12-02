DROP POLICY IF EXISTS "User administrators can read profiles in scope" ON public.profiles;
DROP FUNCTION IF EXISTS public.sec_can_view_user(uuid, uuid);
