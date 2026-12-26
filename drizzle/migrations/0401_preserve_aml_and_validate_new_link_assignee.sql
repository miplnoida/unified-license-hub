CREATE OR REPLACE FUNCTION public.tg_correspondence_scope_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN

 IF TG_OP='INSERT' THEN
   IF lower(COALESCE(NEW.source_type,'')) LIKE 'aml%' OR public.activity_entry_is_aml(NEW.source_type,NEW.source_id::text) THEN

 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
  IF NEW.licensee_id IS NOT NULL AND public.is_internal_staff(auth.uid()) AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
   RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
  RETURN NEW;
 END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_in_scope(auth.uid(),OLD.id,true) THEN
  RAISE EXCEPTION 'This conversation belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_can_work(auth.uid(),OLD.id) THEN
  RAISE EXCEPTION 'Your access to conversations is read only.' USING ERRCODE='42501'; END IF;
 IF NEW.assigned_officer_id IS NOT NULL AND NEW.assigned_officer_id IS DISTINCT FROM OLD.assigned_officer_id
    AND NOT public.correspondence_staff_in_scope(NEW.assigned_officer_id,OLD.id,false) THEN
  RAISE EXCEPTION 'The chosen officer is not authorised for this institution. Choose an officer of its regulator.' USING ERRCODE='42501'; END IF;
 IF NEW.licensee_id IS NOT NULL AND NEW.licensee_id IS DISTINCT FROM OLD.licensee_id AND public.is_internal_staff(auth.uid())
    AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;

   END IF;
 ELSE
   IF lower(COALESCE(OLD.source_type,'')) LIKE 'aml%' OR lower(COALESCE(NEW.source_type,'')) LIKE 'aml%' OR public.activity_entry_is_aml(OLD.source_type,OLD.source_id::text) OR public.activity_entry_is_aml(NEW.source_type,NEW.source_id::text) THEN

 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
  IF NEW.licensee_id IS NOT NULL AND public.is_internal_staff(auth.uid()) AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
   RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
  RETURN NEW;
 END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_in_scope(auth.uid(),OLD.id,true) THEN
  RAISE EXCEPTION 'This conversation belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_can_work(auth.uid(),OLD.id) THEN
  RAISE EXCEPTION 'Your access to conversations is read only.' USING ERRCODE='42501'; END IF;
 IF NEW.assigned_officer_id IS NOT NULL AND NEW.assigned_officer_id IS DISTINCT FROM OLD.assigned_officer_id
    AND NOT public.correspondence_staff_in_scope(NEW.assigned_officer_id,OLD.id,false) THEN
  RAISE EXCEPTION 'The chosen officer is not authorised for this institution. Choose an officer of its regulator.' USING ERRCODE='42501'; END IF;
 IF NEW.licensee_id IS NOT NULL AND NEW.licensee_id IS DISTINCT FROM OLD.licensee_id AND public.is_internal_staff(auth.uid())
    AND NOT public.institution_in_scope(auth.uid(),NEW.licensee_id,'case') THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;

   END IF;
 END IF;
 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
  IF public.is_internal_staff(auth.uid()) AND (NEW.licensee_id IS NOT NULL OR NEW.source_id IS NOT NULL OR NEW.regulator_id IS NOT NULL) AND NOT public.correspondence_record_in_scope(auth.uid(),NEW.source_type,NEW.source_id,NEW.licensee_id,NEW.regulator_id) THEN
   RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
  RETURN NEW;
 END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_in_scope(auth.uid(),OLD.id,true) THEN
  RAISE EXCEPTION 'This conversation belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND NOT public.correspondence_staff_can_work(auth.uid(),OLD.id) THEN
  RAISE EXCEPTION 'Your access to conversations is read only.' USING ERRCODE='42501'; END IF;
 IF NEW.assigned_officer_id IS NOT NULL AND (NEW.assigned_officer_id IS DISTINCT FROM OLD.assigned_officer_id OR NEW.licensee_id IS DISTINCT FROM OLD.licensee_id OR NEW.source_id IS DISTINCT FROM OLD.source_id OR NEW.source_type IS DISTINCT FROM OLD.source_type OR NEW.regulator_id IS DISTINCT FROM OLD.regulator_id) AND NOT (CASE WHEN NEW.licensee_id IS NULL AND NEW.source_id IS NULL AND NEW.regulator_id IS NULL THEN COALESCE(public.sec_user_regulators(NEW.created_by,ARRAY['correspondence_management']) && public.sec_user_regulators(NEW.assigned_officer_id,ARRAY['correspondence_management']),false) ELSE public.correspondence_record_in_scope(NEW.assigned_officer_id,NEW.source_type,NEW.source_id,NEW.licensee_id,NEW.regulator_id) END) THEN
  RAISE EXCEPTION 'The chosen officer is not authorised for this institution. Choose an officer of its regulator.' USING ERRCODE='42501'; END IF;
 IF public.is_internal_staff(auth.uid()) AND (NEW.licensee_id IS DISTINCT FROM OLD.licensee_id OR NEW.source_id IS DISTINCT FROM OLD.source_id OR NEW.source_type IS DISTINCT FROM OLD.source_type OR NEW.regulator_id IS DISTINCT FROM OLD.regulator_id) AND NOT public.correspondence_record_in_scope(auth.uid(),NEW.source_type,NEW.source_id,NEW.licensee_id,NEW.regulator_id) THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END $function$;

