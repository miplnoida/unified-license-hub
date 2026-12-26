-- Lists at production size. Measured on a private copy with 1,000 made-up institutions, 4,000
-- applications and 2,000 complaints: a company's own application list took 9 to 20 seconds and a
-- staff workflow list 10 seconds, because the same questions were asked again for every record.
-- Each rule below gives the same answer as before (compared for every account, see README); the
-- answers are now worked out once per request.
-- (1) Applications outside a person's licensing or finance responsibility. Empty for people who are
--     not staff and for super administrators: application_within_responsibility_for is always true for them.
CREATE OR REPLACE FUNCTION public.application_outside_ids(_user uuid, _area text DEFAULT 'licensing') RETURNS uuid[]
    LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE regs uuid[]; fn uuid; ext boolean; has_portfolio boolean; by_entity boolean; by_sub boolean; all_regs uuid[]; ids uuid[];
BEGIN
  IF auth.uid() IS NOT NULL AND auth.uid() <> _user AND NOT public.is_internal_staff_user(auth.uid()) THEN RETURN '{}'; END IF;
  IF _user IS NULL THEN RETURN COALESCE((SELECT array_agg(id) FROM public.applications), '{}'); END IF;
  IF public.is_super_admin(_user) OR NOT public.is_internal_staff(_user) THEN RETURN '{}'; END IF;
  ext := public.has_external_role(_user);
  regs := public.staff_application_regulators(_user, _area);
  fn := (SELECT id FROM public.regulatory_functions WHERE module_key = 'license_management' AND status = 'active');
  has_portfolio := EXISTS (SELECT 1 FROM public.staff_portfolios p WHERE p.user_id = _user
    AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id = fn) AND public.staff_portfolio_started(p));
  by_entity := has_portfolio AND EXISTS (SELECT 1 FROM public.staff_portfolios p JOIN public.staff_portfolio_scopes s ON s.portfolio_id = p.id
    WHERE p.user_id = _user AND s.scope_kind = 'entity');
  by_sub := has_portfolio AND EXISTS (SELECT 1 FROM public.staff_portfolios p JOIN public.staff_portfolio_scopes s ON s.portfolio_id = p.id
    WHERE p.user_id = _user AND s.scope_kind = 'sub_sector');
  all_regs := ARRAY(SELECT p.regulator_id FROM public.staff_portfolios p WHERE p.user_id = _user AND p.status = 'active' AND p.coverage_mode = 'all'
    AND p.effective_from <= now() AND (p.effective_to IS NULL OR p.effective_to > now()) AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id = fn));
  WITH a AS MATERIALIZED (
    SELECT a.id, a.regulator_id AS reg, public.safe_uuid(a.data ->> 'sector_id') AS sec, public.safe_uuid(a.data ->> 'sub_sector_id') AS sub
      FROM public.applications a WHERE a.applicant_id IS DISTINCT FROM _user
  ), full_scope AS MATERIALIZED (
    -- what the application itself does not say is read from its licence, form and workflow
    SELECT a.id, s.regulator_id AS reg, s.sector_id AS sec, s.sub_sector_id AS sub, s.entity_id AS ent
      FROM a, LATERAL public.application_responsibility_scope(a.id) s
     WHERE a.reg IS NULL OR ((has_portfolio AND (a.sec IS NULL OR (by_sub AND a.sub IS NULL) OR by_entity)) AND a.reg = ANY (regs))
  ), scope AS (
    SELECT a.id, CASE WHEN f.id IS NULL THEN a.reg ELSE f.reg END AS reg, CASE WHEN f.id IS NULL THEN a.sec ELSE f.sec END AS sec,
           CASE WHEN by_sub THEN CASE WHEN f.id IS NULL THEN a.sub ELSE f.sub END END AS sub, CASE WHEN by_entity THEN f.ent END AS ent
      FROM a LEFT JOIN full_scope f ON f.id = a.id
  ), kinds AS MATERIALIZED (
    SELECT k.reg, k.sec, k.sub, k.ent,
           CASE WHEN k.reg IS NULL OR NOT (k.reg = ANY (regs)) OR fn IS NULL THEN false
                WHEN NOT has_portfolio THEN true
                WHEN k.sec IS NULL AND NOT (k.reg = ANY (all_regs)) THEN false
                ELSE COALESCE(public.staff_portfolio_allows(_user, k.reg, fn, k.sec, k.sub, k.ent), false) END AS ok
      FROM (SELECT DISTINCT reg, sec, sub, ent FROM scope) k
  )
  SELECT COALESCE(array_agg(s.id), '{}') INTO ids
    FROM scope s JOIN kinds k ON k.reg IS NOT DISTINCT FROM s.reg AND k.sec IS NOT DISTINCT FROM s.sec AND k.sub IS NOT DISTINCT FROM s.sub AND k.ent IS NOT DISTINCT FROM s.ent
   WHERE NOT k.ok AND NOT (ext AND public.external_can_access_application(_user, s.id, 'can_view'));
  RETURN ids;
