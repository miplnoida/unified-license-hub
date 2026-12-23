-- Module 19 (DEF-E3-267): Fit & Proper records are closed to every signed-in user while the module is switched off.
-- Evaluated once per statement; has no effect while the module is on.
DROP POLICY IF EXISTS package_module_on ON public.fp_appeals;
CREATE POLICY package_module_on ON public.fp_appeals AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_assessments;
CREATE POLICY package_module_on ON public.fp_assessments AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_committee_decision_snapshots;
CREATE POLICY package_module_on ON public.fp_committee_decision_snapshots AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_committee_members;
CREATE POLICY package_module_on ON public.fp_committee_members AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_committee_recusals;
CREATE POLICY package_module_on ON public.fp_committee_recusals AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_committee_votes;
CREATE POLICY package_module_on ON public.fp_committee_votes AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_committees;
CREATE POLICY package_module_on ON public.fp_committees AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_condition_events;
CREATE POLICY package_module_on ON public.fp_condition_events AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_condition_evidence;
CREATE POLICY package_module_on ON public.fp_condition_evidence AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_conditions;
CREATE POLICY package_module_on ON public.fp_conditions AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_determinations;
CREATE POLICY package_module_on ON public.fp_determinations AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_findings;
CREATE POLICY package_module_on ON public.fp_findings AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_individual_party_links;
CREATE POLICY package_module_on ON public.fp_individual_party_links AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_individual_roles;
CREATE POLICY package_module_on ON public.fp_individual_roles AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_individuals;
CREATE POLICY package_module_on ON public.fp_individuals AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_manual_screening_tasks;
CREATE POLICY package_module_on ON public.fp_manual_screening_tasks AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_monitoring_events;
CREATE POLICY package_module_on ON public.fp_monitoring_events AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_screening_configs;
CREATE POLICY package_module_on ON public.fp_screening_configs AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_screening_execution_rules;
CREATE POLICY package_module_on ON public.fp_screening_execution_rules AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_screening_runs;
CREATE POLICY package_module_on ON public.fp_screening_runs AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_sector_decision_rules;
CREATE POLICY package_module_on ON public.fp_sector_decision_rules AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_task_evidence;
CREATE POLICY package_module_on ON public.fp_task_evidence AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
DROP POLICY IF EXISTS package_module_on ON public.fp_training_attestations;
CREATE POLICY package_module_on ON public.fp_training_attestations AS RESTRICTIVE FOR ALL TO authenticated
  USING ((SELECT public.package_module_enabled('fit_and_proper'))) WITH CHECK ((SELECT public.package_module_enabled('fit_and_proper')));