CREATE OR REPLACE FUNCTION public.correspondence_staff_in_scope(_user uuid,_thread uuid,_personal boolean DEFAULT true)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT _user IS NOT NULL AND EXISTS(SELECT 1 FROM public.correspondence_threads t WHERE t.id=_thread AND (
 public.is_super_admin(_user)
 OR (_personal AND (t.assigned_officer_id=_user OR t.created_by=_user OR EXISTS(SELECT 1 FROM public.correspondence_thread_participants p WHERE p.thread_id=t.id AND p.user_id=_user AND p.is_internal)))
 OR CASE
 WHEN lower(COALESCE(t.source_type,'')) LIKE 'aml%' OR public.activity_entry_is_aml(t.source_type,t.source_id::text) THEN CASE WHEN t.licensee_id IS NOT NULL THEN public.institution_in_scope(_user,t.licensee_id,'case') WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(public.institution_staff_regulators(_user)) ELSE COALESCE(public.is_internal_staff(t.created_by) AND public.institution_staff_regulators(t.created_by) && public.institution_staff_regulators(_user),false) END
 WHEN lower(COALESCE(t.source_type,'')) IN ('application','applications') AND t.source_id IS NOT NULL THEN EXISTS(SELECT 1 FROM public.applications ap WHERE ap.id=t.source_id) AND public.application_within_responsibility(_user,t.source_id)
 WHEN t.source_id IS NOT NULL AND NULLIF(t.source_type,'') IS NOT NULL THEN public.staff_record_in_scope(_user,t.source_type,t.source_id::text)
 WHEN t.licensee_id IS NOT NULL THEN public.module_entity_in_scope(_user,t.licensee_id,ARRAY['correspondence_management'])
 WHEN t.regulator_id IS NOT NULL THEN t.regulator_id=ANY(public.sec_user_regulators(_user,ARRAY['correspondence_management']))
 ELSE COALESCE(public.is_internal_staff(t.created_by) AND public.sec_user_regulators(t.created_by,ARRAY['correspondence_management']) && public.sec_user_regulators(_user,ARRAY['correspondence_management']),false) END));
