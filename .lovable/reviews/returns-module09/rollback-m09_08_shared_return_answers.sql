DROP POLICY IF EXISTS "Return preparers save return answers" ON public.form_responses;
DROP POLICY IF EXISTS "Return preparers read return answers" ON public.form_responses;
DROP FUNCTION IF EXISTS public.returns_can_prepare_requirement(uuid);
