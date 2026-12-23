-- Complaint child records and routines follow the complaint's own access rule;
-- staff without an applicable portfolio stay inside their authorised regulators.

-- 1. Regulator scope for complaint reads.
CREATE OR REPLACE FUNCTION public.complaint_read_within_portfolio(_uid uuid, _regulator_id uuid, _licensee_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  fn uuid := public.regulatory_function_for_module('complaint_management');
  applicable boolean;
  regs uuid[];
BEGIN
  IF _uid IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_uid) THEN RETURN true; END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.staff_portfolios sp
    WHERE sp.user_id = _uid AND sp.status = 'active'
      AND sp.effective_from <= now()
      AND (sp.effective_to IS NULL OR sp.effective_to > now())
      AND (sp.regulatory_function_id IS NULL OR fn IS NULL OR sp.regulatory_function_id = fn)
  ) INTO applicable;

  IF applicable THEN
    RETURN public.staff_portfolio_allows(
      _uid, _regulator_id, fn,
      (SELECT l.sector_id FROM public.licensees l WHERE l.id = _licensee_id),
      (SELECT l.sub_sector_id FROM public.licensees l WHERE l.id = _licensee_id),
      _licensee_id);
  END IF;

  -- No applicable portfolio: home regulator, any current portfolio regulator,
  -- or regulators explicitly scoped on the role. No regulator means no reach.
  regs := public.sec_user_regulators(_uid)
          || COALESCE(ARRAY(
               SELECT x::uuid FROM jsonb_array_elements_text(
                 public.user_regulator_scope_for(_uid, 'complaint_management', 'view') -> 'regulators') x), '{}'::uuid[]);
  IF cardinality(regs) = 0 THEN RETURN false; END IF;
  RETURN _regulator_id IS NULL OR _regulator_id = ANY (regs);
END;
$function$;

-- 2. One predicate equal to the three read rules on complaints, usable inside owner-rights routines.
CREATE OR REPLACE FUNCTION public.complaint_caller_can_read(_complaint_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT auth.uid() IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.complaints c
    WHERE c.id = _complaint_id
      AND ( public.is_super_admin(auth.uid())
            OR auth.uid() = c.complainant_id
            OR (c.internal_created_by IS NOT NULL AND c.internal_created_by = auth.uid())
            OR (c.investigator_id IS NULL AND public.is_internal_staff(auth.uid())
                AND public.has_permission(auth.uid(), 'complaint_management', 'assign'))
            OR public.has_scoped_permission(auth.uid(), 'complaint_management', 'view', c.id, c.license_holder_id,
                 (SELECT l.sector_id FROM public.licensees l WHERE l.id = c.license_holder_id), c.complainant_id) )
      AND ( public.is_super_admin(auth.uid())
            OR c.complainant_id = auth.uid()
            OR (c.internal_created_by IS NOT NULL AND c.internal_created_by = auth.uid())
            OR NOT public.is_internal_staff(auth.uid())
            OR public.complaint_read_within_portfolio(auth.uid(), c.regulator_id, c.licensee_id) )
      AND ( public.is_internal_staff(auth.uid())
            OR NOT public.has_external_role(auth.uid())
            OR c.complainant_id = auth.uid()
            OR public.external_can_access_complaint(auth.uid(), c.id, 'can_view_status')
            OR public.external_can_access_complaint(auth.uid(), c.id, 'can_submit_complaints') )
  );
$function$;

CREATE OR REPLACE FUNCTION public.complaint_child_row_allowed(_complaint_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT NOT public.is_internal_staff(auth.uid())
      OR public.is_super_admin(auth.uid())
      OR (_complaint_id IS NOT NULL AND public.complaint_caller_can_read(_complaint_id));
$function$;

CREATE OR REPLACE FUNCTION public.complaint_id_for(_kind text, _id uuid)
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE _kind
    WHEN 'rfi' THEN (SELECT r.complaint_id FROM public.complaint_rfis r WHERE r.id = _id)
    WHEN 'rfi_item' THEN (SELECT r.complaint_id FROM public.complaint_rfi_items i
                            JOIN public.complaint_rfis r ON r.id = i.rfi_id WHERE i.id = _id)
    WHEN 'evidence' THEN (SELECT e.complaint_id FROM public.complaint_evidence e WHERE e.id = _id)
    WHEN 'allegation' THEN (SELECT a.complaint_id FROM public.complaint_allegations a WHERE a.id = _id)
    WHEN 'representation' THEN (SELECT p.complaint_id FROM public.complaint_representations p WHERE p.id = _id)
  END;
$function$;

CREATE OR REPLACE FUNCTION public.complaint_staff_regulator_ok(_regulator_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT NOT public.is_internal_staff(auth.uid())
      OR public.is_super_admin(auth.uid())
      OR public.complaint_read_within_portfolio(auth.uid(), _regulator_id, NULL::uuid);
$function$;

CREATE OR REPLACE FUNCTION public.complaint_scope_require(_complaint_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _complaint_id IS NULL OR auth.uid() IS NULL THEN RETURN; END IF;
  IF NOT public.is_internal_staff(auth.uid()) THEN RETURN; END IF;
  IF NOT public.complaint_caller_can_read(_complaint_id) THEN
    RAISE EXCEPTION 'not_authorized: outside regulatory scope for this complaint' USING ERRCODE = '42501';
  END IF;
END;
$function$;

REVOKE ALL ON FUNCTION public.complaint_caller_can_read(uuid), public.complaint_child_row_allowed(uuid),
  public.complaint_id_for(text, uuid), public.complaint_staff_regulator_ok(uuid), public.complaint_scope_require(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.complaint_caller_can_read(uuid), public.complaint_child_row_allowed(uuid),
  public.complaint_id_for(text, uuid), public.complaint_staff_regulator_ok(uuid), public.complaint_scope_require(uuid) TO authenticated, service_role;

-- 4. Read-only triage helper answers only for a complaint the caller may open.
CREATE OR REPLACE FUNCTION public.complaint_triage_gate_ok(_complaint_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.complaint_child_row_allowed(_complaint_id) AND EXISTS (
    SELECT 1 FROM public.complaint_jurisdiction_assessments a
     WHERE a.complaint_id = _complaint_id
       AND a.status = 'DECIDED'
       AND a.decision_outcome IN ('ACCEPTED','PARTIALLY_ACCEPTED')
  );
$function$;


-- 3. Restrictive rules on every complaint child table.
DROP POLICY IF EXISTS complaint_allegation_history_follow_complaint_scope ON public.complaint_allegation_history;
CREATE POLICY complaint_allegation_history_follow_complaint_scope ON public.complaint_allegation_history AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_allegations_follow_complaint_scope ON public.complaint_allegations;
CREATE POLICY complaint_allegations_follow_complaint_scope ON public.complaint_allegations AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_contact_preferences_follow_complaint_scope ON public.complaint_contact_preferences;
CREATE POLICY complaint_contact_preferences_follow_complaint_scope ON public.complaint_contact_preferences AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_correspondence_follow_complaint_scope ON public.complaint_correspondence;
CREATE POLICY complaint_correspondence_follow_complaint_scope ON public.complaint_correspondence AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_escalation_cases_follow_complaint_scope ON public.complaint_escalation_cases;
CREATE POLICY complaint_escalation_cases_follow_complaint_scope ON public.complaint_escalation_cases AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_escalation_log_follow_complaint_scope ON public.complaint_escalation_log;
CREATE POLICY complaint_escalation_log_follow_complaint_scope ON public.complaint_escalation_log AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_evidence_follow_complaint_scope ON public.complaint_evidence;
CREATE POLICY complaint_evidence_follow_complaint_scope ON public.complaint_evidence AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_intake_details_follow_complaint_scope ON public.complaint_intake_details;
CREATE POLICY complaint_intake_details_follow_complaint_scope ON public.complaint_intake_details AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_investigation_plans_follow_complaint_scope ON public.complaint_investigation_plans;
CREATE POLICY complaint_investigation_plans_follow_complaint_scope ON public.complaint_investigation_plans AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_investigation_tasks_follow_complaint_scope ON public.complaint_investigation_tasks;
CREATE POLICY complaint_investigation_tasks_follow_complaint_scope ON public.complaint_investigation_tasks AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_jurisdiction_assessments_follow_complaint_scope ON public.complaint_jurisdiction_assessments;
CREATE POLICY complaint_jurisdiction_assessments_follow_complaint_scope ON public.complaint_jurisdiction_assessments AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_jurisdiction_factors_follow_complaint_scope ON public.complaint_jurisdiction_factors;
CREATE POLICY complaint_jurisdiction_factors_follow_complaint_scope ON public.complaint_jurisdiction_factors AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_jurisdiction_info_requests_follow_complaint_scope ON public.complaint_jurisdiction_info_requests;
CREATE POLICY complaint_jurisdiction_info_requests_follow_complaint_scope ON public.complaint_jurisdiction_info_requests AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_parties_follow_complaint_scope ON public.complaint_parties;
CREATE POLICY complaint_parties_follow_complaint_scope ON public.complaint_parties AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_referrals_follow_complaint_scope ON public.complaint_referrals;
CREATE POLICY complaint_referrals_follow_complaint_scope ON public.complaint_referrals AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_representation_events_follow_complaint_scope ON public.complaint_representation_events;
CREATE POLICY complaint_representation_events_follow_complaint_scope ON public.complaint_representation_events AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_representations_follow_complaint_scope ON public.complaint_representations;
CREATE POLICY complaint_representations_follow_complaint_scope ON public.complaint_representations AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_respondents_follow_complaint_scope ON public.complaint_respondents;
CREATE POLICY complaint_respondents_follow_complaint_scope ON public.complaint_respondents AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_rfis_follow_complaint_scope ON public.complaint_rfis;
CREATE POLICY complaint_rfis_follow_complaint_scope ON public.complaint_rfis AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_triage_evaluations_follow_complaint_scope ON public.complaint_triage_evaluations;
CREATE POLICY complaint_triage_evaluations_follow_complaint_scope ON public.complaint_triage_evaluations AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_vulnerability_assessments_follow_complaint_scope ON public.complaint_vulnerability_assessments;
CREATE POLICY complaint_vulnerability_assessments_follow_complaint_scope ON public.complaint_vulnerability_assessments AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(complaint_id));

DROP POLICY IF EXISTS complaint_evidence_allegations_follow_complaint_scope ON public.complaint_evidence_allegations;
CREATE POLICY complaint_evidence_allegations_follow_complaint_scope ON public.complaint_evidence_allegations AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(public.complaint_id_for('evidence', evidence_id)))
  WITH CHECK (public.complaint_child_row_allowed(public.complaint_id_for('evidence', evidence_id)));

DROP POLICY IF EXISTS complaint_representation_allegations_follow_complaint_scope ON public.complaint_representation_allegations;
CREATE POLICY complaint_representation_allegations_follow_complaint_scope ON public.complaint_representation_allegations AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(public.complaint_id_for('representation', representation_id)))
  WITH CHECK (public.complaint_child_row_allowed(public.complaint_id_for('representation', representation_id)));

DROP POLICY IF EXISTS complaint_rfi_allegations_follow_complaint_scope ON public.complaint_rfi_allegations;
CREATE POLICY complaint_rfi_allegations_follow_complaint_scope ON public.complaint_rfi_allegations AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(public.complaint_id_for('rfi', rfi_id)))
  WITH CHECK (public.complaint_child_row_allowed(public.complaint_id_for('rfi', rfi_id)));

DROP POLICY IF EXISTS complaint_rfi_items_follow_complaint_scope ON public.complaint_rfi_items;
CREATE POLICY complaint_rfi_items_follow_complaint_scope ON public.complaint_rfi_items AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(public.complaint_id_for('rfi', rfi_id)))
  WITH CHECK (public.complaint_child_row_allowed(public.complaint_id_for('rfi', rfi_id)));