$$;
CREATE OR REPLACE FUNCTION public.e360_section_in_scope(_user uuid,_entity uuid,_section text)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public AS $$
DECLARE mods text[];
BEGIN
 IF NOT public.e360_section_allowed(_user,_section) THEN RETURN false; END IF;
 IF _section LIKE 'aml%' THEN RETURN true; END IF;
 IF _section IN ('overview','identity','business_profile','licences','ownership','relationships','governance','timeline','provenance') THEN RETURN public.institution_in_scope(_user,_entity,'record'); END IF;
 mods:=CASE WHEN _section LIKE 'fit_and_proper%' THEN ARRAY['fit_and_proper']
 WHEN _section IN ('prudential','risk','supervision') THEN ARRAY['prudential_supervision']
 WHEN _section='returns' THEN ARRAY['returns_management']
 WHEN _section='examinations' THEN ARRAY['inspection_management','prudential_supervision']
 WHEN _section='enforcement' THEN ARRAY['enforcement_management']
 WHEN _section='market_conduct' THEN ARRAY['market_conduct','complaint_management']
 WHEN _section='resilience' THEN ARRAY['operational_resilience','prudential_supervision']
 WHEN _section='regulatory_requests' THEN ARRAY['regulatory_requests','entity_structure']
 WHEN _section='correspondence' THEN ARRAY['correspondence_management','coordination']
 WHEN _section='documents' THEN ARRAY['document_management','entity_structure','licensee_management']
 ELSE '{}'::text[] END;
 IF cardinality(mods)=0 THEN RETURN false; END IF;
 RETURN public.module_entity_in_scope(_user,_entity,mods);
END $$;