END $$;

-- (2) Every application a person may read: the same answer as can_read_application, for the whole list.
CREATE OR REPLACE FUNCTION public.application_readable_ids(_user uuid) RETURNS uuid[]
    LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE ext boolean; own_entity uuid; ents uuid[]; outside uuid[];
BEGIN
  IF auth.uid() IS NOT NULL AND auth.uid() <> _user AND NOT public.is_internal_staff_user(auth.uid()) THEN RETURN '{}'; END IF;
  IF _user IS NULL THEN RETURN '{}'; END IF;
  IF public.is_super_admin(_user) THEN RETURN COALESCE((SELECT array_agg(id) FROM public.applications), '{}'); END IF;
  ext := public.has_external_role(_user);
  IF public.has_permission(_user, 'application_management', 'view_all_entities') OR (NOT ext AND public.has_permission(_user, 'application_management', 'view')) THEN
    outside := public.application_outside_ids(_user, 'licensing');
    RETURN COALESCE((SELECT array_agg(id) FROM public.applications WHERE NOT (id IN (SELECT unnest(outside)))), '{}');
  END IF;
  IF ext AND public.is_internal_staff_user(_user) THEN
    RETURN COALESCE((SELECT array_agg(id) FROM public.applications a WHERE public.can_read_application(_user, a.id)), '{}');
  END IF;
  own_entity := public.user_licensee_id(_user);
  -- every institution external_user_belongs_to_entity could accept, before that rule itself is applied
  ents := ARRAY(SELECT e FROM (
      SELECT public.external_user_entity_ids(_user) e
      UNION SELECT m.entity_id FROM public.entity_user_memberships m WHERE m.user_id = _user
      UNION SELECT m.licensee_id FROM public.ppoc_entity_mappings m WHERE m.ppoc_user_id = _user
      UNION SELECT u.entity_id FROM public.entity_user_access u WHERE u.user_id = _user
      UNION SELECT l.id FROM public.licensees l WHERE l.applicant_id = _user
      UNION SELECT l.id FROM public.licensees l JOIN public.licenses lic ON lic.id = l.license_id WHERE lic.holder_id = _user
      UNION SELECT own_entity) x WHERE e IS NOT NULL);
  RETURN COALESCE((SELECT array_agg(c.id) FROM (
      SELECT a.id FROM public.applications a WHERE a.applicant_id = _user
      UNION SELECT public.application_ids_for_licensee(own_entity)
      UNION SELECT a.id FROM public.applications a JOIN public.profiles p ON p.id = a.applicant_id WHERE p.licensee_id = ANY (ents)
      UNION SELECT a.id FROM public.applications a WHERE a.data ->> 'licensee_id' = ANY (ents::text[])
      UNION SELECT lic.application_id FROM public.licenses lic JOIN public.licensees l ON l.license_id = lic.id WHERE l.id = ANY (ents)
      UNION SELECT lic.application_id FROM public.licenses lic WHERE lic.holder_id = ANY (ents)
    ) c WHERE c.id IS NOT NULL AND public.can_read_application(_user, c.id)), '{}');
