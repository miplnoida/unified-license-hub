-- Fix 8 correction: the actor-role reader answered false/false for officers whose read access comes from
-- an "all" scope. It reveals only the caller's own relation to the assessment, so no read test is needed.
CREATE OR REPLACE FUNCTION public.prudential_assessment_actor_role(_assessment_id uuid)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
  SELECT COALESCE((
    SELECT jsonb_build_object(
             'is_author', public.prudential_assessment_is_author(a.id, auth.uid()),
             'is_reviewer', a.reviewed_by IS NOT NULL AND a.reviewed_by = auth.uid())
      FROM public.prudential_assessments a
     WHERE a.id = _assessment_id AND auth.uid() IS NOT NULL),
    jsonb_build_object('is_author', false, 'is_reviewer', false));
$fn$;