CREATE OR REPLACE FUNCTION public.entity360_section(_entity_id uuid, _section text, _as_of timestamp with time zone DEFAULT NULL::timestamp with time zone, _limit integer DEFAULT 100, _offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  u uuid := auth.uid();
  lim int := LEAST(GREATEST(COALESCE(_limit,100),1), 500);
  off int := GREATEST(COALESCE(_offset,0),0);
  asof timestamptz := COALESCE(_as_of, now());
  rows jsonb := '[]'::jsonb;
BEGIN
  IF u IS NULL OR NOT public.is_internal_staff(u) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF NOT public.e360_section_in_scope(u,_entity_id,_section) THEN
    RETURN jsonb_build_object('section', _section, 'allowed', false, 'rows', '[]'::jsonb);
  END IF;

  IF _section = 'identity' THEN
    rows := COALESCE((SELECT jsonb_agg(x ORDER BY x->>'is_primary' DESC) FROM (
      SELECT jsonb_build_object('id', i.id, 'type', it.label, 'value', i.identifier_value,
        'normalized_value', i.normalized_value, 'scope', i.uniqueness_scope,
        'verification_status', i.verification_status, 'is_primary', i.is_primary,
        'effective_from', i.effective_from, 'effective_to', i.effective_to) AS x
      FROM public.entity_identifiers i
      LEFT JOIN public.entity_identifier_types it ON it.id = i.identifier_type_id
      WHERE i.entity_id = _entity_id
        AND (_as_of IS NULL OR (i.effective_from <= asof AND (i.effective_to IS NULL OR i.effective_to > asof)))
      LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'business_profile' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', f.id, 'concept', dc.name, 'concept_key', dc.code,
        'value', COALESCE(f.value_text, f.value_number::text, f.value_date::text,
                          f.value_datetime::text, f.value_boolean::text, f.value_json::text),
        'valid_from', f.valid_from, 'valid_to', f.valid_to,
        'approval_status', f.approval_status, 'verified_at', f.verified_at) AS x
      FROM public.entity_facts f
      LEFT JOIN public.data_concepts dc ON dc.id = f.data_concept_id
      WHERE f.entity_id = _entity_id AND f.superseded_at IS NULL
        AND (_as_of IS NULL OR (f.valid_from <= asof AND (f.valid_to IS NULL OR f.valid_to > asof)))
      ORDER BY dc.name LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'licences' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', li.id, 'license_number', li.license_number,
        'license_type', li.license_type, 'status', li.status, 'issued_at', li.issued_at,
        'valid_from', li.valid_from, 'valid_until', li.valid_until,
        'is_primary', el.is_primary, 'effective_from', el.effective_from,
        'effective_to', el.effective_to, 'source', el.source) AS x
      FROM public.entity_licenses el JOIN public.licenses li ON li.id = el.license_id
      WHERE el.entity_id = _entity_id
        AND (_as_of IS NULL OR (el.effective_from <= asof AND (el.effective_to IS NULL OR el.effective_to > asof)))
      ORDER BY el.is_primary DESC NULLS LAST, li.issued_at DESC NULLS LAST
      LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'ownership' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', oi.id, 'owner_party_id', oi.owner_party_id,
        'owner_name', p.display_name, 'owner_kind', p.party_kind,
        'economic_interest_percentage', oi.economic_interest_percentage,
        'voting_rights_percentage', oi.voting_rights_percentage,
        'beneficial_interest_percentage', oi.beneficial_interest_percentage,
        'is_direct', oi.is_direct, 'is_controller', oi.is_controller,
        'recorded_ubo', oi.is_ubo,
        'ownership_type', ot.label,
        'owner_entity_id', lo.id,
        'source', CASE WHEN oi.source_change_set_id IS NOT NULL THEN 'Governed change set'
                       WHEN oi.source_submission_id IS NOT NULL THEN 'Regulatory submission'
                       ELSE 'Regulator record' END,
        'approval_status', oi.approval_status, 'valid_from', oi.effective_from,
        'valid_to', oi.effective_to) AS x
      FROM public.ownership_interests oi
      LEFT JOIN public.ownership_types ot ON ot.id = oi.ownership_type_id
      LEFT JOIN public.licensees lo ON lo.party_id = oi.owner_party_id
      LEFT JOIN public.parties p ON p.id = oi.owner_party_id
      WHERE oi.owned_entity_id = _entity_id
        AND (_as_of IS NULL
             OR (oi.effective_from <= asof
                 AND (oi.effective_to IS NULL OR oi.effective_to > asof)
                 AND (oi.superseded_at IS NULL OR oi.superseded_at > asof)))
      ORDER BY oi.economic_interest_percentage DESC NULLS LAST
      LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'relationships' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', r.id,
        'related_party_id', CASE WHEN r.source_party_id = e.ep THEN r.target_party_id ELSE r.source_party_id END,
        'related_entity_name', CASE WHEN r.source_party_id = e.ep THEN COALESCE(lt.name, pt.display_name)
                                    ELSE COALESCE(ls.name, ps.display_name) END,
        'related_party_kind', CASE WHEN r.source_party_id = e.ep THEN pt.party_kind ELSE ps.party_kind END,
        'related_entity_id', CASE WHEN r.source_party_id = e.ep THEN lt.id ELSE ls.id END,
        'relationship_type', CASE WHEN r.source_party_id = e.ep THEN rt.label ELSE COALESCE(irt.label, rt.label) END,
        'relationship_key', CASE WHEN r.source_party_id = e.ep THEN rt.key ELSE COALESCE(irt.key, rt.key) END,
        'perspective', CASE WHEN r.source_party_id = e.ep THEN 'DIRECT' ELSE 'INVERSE' END,
        'status', r.status, 'valid_from', r.effective_from, 'valid_to', r.effective_to,
        'source', CASE WHEN r.source_change_set_id IS NOT NULL THEN 'Governed change set'
                       WHEN r.source_submission_id IS NOT NULL THEN 'Regulatory submission'
                       ELSE 'Regulator record' END) AS x
      FROM public.party_relationships r
      CROSS JOIN (SELECT party_id AS ep FROM public.licensees WHERE id = _entity_id) e
      JOIN public.relationship_types rt ON rt.id = r.relationship_type_id
      LEFT JOIN public.relationship_types irt ON irt.id = rt.inverse_relationship_type_id
      LEFT JOIN public.parties ps ON ps.id = r.source_party_id
      LEFT JOIN public.parties pt ON pt.id = r.target_party_id
      LEFT JOIN public.licensees ls ON ls.party_id = r.source_party_id
      LEFT JOIN public.licensees lt ON lt.party_id = r.target_party_id
      WHERE r.superseded_at IS NULL
        AND (r.entity_id = _entity_id OR r.source_party_id = e.ep OR r.target_party_id = e.ep)
        AND (_as_of IS NULL
             OR (r.effective_from <= asof
                 AND (r.effective_to IS NULL OR r.effective_to > asof)
                 AND (r.superseded_at IS NULL OR r.superseded_at > asof)))
      ORDER BY r.effective_from DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'governance' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', a.id, 'person_party_id', a.person_party_id,
        'person_name', p.display_name, 'role', rt.label, 'role_key', rt.key,
        'is_executive', a.is_executive, 'status', a.status,
        'regulatory_approval_status', a.regulatory_approval_status,
        'appointment_date', a.appointment_date, 'effective_from', a.effective_from,
        'effective_to', a.effective_to, 'fp_individual_id', a.fp_individual_id) AS x
      FROM public.entity_appointments a
      LEFT JOIN public.parties p ON p.id = a.person_party_id
      LEFT JOIN public.role_types rt ON rt.id = a.role_type_id
      WHERE a.entity_id = _entity_id
        AND (_as_of IS NULL
             OR (a.effective_from <= asof
                 AND (a.effective_to IS NULL OR a.effective_to > asof)
                 AND (a.superseded_at IS NULL OR a.superseded_at > asof)))
      ORDER BY a.effective_from DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'fit_and_proper' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', f.id, 'individual_name', ind.full_name,
        'assessment_type', f.assessment_type, 'status', f.status, 'pq_state', f.pq_state,
        'submitted_at', f.submitted_at, 'determined_at', f.determined_at,
        'closed_at', f.closed_at) AS x
      FROM public.fp_assessments f
      LEFT JOIN public.fp_individuals ind ON ind.id = f.individual_id
      WHERE f.licensee_id = _entity_id
      ORDER BY f.submitted_at DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'returns' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', rf.id, 'filing_reference', rf.filing_reference,
        'status', rf.status, 'period_label', p.period_label, 'due_date', p.due_date,
        'submitted_at', rf.submitted_at, 'accepted_at', rf.accepted_at,
        'version', rf.current_version_number, 'return_definition_id', rf.return_definition_id) AS x
      FROM public.return_filings rf
      LEFT JOIN public.reporting_periods p ON p.id = rf.reporting_period_id
      WHERE rf.entity_id = _entity_id
      ORDER BY p.due_date DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'risk' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', r.id, 'overall_rating', r.overall_rating,
        'risk_score', r.risk_score, 'assessment_date', r.assessment_date,
        'risk_factors', r.risk_factors, 'mitigation_measures', r.mitigation_measures) AS x
      FROM public.risk_ratings r WHERE r.entity_id = _entity_id
      ORDER BY r.assessment_date DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'supervision' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', sp.id, 'status', sp.status,
        'approval_status', sp.approval_status, 'created_from', sp.created_from,
        'created_at', sp.created_at,
        'open_actions', (SELECT count(*) FROM public.supervisory_plan_actions sa
          WHERE sa.plan_id = sp.id AND sa.status <> 'completed')) AS x
      FROM public.supervisory_plans sp WHERE sp.entity_id = _entity_id
      ORDER BY sp.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'prudential' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', pa.id, 'period_start', pa.period_start,
        'period_end', pa.period_end, 'overall_rating', pa.overall_rating,
        'status', pa.status, 'conclusion', pa.conclusion, 'approved_at', pa.approved_at) AS x
      FROM public.prudential_assessments pa WHERE pa.entity_id = _entity_id
      ORDER BY pa.period_end DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'market_conduct' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', c.id, 'complaint_number', c.complaint_number,
        'subject', c.subject, 'status', c.status, 'severity', c.severity,
        'created_at', c.created_at, 'closed_at', c.closed_at, 'sla_due_at', c.sla_due_at) AS x
      FROM public.complaints c WHERE c.licensee_id = _entity_id
      ORDER BY c.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'aml' THEN
    -- EPIC 4 / W3: the legacy AML block is retired. AML truth is served solely by
    -- aml_entity_panel() over the canonical spine; this branch returns no rows so
    -- no second, divergent AML view can be rendered.
    rows := '[]'::jsonb;

  ELSIF _section = 'resilience' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('kind', 'arrangement', 'id', ra.id,
        'arrangement_type', ra.arrangement_type, 'provider_name', ra.provider_name,
        'criticality', ra.criticality, 'status', ra.status,
        'effective_from', ra.effective_from, 'last_assessed_at', ra.last_assessed_at) AS x,
        ra.created_at AS ord
      FROM public.resilience_arrangements ra WHERE ra.entity_id = _entity_id
      UNION ALL
      SELECT jsonb_build_object('kind', 'incident', 'id', ri.id, 'reference', ri.reference,
        'incident_type', ri.incident_type, 'severity', ri.severity,
        'occurred_at', ri.occurred_at, 'resolved_at', ri.resolved_at,
        'status', ri.status, 'summary', ri.summary), ri.created_at
      FROM public.resilience_incidents ri WHERE ri.entity_id = _entity_id
      ORDER BY ord DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'examinations' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', e.id, 'reference', e.reference, 'title', e.title,
        'examination_type', e.examination_type, 'stage', e.stage, 'risk_rating', e.risk_rating,
        'fieldwork_start', e.fieldwork_start, 'fieldwork_end', e.fieldwork_end,
        'closed_at', e.closed_at,
        'open_findings', (SELECT count(*) FROM public.supervisory_finding sf
          WHERE sf.examination_id = e.id
            AND public.supervisory_finding_can_read(sf) AND public.supervisory_finding_entity_scope_allows(u, sf.entity_id, sf.domain_code)
            AND lower(coalesce(sf.status,'')) NOT IN ('closed','withdrawn','superseded'))) AS x
      FROM public.examinations e WHERE e.entity_id = _entity_id
        -- only examinations the caller may read for this institution (DEF-E3-188)
        AND public.can_read_examination_in_domain(u, e.entity_id, e.domain_code)
      ORDER BY e.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'enforcement' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', ea.id, 'case_number', ea.case_number,
        'enforcement_type', ea.enforcement_type, 'status', ea.status,
        'date_opened', ea.date_opened, 'penalty_amount', ea.penalty_amount,
        'decision_outcome', ea.decision_outcome, 'closed_at', ea.closed_at) AS x
      FROM public.enforcement_actions ea WHERE ea.entity_id = _entity_id
      ORDER BY ea.date_opened DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'regulatory_requests' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', rr.id, 'request_number', rr.request_number,
        'status', rr.status, 'priority', rr.priority, 'summary', rr.summary,
        'submitted_at', rr.submitted_at, 'decided_at', rr.decided_at,
        'closed_at', rr.closed_at, 'change_set_id', rr.change_set_id) AS x
      FROM public.regulatory_requests rr WHERE rr.entity_id = _entity_id
      ORDER BY rr.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'correspondence' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', t.id, 'reference', t.reference, 'subject', t.subject,
        'channel', t.channel, 'direction', t.direction, 'status', t.status,
        'received_at', t.received_at, 'due_at', t.due_at, 'closed_at', t.closed_at) AS x
      FROM public.correspondence_threads t WHERE t.licensee_id = _entity_id AND public.correspondence_staff_in_scope(u,t.id,true)
      ORDER BY COALESCE(t.last_message_at, t.created_at) DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'documents' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', d.id, 'file_name', d.file_name,
        'file_path', d.file_path, 'file_size', d.file_size, 'mime_type', d.mime_type,
        'uploaded_at', d.created_at) AS x
      FROM public.documents d
      WHERE d.entity_id = _entity_id AND public.document_staff_right(u,d.entity_type,d.entity_id::text) AND public.document_source_in_scope(u,d.entity_type,d.entity_id::text)
        AND (_as_of IS NULL OR d.created_at <= asof)
      ORDER BY d.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'provenance' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', cs.id, 'change_set_number', cs.change_set_number,
        'origin_type', cs.origin_type, 'status', cs.status, 'summary', cs.summary,
        'effective_date', cs.effective_date, 'submitted_at', cs.submitted_at,
        'approved_at', cs.approved_at, 'applied_at', cs.applied_at) AS x
      FROM public.entity_change_sets cs WHERE cs.entity_id = _entity_id
      ORDER BY cs.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);
  END IF;

  RETURN jsonb_build_object('section', _section, 'allowed', true,
    'as_of', _as_of, 'limit', lim, 'offset', off, 'rows', rows);
END;
$function$;