END $$;
CREATE INDEX IF NOT EXISTS idx_profiles_licensee ON public.profiles (licensee_id) WHERE licensee_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_applications_data_licensee ON public.applications ((data ->> 'licensee_id')) WHERE data ->> 'licensee_id' IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_applications_entity ON public.applications (entity_id) WHERE entity_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_workflow_instances_entity_only ON public.workflow_instances (entity_id);

-- (3) Complaints of staff without a complaints responsibility depend only on the complaint's regulator.
--     NULL = the person has such a responsibility, so each complaint is checked against it.
CREATE OR REPLACE FUNCTION public.complaint_home_regulators(_uid uuid) RETURNS uuid[]
    LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE fn uuid := public.staff_module_function('complaint_management');
BEGIN
  IF _uid IS NULL THEN RETURN '{}'; END IF;
  IF EXISTS (SELECT 1 FROM public.staff_portfolios sp WHERE sp.user_id = _uid AND sp.status = 'active' AND sp.effective_from <= now()
      AND (sp.effective_to IS NULL OR sp.effective_to > now()) AND (sp.regulatory_function_id IS NULL OR fn IS NULL OR sp.regulatory_function_id = fn)) THEN RETURN NULL; END IF;
  IF public.staff_module_ended(_uid, 'complaint_management') THEN RETURN '{}'; END IF;
  RETURN public.sec_user_regulators(_uid, ARRAY['complaint_management'])
      || COALESCE(ARRAY(SELECT x::uuid FROM jsonb_array_elements_text(public.user_regulator_scope_for(_uid, 'complaint_management', 'view') -> 'regulators') x), '{}'::uuid[]);
END $$;

-- (4) A person's own applications and registrations, for the workflow list.
CREATE OR REPLACE FUNCTION public.own_workflow_entity_ids(_user uuid) RETURNS uuid[]
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT COALESCE(array_agg(id), '{}') FROM (
    SELECT id FROM public.applications WHERE applicant_id = _user UNION SELECT id FROM public.registrations WHERE user_id = _user) x
   WHERE public.application_link_within_responsibility(_user, id)
$$;
REVOKE ALL ON FUNCTION public.application_outside_ids(uuid, text), public.application_readable_ids(uuid), public.complaint_home_regulators(uuid), public.own_workflow_entity_ids(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.application_outside_ids(uuid, text), public.application_readable_ids(uuid), public.complaint_home_regulators(uuid), public.own_workflow_entity_ids(uuid) TO authenticated, service_role;

-- (5) The rules on the application's child records use the lists above. Only columns with a link to the
--     applications table are changed, so a record can never name an application the list does not know.
ALTER POLICY "staff_responsibility_read" ON public."twinpeaks_disagreements"
  USING (((application_id IS NULL) OR ((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest))))));
ALTER POLICY "application_form_versions_read" ON public."application_form_versions"
  USING ((application_id IN ( SELECT unnest(application_readable_ids(( SELECT auth.uid() AS uid))) AS unnest)));
ALTER POLICY "staff_responsibility_read" ON public."application_form_versions"
  USING (((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest)))));
ALTER POLICY "portal_users_own_records" ON public."post_license_effects"
  USING (((NOT ( SELECT portal_user_only(( SELECT auth.uid() AS uid)) AS portal_user_only)) OR (application_id IN ( SELECT unnest(application_readable_ids(( SELECT auth.uid() AS uid))) AS unnest))));
ALTER POLICY "staff_responsibility_read" ON public."post_license_effects"
  USING (((application_id IS NULL) OR ((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest))))));
ALTER POLICY "staff_responsibility_read" ON public."sla_stage_instances"
  USING (((safe_uuid((entity_id)::text) IS NULL) OR (NOT (safe_uuid((entity_id)::text) IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest)))));
ALTER POLICY "staff_responsibility_read" ON public."licensing_provisioning_outbox"
  USING (((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest)))));