DROP POLICY IF EXISTS complaint_rfi_responses_follow_complaint_scope ON public.complaint_rfi_responses;
CREATE POLICY complaint_rfi_responses_follow_complaint_scope ON public.complaint_rfi_responses AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(public.complaint_id_for('rfi_item', rfi_item_id)))
  WITH CHECK (public.complaint_child_row_allowed(public.complaint_id_for('rfi_item', rfi_item_id)));

DROP POLICY IF EXISTS complaint_duplicate_pairs_follow_complaint_scope ON public.complaint_duplicate_pairs;
CREATE POLICY complaint_duplicate_pairs_follow_complaint_scope ON public.complaint_duplicate_pairs AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_child_row_allowed(primary_complaint_id) AND public.complaint_child_row_allowed(candidate_complaint_id))
  WITH CHECK (public.complaint_child_row_allowed(primary_complaint_id) AND public.complaint_child_row_allowed(candidate_complaint_id));

DROP POLICY IF EXISTS complaint_duplicate_clusters_follow_complaint_scope ON public.complaint_duplicate_clusters;
CREATE POLICY complaint_duplicate_clusters_follow_complaint_scope ON public.complaint_duplicate_clusters AS RESTRICTIVE FOR ALL TO authenticated
  USING (NOT EXISTS (SELECT 1 FROM unnest(member_ids) m(id) WHERE NOT public.complaint_child_row_allowed(m.id::uuid)))
  WITH CHECK (NOT EXISTS (SELECT 1 FROM unnest(member_ids) m(id) WHERE NOT public.complaint_child_row_allowed(m.id::uuid)));

DROP POLICY IF EXISTS complaint_import_batches_follow_regulator_scope ON public.complaint_import_batches;
CREATE POLICY complaint_import_batches_follow_regulator_scope ON public.complaint_import_batches AS RESTRICTIVE FOR ALL TO authenticated
  USING (public.complaint_staff_regulator_ok(regulator_id))
  WITH CHECK (public.complaint_staff_regulator_ok(regulator_id));

DROP POLICY IF EXISTS complaint_import_rows_follow_regulator_scope ON public.complaint_import_rows;
CREATE POLICY complaint_import_rows_follow_regulator_scope ON public.complaint_import_rows AS RESTRICTIVE FOR ALL TO authenticated
  USING (EXISTS (SELECT 1 FROM public.complaint_import_batches b WHERE b.id = complaint_import_rows.batch_id))
  WITH CHECK (EXISTS (SELECT 1 FROM public.complaint_import_batches b WHERE b.id = complaint_import_rows.batch_id));

