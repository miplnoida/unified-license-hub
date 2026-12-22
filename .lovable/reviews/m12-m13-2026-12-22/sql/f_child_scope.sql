CREATE OR REPLACE FUNCTION public.examination_child_read_allowed(_uid uuid, _examination_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT NOT public.examination_is_prudential(_examination_id)
      OR NOT public.is_internal_staff(_uid)
      OR public.is_super_admin(_uid)
      OR EXISTS (SELECT 1 FROM public.examinations e
                  WHERE e.id = _examination_id
                    AND public.can_read_examination_in_domain(_uid, e.entity_id, e.domain_code));
$$;
REVOKE ALL ON FUNCTION public.examination_child_read_allowed(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.examination_child_read_allowed(uuid, uuid) TO authenticated, service_role;
DROP POLICY IF EXISTS examination_team_members_scope_read ON public.examination_team_members;
CREATE POLICY examination_team_members_scope_read ON public.examination_team_members AS RESTRICTIVE FOR SELECT TO authenticated USING (public.examination_child_read_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_scoping_scope_read ON public.examination_scoping;
CREATE POLICY examination_scoping_scope_read ON public.examination_scoping AS RESTRICTIVE FOR SELECT TO authenticated USING (public.examination_child_read_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_data_requests_scope_read ON public.examination_data_requests;
CREATE POLICY examination_data_requests_scope_read ON public.examination_data_requests AS RESTRICTIVE FOR SELECT TO authenticated USING (public.examination_child_read_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_workpapers_scope_read ON public.examination_workpapers;
CREATE POLICY examination_workpapers_scope_read ON public.examination_workpapers AS RESTRICTIVE FOR SELECT TO authenticated USING (public.examination_child_read_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_findings_scope_read ON public.examination_findings;
CREATE POLICY examination_findings_scope_read ON public.examination_findings AS RESTRICTIVE FOR SELECT TO authenticated USING (public.examination_child_read_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_exit_meetings_scope_read ON public.examination_exit_meetings;
CREATE POLICY examination_exit_meetings_scope_read ON public.examination_exit_meetings AS RESTRICTIVE FOR SELECT TO authenticated USING (public.examination_child_read_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_reports_scope_read ON public.examination_reports;
CREATE POLICY examination_reports_scope_read ON public.examination_reports AS RESTRICTIVE FOR SELECT TO authenticated USING (public.examination_child_read_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_team_members_scope_insert ON public.examination_team_members;
CREATE POLICY examination_team_members_scope_insert ON public.examination_team_members AS RESTRICTIVE FOR INSERT TO authenticated WITH CHECK (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_team_members_scope_update ON public.examination_team_members;
CREATE POLICY examination_team_members_scope_update ON public.examination_team_members AS RESTRICTIVE FOR UPDATE TO authenticated USING (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_team_members_scope_delete ON public.examination_team_members;
CREATE POLICY examination_team_members_scope_delete ON public.examination_team_members AS RESTRICTIVE FOR DELETE TO authenticated USING (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_workpapers_scope_insert ON public.examination_workpapers;
CREATE POLICY examination_workpapers_scope_insert ON public.examination_workpapers AS RESTRICTIVE FOR INSERT TO authenticated WITH CHECK (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_workpapers_scope_update ON public.examination_workpapers;
CREATE POLICY examination_workpapers_scope_update ON public.examination_workpapers AS RESTRICTIVE FOR UPDATE TO authenticated USING (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_workpapers_scope_delete ON public.examination_workpapers;
CREATE POLICY examination_workpapers_scope_delete ON public.examination_workpapers AS RESTRICTIVE FOR DELETE TO authenticated USING (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_findings_scope_insert ON public.examination_findings;
CREATE POLICY examination_findings_scope_insert ON public.examination_findings AS RESTRICTIVE FOR INSERT TO authenticated WITH CHECK (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_findings_scope_update ON public.examination_findings;
CREATE POLICY examination_findings_scope_update ON public.examination_findings AS RESTRICTIVE FOR UPDATE TO authenticated USING (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_findings_scope_delete ON public.examination_findings;
CREATE POLICY examination_findings_scope_delete ON public.examination_findings AS RESTRICTIVE FOR DELETE TO authenticated USING (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_reports_scope_insert ON public.examination_reports;
CREATE POLICY examination_reports_scope_insert ON public.examination_reports AS RESTRICTIVE FOR INSERT TO authenticated WITH CHECK (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_reports_scope_update ON public.examination_reports;
CREATE POLICY examination_reports_scope_update ON public.examination_reports AS RESTRICTIVE FOR UPDATE TO authenticated USING (public.examination_child_write_allowed(auth.uid(), examination_id));
DROP POLICY IF EXISTS examination_reports_scope_delete ON public.examination_reports;
CREATE POLICY examination_reports_scope_delete ON public.examination_reports AS RESTRICTIVE FOR DELETE TO authenticated USING (public.examination_child_write_allowed(auth.uid(), examination_id));
