-- Module 09: the answers of a return part could only be opened and saved by the
-- user who first saved them. A colleague at the same institution saw a blank form
-- and their save changed nothing, without any message. Anyone who may prepare the
-- return for that institution can now open and save its answers. Submitted,
-- accepted and superseded versions stay locked by tg_form_responses_return_lock.
CREATE OR REPLACE FUNCTION public.returns_can_prepare_requirement(_requirement_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE((
    SELECT public.returns_can_prepare_obligation(f.entity_reporting_obligation_id)
      FROM public.return_filing_form_requirements r
      JOIN public.return_filing_versions v ON v.id = r.return_filing_version_id
      JOIN public.return_filings f ON f.id = v.return_filing_id
     WHERE r.id = _requirement_id), false);
$function$;
REVOKE ALL ON FUNCTION public.returns_can_prepare_requirement(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_can_prepare_requirement(uuid) TO authenticated, service_role;

CREATE POLICY "Return preparers read return answers" ON public.form_responses
  FOR SELECT TO authenticated
  USING (entity_type = 'return_filing_requirement' AND public.returns_can_prepare_requirement(entity_id));

CREATE POLICY "Return preparers save return answers" ON public.form_responses
  FOR UPDATE TO authenticated
  USING (entity_type = 'return_filing_requirement' AND public.returns_can_prepare_requirement(entity_id))
  WITH CHECK (entity_type = 'return_filing_requirement' AND public.returns_can_prepare_requirement(entity_id));