ALTER POLICY "staff_responsibility_read" ON public."license_appeals"
  USING (((application_id IS NULL) OR (filed_by = ( SELECT auth.uid() AS uid)) OR is_appeal_panel_member(( SELECT auth.uid() AS uid), id) OR ((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest))))));
ALTER POLICY "application_rfi_items_read" ON public."application_rfi_items"
  USING ((EXISTS ( SELECT 1
   FROM application_rfis r
  WHERE ((r.id = application_rfi_items.rfi_id) AND (r.application_id IN ( SELECT unnest(application_readable_ids(( SELECT auth.uid() AS uid))) AS unnest))))));
ALTER POLICY "application_rfi_responses_read" ON public."application_rfi_responses"
  USING ((EXISTS ( SELECT 1
   FROM (application_rfi_items it
     JOIN application_rfis r ON ((r.id = it.rfi_id)))
  WHERE ((it.id = application_rfi_responses.rfi_item_id) AND (r.application_id IN ( SELECT unnest(application_readable_ids(( SELECT auth.uid() AS uid))) AS unnest))))));
ALTER POLICY "staff_responsibility_read" ON public."registration_licensing_handoffs"
  USING (((application_id IS NULL) OR ((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest))))));
ALTER POLICY "staff_responsibility_read" ON public."payments"
  USING (((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'finance'::text)) AS unnest)))));
ALTER POLICY "staff_responsibility_read" ON public."decision_artifacts"
  USING (((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest)))));
ALTER POLICY "staff_responsibility_read" ON public."application_requirement_migration_status"
  USING (((application_id IS NULL) OR ((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest))))));
ALTER POLICY "staff_responsibility_read" ON public."fee_assessments"
  USING (((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'finance'::text)) AS unnest)))));
ALTER POLICY "portal_users_own_records" ON public."post_license_acknowledgements"
  USING (((NOT ( SELECT portal_user_only(( SELECT auth.uid() AS uid)) AS portal_user_only)) OR (application_id IN ( SELECT unnest(application_readable_ids(( SELECT auth.uid() AS uid))) AS unnest))));
ALTER POLICY "staff_responsibility_read" ON public."post_license_acknowledgements"
  USING (((application_id IS NULL) OR ((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest))))));
ALTER POLICY "staff_responsibility_read" ON public."sufficiency_evaluations"
  USING (((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest)))));
ALTER POLICY "staff_responsibility_read" ON public."sufficiency_determinations"
  USING (((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest)))));
ALTER POLICY "portal_users_own_records" ON public."application_fp_links"
  USING (((NOT ( SELECT portal_user_only(( SELECT auth.uid() AS uid)) AS portal_user_only)) OR (application_id IN ( SELECT unnest(application_readable_ids(( SELECT auth.uid() AS uid))) AS unnest))));
ALTER POLICY "acknowledgements_read" ON public."application_acknowledgements"
  USING ((application_id IN ( SELECT unnest(application_readable_ids(( SELECT auth.uid() AS uid))) AS unnest)));
ALTER POLICY "staff_responsibility_read" ON public."application_acknowledgements"
  USING (((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest)))));
ALTER POLICY "staff_responsibility_read" ON public."application_legal_referrals"
  USING (((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest)))));
ALTER POLICY "staff_responsibility_read" ON public."approval_actions"
  USING (((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest)))));
ALTER POLICY "staff_responsibility_read" ON public."fee_components"
  USING (((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'finance'::text)) AS unnest)))));
ALTER POLICY "application_ai_assessments_read" ON public."application_ai_assessments"
  USING (((application_id IN ( SELECT unnest(application_readable_ids(( SELECT auth.uid() AS uid))) AS unnest)) AND (NOT ( SELECT has_external_role(auth.uid()) AS has_external_role))));
ALTER POLICY "staff_responsibility_read" ON public."application_ai_assessments"
  USING (((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest)))));
ALTER POLICY "staff_responsibility_read" ON public."twinpeaks_clearances"
  USING (((application_id IS NULL) OR ((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest))))));
