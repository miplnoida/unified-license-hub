-- "ALL" write rules also grant reading, so add one restrictive read boundary per table:
-- staff never read a Fit & Proper row outside their authorised regulators.
CREATE OR REPLACE FUNCTION public.fp_row_in_scope(_assessment_id uuid, _individual_id uuid, _determination_id uuid DEFAULT NULL)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT NOT public.fp_is_staff(auth.uid())
      OR public.is_super_admin(auth.uid())
      OR CASE
           WHEN COALESCE(_assessment_id, (SELECT d.assessment_id FROM public.fp_determinations d WHERE d.id = _determination_id)) IS NOT NULL
             THEN public.fp_staff_covers_assessment(auth.uid(),
                    COALESCE(_assessment_id, (SELECT d.assessment_id FROM public.fp_determinations d WHERE d.id = _determination_id)))
           WHEN _individual_id IS NOT NULL THEN public.fp_staff_covers_individual(auth.uid(), _individual_id)
           ELSE false END;
$f$;
REVOKE ALL ON FUNCTION public.fp_row_in_scope(uuid, uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_row_in_scope(uuid, uuid, uuid) TO authenticated, service_role;

DROP POLICY IF EXISTS fp_regulator_scope_read ON public.fp_findings;
CREATE POLICY fp_regulator_scope_read ON public.fp_findings AS RESTRICTIVE FOR SELECT TO authenticated
  USING (public.fp_row_in_scope(assessment_id, individual_id));
DROP POLICY IF EXISTS fp_regulator_scope_read ON public.fp_screening_runs;
CREATE POLICY fp_regulator_scope_read ON public.fp_screening_runs AS RESTRICTIVE FOR SELECT TO authenticated
  USING (public.fp_row_in_scope(assessment_id, individual_id));
DROP POLICY IF EXISTS fp_regulator_scope_read ON public.fp_manual_screening_tasks;
CREATE POLICY fp_regulator_scope_read ON public.fp_manual_screening_tasks AS RESTRICTIVE FOR SELECT TO authenticated
  USING (public.fp_row_in_scope(assessment_id, individual_id));
DROP POLICY IF EXISTS fp_regulator_scope_read ON public.fp_determinations;
CREATE POLICY fp_regulator_scope_read ON public.fp_determinations AS RESTRICTIVE FOR SELECT TO authenticated
  USING (public.fp_row_in_scope(assessment_id, individual_id));
DROP POLICY IF EXISTS fp_regulator_scope_read ON public.fp_conditions;
CREATE POLICY fp_regulator_scope_read ON public.fp_conditions AS RESTRICTIVE FOR SELECT TO authenticated
  USING (public.fp_row_in_scope(NULL, individual_id, determination_id));
DROP POLICY IF EXISTS fp_regulator_scope_read ON public.fp_appeals;
CREATE POLICY fp_regulator_scope_read ON public.fp_appeals AS RESTRICTIVE FOR SELECT TO authenticated
  USING (public.fp_row_in_scope(NULL, individual_id, determination_id));
DROP POLICY IF EXISTS fp_regulator_scope_read ON public.fp_monitoring_events;
CREATE POLICY fp_regulator_scope_read ON public.fp_monitoring_events AS RESTRICTIVE FOR SELECT TO authenticated
  USING (public.fp_row_in_scope(NULL, individual_id, determination_id));
DROP POLICY IF EXISTS fp_regulator_scope_read ON public.fp_task_evidence;
CREATE POLICY fp_regulator_scope_read ON public.fp_task_evidence AS RESTRICTIVE FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.fp_manual_screening_tasks t
                  WHERE t.id = fp_task_evidence.task_id AND public.fp_row_in_scope(t.assessment_id, t.individual_id)));
DROP POLICY IF EXISTS fp_regulator_scope_read ON public.fp_assessments;
CREATE POLICY fp_regulator_scope_read ON public.fp_assessments AS RESTRICTIVE FOR SELECT TO authenticated
  USING (public.fp_row_in_scope(id, individual_id));
DROP POLICY IF EXISTS fp_regulator_scope_read ON public.fp_individuals;
CREATE POLICY fp_regulator_scope_read ON public.fp_individuals AS RESTRICTIVE FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.fp_row_in_scope(NULL, id));

-- Committees that were set up before regulators were recorded stay readable by internal staff;
-- they can be changed only by a Super Administrator.
DROP POLICY IF EXISTS fp_committees_scoped_read ON public.fp_committees;
CREATE POLICY fp_committees_scoped_read ON public.fp_committees FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid())
         OR (public.is_internal_staff(auth.uid()) AND (regulator_id IS NULL OR public.fp_regulator_visible(regulator_id))));
DROP POLICY IF EXISTS fp_committee_members_scoped_read ON public.fp_committee_members;
CREATE POLICY fp_committee_members_scoped_read ON public.fp_committee_members FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid())
         OR (public.is_internal_staff(auth.uid())
             AND EXISTS (SELECT 1 FROM public.fp_committees c
                          WHERE c.id = fp_committee_members.committee_id
                            AND (c.regulator_id IS NULL OR public.fp_regulator_visible(c.regulator_id)))));
