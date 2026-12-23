-- Module 19 (DEF-E3-279): caller-level gate answered once per statement.
-- True whenever any existing permissive read rule on the four tables could be true for
-- some row, so adding it as a restrictive rule leaves every caller's visible rows unchanged.
CREATE OR REPLACE FUNCTION public.fp_caller_reads_any(_user uuid)
 RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  IF public.has_permission(_user, 'fit_and_proper', 'view')
     OR public.has_permission(_user, 'fit_and_proper', 'view_all_entities')
     OR public.has_permission(_user, 'fit_and_proper', 'edit')
     OR public.has_permission(_user, 'fit_and_proper', 'workflow_action') THEN
    RETURN true;
  END IF;
  IF EXISTS (SELECT 1 FROM public.fp_individuals fi WHERE fi.user_id = _user) THEN RETURN true; END IF;
  RETURN EXISTS (SELECT 1 FROM public.fp_assessments a WHERE a.submitted_by = _user OR a.created_by = _user);
END;
$function$;

REVOKE ALL ON FUNCTION public.fp_caller_reads_any(uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.fp_caller_reads_any(uuid) TO authenticated, service_role;

DROP POLICY IF EXISTS fp_caller_gate ON public.fp_individuals;
CREATE POLICY fp_caller_gate ON public.fp_individuals AS RESTRICTIVE FOR SELECT TO authenticated
  USING ((SELECT public.fp_caller_reads_any((SELECT auth.uid()))));
DROP POLICY IF EXISTS fp_caller_gate ON public.fp_assessments;
CREATE POLICY fp_caller_gate ON public.fp_assessments AS RESTRICTIVE FOR SELECT TO authenticated
  USING ((SELECT public.fp_caller_reads_any((SELECT auth.uid()))));
DROP POLICY IF EXISTS fp_caller_gate ON public.fp_findings;
CREATE POLICY fp_caller_gate ON public.fp_findings AS RESTRICTIVE FOR SELECT TO authenticated
  USING ((SELECT public.fp_caller_reads_any((SELECT auth.uid()))));
DROP POLICY IF EXISTS fp_caller_gate ON public.fp_conditions;
CREATE POLICY fp_caller_gate ON public.fp_conditions AS RESTRICTIVE FOR SELECT TO authenticated
  USING ((SELECT public.fp_caller_reads_any((SELECT auth.uid()))));