ALTER POLICY "portal_users_own_records" ON public."application_form_requirements"
  USING (((NOT ( SELECT portal_user_only(( SELECT auth.uid() AS uid)) AS portal_user_only)) OR (application_id IN ( SELECT unnest(application_readable_ids(( SELECT auth.uid() AS uid))) AS unnest))));
ALTER POLICY "staff_responsibility_read" ON public."application_form_requirements"
  USING (((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest)))));
ALTER POLICY "staff_responsibility_scope" ON public."workflow_instances"
  USING (((entity_type = ANY (ARRAY['registration'::text, 'complaint'::text, 'return'::text, 'return_filing'::text])) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE (a.id = workflow_instances.entity_id))) OR ((entity_id IS NULL) OR (NOT (entity_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest))))));
ALTER POLICY "application_rfis_read" ON public."application_rfis"
  USING ((application_id IN ( SELECT unnest(application_readable_ids(( SELECT auth.uid() AS uid))) AS unnest)));
ALTER POLICY "staff_responsibility_read" ON public."application_rfis"
  USING (((application_id IS NULL) OR (NOT (application_id IN ( SELECT unnest(application_outside_ids(( SELECT auth.uid() AS uid), 'licensing'::text)) AS unnest)))));
ALTER POLICY applications_read ON public.applications USING (
  ( SELECT application_read_all(( SELECT auth.uid() AS uid)) AS application_read_all)
  OR (regulator_id::text = ANY (( SELECT application_read_keys(( SELECT auth.uid() AS uid)) AS application_read_keys)::text[]))
  OR ((regulator_id::text || ':'::text || lower(data ->> 'sector_id'::text)) = ANY (( SELECT application_read_keys(( SELECT auth.uid() AS uid)) AS application_read_keys)::text[]))
  OR (id IN ( SELECT unnest(application_readable_ids(( SELECT auth.uid() AS uid))) AS unnest)));
ALTER POLICY workflow_instances_read ON public.workflow_instances USING (
  ( SELECT can_view_workflow_records(( SELECT auth.uid() AS uid)) AS can_view_workflow_records)
  OR (entity_id = ANY (( SELECT own_workflow_entity_ids(( SELECT auth.uid() AS uid)) AS own_workflow_entity_ids)::uuid[])));
ALTER POLICY "Finance reviewers read payments in their regulators" ON public.payments USING (
  ( SELECT has_permission(auth.uid(), 'fee_management'::text, 'verify_payment'::text) AS has_permission) AND payment_finance_can_read(( SELECT auth.uid() AS uid), id));
ALTER POLICY external_payments_select_capability_gate ON public.payments USING (
  (NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR ((user_id = ( SELECT auth.uid() AS uid))
    AND (external_can_access_payment(( SELECT auth.uid() AS uid), id, 'can_view_status'::text) OR external_can_access_payment(( SELECT auth.uid() AS uid), id, 'can_submit'::text))));
ALTER POLICY complaints_select_portfolio_narrowing ON public.complaints USING (
  ( SELECT is_super_admin(auth.uid()) AS is_super_admin) OR (complainant_id = ( SELECT auth.uid() AS uid)) OR ((internal_created_by IS NOT NULL) AND (internal_created_by = ( SELECT auth.uid() AS uid)))
  OR (NOT ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff))
  OR CASE WHEN ( SELECT complaint_home_regulators(( SELECT auth.uid() AS uid)) IS NULL) THEN complaint_read_within_portfolio(( SELECT auth.uid() AS uid), regulator_id, licensee_id)
          ELSE ( SELECT cardinality(complaint_home_regulators(( SELECT auth.uid() AS uid))) > 0) AND ((regulator_id IS NULL) OR (regulator_id = ANY (( SELECT complaint_home_regulators(( SELECT auth.uid() AS uid)) AS complaint_home_regulators)::uuid[]))) END);
ALTER POLICY external_complaints_select_capability_gate ON public.complaints USING (
  ( SELECT is_internal_staff(auth.uid()) AS is_internal_staff) OR (NOT ( SELECT has_external_role(auth.uid()) AS has_external_role)) OR (complainant_id = ( SELECT auth.uid() AS uid)));