-- 5. Existing owner-rights routines: same logic, plus the complaint scope test.
CREATE OR REPLACE FUNCTION public.complaint_blockers(_complaint_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _c record; _out jsonb := '[]'::jsonb; _open_rfis int;
BEGIN
  PERFORM public.complaint_scope_require(_complaint_id);
  SELECT * INTO _c FROM public.complaints WHERE id = _complaint_id;
  IF _c IS NULL THEN RETURN _out; END IF;
  IF _c.status IN ('closed', 'resolved') THEN RETURN _out; END IF;

  IF _c.investigator_id IS NULL THEN
    _out := _out || jsonb_build_array(jsonb_build_object('code','NO_OWNER','label','No investigating officer is assigned'));
  END IF;
  IF _c.acknowledged_at IS NULL THEN
    _out := _out || jsonb_build_array(jsonb_build_object('code','NOT_ACKNOWLEDGED','label','The complainant has not been acknowledged'));
  END IF;

  SELECT count(*) INTO _open_rfis FROM public.complaint_rfis r
   WHERE r.complaint_id = _complaint_id AND coalesce(r.status, '') NOT IN ('closed', 'completed', 'cancelled', 'responded');
  IF _open_rfis > 0 THEN
    _out := _out || jsonb_build_array(jsonb_build_object('code','OPEN_RFI',
      'label', _open_rfis || ' outstanding information request(s) awaiting response'));
  END IF;

  IF _c.status IN ('under_investigation', 'investigation') AND coalesce(btrim(_c.findings), '') = '' THEN
    _out := _out || jsonb_build_array(jsonb_build_object('code','NO_FINDINGS','label','No investigation findings have been recorded'));
  END IF;
  IF coalesce(btrim(_c.resolution), '') = '' AND coalesce(btrim(_c.resolution_notes), '') = ''
     AND _c.status IN ('pending_closure', 'awaiting_closure') THEN
    _out := _out || jsonb_build_array(jsonb_build_object('code','NO_RESOLUTION','label','No resolution has been recorded'));
  END IF;
  RETURN _out;
END; $function$;

CREATE OR REPLACE FUNCTION public.complaint_case(_complaint_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _c record; _entity text; _owner text; _res jsonb;
BEGIN
  PERFORM public.complaint_scope_require(_complaint_id);
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501'; END IF;
  SELECT * INTO _c FROM public.complaints WHERE id = _complaint_id;
  IF _c IS NULL THEN RAISE EXCEPTION 'Complaint not found' USING ERRCODE = 'P0002'; END IF;

  SELECT l.name INTO _entity FROM public.licensees l WHERE l.id = coalesce(_c.licensee_id, _c.license_holder_id);
  SELECT p.full_name INTO _owner FROM public.profiles p WHERE p.id = _c.investigator_id;

  _res := jsonb_build_object(
    'id', _c.id,
    'reference', _c.complaint_number,
    'subject', _c.subject,
    'case_type', 'Complaint',
    'entity_id', coalesce(_c.licensee_id, _c.license_holder_id),
    'entity_name', _entity,
    'entity_href', CASE WHEN coalesce(_c.licensee_id, _c.license_holder_id) IS NOT NULL
                        THEN '/entities/' || coalesce(_c.licensee_id, _c.license_holder_id) ELSE NULL END,
    'stage', upper(_c.status),
    'stage_label', initcap(replace(_c.status, '_', ' ')),
    'status', _c.status,
    'status_label', initcap(replace(_c.status, '_', ' ')),
    'owner_id', _c.investigator_id,
    'owner_name', _owner,
    'team', _c.assigned_team,
    'priority', coalesce(_c.priority, 'medium'),
    'severity', coalesce(_c.severity, 'medium'),
    'sla_due_at', _c.sla_due_at,
    'sla_state', CASE
      WHEN _c.status IN ('closed', 'resolved') THEN 'paused'
      WHEN _c.sla_due_at IS NULL THEN 'paused'
      WHEN _c.sla_due_at < now() THEN 'breached'
      WHEN _c.sla_due_at < now() + interval '3 days' THEN 'due_soon'
      ELSE 'on_track' END,
    'is_terminal', (_c.status IN ('closed', 'resolved')),
    'waiting_on', CASE
      WHEN _c.status IN ('closed', 'resolved') THEN NULL
      WHEN _c.investigator_id IS NULL THEN 'Case allocation'
      WHEN EXISTS (SELECT 1 FROM public.complaint_rfis r WHERE r.complaint_id = _c.id
                     AND coalesce(r.status,'') NOT IN ('closed','completed','cancelled','responded'))
        THEN 'Regulated entity / complainant'
      ELSE 'Assigned officer' END,
    'next_action_label', CASE
      WHEN _c.status IN ('closed', 'resolved') THEN NULL
      WHEN _c.investigator_id IS NULL THEN 'Allocate an investigating officer'
      WHEN _c.acknowledged_at IS NULL THEN 'Acknowledge the complainant'
      WHEN _c.status IN ('under_investigation', 'investigation') THEN 'Record investigation findings'
      ELSE 'Progress the complaint' END,
    'blockers', public.complaint_blockers(_complaint_id),
    'vulnerability_indicator', _c.vulnerability_indicator,
    'repeat_complaint_count', _c.repeat_complaint_count,
    'opened_at', _c.created_at,
    'acknowledged_at', _c.acknowledged_at,
    'resolved_at', _c.resolved_at,
    'closed_at', _c.closed_at,
    'last_activity_at', greatest(_c.updated_at, _c.created_at),
    'counts', jsonb_build_object(
      'evidence', (SELECT count(*) FROM public.complaint_evidence e WHERE e.complaint_id = _c.id),
      'rfis', (SELECT count(*) FROM public.complaint_rfis r WHERE r.complaint_id = _c.id),
      'open_rfis', (SELECT count(*) FROM public.complaint_rfis r WHERE r.complaint_id = _c.id
                      AND coalesce(r.status,'') NOT IN ('closed','completed','cancelled','responded')),
      'tasks', (SELECT count(*) FROM public.complaint_investigation_tasks t WHERE t.complaint_id = _c.id),
      'open_tasks', (SELECT count(*) FROM public.complaint_investigation_tasks t WHERE t.complaint_id = _c.id
                       AND coalesce(t.status,'') NOT IN ('completed','cancelled')),
      'findings', (SELECT count(*) FROM public.conduct_findings f
                     WHERE f.source_type = 'complaint' AND f.source_id = _c.id),
      'remediation_open', (SELECT count(*) FROM public.conduct_actions a
                             WHERE a.source_module = 'complaint' AND a.source_id = _c.id
                               AND a.status NOT IN ('completed','waived','cancelled')),
      'linked_alerts', (SELECT count(*) FROM public.conduct_alerts al WHERE al.complaint_id = _c.id)));

  RETURN _res;
END; $function$;

CREATE OR REPLACE FUNCTION public.complaint_investigation_gate(_complaint_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE c public.complaints; a public.complaint_jurisdiction_assessments;
        v_blockers text[] := '{}'; v_scope text;
BEGIN
  PERFORM public.complaint_scope_require(_complaint_id);
  SELECT * INTO c FROM public.complaints WHERE id = _complaint_id;
  IF c.id IS NULL THEN RAISE EXCEPTION 'Complaint not found' USING ERRCODE='P0002'; END IF;
  SELECT * INTO a FROM public.complaint_jurisdiction_assessments WHERE complaint_id = _complaint_id;

  IF a.id IS NULL OR a.status <> 'DECIDED' THEN
    v_blockers := v_blockers || ARRAY['Jurisdiction assessment is not yet decided'];
  ELSIF a.decision_outcome NOT IN ('ACCEPTED','PARTIALLY_ACCEPTED') THEN
    v_blockers := v_blockers || ARRAY['Jurisdiction outcome does not place this complaint within our role'];
  END IF;

  IF coalesce(c.triage_confirmation_status,'') NOT IN ('CONFIRMED','OVERRIDDEN') THEN
    v_blockers := v_blockers || ARRAY['Supervisory triage has not been confirmed'];
  END IF;

  IF c.vulnerability_review_state = 'needs_remediation' THEN
    v_blockers := v_blockers || ARRAY['The vulnerability review is outstanding: confirm it, or record that it does not apply'];
  END IF;

  v_scope := CASE WHEN a.decision_outcome = 'PARTIALLY_ACCEPTED' THEN 'PARTIAL'
                  WHEN a.decision_outcome = 'ACCEPTED' THEN 'FULL' ELSE NULL END;

  RETURN jsonb_build_object(
    'ok', array_length(v_blockers,1) IS NULL,
    'blockers', to_jsonb(v_blockers),
    'jurisdiction_status', a.status,
    'jurisdiction_outcome', a.decision_outcome,
    'triage_confirmation_status', c.triage_confirmation_status,
    'vulnerability_review_state', c.vulnerability_review_state,
    'investigation_scope', v_scope);
END; $function$;

CREATE OR REPLACE FUNCTION public.complaint_triage_record_evaluation(_complaint_id uuid, _payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  c public.complaints;
  v_harm text; v_priority text; v_risk text; v_sys text; v_sla int;
  v_rule uuid; v_rule_version_id uuid; v_rule_version int; v_source text;
  v_eval uuid;
BEGIN
  PERFORM public.complaint_scope_require(_complaint_id);
  IF current_setting('role', true) IS DISTINCT FROM 'service_role'
     AND auth.role() IS DISTINCT FROM 'service_role' THEN
    RAISE EXCEPTION 'not_authorized: automated triage evaluations are recorded by the backend only'
      USING ERRCODE = '42501';
  END IF;

  SELECT * INTO c FROM public.complaints WHERE id = _complaint_id;
  IF c.id IS NULL THEN RAISE EXCEPTION 'Complaint not found' USING ERRCODE = 'P0002'; END IF;

  v_source   := COALESCE(NULLIF(btrim(_payload->>'source'),''), 'auto');
  IF v_source NOT IN ('auto','auto_retry') THEN
    RAISE EXCEPTION 'Invalid automated triage source' USING ERRCODE = '22023';
  END IF;

  v_harm     := NULLIF(upper(btrim(coalesce(_payload->>'consumer_harm',''))), '');
  v_priority := NULLIF(lower(btrim(coalesce(_payload->>'priority',''))), '');
  v_risk     := NULLIF(upper(btrim(coalesce(_payload->>'conduct_risk_level',''))), '');
  v_sys      := NULLIF(upper(btrim(coalesce(_payload->>'systemic_potential',''))), '');
  v_sla      := NULLIF(_payload->>'sla_days','')::int;
  v_rule     := NULLIF(_payload->>'rule_id','')::uuid;
  v_rule_version_id := NULLIF(_payload->>'rule_version_id','')::uuid;
  v_rule_version    := NULLIF(_payload->>'rule_version','')::int;

  IF v_harm IS NOT NULL AND v_harm NOT IN ('LOW','MODERATE','HIGH','SEVERE') THEN
    RAISE EXCEPTION 'Invalid consumer harm level' USING ERRCODE = '22023'; END IF;
  IF v_priority IS NOT NULL AND v_priority NOT IN ('p1','p2','p3','p4') THEN
    RAISE EXCEPTION 'Invalid case priority' USING ERRCODE = '22023'; END IF;
  IF v_risk IS NOT NULL AND v_risk NOT IN ('LOW','MODERATE','HIGH','CRITICAL') THEN
    RAISE EXCEPTION 'Invalid conduct risk level' USING ERRCODE = '22023'; END IF;
  IF v_sys IS NOT NULL AND v_sys NOT IN ('INDIVIDUAL','RECURRING','POTENTIAL_SYSTEMIC') THEN
    RAISE EXCEPTION 'Automated triage may not confirm a systemic issue' USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.complaint_triage_evaluations
    (complaint_id, source, rule_id, rule_version_id, rule_version, input_snapshot, output_snapshot,
     consumer_harm, priority, conduct_risk_level, systemic_potential, sla_days, evaluated_by)
  VALUES (_complaint_id, v_source, v_rule, v_rule_version_id, v_rule_version,
          public.complaint_triage_inputs(_complaint_id),
          COALESCE(_payload->'output_snapshot', jsonb_build_object(
            'consumer_harm', v_harm, 'priority', v_priority,
            'conduct_risk_level', v_risk, 'systemic_potential', v_sys,
            'sla_days', v_sla, 'decided_by_human', false)),
          v_harm, v_priority, v_risk, v_sys, v_sla, NULL)
  RETURNING id INTO v_eval;

  -- The automated recommendation only pre-fills; it never marks triage confirmed.
  UPDATE public.complaints
     SET consumer_harm = COALESCE(consumer_harm, v_harm),
         priority = COALESCE(v_priority, priority),
         conduct_risk_level = COALESCE(conduct_risk_level, v_risk),
         systemic_potential = COALESCE(systemic_potential, v_sys),
         sla_days = COALESCE(v_sla, sla_days),
         triage_confirmation_status = COALESCE(triage_confirmation_status, 'PENDING_CONFIRMATION'),
         updated_at = now()
   WHERE id = _complaint_id;

  RETURN jsonb_build_object('evaluation_id', v_eval, 'source', v_source);
END;
$function$;

CREATE OR REPLACE FUNCTION public.complaint_intake_persist_structured(_complaint_id uuid, _variant text, _payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_cfg public.complaint_public_intake_config%ROWTYPE;
  v_item jsonb;
  v_contact jsonb := _payload->'contact_preference';
  v_support jsonb := _payload->'support_declaration';
  v_details jsonb := _payload->'intake_details';
  v_reg uuid;
  v_primary_licensee uuid;
  v_primary_name text;
  v_code text;
  v_code_hash text;
  v_first boolean := true;
  v_source text := CASE WHEN lower(coalesce(_variant,'')) IN ('internal','staff') THEN 'staff_entered' ELSE 'consumer_declared' END;
BEGIN
  PERFORM public.complaint_scope_require(_complaint_id);
  SELECT * INTO v_cfg FROM public.complaint_public_intake_config
   WHERE regulator_id IS NULL ORDER BY created_at LIMIT 1;

  -- ---- parties ----
  IF jsonb_typeof(_payload->'parties') = 'array' THEN
    FOR v_item IN SELECT * FROM jsonb_array_elements(_payload->'parties') LOOP
      INSERT INTO public.complaint_parties (
        complaint_id, party_role, party_type, is_primary_contact, full_name, business_name,
        position_or_title, relationship_to_consumer, authority_basis, authority_confirmed,
        email, phone, confidentiality, information_source, notes
      ) VALUES (
        _complaint_id,
        coalesce(NULLIF(v_item->>'party_role',''),'complainant'),
        coalesce(NULLIF(v_item->>'party_type',''),'individual'),
        coalesce((v_item->>'is_primary_contact')::boolean, v_first),
        NULLIF(btrim(coalesce(v_item->>'full_name','')),''),
        NULLIF(btrim(coalesce(v_item->>'business_name','')),''),
        NULLIF(btrim(coalesce(v_item->>'position_or_title','')),''),
        NULLIF(btrim(coalesce(v_item->>'relationship_to_consumer','')),''),
        NULLIF(btrim(coalesce(v_item->>'authority_basis','')),''),
        coalesce((v_item->>'authority_confirmed')::boolean,false),
        NULLIF(btrim(lower(coalesce(v_item->>'email',''))),''),
        NULLIF(btrim(coalesce(v_item->>'phone','')),''),
        coalesce(NULLIF(v_item->>'confidentiality',''),'standard'),
        v_source,
        NULLIF(btrim(coalesce(v_item->>'notes','')),'')
      );
      v_first := false;
    END LOOP;
  END IF;

  -- ---- respondents ----
  IF jsonb_typeof(_payload->'respondents') = 'array' THEN
    v_first := true;
    FOR v_item IN SELECT * FROM jsonb_array_elements(_payload->'respondents') LOOP
      INSERT INTO public.complaint_respondents (
        complaint_id, is_primary, match_state, respondent_role, licensee_id, license_id,
        legal_name, trading_name, website, email, phone, address, country,
        online_reference, service_offered, agent_name,
        related_principal_licensee_id, related_principal_name, consumer_notes, information_source
      ) VALUES (
        _complaint_id,
        coalesce((v_item->>'is_primary')::boolean, v_first),
        coalesce(NULLIF(v_item->>'match_state',''),'PENDING_MATCH'),
        coalesce(NULLIF(v_item->>'respondent_role',''),'provider'),
        NULLIF(v_item->>'licensee_id','')::uuid,
        NULLIF(v_item->>'license_id','')::uuid,
        NULLIF(btrim(coalesce(v_item->>'legal_name','')),''),
        NULLIF(btrim(coalesce(v_item->>'trading_name','')),''),
        NULLIF(btrim(coalesce(v_item->>'website','')),''),
        NULLIF(btrim(lower(coalesce(v_item->>'email',''))),''),
        NULLIF(btrim(coalesce(v_item->>'phone','')),''),
        NULLIF(btrim(coalesce(v_item->>'address','')),''),
        NULLIF(btrim(coalesce(v_item->>'country','')),''),
        NULLIF(btrim(coalesce(v_item->>'online_reference','')),''),
        NULLIF(btrim(coalesce(v_item->>'service_offered','')),''),
        NULLIF(btrim(coalesce(v_item->>'agent_name','')),''),
        NULLIF(v_item->>'related_principal_licensee_id','')::uuid,
        NULLIF(btrim(coalesce(v_item->>'related_principal_name','')),''),
        NULLIF(btrim(coalesce(v_item->>'consumer_notes','')),''),
        v_source
      );
      v_first := false;
    END LOOP;

    SELECT licensee_id, coalesce(legal_name, trading_name)
      INTO v_primary_licensee, v_primary_name
      FROM public.complaint_respondents
     WHERE complaint_id = _complaint_id
     ORDER BY is_primary DESC, created_at ASC LIMIT 1;
  END IF;

  -- ---- contact preference ----
  IF v_contact IS NOT NULL AND jsonb_typeof(v_contact) = 'object' THEN
    INSERT INTO public.complaint_contact_preferences (
      complaint_id, preferred_method, alternative_method, email, phone,
      postal_address_line1, postal_address_line2, city, region, postal_code, country,
      preferred_language, accessibility_needs, safe_contact_instructions, information_source
    ) VALUES (
      _complaint_id,
      lower(coalesce(NULLIF(v_contact->>'preferred_method',''),'email')),
      NULLIF(lower(coalesce(v_contact->>'alternative_method','')),''),
      NULLIF(btrim(lower(coalesce(v_contact->>'email',''))),''),
      NULLIF(btrim(coalesce(v_contact->>'phone','')),''),
      NULLIF(btrim(coalesce(v_contact->>'postal_address_line1','')),''),
      NULLIF(btrim(coalesce(v_contact->>'postal_address_line2','')),''),
      NULLIF(btrim(coalesce(v_contact->>'city','')),''),
      NULLIF(btrim(coalesce(v_contact->>'region','')),''),
      NULLIF(btrim(coalesce(v_contact->>'postal_code','')),''),
      NULLIF(btrim(coalesce(v_contact->>'country','')),''),
      coalesce(NULLIF(btrim(coalesce(v_contact->>'preferred_language','')),''),'English'),
      NULLIF(btrim(coalesce(v_contact->>'accessibility_needs','')),''),
      NULLIF(btrim(coalesce(v_contact->>'safe_contact_instructions','')),''),
      v_source
    )
    ON CONFLICT (complaint_id) DO NOTHING;
  END IF;

  -- ---- self-declared support / vulnerability ----
  IF v_support IS NOT NULL AND jsonb_typeof(v_support) = 'object'
     AND coalesce((v_support->>'support_required')::boolean,false) THEN
    INSERT INTO public.complaint_vulnerability_assessments (
      complaint_id, source, support_required, categories, consumer_notes, staff_review_state
    ) VALUES (
      _complaint_id,
      CASE WHEN v_source = 'staff_entered' THEN 'staff_assessed' ELSE 'self_declared' END,
      true,
      coalesce((SELECT array_agg(x) FROM jsonb_array_elements_text(coalesce(v_support->'categories','[]'::jsonb)) x), '{}'),
      NULLIF(btrim(coalesce(v_support->>'consumer_notes','')),''),
      'pending'
    );
  END IF;

  -- ---- structured intake details ----
  IF v_details IS NOT NULL AND jsonb_typeof(v_details) = 'object' THEN
    INSERT INTO public.complaint_intake_details (
      complaint_id, sector_id, product_id, product_family, product_other, service_description,
      channel_id, channel_code, channel_other, customer_segment,
      incident_date, incident_date_to, is_ongoing, location, transaction_reference,
      amount_involved, currency, amount_disputed, claimed_loss, continuing_loss,
      urgent_funds_access, suspected_fraud,
      raised_with_entity, entity_complaint_reference, raised_with_entity_date,
      raised_with_entity_channel, acknowledgement_received, final_response_received,
      final_response_date, outcome_offered, redress_offered, redress_offered_amount,
      redress_accepted, still_dissatisfied_reason,
      desired_outcomes, desired_outcome_other, desired_amount,
      declaration_accepted, privacy_notice_version, privacy_notice_acknowledged,
      respondent_contact_permitted, information_sharing_acknowledged, declared_at
    ) VALUES (
      _complaint_id,
      NULLIF(v_details->>'sector_id','')::uuid,
      NULLIF(v_details->>'product_id','')::uuid,
      NULLIF(btrim(coalesce(v_details->>'product_family','')),''),
      NULLIF(btrim(coalesce(v_details->>'product_other','')),''),
      NULLIF(btrim(coalesce(v_details->>'service_description','')),''),
      NULLIF(v_details->>'channel_id','')::uuid,
      NULLIF(btrim(coalesce(v_details->>'channel_code','')),''),
      NULLIF(btrim(coalesce(v_details->>'channel_other','')),''),
      NULLIF(btrim(coalesce(v_details->>'customer_segment','')),''),
      NULLIF(v_details->>'incident_date','')::date,
      NULLIF(v_details->>'incident_date_to','')::date,
      coalesce((v_details->>'is_ongoing')::boolean,false),
      NULLIF(btrim(coalesce(v_details->>'location','')),''),
      NULLIF(btrim(coalesce(v_details->>'transaction_reference','')),''),
      NULLIF(v_details->>'amount_involved','')::numeric,
      coalesce(NULLIF(v_details->>'currency',''),'XCD'),
      NULLIF(v_details->>'amount_disputed','')::numeric,
      NULLIF(v_details->>'claimed_loss','')::numeric,
      coalesce((v_details->>'continuing_loss')::boolean,false),
      coalesce((v_details->>'urgent_funds_access')::boolean,false),
      coalesce((v_details->>'suspected_fraud')::boolean,false),
      coalesce((v_details->>'raised_with_entity')::boolean,false),
      NULLIF(btrim(coalesce(v_details->>'entity_complaint_reference','')),''),
      NULLIF(v_details->>'raised_with_entity_date','')::date,
      NULLIF(btrim(coalesce(v_details->>'raised_with_entity_channel','')),''),
      (v_details->>'acknowledgement_received')::boolean,
      (v_details->>'final_response_received')::boolean,
      NULLIF(v_details->>'final_response_date','')::date,
      NULLIF(btrim(coalesce(v_details->>'outcome_offered','')),''),
      NULLIF(btrim(coalesce(v_details->>'redress_offered','')),''),
      NULLIF(v_details->>'redress_offered_amount','')::numeric,
      (v_details->>'redress_accepted')::boolean,
      NULLIF(btrim(coalesce(v_details->>'still_dissatisfied_reason','')),''),
      coalesce((SELECT array_agg(x) FROM jsonb_array_elements_text(coalesce(v_details->'desired_outcomes','[]'::jsonb)) x), '{}'),
      NULLIF(btrim(coalesce(v_details->>'desired_outcome_other','')),''),
      NULLIF(v_details->>'desired_amount','')::numeric,
      coalesce((v_details->>'declaration_accepted')::boolean,false),
      coalesce(NULLIF(v_details->>'privacy_notice_version',''), v_cfg.privacy_notice_version),
      coalesce((v_details->>'privacy_notice_acknowledged')::boolean,false),
      (v_details->>'respondent_contact_permitted')::boolean,
      coalesce((v_details->>'information_sharing_acknowledged')::boolean,false),
      now()
    )
    ON CONFLICT (complaint_id) DO NOTHING;
  END IF;

  -- ---- regulator routing (config-driven, never hard-coded) ----
  SELECT regulator_id INTO v_reg FROM public.complaints WHERE id = _complaint_id;
  IF v_reg IS NULL AND v_primary_licensee IS NOT NULL THEN
    SELECT coalesce(l.lead_regulator_id, l.alternate_regulator_id)
      INTO v_reg FROM public.licensees l WHERE l.id = v_primary_licensee;
  END IF;
  IF v_reg IS NULL THEN
    v_reg := v_cfg.default_intake_regulator_id;
  END IF;
  IF v_reg IS NOT NULL THEN
    UPDATE public.complaints SET regulator_id = v_reg WHERE id = _complaint_id AND regulator_id IS NULL;
  END IF;

  -- ---- compatibility: keep legacy inline columns aligned with canonical records ----
  UPDATE public.complaints c SET
    licensee_id = coalesce(c.licensee_id, v_primary_licensee),
    license_holder_id = coalesce(c.license_holder_id, v_primary_licensee),
    complainant_name = coalesce(c.complainant_name, (
      SELECT coalesce(p.full_name, p.business_name) FROM public.complaint_parties p
       WHERE p.complaint_id = _complaint_id ORDER BY p.is_primary_contact DESC, p.created_at LIMIT 1)),
    complainant_phone = coalesce(c.complainant_phone, (
      SELECT cp.phone FROM public.complaint_contact_preferences cp WHERE cp.complaint_id = _complaint_id)),
    email = coalesce(c.email, (
      SELECT cp.email FROM public.complaint_contact_preferences cp WHERE cp.complaint_id = _complaint_id)),
    preferred_contact_method = coalesce(c.preferred_contact_method, (
      SELECT cp.preferred_method FROM public.complaint_contact_preferences cp WHERE cp.complaint_id = _complaint_id)),
    incident_date = coalesce(c.incident_date, (
      SELECT d.incident_date FROM public.complaint_intake_details d WHERE d.complaint_id = _complaint_id)),
    product_id = coalesce(c.product_id, (
      SELECT d.product_id FROM public.complaint_intake_details d WHERE d.complaint_id = _complaint_id)),
    channel_id = coalesce(c.channel_id, (
      SELECT d.channel_id FROM public.complaint_intake_details d WHERE d.complaint_id = _complaint_id)),
    vulnerability_indicator = c.vulnerability_indicator OR EXISTS (
      SELECT 1 FROM public.complaint_vulnerability_assessments v
       WHERE v.complaint_id = _complaint_id AND v.support_required)
  WHERE c.id = _complaint_id;

  -- ---- jurisdiction scaffold: always PENDING_ASSESSMENT at intake ----
  INSERT INTO public.complaint_jurisdiction_assessments (complaint_id, status, regulator_id, routing_basis)
  VALUES (_complaint_id, 'PENDING_ASSESSMENT', v_reg,
    CASE WHEN v_primary_licensee IS NOT NULL THEN 'matched_respondent'
         WHEN v_reg IS NOT NULL THEN 'configured_intake_authority'
         ELSE 'unrouted_pending_assessment' END)
  ON CONFLICT (complaint_id) DO NOTHING;

  -- ---- tracking credential (returned once) ----
  IF NOT EXISTS (SELECT 1 FROM public.complaint_tracking_credentials WHERE complaint_id = _complaint_id) THEN
    v_code := upper(encode(extensions.gen_random_bytes(6),'hex'));
    v_code_hash := encode(extensions.digest(v_code || ':' || _complaint_id::text, 'sha256'),'hex');
    INSERT INTO public.complaint_tracking_credentials (complaint_id, code_hash, code_hint, expires_at)
    VALUES (_complaint_id, v_code_hash, right(v_code,4),
      CASE WHEN v_cfg.tracking_code_ttl_days IS NOT NULL
           THEN now() + make_interval(days => v_cfg.tracking_code_ttl_days) END);
  END IF;

  RETURN jsonb_build_object(
    'tracking_access_code', v_code,
    'regulator_id', v_reg,
    'primary_licensee_id', v_primary_licensee,
    'primary_respondent_name', v_primary_name
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.complaint_record_closure_review(_complaint_id uuid, _decision text, _resolution_summary text DEFAULT NULL::text, _rationale text DEFAULT NULL::text, _outcome_category text DEFAULT NULL::text, _final_communication_ref text DEFAULT NULL::text, _evidence_complete boolean DEFAULT false, _qa_required boolean DEFAULT false, _reviewer_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_id uuid;
BEGIN
  PERFORM public.complaint_scope_require(_complaint_id);
  IF NOT public.has_complaint_perm(auth.uid(),'edit') THEN
    RAISE EXCEPTION 'not authorised' USING ERRCODE = '42501';
  END IF;
  IF _decision NOT IN ('closure_proposed','closed') THEN
    RAISE EXCEPTION 'invalid decision %', _decision USING ERRCODE = '22023';
  END IF;
  IF _decision IN ('closure_proposed','closed') THEN
    IF COALESCE(btrim(_resolution_summary),'') = '' THEN
      RAISE EXCEPTION 'resolution summary is required' USING ERRCODE = '22023';
    END IF;
    IF COALESCE(length(btrim(_rationale)),0) < 10 THEN
      RAISE EXCEPTION 'rationale of at least 10 characters is required' USING ERRCODE = '22023';
    END IF;
    IF COALESCE(btrim(_outcome_category),'') = '' THEN
      RAISE EXCEPTION 'outcome category is required' USING ERRCODE = '22023';
    END IF;
    IF NOT COALESCE(_evidence_complete,false) THEN
      RAISE EXCEPTION 'evidence completeness must be confirmed' USING ERRCODE = '22023';
    END IF;
  END IF;
  IF _decision = 'qa_returned' AND COALESCE(length(btrim(_rationale)),0) < 10 THEN
    RAISE EXCEPTION 'return reason of at least 10 characters is required' USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.complaint_closure_reviews(
    complaint_id, stage, decision, resolution_summary, rationale, outcome_category,
    final_communication_ref, evidence_complete, qa_required, reviewer_id)
  VALUES (_complaint_id,
          CASE WHEN _decision LIKE 'qa_%' THEN 'qa' ELSE 'closure' END,
          _decision, _resolution_summary, _rationale, _outcome_category,
          _final_communication_ref, COALESCE(_evidence_complete,false),
          COALESCE(_qa_required,false), _reviewer_id)
  RETURNING id INTO v_id;
  RETURN v_id;
END $function$;

CREATE OR REPLACE FUNCTION public.complaint_rfi_approve(p_rfi_id uuid, p_notes text DEFAULT NULL::text, p_due_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_rec record;
  v_questions integer;
  v_due timestamptz;
BEGIN
  PERFORM public.complaint_scope_require(public.complaint_id_for('rfi', p_rfi_id));
  SELECT * INTO v_rec FROM public.complaint_rfis WHERE id = p_rfi_id;
  IF v_rec.id IS NULL THEN RAISE EXCEPTION 'rfi_not_found'; END IF;
  IF NOT public.can_approve_complaint_rfi(auth.uid()) THEN
    RAISE EXCEPTION 'not_authorised_to_approve_complaint_rfi';
  END IF;
  IF v_rec.approval_state <> 'pending_approval' THEN
    RAISE EXCEPTION 'rfi_not_pending_approval';
  END IF;

  SELECT count(*) INTO v_questions FROM public.complaint_rfi_items WHERE rfi_id = p_rfi_id;
  IF v_questions = 0 THEN RAISE EXCEPTION 'at_least_one_question_required'; END IF;

  v_due := COALESCE(p_due_at, v_rec.due_at);

  UPDATE public.complaint_rfis
  SET approval_state = 'dispatched',
      status = 'open',
      due_at = v_due,
      approved_at = now(),
      approved_by = auth.uid(),
      approval_notes = NULLIF(btrim(coalesce(p_notes,'')), ''),
      rejection_reason = NULL,
      dispatched_at = now(),
      raised_at = now()
  WHERE id = p_rfi_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (auth.uid(), 'complaint.rfi_approved', 'complaint', v_rec.complaint_id,
          jsonb_build_object('rfi_id', p_rfi_id, 'notes', p_notes, 'due_at', v_due,
                             'nominated_approver_id', v_rec.approver_id,
                             'acted_as_nominee', v_rec.approver_id IS NOT DISTINCT FROM auth.uid()),
          jsonb_build_object('licensee_id', v_rec.licensee_id));

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (auth.uid(), 'complaint.rfi_dispatched', 'complaint', v_rec.complaint_id,
          jsonb_build_object('rfi_id', p_rfi_id, 'questions', v_questions, 'due_at', v_due,
                             'recipient_licensee_id', v_rec.licensee_id, 'dispatched_at', now()),
          jsonb_build_object('licensee_id', v_rec.licensee_id));

  RETURN jsonb_build_object('ok', true, 'questions', v_questions,
                            'licensee_id', v_rec.licensee_id,
                            'complaint_id', v_rec.complaint_id, 'due_at', v_due);
END;
$function$;

CREATE OR REPLACE FUNCTION public.complaint_rfi_cancel(p_rfi_id uuid, p_reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_complaint uuid;
BEGIN
  PERFORM public.complaint_scope_require(public.complaint_id_for('rfi', p_rfi_id));
  IF NOT (public.is_super_admin(auth.uid()) OR public.has_complaint_perm(auth.uid(), 'edit')) THEN
    RAISE EXCEPTION 'not_authorised';
  END IF;

  IF btrim(coalesce(p_reason,'')) = '' THEN
    RAISE EXCEPTION 'reason_required';
  END IF;

  SELECT complaint_id INTO v_complaint FROM public.complaint_rfis WHERE id = p_rfi_id;
  IF v_complaint IS NULL THEN RAISE EXCEPTION 'rfi_not_found'; END IF;

  UPDATE public.complaint_rfis
  SET status = 'cancelled', closure_notes = btrim(p_reason),
      closed_by = auth.uid(), closed_at = now()
  WHERE id = p_rfi_id AND status IN ('draft','open','submitted');

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (auth.uid(), 'complaint.rfi_cancelled', 'complaint', v_complaint,
          jsonb_build_object('rfi_id', p_rfi_id, 'reason', btrim(p_reason)));
END;
$function$;

CREATE OR REPLACE FUNCTION public.complaint_rfi_close(p_rfi_id uuid, p_notes text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_complaint uuid;
BEGIN
  PERFORM public.complaint_scope_require(public.complaint_id_for('rfi', p_rfi_id));
  IF NOT (public.is_super_admin(auth.uid()) OR public.has_complaint_perm(auth.uid(), 'edit')) THEN
    RAISE EXCEPTION 'not_authorised';
  END IF;

  SELECT complaint_id INTO v_complaint FROM public.complaint_rfis WHERE id = p_rfi_id;
  IF v_complaint IS NULL THEN RAISE EXCEPTION 'rfi_not_found'; END IF;

  UPDATE public.complaint_rfis
  SET status = 'closed', closure_notes = NULLIF(btrim(coalesce(p_notes,'')), ''),
      closed_by = auth.uid(), closed_at = now()
  WHERE id = p_rfi_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (auth.uid(), 'complaint.rfi_closed', 'complaint', v_complaint,
          jsonb_build_object('rfi_id', p_rfi_id, 'notes', p_notes));
END;
$function$;

CREATE OR REPLACE FUNCTION public.complaint_rfi_reject(p_rfi_id uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_rec record;
BEGIN
  PERFORM public.complaint_scope_require(public.complaint_id_for('rfi', p_rfi_id));
  SELECT * INTO v_rec FROM public.complaint_rfis WHERE id = p_rfi_id;
  IF v_rec.id IS NULL THEN RAISE EXCEPTION 'rfi_not_found'; END IF;
  IF NOT public.can_approve_complaint_rfi(auth.uid()) THEN
    RAISE EXCEPTION 'not_authorised_to_approve_complaint_rfi';
  END IF;
  IF v_rec.approval_state <> 'pending_approval' THEN
    RAISE EXCEPTION 'rfi_not_pending_approval';
  END IF;
  IF btrim(coalesce(p_reason,'')) = '' THEN
    RAISE EXCEPTION 'rejection_reason_required';
  END IF;

  UPDATE public.complaint_rfis
  SET approval_state = 'rejected',
      rejection_reason = btrim(p_reason),
      approved_at = NULL,
      approved_by = NULL
  WHERE id = p_rfi_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (auth.uid(), 'complaint.rfi_rejected', 'complaint', v_rec.complaint_id,
          jsonb_build_object('rfi_id', p_rfi_id, 'reason', btrim(p_reason)),
          jsonb_build_object('licensee_id', v_rec.licensee_id));

  RETURN jsonb_build_object('ok', true, 'drafter_id', v_rec.raised_by,
                            'complaint_id', v_rec.complaint_id);
END;
$function$;

CREATE OR REPLACE FUNCTION public.complaint_rfi_submit_for_approval(p_rfi_id uuid, p_approver_id uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_rec record;
BEGIN
  PERFORM public.complaint_scope_require(public.complaint_id_for('rfi', p_rfi_id));
  SELECT * INTO v_rec FROM public.complaint_rfis WHERE id = p_rfi_id;
  IF v_rec.id IS NULL THEN RAISE EXCEPTION 'rfi_not_found'; END IF;
  IF v_rec.approval_state NOT IN ('draft','rejected') THEN
    RAISE EXCEPTION 'rfi_not_in_draft_state';
  END IF;
  IF NOT (
    public.is_super_admin(auth.uid())
    OR (public.has_complaint_perm(auth.uid(), 'edit')
        AND (v_rec.raised_by = auth.uid() OR public.can_approve_complaint_rfi(auth.uid())))
  ) THEN
    RAISE EXCEPTION 'not_authorised';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.complaint_rfi_items WHERE rfi_id = p_rfi_id) THEN
    RAISE EXCEPTION 'at_least_one_question_required';
  END IF;

  UPDATE public.complaint_rfis
  SET approval_state = 'pending_approval',
      approver_id = COALESCE(p_approver_id, approver_id),
      submitted_for_approval_at = now(),
      submitted_for_approval_by = auth.uid(),
      rejection_reason = NULL
  WHERE id = p_rfi_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (auth.uid(), 'complaint.rfi_approval_requested', 'complaint', v_rec.complaint_id,
          jsonb_build_object('rfi_id', p_rfi_id,
                             'approver_id', COALESCE(p_approver_id, v_rec.approver_id),
                             'nominated', p_approver_id IS NOT NULL),
          jsonb_build_object('licensee_id', v_rec.licensee_id));
END;
$function$;

CREATE OR REPLACE FUNCTION public.complaint_rfi_update_draft(p_rfi_id uuid, p_summary text, p_due_at timestamp with time zone, p_items jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_rec record;
  v_before jsonb;
  v_after jsonb;
  v_item jsonb;
  v_ord integer := 0;
BEGIN
  PERFORM public.complaint_scope_require(public.complaint_id_for('rfi', p_rfi_id));
  SELECT * INTO v_rec FROM public.complaint_rfis WHERE id = p_rfi_id;
  IF v_rec.id IS NULL THEN RAISE EXCEPTION 'rfi_not_found'; END IF;
  IF v_rec.approval_state NOT IN ('draft','pending_approval','rejected') THEN
    RAISE EXCEPTION 'rfi_already_dispatched';
  END IF;
  IF NOT (
    public.is_super_admin(auth.uid())
    OR public.can_approve_complaint_rfi(auth.uid())
    OR (v_rec.raised_by = auth.uid() AND public.has_complaint_perm(auth.uid(), 'edit'))
  ) THEN
    RAISE EXCEPTION 'not_authorised';
  END IF;
  IF p_items IS NULL OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'at_least_one_question_required';
  END IF;

  SELECT jsonb_build_object(
           'summary', v_rec.summary,
           'due_at', v_rec.due_at,
           'items', COALESCE(jsonb_agg(jsonb_build_object(
             'ordinal', i.ordinal, 'prompt', i.prompt,
             'question_type', i.question_type, 'required', i.required)
             ORDER BY i.ordinal), '[]'::jsonb))
    INTO v_before
  FROM public.complaint_rfi_items i WHERE i.rfi_id = p_rfi_id;

  DELETE FROM public.complaint_rfi_items WHERE rfi_id = p_rfi_id;

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
    v_ord := v_ord + 1;
    IF btrim(coalesce(v_item->>'prompt','')) = '' THEN
      RAISE EXCEPTION 'question_prompt_required';
    END IF;
    INSERT INTO public.complaint_rfi_items (rfi_id, ordinal, prompt, question_type, required)
    VALUES (p_rfi_id, v_ord, btrim(v_item->>'prompt'),
            coalesce(NULLIF(v_item->>'question_type',''), 'text'),
            coalesce((v_item->>'required')::boolean, true));
  END LOOP;

  UPDATE public.complaint_rfis
  SET summary = NULLIF(btrim(coalesce(p_summary,'')), ''),
      due_at = p_due_at
  WHERE id = p_rfi_id;

  SELECT jsonb_build_object(
           'summary', NULLIF(btrim(coalesce(p_summary,'')), ''),
           'due_at', p_due_at,
           'items', COALESCE(jsonb_agg(jsonb_build_object(
             'ordinal', i.ordinal, 'prompt', i.prompt,
             'question_type', i.question_type, 'required', i.required)
             ORDER BY i.ordinal), '[]'::jsonb))
    INTO v_after
  FROM public.complaint_rfi_items i WHERE i.rfi_id = p_rfi_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value, metadata)
  VALUES (auth.uid(), 'complaint.rfi_modified', 'complaint', v_rec.complaint_id,
          v_before, v_after,
          jsonb_build_object('rfi_id', p_rfi_id, 'licensee_id', v_rec.licensee_id,
                             'modified_by_approver', public.can_approve_complaint_rfi(auth.uid())));
END;
$function$;

CREATE OR REPLACE FUNCTION public.complaint_rfi_return_item(p_item_id uuid, p_reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_rfi uuid;
  v_complaint uuid;
BEGIN
  PERFORM public.complaint_scope_require(public.complaint_id_for('rfi_item', p_item_id));
  IF NOT (public.is_super_admin(auth.uid()) OR public.has_complaint_perm(auth.uid(), 'edit')) THEN
    RAISE EXCEPTION 'not_authorised';
  END IF;
  IF btrim(coalesce(p_reason,'')) = '' THEN
    RAISE EXCEPTION 'clarification_reason_required';
  END IF;

  SELECT i.rfi_id, r.complaint_id INTO v_rfi, v_complaint
  FROM public.complaint_rfi_items i
  JOIN public.complaint_rfis r ON r.id = i.rfi_id
  WHERE i.id = p_item_id;
  IF v_rfi IS NULL THEN RAISE EXCEPTION 'rfi_item_not_found'; END IF;

  UPDATE public.complaint_rfi_items
  SET response_status = 'returned', returned_reason = btrim(p_reason)
  WHERE id = p_item_id;

  UPDATE public.complaint_rfis
  SET status = 'open', submitted_at = NULL, submitted_by = NULL
  WHERE id = v_rfi AND status = 'submitted';

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
  VALUES (auth.uid(), 'complaint.rfi_item_returned', 'complaint', v_complaint,
          jsonb_build_object('rfi_id', v_rfi, 'item_id', p_item_id, 'reason', btrim(p_reason)));
END;
$function$;

CREATE OR REPLACE FUNCTION public.mc02_complaint_guard(_complaint_id uuid, _action text)
 RETURNS complaints
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); c public.complaints;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  SELECT * INTO c FROM public.complaints WHERE id = _complaint_id;
  IF c.id IS NULL THEN RAISE EXCEPTION 'Complaint not found' USING ERRCODE = 'P0002'; END IF;
  IF NOT public.has_complaint_perm(v_uid, _action) THEN
    RAISE EXCEPTION 'not_authorized: complaint_management.%', _action USING ERRCODE = '42501';
  END IF;
  IF NOT public.is_super_admin(v_uid) THEN
    IF NOT public.regulatory_scope_allows(v_uid, 'complaint_management', _action,
             c.regulator_id, NULL::uuid, NULL::uuid, c.licensee_id, NULL::uuid) THEN
      RAISE EXCEPTION 'not_authorized: outside regulatory scope for this complaint' USING ERRCODE = '42501';
    END IF;
  END IF;
  IF NOT public.is_super_admin(v_uid)
     AND NOT public.complaint_read_within_portfolio(v_uid, c.regulator_id, c.licensee_id) THEN
    RAISE EXCEPTION 'not_authorized: outside regulatory scope for this complaint' USING ERRCODE = '42501';
  END IF;
  RETURN c;
END;
$function$;

CREATE OR REPLACE FUNCTION public.complaint_triage_inputs(_complaint_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'complaint_id', c.id,
    'complaint_type_id', c.complaint_type_id,
    'conduct_risk_category_id', c.conduct_risk_category_id,
    'product_id', c.product_id,
    'channel_id', c.channel_id,
    'customer_type', c.customer_type,
    'incident_date', c.incident_date,
    'intake_source', c.intake_source,
    'repeat_complaint_count', c.repeat_complaint_count,
    'vulnerability_self_declared', COALESCE(v.support_required, c.vulnerability_indicator, false),
    'vulnerability_staff_confirmed', v.staff_support_required,
    'respondent_match_state', (SELECT r.match_state FROM public.complaint_respondents r
                                WHERE r.complaint_id = c.id ORDER BY r.is_primary DESC LIMIT 1),
    'respondent_regulated', (SELECT r.licensee_id IS NOT NULL FROM public.complaint_respondents r
                                WHERE r.complaint_id = c.id ORDER BY r.is_primary DESC LIMIT 1),
    'customer_segment', d.customer_segment,
    'claimed_loss', d.claimed_loss,
    'amount_disputed', d.amount_disputed,
    'continuing_loss', d.continuing_loss,
    'urgent_funds_access', d.urgent_funds_access,
    'suspected_fraud', d.suspected_fraud,
    'raised_with_entity', d.raised_with_entity,
    'final_response_received', d.final_response_received,
    'duplicate_cluster', EXISTS (SELECT 1 FROM public.complaint_duplicate_pairs p
                                  WHERE p.primary_complaint_id = c.id OR p.candidate_complaint_id = c.id),
    'open_alerts', (SELECT count(*) FROM public.conduct_alerts a
                     WHERE a.licensee_id = c.licensee_id AND a.status IN ('open','acknowledged')),
    'captured_at', now()
  )
  FROM public.complaints c
  LEFT JOIN public.complaint_vulnerability_assessments v ON v.complaint_id = c.id
  LEFT JOIN public.complaint_intake_details d ON d.complaint_id = c.id
  WHERE c.id = _complaint_id AND public.complaint_child_row_allowed(c.id);
$function$;

CREATE OR REPLACE FUNCTION public.complaints_analytics(_filters jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_is_internal boolean; v_result jsonb;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  v_is_internal := public.has_complaint_perm(v_uid,'view_all') OR public.has_complaint_perm(v_uid,'triage');
  IF NOT v_is_internal THEN RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501'; END IF;

  WITH scope AS (
    SELECT c.*, public.complaint_sla_status(c.created_at,c.sla_due_at,c.sla_days,c.resolved_at) AS sla_status
      FROM public.complaints c
     WHERE (public.is_super_admin(v_uid) OR public.complaint_read_within_portfolio(v_uid, c.regulator_id, c.licensee_id))
       AND (NULLIF(_filters->>'date_from','') IS NULL OR c.created_at >= (_filters->>'date_from')::timestamptz)
       AND (NULLIF(_filters->>'date_to','')   IS NULL OR c.created_at <= (_filters->>'date_to')::timestamptz)
       AND (NULLIF(_filters->>'regulator_id','') IS NULL OR c.regulator_id = (_filters->>'regulator_id')::uuid)
       AND (NULLIF(_filters->>'severity','') IS NULL OR c.severity = _filters->>'severity')
       AND (NULLIF(_filters->>'complaint_type_id','') IS NULL OR c.complaint_type_id = (_filters->>'complaint_type_id')::uuid)
  )
  SELECT jsonb_build_object(
    'total', (SELECT count(*) FROM scope),
    'open', (SELECT count(*) FROM scope WHERE status IN ('submitted','under_investigation')),
    'resolved_or_closed', (SELECT count(*) FROM scope WHERE status IN ('resolved','closed')),
    'avg_resolve_hours', (SELECT COALESCE(ROUND(EXTRACT(EPOCH FROM AVG(resolved_at-created_at))/3600.0,1),0) FROM scope WHERE resolved_at IS NOT NULL),
    'breached', (SELECT count(*) FROM scope WHERE sla_status='breached'),
    'at_risk',  (SELECT count(*) FROM scope WHERE sla_status='at_risk'),
    'on_track', (SELECT count(*) FROM scope WHERE sla_status='on_track'),
    'by_status',   (SELECT COALESCE(jsonb_object_agg(status,cnt),'{}'::jsonb) FROM (SELECT status,count(*) cnt FROM scope GROUP BY status) s),
    'by_severity', (SELECT COALESCE(jsonb_object_agg(severity,cnt),'{}'::jsonb) FROM (SELECT severity,count(*) cnt FROM scope GROUP BY severity) s),
    'by_type', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('type_id',complaint_type_id,'name',name,'count',cnt) ORDER BY cnt DESC),'[]'::jsonb)
        FROM (SELECT s.complaint_type_id,t.name,count(*) cnt FROM scope s LEFT JOIN public.complaint_types t ON t.id=s.complaint_type_id GROUP BY s.complaint_type_id,t.name) x
    ),
    'trend', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('day',day,'count',cnt) ORDER BY day),'[]'::jsonb)
        FROM (SELECT date_trunc('day',created_at)::date AS day,count(*) cnt FROM scope GROUP BY 1) d
    )
  ) INTO v_result;
  RETURN v_result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.complaints_dashboard_counts(_scope jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_is_internal boolean;
  v_result jsonb;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  v_is_internal := public.has_complaint_perm(v_uid,'view_all') OR public.has_complaint_perm(v_uid,'triage');
  IF NOT v_is_internal THEN RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501'; END IF;

  WITH scope AS (
    SELECT c.*, public.complaint_sla_status(c.created_at,c.sla_due_at,c.sla_days,c.resolved_at) AS sla_status
      FROM public.complaints c
     WHERE (public.is_super_admin(v_uid) OR public.complaint_read_within_portfolio(v_uid, c.regulator_id, c.licensee_id))
       AND (NULLIF(_scope->>'regulator_id','') IS NULL OR c.regulator_id = (_scope->>'regulator_id')::uuid)
       AND (NULLIF(_scope->>'licensee_id','') IS NULL OR c.licensee_id = (_scope->>'licensee_id')::uuid)
       AND (NULLIF(_scope->>'date_from','') IS NULL OR c.created_at >= (_scope->>'date_from')::timestamptz)
       AND (NULLIF(_scope->>'date_to','')   IS NULL OR c.created_at <= (_scope->>'date_to')::timestamptz)
  )
  SELECT jsonb_build_object(
    'total', (SELECT count(*) FROM scope),
    'open',  (SELECT count(*) FROM scope WHERE status NOT IN ('closed','resolved')),
    'critical', (SELECT count(*) FROM scope WHERE severity = 'critical'),
    'under_investigation', (SELECT count(*) FROM scope WHERE status = 'under_investigation'),
    'closed', (SELECT count(*) FROM scope WHERE status IN ('closed','resolved')),
    'breached', (SELECT count(*) FROM scope WHERE sla_status = 'breached'),
    'by_licensee', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('licensee_id',licensee_id,'count',cnt) ORDER BY cnt DESC), '[]'::jsonb)
        FROM (SELECT licensee_id, count(*) cnt FROM scope WHERE licensee_id IS NOT NULL GROUP BY licensee_id LIMIT 20) s
    ),
    'trend', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('day', d::text, 'count', cnt) ORDER BY d), '[]'::jsonb)
        FROM (
          SELECT date_trunc('day', created_at)::date d, count(*) cnt
            FROM scope
           WHERE created_at >= now() - interval '90 days'
           GROUP BY 1
        ) s
    )
  ) INTO v_result;

  RETURN v_result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.complaint_intake_queue(_filters jsonb DEFAULT '{}'::jsonb, _page integer DEFAULT 1, _page_size integer DEFAULT 25, _search text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_rows jsonb; v_total bigint;
        v_limit int := LEAST(GREATEST(COALESCE(_page_size,25),1),200);
        v_offset int := (GREATEST(COALESCE(_page,1),1) - 1) * LEAST(GREATEST(COALESCE(_page_size,25),1),200);
BEGIN
  IF v_uid IS NULL OR NOT public.has_complaint_perm(v_uid,'view') THEN
    RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501';
  END IF;

  WITH base AS (
    SELECT c.id, c.complaint_number, c.created_at, c.subject, c.status,
           c.complainant_name, c.priority, c.consumer_harm, c.conduct_risk_level,
           c.systemic_potential, c.intake_source, c.sla_due_at, c.investigator_id,
           c.regulator_id, c.licensee_id, c.triage_confirmation_status,
           COALESCE(a.status,'PENDING_ASSESSMENT') AS jurisdiction_status,
           a.decision_outcome,
           r.legal_name AS respondent_name, r.trading_name AS respondent_trading_name,
           r.match_state AS respondent_match_state,
           (r.licensee_id IS NOT NULL) AS respondent_regulated,
           p.name AS product_name,
           COALESCE(v.support_required,false) AS support_declared,
           COALESCE(v.staff_review_state,'pending') AS support_review_state,
           prof.full_name AS assigned_officer,
           EXTRACT(day FROM now() - c.created_at)::int AS age_days
    FROM public.complaints c
    LEFT JOIN public.complaint_jurisdiction_assessments a ON a.complaint_id = c.id
    LEFT JOIN LATERAL (SELECT * FROM public.complaint_respondents x
                        WHERE x.complaint_id = c.id ORDER BY x.is_primary DESC LIMIT 1) r ON true
    LEFT JOIN public.conduct_products p ON p.id = c.product_id
    LEFT JOIN public.complaint_vulnerability_assessments v ON v.complaint_id = c.id
    LEFT JOIN public.profiles prof ON prof.id = c.investigator_id
    WHERE (public.is_super_admin(v_uid) OR public.complaint_read_within_portfolio(v_uid, c.regulator_id, c.licensee_id))
      AND (public.is_super_admin(v_uid) OR public.regulatory_scope_allows(
             v_uid,'complaint_management','view', c.regulator_id, NULL, NULL, c.licensee_id, NULL))
      AND (NULLIF(_filters->>'regulator_id','') IS NULL OR c.regulator_id = (_filters->>'regulator_id')::uuid)
      AND (NULLIF(_filters->>'assigned_officer','') IS NULL OR c.investigator_id = (_filters->>'assigned_officer')::uuid)
      AND (NULLIF(_filters->>'priority','') IS NULL OR c.priority = _filters->>'priority')
      AND (NULLIF(_filters->>'intake_source','') IS NULL OR c.intake_source = _filters->>'intake_source')
      AND (NULLIF(_filters->>'jurisdiction_status','') IS NULL
           OR COALESCE(a.status,'PENDING_ASSESSMENT') = _filters->>'jurisdiction_status')
      AND (NULLIF(_filters->>'respondent_match_state','') IS NULL
           OR upper(coalesce(r.match_state,'')) = upper(_filters->>'respondent_match_state'))
      AND (NULLIF(_filters->>'support_review_state','') IS NULL
           OR COALESCE(v.staff_review_state,'pending') = _filters->>'support_review_state')
      AND (NULLIF(_filters->>'min_age_days','') IS NULL
           OR c.created_at <= now() - ((_filters->>'min_age_days')::int || ' days')::interval)
      AND (COALESCE((_filters->>'support_declared')::boolean, false) = false OR COALESCE(v.support_required,false))
      AND (COALESCE((_filters->>'suspected_unauthorised')::boolean, false) = false
           OR upper(coalesce(r.match_state,'')) IN ('SUSPECTED_UNAUTHORISED','UNMATCHED','PENDING_MATCH'))
      AND (COALESCE((_filters->>'overdue_only')::boolean, false) = false
           OR (c.sla_due_at IS NOT NULL AND c.sla_due_at < now()))
      AND (NULLIF(_search,'') IS NULL
           OR c.complaint_number ILIKE '%'||_search||'%'
           OR c.subject ILIKE '%'||_search||'%'
           OR COALESCE(c.complainant_name,'') ILIKE '%'||_search||'%'
           OR COALESCE(r.legal_name,'') ILIKE '%'||_search||'%')
  )
  SELECT COALESCE(jsonb_agg(t ORDER BY t.created_at), '[]'::jsonb), (SELECT count(*) FROM base)
    INTO v_rows, v_total
  FROM (SELECT * FROM base ORDER BY created_at LIMIT v_limit OFFSET v_offset) t;

  RETURN jsonb_build_object('rows', v_rows, 'total', v_total, 'page', GREATEST(COALESCE(_page,1),1),
                            'page_size', v_limit);
END;
$function$;

CREATE OR REPLACE FUNCTION public.complaint_intake_queue_counts(_scope jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v jsonb; v_configured boolean;
BEGIN
  IF v_uid IS NULL OR NOT public.has_complaint_perm(v_uid,'view') THEN
    RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501';
  END IF;
  WITH base AS (
    SELECT c.id, c.priority, c.created_at, c.triage_confirmation_status,
           COALESCE(a.status,'PENDING_ASSESSMENT') AS jstatus, a.decision_outcome,
           upper(coalesce(r.match_state,'')) AS match_state,
           COALESCE(v2.support_required,false) AS support_declared,
           COALESCE(v2.staff_review_state,'pending') AS support_state,
           (public.complaint_jurisdiction_sla(c.regulator_id)
              ->> 'jurisdiction_assessment_days')::int AS target_days
    FROM public.complaints c
    LEFT JOIN public.complaint_jurisdiction_assessments a ON a.complaint_id = c.id
    LEFT JOIN LATERAL (SELECT x.* FROM public.complaint_respondents x
                        WHERE x.complaint_id = c.id ORDER BY x.is_primary DESC LIMIT 1) r ON true
    LEFT JOIN public.complaint_vulnerability_assessments v2 ON v2.complaint_id = c.id
    WHERE (public.is_super_admin(v_uid) OR public.complaint_read_within_portfolio(v_uid, c.regulator_id, c.licensee_id))
      AND (public.is_super_admin(v_uid) OR public.regulatory_scope_allows(
             v_uid,'complaint_management','view', c.regulator_id, NULL, NULL, c.licensee_id, NULL))
      AND (NULLIF(_scope->>'regulator_id','') IS NULL OR c.regulator_id = (_scope->>'regulator_id')::uuid)
  )
  SELECT jsonb_build_object(
    'awaiting_jurisdiction_assessment', count(*) FILTER (WHERE jstatus IN ('PENDING_ASSESSMENT','IN_ASSESSMENT')),
    'waiting_for_information', count(*) FILTER (WHERE jstatus = 'PENDING_INFORMATION'),
    'ready_for_triage', count(*) FILTER (WHERE jstatus = 'DECIDED'
        AND decision_outcome IN ('ACCEPTED','PARTIALLY_ACCEPTED')
        AND COALESCE(triage_confirmation_status,'PENDING') NOT IN ('CONFIRMED','OVERRIDDEN')),
    'p1_complaints', count(*) FILTER (WHERE priority = 'p1'),
    'support_reviews_pending', count(*) FILTER (WHERE support_declared AND support_state = 'pending'),
    'unmatched_respondents', count(*) FILTER (WHERE match_state IN ('UNMATCHED','PENDING_MATCH')),
    'suspected_unauthorised', count(*) FILTER (WHERE match_state = 'SUSPECTED_UNAUTHORISED'),
    'intermediary_respondents', count(*) FILTER (WHERE match_state = 'INTERMEDIARY'),
    'previously_regulated_respondents', count(*) FILTER (WHERE match_state = 'MATCHED_PREVIOUSLY_REGULATED'),
    -- Overdue exists ONLY where an operational target is configured.
    'overdue_jurisdiction_assessments', count(*) FILTER (
        WHERE jstatus IN ('PENDING_ASSESSMENT','IN_ASSESSMENT')
          AND target_days IS NOT NULL
          AND created_at < now() - (target_days || ' days')::interval),
    'overdue_target_configured', COALESCE(bool_or(target_days IS NOT NULL), false)
  ) INTO v FROM base;

  v_configured := COALESCE((v->>'overdue_target_configured')::boolean, false);
  RETURN COALESCE(v, '{}'::jsonb)
         || jsonb_build_object('overdue_basis',
              CASE WHEN v_configured THEN 'CONFIGURED_OPERATIONAL_TARGET' ELSE 'NOT_CONFIGURED' END);
END;
$function$;
