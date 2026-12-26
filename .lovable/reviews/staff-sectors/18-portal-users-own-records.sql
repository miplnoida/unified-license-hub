-- Institution users and applicants held staff-type view rights ("licence view", "application view") that several
-- staff read rules accepted without asking whose record it was. They now reach only their own records.

CREATE FUNCTION public.portal_user_only(_user uuid) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT _user IS NOT NULL AND public.has_external_role(_user) AND NOT public.is_internal_staff(_user) AND NOT public.is_super_admin(_user) $f$;

CREATE FUNCTION public.license_scope_open(_user uuid,_kind text) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT public.institution_scope_open(_user,_kind) AND NOT public.portal_user_only(_user) $f$;

CREATE OR REPLACE FUNCTION public.license_scope_ids(_user uuid)
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 WITH regs AS (SELECT public.institution_staff_regulators(_user) r), mine AS (
   SELECT a.entity_id FROM public.entity_supervision_assignments a WHERE COALESCE(a.status,'active')='active' AND (a.effective_to IS NULL OR a.effective_to>now())
     AND _user IN (a.lead_supervisor_user_id,a.alternate_supervisor_user_id,a.supervisor_id))
   , own AS (SELECT public.external_user_entity_ids(_user) entity_id UNION SELECT m.entity_id FROM public.entity_user_memberships m WHERE m.user_id=_user AND public.entity_membership_current(m.status,m.effective_from,m.effective_to))
 SELECT COALESCE(array_agg(DISTINCT id),'{}'::uuid[]) FROM (
  SELECT l.id FROM public.licenses l LEFT JOIN public.applications ap ON ap.id=l.application_id LEFT JOIN public.sectors s ON s.id=l.sector_id, regs
   WHERE COALESCE(l.regulator_id,ap.regulator_id,CASE WHEN l.application_id IS NOT NULL THEN (public.application_responsibility_scope(l.application_id)).regulator_id END,s.regulator_id)=ANY(regs.r)
  UNION SELECT l.id FROM public.licenses l WHERE l.holder_id=_user
  UNION SELECT l.id FROM public.licenses l JOIN public.applications a ON a.id=l.application_id WHERE a.applicant_id=_user
  UNION SELECT public.ppoc_accessible_license_ids(_user)
  UNION SELECT x.id FROM own JOIN LATERAL (
     SELECT el.license_id id FROM public.entity_licenses el WHERE el.entity_id=own.entity_id UNION SELECT e.license_id FROM public.licensees e WHERE e.id=own.entity_id
     UNION SELECT l.id FROM public.licenses l JOIN public.applications a ON a.id=l.application_id WHERE a.entity_id=own.entity_id UNION SELECT l.id FROM public.licenses l WHERE l.holder_id=own.entity_id) x ON true
  UNION SELECT el.license_id FROM public.entity_licenses el WHERE el.entity_id IN (SELECT entity_id FROM mine)
  UNION SELECT e.license_id FROM public.licensees e WHERE e.id IN (SELECT entity_id FROM mine)
 ) z WHERE id IS NOT NULL $function$;
CREATE OR REPLACE FUNCTION public.license_case_in_scope(_user uuid, _license uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT _user IS NOT NULL AND _license IS NOT NULL AND (public.license_scope_open(_user,'case')
  OR public.license_regulator_of(_license)=ANY(public.institution_staff_regulators(_user))
  OR EXISTS(SELECT 1 FROM public.licenses l WHERE l.id=_license AND l.holder_id=_user)
  OR (public.has_external_role(_user) AND _license=ANY(public.license_scope_ids(_user)))
  OR EXISTS(SELECT 1 FROM public.entity_supervision_assignments a WHERE a.entity_id=public.entity_for_license(_license) AND COALESCE(a.status,'active')='active' AND (a.effective_to IS NULL OR a.effective_to>now())
     AND _user IN (a.lead_supervisor_user_id,a.alternate_supervisor_user_id,a.supervisor_id))) $function$;
CREATE OR REPLACE FUNCTION public.can_read_license(_user uuid, _license_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  h_id uuid;
  s_id uuid;
  app_id uuid;
  lic_entity uuid;
BEGIN
  IF _user IS NULL OR _license_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;

  SELECT holder_id, sector_id, application_id
    INTO h_id, s_id, app_id
  FROM public.licenses WHERE id = _license_id;

  -- Supervisory / internal scoped access (unchanged)
  IF public.has_scoped_permission(_user, 'license_management', 'view', h_id, s_id, NULL)
     AND (public.license_scope_open(_user,'record') OR public.license_case_in_scope(_user,_license_id)
          OR public.user_scope_for(_user,'license_management','view')->>'scope' IN ('institution','assigned')) THEN RETURN true; END IF;

  -- Holder side: the licence holder account itself
  IF h_id IS NOT NULL AND h_id = _user THEN RETURN true; END IF;

  -- Holder side: applicant on the originating application
  IF app_id IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.applications a
    WHERE a.id = app_id AND a.applicant_id = _user
  ) THEN RETURN true; END IF;

  -- Entity linked to this licence
  SELECT id INTO lic_entity FROM public.licensees WHERE id = public.entity_for_license(_license_id) LIMIT 1;

  IF lic_entity IS NOT NULL THEN
    IF public.can_read_licensee(_user, lic_entity) THEN RETURN true; END IF;
    IF EXISTS (
      SELECT 1 FROM public.entity_user_access ea
      WHERE (ea.user_id = _user
        AND ea.entity_id = lic_entity
        AND ea.is_active = true
        AND (ea.end_date IS NULL OR ea.end_date >= CURRENT_DATE)) AND public.entity_link_current(ea.is_active, ea.start_date, ea.end_date)
    ) THEN RETURN true; END IF;
  END IF;

  -- Legacy path: holder_id treated as a licensee id (older data)
  IF h_id IS NOT NULL AND public.can_read_licensee(_user, h_id) THEN RETURN true; END IF;

  RETURN false;
END;
$function$;
CREATE OR REPLACE FUNCTION public.license_read_all(_user uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  RETURN public.license_scope_open(_user,'record') AND public.has_permission(_user, 'license_management', 'view')
     AND public.user_scope_for(_user, 'license_management', 'view') ->> 'scope' = 'all';
END;
$function$;
CREATE OR REPLACE FUNCTION public.license_register_page(_search text DEFAULT NULL::text, _status text DEFAULT NULL::text, _sector_id uuid DEFAULT NULL::uuid, _sla_state text DEFAULT NULL::text, _page integer DEFAULT 0, _page_size integer DEFAULT 25, _sort_by text DEFAULT 'valid_until'::text, _sort_dir text DEFAULT 'asc'::text)
 RETURNS TABLE(license_id uuid, license_number text, entity_id uuid, entity_name text, license_type text, status text, issued_at timestamp with time zone, valid_from timestamp with time zone, valid_until timestamp with time zone, sla_state text, days_to_expiry numeric, open_conditions integer, overdue_conditions integer, open_matter_kind text, next_action text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_internal boolean; v_off int; v_open boolean; v_scope uuid[];
BEGIN
  v_internal := public.is_super_admin(auth.uid()) OR public.has_permission(auth.uid(),'license_management','view');
  v_open := public.license_scope_open(auth.uid(),'record');
  v_scope := CASE WHEN v_open THEN '{}'::uuid[] ELSE public.license_scope_ids(auth.uid()) END;
  _page_size := LEAST(GREATEST(COALESCE(_page_size,25),1),200);
  v_off := GREATEST(COALESCE(_page,0),0) * _page_size;

  RETURN QUERY
  WITH base AS (
    SELECT l.*, le.id AS ent_id, le.name AS ent_name,
      CASE WHEN l.valid_until IS NULL THEN NULL ELSE EXTRACT(EPOCH FROM (l.valid_until - now()))/86400 END AS d2e,
      COALESCE((public.license_lifecycle_policy(l.sector_id,l.sub_sector_id,l.category_id)->>'renewal_window_days')::int, 90) AS win
    FROM public.licenses l
    LEFT JOIN public.licensees le ON le.id = public.entity_for_license(l.id)
    WHERE ((v_internal AND (v_open OR l.id = ANY(v_scope))) OR l.holder_id = auth.uid())
      AND (_status IS NULL OR l.status = _status)
      AND (_sector_id IS NULL OR l.sector_id = _sector_id)
      AND (_search IS NULL OR _search = '' OR l.license_number ILIKE '%'||_search||'%' OR COALESCE(le.name,'') ILIKE '%'||_search||'%' OR COALESCE(l.license_type,'') ILIKE '%'||_search||'%')
  ), scored AS (
    SELECT b.*,
      CASE WHEN b.status IN ('revoked','surrendered') THEN 'closed'
           WHEN b.d2e IS NULL THEN 'on_track'
           WHEN b.d2e < 0 THEN 'breached'
           WHEN b.d2e <= b.win THEN 'due_soon'
           ELSE 'on_track' END AS sla,
      (SELECT count(*)::int FROM public.license_conditions c WHERE c.license_id = b.id AND c.status IN ('open','in_progress')) AS oc,
      (SELECT count(*)::int FROM public.license_conditions c WHERE c.license_id = b.id AND c.status IN ('open','in_progress') AND c.due_date < current_date) AS ovc,
      (SELECT m.matter_kind FROM public.license_lifecycle_matters m WHERE m.license_id = b.id AND m.status = 'open' ORDER BY m.opened_at LIMIT 1) AS mk
    FROM base b
  ), filtered AS (
    SELECT * FROM scored WHERE (_sla_state IS NULL OR sla = _sla_state)
  )
  SELECT f.id, f.license_number, f.ent_id, COALESCE(f.ent_name, f.license_type),
         f.license_type, f.status, f.issued_at, f.valid_from, f.valid_until,
         f.sla, f.d2e, f.oc, f.ovc, f.mk,
         CASE
           WHEN f.status IN ('revoked','surrendered') THEN NULL
           WHEN f.mk IS NOT NULL THEN 'Progress ' || replace(f.mk,'_',' ')
           WHEN f.sla = 'breached' THEN 'Complete expiry review'
           WHEN f.sla = 'due_soon' THEN 'Start renewal'
           WHEN f.ovc > 0 THEN 'Review overdue conditions'
           ELSE NULL END,
         count(*) OVER ()
  FROM filtered f
  ORDER BY
    CASE WHEN _sort_dir = 'desc' THEN NULL ELSE
      CASE _sort_by WHEN 'license_number' THEN f.license_number WHEN 'status' THEN f.status ELSE NULL END END ASC,
    CASE WHEN _sort_dir = 'desc' THEN
      CASE _sort_by WHEN 'license_number' THEN f.license_number WHEN 'status' THEN f.status ELSE NULL END END DESC,
    CASE WHEN _sort_by = 'valid_until' AND _sort_dir <> 'desc' THEN f.valid_until END ASC NULLS LAST,
    CASE WHEN _sort_by = 'valid_until' AND _sort_dir = 'desc' THEN f.valid_until END DESC NULLS LAST,
    f.issued_at DESC
  LIMIT _page_size OFFSET v_off;
END $function$;
ALTER POLICY staff_regulator_scope ON public.license_actions USING (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
ALTER POLICY staff_regulator_scope ON public.license_conditions USING (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
ALTER POLICY staff_regulator_scope ON public.license_condition_evidence USING (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
ALTER POLICY staff_regulator_scope ON public.license_renewals USING (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
ALTER POLICY staff_regulator_scope ON public.license_decisions USING (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
ALTER POLICY staff_regulator_scope ON public.license_lifecycle_matters USING (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
ALTER POLICY staff_regulator_scope ON public.license_matter_notices USING (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
ALTER POLICY staff_regulator_scope ON public.license_matter_representations USING (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
ALTER POLICY staff_regulator_scope ON public.license_variations USING (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
ALTER POLICY staff_regulator_scope ON public.license_decision_appeals USING (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
ALTER POLICY staff_regulator_scope ON public.license_fee_assessments USING (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
ALTER POLICY staff_regulator_scope ON public.license_verification_cases USING (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.license_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
ALTER POLICY staff_regulator_scope ON public.license_terms USING ((SELECT public.license_scope_open((SELECT auth.uid()),'record')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]));
ALTER POLICY staff_regulator_scope_certificates ON storage.objects USING (bucket_id<>'license-certificates' OR public.license_scope_open((SELECT auth.uid()),'record') OR public.license_case_in_scope((SELECT auth.uid()),public.safe_uuid(split_part(name,'/',1))));

-- Records that also belong to one applicant or institution
CREATE POLICY portal_users_own_records ON public.application_ai_assessments AS RESTRICTIVE FOR ALL TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid())))) WITH CHECK (NOT (SELECT public.portal_user_only((SELECT auth.uid()))));
CREATE POLICY portal_users_own_records ON public.application_form_requirements AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR public.can_read_application((SELECT auth.uid()),application_id));
CREATE POLICY portal_users_own_records ON public.application_fp_links AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR public.can_read_application((SELECT auth.uid()),application_id));
CREATE POLICY portal_users_own_records ON public.post_license_acknowledgements AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR public.can_read_application((SELECT auth.uid()),application_id));
CREATE POLICY portal_users_own_records ON public.post_license_effects AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR public.can_read_application((SELECT auth.uid()),application_id));
CREATE POLICY portal_users_own_records ON public.licensing_provisioning_outbox AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))));
CREATE POLICY portal_users_own_records ON public.post_license_fp_subject_links AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))));
CREATE POLICY portal_users_own_records ON public.sufficiency_determinations AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))));
CREATE POLICY portal_users_own_records ON public.license_expiry_sweep_runs AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))));
CREATE POLICY portal_users_no_insert ON public.application_rfis AS RESTRICTIVE FOR INSERT TO authenticated WITH CHECK (NOT (SELECT public.portal_user_only((SELECT auth.uid()))));
CREATE POLICY portal_users_no_update ON public.application_rfis AS RESTRICTIVE FOR UPDATE TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))));
CREATE POLICY portal_users_no_delete ON public.application_rfis AS RESTRICTIVE FOR DELETE TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))));
CREATE POLICY portal_users_no_insert ON public.application_rfi_items AS RESTRICTIVE FOR INSERT TO authenticated WITH CHECK (NOT (SELECT public.portal_user_only((SELECT auth.uid()))));
CREATE POLICY portal_users_no_update ON public.application_rfi_items AS RESTRICTIVE FOR UPDATE TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))));
CREATE POLICY portal_users_no_delete ON public.application_rfi_items AS RESTRICTIVE FOR DELETE TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))));
CREATE POLICY portal_users_no_insert ON public.application_rfi_responses AS RESTRICTIVE FOR INSERT TO authenticated WITH CHECK (NOT (SELECT public.portal_user_only((SELECT auth.uid()))));
CREATE POLICY portal_users_no_update ON public.application_rfi_responses AS RESTRICTIVE FOR UPDATE TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))));
CREATE POLICY portal_users_no_delete ON public.application_rfi_responses AS RESTRICTIVE FOR DELETE TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))));
CREATE POLICY portal_users_own_records ON public.form_submission_values AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR EXISTS(SELECT 1 FROM public.form_responses r WHERE r.id=response_id));
CREATE POLICY portal_users_own_records ON public.license_appeals AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR filed_by=(SELECT auth.uid()) OR EXISTS(SELECT 1 FROM public.applications a WHERE a.id=application_id AND a.applicant_id=(SELECT auth.uid())) OR public.is_appeal_panel_member((SELECT auth.uid()),id));
CREATE POLICY portal_users_own_records ON public.license_appeal_participation AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR user_id=(SELECT auth.uid()));
CREATE POLICY portal_users_own_records ON public.regulated_establishments AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR entity_id=ANY((SELECT public.institution_scope_ids((SELECT auth.uid())))::uuid[]));
CREATE POLICY portal_users_own_records ON public.entity_currency_profiles AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR entity_id=ANY((SELECT public.institution_scope_ids((SELECT auth.uid())))::uuid[]));
CREATE POLICY portal_users_own_records ON public.regulated_establishment_events AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR EXISTS(SELECT 1 FROM public.regulated_establishments e WHERE e.id=establishment_id));
CREATE POLICY portal_users_own_records ON public.regulatory_request_form_requirements AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR EXISTS(SELECT 1 FROM public.regulatory_requests r WHERE r.id=request_id));
CREATE POLICY portal_users_own_records ON public.return_upload_imports AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR EXISTS(SELECT 1 FROM public.return_upload_attempts a WHERE a.id=upload_id AND (a.uploaded_by=(SELECT auth.uid()) OR (a.return_id IS NOT NULL AND public.can_read_return_filed((SELECT auth.uid()),a.return_id)))));
CREATE POLICY portal_users_own_records ON public.staff_portfolios AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR user_id=(SELECT auth.uid()));
CREATE POLICY portal_users_own_records ON public.regulatory_team_members AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR user_id=(SELECT auth.uid()));
CREATE POLICY portal_users_own_records ON public.staff_portfolio_scopes AS RESTRICTIVE FOR SELECT TO authenticated USING (NOT (SELECT public.portal_user_only((SELECT auth.uid()))) OR EXISTS(SELECT 1 FROM public.staff_portfolios s WHERE s.id=portfolio_id));
CREATE OR REPLACE FUNCTION public.can_read_license_appeal(_user_id uuid, _appeal_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.license_appeals la
    JOIN public.applications a ON a.id = la.application_id
    WHERE la.id = _appeal_id
      AND (
        la.filed_by = _user_id
        OR a.applicant_id = _user_id
        OR (public.has_permission(_user_id, 'license_appeals', 'view') AND NOT public.portal_user_only(_user_id))
        OR public.is_appeal_panel_member(_user_id, la.id)
      )
  );
$function$;
REVOKE EXECUTE ON FUNCTION public.portal_user_only(uuid), public.license_scope_open(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.portal_user_only(uuid), public.license_scope_open(uuid,text) TO authenticated, service_role;
