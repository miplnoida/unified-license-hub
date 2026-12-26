-- Rollback of the staff-sector draft (0331-0395) to the app at 0330. Generated from the live definitions, 24 Dec 2026.
-- Added routines, one table and five fields stay in place, unused: nothing recorded is lost.
SET LOCAL check_function_bodies = off;
CREATE OR REPLACE FUNCTION public.entity_change_propose(_entity_id uuid, _change_kind text, _details jsonb, _summary text, _evidence jsonb, _effective_date date DEFAULT NULL::date, _regulatory_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_party uuid; v_item jsonb; v_cs jsonb; v_id uuid; v_num text; v_ev jsonb; v_path text;
  v_concept uuid; v_cur text; v_addr text; v_name text; v_kind text; v_owned uuid;
  v_ec text; v_vt text; v_type uuid; v_d jsonb := COALESCE(_details, '{}'::jsonb);
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '42501'; END IF;
  IF NOT public.entity_change_can_propose(_entity_id) THEN
    RAISE EXCEPTION 'Not authorized: entity_structure.propose' USING ERRCODE = '42501';
  END IF;
  SELECT party_id INTO v_party FROM public.licensees WHERE id = _entity_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Entity not found' USING ERRCODE = '22023'; END IF;

  IF btrim(COALESCE(_summary,'')) = '' THEN
    RAISE EXCEPTION 'A reason for the change is required' USING ERRCODE = '22023';
  END IF;
  IF length(_summary) > 1000 THEN
    RAISE EXCEPTION 'The reason must be 1000 characters or fewer' USING ERRCODE = '22023';
  END IF;
  IF _evidence IS NULL OR jsonb_typeof(_evidence) <> 'array' OR jsonb_array_length(_evidence) = 0 THEN
    RAISE EXCEPTION 'A supporting document is required' USING ERRCODE = '22023';
  END IF;
  IF jsonb_array_length(_evidence) > 5 THEN
    RAISE EXCEPTION 'No more than 5 supporting documents can be attached' USING ERRCODE = '22023';
  END IF;
  FOR v_ev IN SELECT * FROM jsonb_array_elements(_evidence) LOOP
    v_path := COALESCE(v_ev->>'path','');
    IF v_path NOT LIKE _entity_id::text || '/%'
       OR NOT EXISTS (SELECT 1 FROM storage.objects o
                       WHERE o.bucket_id = 'entity-change-evidence' AND o.name = v_path) THEN
      RAISE EXCEPTION 'The supporting document could not be found. Please upload it again.' USING ERRCODE = '22023';
    END IF;
  END LOOP;
  IF _regulatory_request_id IS NOT NULL AND NOT EXISTS (
       SELECT 1 FROM public.regulatory_requests r
        WHERE r.id = _regulatory_request_id AND r.entity_id = _entity_id
          AND r.status NOT IN ('CLOSED','REJECTED','WITHDRAWN')) THEN
    RAISE EXCEPTION 'The selected request is not an open request of this institution' USING ERRCODE = '22023';
  END IF;

  IF _change_kind = 'REGISTERED_ADDRESS' THEN
    v_addr := btrim(COALESCE(v_d->>'address',''));
    IF v_addr = '' THEN RAISE EXCEPTION 'The new registered address is required' USING ERRCODE = '22023'; END IF;
    IF length(v_addr) > 500 THEN
      RAISE EXCEPTION 'The registered address must be 500 characters or fewer' USING ERRCODE = '22023';
    END IF;
    SELECT id INTO v_concept FROM public.data_concepts WHERE code = 'ENTITY.REGISTERED_ADDRESS';
    IF v_concept IS NULL THEN RAISE EXCEPTION 'Registered address is not configured' USING ERRCODE = '22023'; END IF;
    SELECT f.value_text INTO v_cur FROM public.entity_facts f
     WHERE f.entity_id = _entity_id AND f.data_concept_id = v_concept AND f.valid_to IS NULL
     ORDER BY f.valid_from DESC LIMIT 1;
    IF v_cur IS NOT NULL AND lower(btrim(v_cur)) = lower(v_addr) THEN
      RAISE EXCEPTION 'The new address is the same as the current registered address' USING ERRCODE = '22023';
    END IF;
    v_item := jsonb_build_object('change_type','ENTITY_FACT','operation','UPSERT','target_table','entity_facts',
      'data_concept_id', v_concept,
      'current_value', CASE WHEN v_cur IS NULL THEN NULL ELSE jsonb_build_object('value_text', v_cur) END,
      'proposed_value', jsonb_build_object('value_text', v_addr));

  ELSIF _change_kind = 'OWNERSHIP' THEN
    v_name := btrim(COALESCE(v_d->>'owner_name',''));
    v_kind := upper(COALESCE(v_d->>'owner_kind',''));
    IF v_name = '' THEN RAISE EXCEPTION 'The owner name is required' USING ERRCODE = '22023'; END IF;
    IF length(v_name) > 200 THEN RAISE EXCEPTION 'The owner name must be 200 characters or fewer' USING ERRCODE = '22023'; END IF;
    IF v_kind NOT IN ('PERSON','ORGANIZATION') THEN
      RAISE EXCEPTION 'Owner type must be a person or an organisation' USING ERRCODE = '22023';
    END IF;
    IF v_kind = 'PERSON' AND v_name !~ '^[[:alpha:]][[:alpha:] .''-]*$' THEN
      RAISE EXCEPTION 'A person''s name may contain letters, spaces, hyphens, apostrophes and full stops only' USING ERRCODE = '22023';
    END IF;
    v_owned := COALESCE(NULLIF(v_d->>'owned_party_id','')::uuid, v_party);
    IF v_owned <> v_party AND NOT (
         v_owned IN (SELECT public.ownership_upstream_parties(v_party))
         AND EXISTS (SELECT 1 FROM public.parties p WHERE p.id = v_owned AND p.party_kind <> 'PERSON')) THEN
      RAISE EXCEPTION 'The selected company is not a recorded owner of this institution' USING ERRCODE = '22023';
    END IF;
    v_ec := btrim(COALESCE(v_d->>'economic_interest_percentage',''));
    v_vt := btrim(COALESCE(v_d->>'voting_rights_percentage',''));
    IF v_ec !~ '^[0-9]{1,3}(\.[0-9]{1,4})?$' THEN
      RAISE EXCEPTION 'Economic interest must be a number above 0 and up to 100' USING ERRCODE = '22023';
    ELSIF v_ec::numeric <= 0 OR v_ec::numeric > 100 THEN
      RAISE EXCEPTION 'Economic interest must be a number above 0 and up to 100' USING ERRCODE = '22023';
    END IF;
    IF v_vt !~ '^[0-9]{1,3}(\.[0-9]{1,4})?$' THEN
      RAISE EXCEPTION 'Voting rights must be a number from 0 to 100' USING ERRCODE = '22023';
    ELSIF v_vt::numeric > 100 THEN
      RAISE EXCEPTION 'Voting rights must be a number from 0 to 100' USING ERRCODE = '22023';
    END IF;
    SELECT id INTO v_type FROM public.ownership_types WHERE key = 'DIRECT_SHAREHOLDING' AND is_active;
    v_item := jsonb_build_object('change_type','OWNERSHIP','operation','UPSERT','target_table','ownership_interests',
      'current_value', NULL,
      'proposed_value', jsonb_build_object(
        'owner_name', v_name, 'owner_kind', v_kind, 'owned_party_id', v_owned,
        'owned_name', (SELECT display_name FROM public.parties WHERE id = v_owned),
        'ownership_type_id', v_type,
        'economic_interest_percentage', v_ec, 'voting_rights_percentage', v_vt,
        'is_direct', true,
        'is_controller', COALESCE((v_d->>'is_controller')::boolean, false),
        'is_ubo', COALESCE((v_d->>'is_ubo')::boolean, false) AND v_kind = 'PERSON'));
  ELSE
    RAISE EXCEPTION 'Unsupported change type' USING ERRCODE = '22023';
  END IF;

  v_cs := public.entity_change_set_create(_entity_id, jsonb_build_array(v_item),
    CASE WHEN _regulatory_request_id IS NULL THEN 'FORM_SUBMISSION' ELSE 'REGULATORY_REQUEST' END,
    btrim(_summary), _effective_date, NULL, NULL, NULL, _regulatory_request_id);
  v_id := (v_cs->>'change_set_id')::uuid;

  INSERT INTO public.entity_change_set_evidence (change_set_id, storage_path, file_name, uploaded_by)
  SELECT v_id, e->>'path', left(COALESCE(NULLIF(btrim(e->>'name'),''), 'document'), 200), auth.uid()
    FROM jsonb_array_elements(_evidence) e;

  PERFORM public.entity_change_set_transition(v_id, 'submit', NULL);
  SELECT change_set_number INTO v_num FROM public.entity_change_sets WHERE id = v_id;
  RETURN jsonb_build_object('success', true, 'change_set_id', v_id, 'change_set_number', v_num);
END $function$;
CREATE OR REPLACE FUNCTION public.entity360_timeline(_entity_id uuid, _domains text[] DEFAULT NULL::text[], _from timestamp with time zone DEFAULT NULL::timestamp with time zone, _to timestamp with time zone DEFAULT NULL::timestamp with time zone, _limit integer DEFAULT 100, _offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  u uuid := auth.uid();
  lim int := LEAST(GREATEST(COALESCE(_limit,100),1), 500);
  off int := GREATEST(COALESCE(_offset,0),0);
  total int;
  events jsonb;
BEGIN
  IF u IS NULL OR NOT public.is_internal_staff(u) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF NOT public.e360_section_allowed(u, 'timeline') THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  CREATE TEMP TABLE IF NOT EXISTS _e360_tl (
    occurred_at timestamptz, domain text, event_type text,
    title text, detail text, source_table text, source_id uuid
  ) ON COMMIT DROP;
  DELETE FROM _e360_tl WHERE true;

  IF public.e360_section_allowed(u,'licences') THEN
    INSERT INTO _e360_tl
    SELECT el.effective_from, 'licensing', 'licence_linked',
      COALESCE(li.license_number, 'Licence'), li.license_type, 'entity_licenses', el.id
    FROM public.entity_licenses el LEFT JOIN public.licenses li ON li.id = el.license_id
    WHERE el.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'ownership') THEN
    INSERT INTO _e360_tl
    SELECT oi.effective_from, 'ownership', 'ownership_recorded',
      COALESCE(p.display_name,'Owner'),
      concat_ws(' ', oi.economic_interest_percentage::text, '% economic interest'),
      'ownership_interests', oi.id
    FROM public.ownership_interests oi LEFT JOIN public.parties p ON p.id = oi.owner_party_id
    WHERE oi.owned_entity_id = _entity_id;

    INSERT INTO _e360_tl
    SELECT a.effective_from, 'governance', 'appointment_recorded',
      COALESCE(p.display_name,'Officer'), rt.label, 'entity_appointments', a.id
    FROM public.entity_appointments a
    LEFT JOIN public.parties p ON p.id = a.person_party_id
    LEFT JOIN public.role_types rt ON rt.id = a.role_type_id
    WHERE a.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'returns') THEN
    INSERT INTO _e360_tl
    SELECT COALESCE(rf.submitted_at, rf.created_at), 'returns', 'filing_' || rf.status,
      rf.filing_reference, pr.period_label, 'return_filings', rf.id
    FROM public.return_filings rf
    LEFT JOIN public.reporting_periods pr ON pr.id = rf.reporting_period_id
    WHERE rf.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'risk') THEN
    INSERT INTO _e360_tl
    SELECT COALESCE(r.assessment_date::timestamptz, r.created_at), 'risk', 'risk_rating_set',
      r.overall_rating, r.notes, 'risk_ratings', r.id
    FROM public.risk_ratings r WHERE r.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'examinations') THEN
    INSERT INTO _e360_tl
    SELECT e.created_at, 'examination', 'examination_' || COALESCE(e.stage,'opened'),
      e.reference, e.title, 'examinations', e.id
    FROM public.examinations e WHERE e.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'enforcement') THEN
    INSERT INTO _e360_tl
    SELECT COALESCE(ea.date_opened::timestamptz, ea.created_at), 'enforcement', 'enforcement_' || ea.status,
      ea.case_number, ea.enforcement_type, 'enforcement_actions', ea.id
    FROM public.enforcement_actions ea WHERE ea.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'market_conduct') THEN
    INSERT INTO _e360_tl
    SELECT c.created_at, 'conduct', 'complaint_' || c.status, c.complaint_number, c.subject,
      'complaints', c.id
    FROM public.complaints c WHERE c.licensee_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'aml') THEN
    INSERT INTO _e360_tl
    SELECT a.assessment_date::timestamptz, 'aml', 'aml_assessment_' || a.status,
      a.reference, a.residual_rating, 'aml_assessments', a.id
    FROM public.aml_assessments a WHERE a.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'resilience') THEN
    INSERT INTO _e360_tl
    SELECT ri.occurred_at, 'resilience', 'incident_' || ri.status, ri.reference, ri.summary,
      'resilience_incidents', ri.id
    FROM public.resilience_incidents ri WHERE ri.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'regulatory_requests') THEN
    INSERT INTO _e360_tl
    SELECT rr.created_at, 'requests', 'request_' || rr.status, rr.request_number, rr.summary,
      'regulatory_requests', rr.id
    FROM public.regulatory_requests rr WHERE rr.entity_id = _entity_id;

    INSERT INTO _e360_tl
    SELECT cs.created_at, 'change', 'change_set_' || cs.status, cs.change_set_number, cs.summary,
      'entity_change_sets', cs.id
    FROM public.entity_change_sets cs WHERE cs.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'correspondence') THEN
    INSERT INTO _e360_tl
    SELECT COALESCE(t.received_at, t.created_at), 'correspondence', 'thread_' || t.status,
      t.reference, t.subject, 'correspondence_threads', t.id
    FROM public.correspondence_threads t WHERE t.licensee_id = _entity_id;
  END IF;

  SELECT count(*) INTO total FROM _e360_tl
  WHERE occurred_at IS NOT NULL
    AND (_domains IS NULL OR domain = ANY(_domains))
    AND (_from IS NULL OR occurred_at >= _from)
    AND (_to IS NULL OR occurred_at <= _to);

  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.occurred_at DESC), '[]'::jsonb) INTO events
  FROM (
    SELECT * FROM _e360_tl
    WHERE occurred_at IS NOT NULL
      AND (_domains IS NULL OR domain = ANY(_domains))
      AND (_from IS NULL OR occurred_at >= _from)
      AND (_to IS NULL OR occurred_at <= _to)
    ORDER BY occurred_at DESC
    LIMIT lim OFFSET off
  ) t;

  RETURN jsonb_build_object('total', total, 'limit', lim, 'offset', off, 'events', events);
END;
$function$;
CREATE OR REPLACE FUNCTION public.entity_set_publication_policy(_entity_id uuid, _policy_key text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_policy uuid; v_old uuid;
BEGIN
  IF NOT public.sec_has_permission(auth.uid(), 'licensee_management', 'edit') THEN
    RAISE EXCEPTION 'licensee_management.edit required' USING ERRCODE='42501';
  END IF;
  SELECT id INTO v_policy FROM public.registry_publication_policies WHERE key = _policy_key AND is_active;
  IF v_policy IS NULL THEN RAISE EXCEPTION 'Unknown publication policy %', _policy_key USING ERRCODE='22023'; END IF;
  SELECT publication_policy_id INTO v_old FROM public.licensees WHERE id = _entity_id;
  UPDATE public.licensees SET publication_policy_id = v_policy, updated_at = now() WHERE id = _entity_id;
  PERFORM public.create_audit_log(auth.uid(), 'entity.publication_policy.changed', 'licensee', _entity_id::text,
    jsonb_build_object('policy_id', v_old), jsonb_build_object('policy_key', _policy_key, 'reason', _reason), '{}'::jsonb);
  RETURN jsonb_build_object('entity_id', _entity_id, 'publication_policy', _policy_key);
END $function$;
CREATE OR REPLACE FUNCTION public.entity_license_summary(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH lic AS (
    SELECT l.* FROM public.licenses l
     WHERE l.application_id IN (SELECT a.id FROM public.applications a WHERE a.entity_id = _entity_id)
  )
  SELECT jsonb_build_object(
    'licences', COALESCE((SELECT jsonb_agg(jsonb_build_object(
        'license_id', l.id, 'license_number', l.license_number, 'license_type', l.license_type,
        'status', l.status, 'issued_at', l.issued_at, 'valid_from', l.valid_from, 'valid_until', l.valid_until,
        'open_matters', (SELECT count(*) FROM public.license_lifecycle_matters m
                          WHERE m.license_id = l.id AND m.status='open'),
        'open_conditions', (SELECT count(*) FROM public.license_conditions c
                             WHERE c.license_id = l.id AND c.status IN ('open','in_progress','evidence_due')),
        'outstanding_fees', (SELECT COALESCE(sum(f.amount),0) FROM public.license_fee_assessments f
                              WHERE f.license_id = l.id AND f.status IN ('due','paid')),
        'live_appeals', (SELECT count(*) FROM public.license_decision_appeals ap
                          WHERE ap.license_id = l.id AND ap.status NOT IN ('withdrawn','determined'))
      ) ORDER BY l.issued_at DESC) FROM lic l), '[]'::jsonb),
    'summary', COALESCE((SELECT jsonb_build_object(
        'total', count(*),
        'active', count(*) FILTER (WHERE status='active'),
        'suspended', count(*) FILTER (WHERE status='suspended'),
        'revoked', count(*) FILTER (WHERE status='revoked'),
        'expiring_90d', count(*) FILTER (WHERE valid_until IS NOT NULL
                          AND valid_until BETWEEN current_date AND current_date + 90))
      FROM lic), jsonb_build_object('total',0,'active',0,'suspended',0,'revoked',0,'expiring_90d',0))
  ) WHERE public.is_internal_staff_user(auth.uid());
$function$;
CREATE OR REPLACE FUNCTION public.entity_registry_search(_criteria jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  q text := btrim(COALESCE(_criteria->>'query',''));
  qn text := upper(regexp_replace(q, '[^A-Za-z0-9]', '', 'g'));
  lim int := LEAST(COALESCE((_criteria->>'limit')::int, 50), 200);
  ids uuid[];
BEGIN
  IF NOT public.sec_has_permission(auth.uid(), 'licensee_management', 'view')
     AND NOT public.sec_has_permission(auth.uid(), 'entity_resolution', 'view') THEN
    RAISE EXCEPTION 'licensee_management.view or entity_resolution.view required' USING ERRCODE='42501';
  END IF;

  SELECT array_agg(id) INTO ids FROM (
    SELECT l.id
    FROM public.licensees l
    LEFT JOIN public.organizations o ON o.party_id = l.party_id
    WHERE q = ''
       OR l.name ILIKE '%'||q||'%'
       OR o.legal_name ILIKE '%'||q||'%'
       OR EXISTS (
         SELECT 1 FROM public.entity_identifiers ei
         WHERE ei.entity_id = l.id AND (qn <> '' AND ei.normalized_value = qn)
       )
       OR EXISTS (
         SELECT 1 FROM public.entity_licenses el
         JOIN public.licenses lic ON lic.id = el.license_id
         WHERE el.entity_id = l.id AND qn <> ''
           AND upper(regexp_replace(lic.license_number, '[^A-Za-z0-9]', '', 'g')) = qn
       )
    ORDER BY l.name
    LIMIT lim
  ) s;

  RETURN COALESCE((
    SELECT jsonb_agg(public.entity_registry_entity_dto(x)) FROM unnest(COALESCE(ids,'{}'::uuid[])) x
  ), '[]'::jsonb);
END $function$;
CREATE OR REPLACE FUNCTION public.entity_change_set_create(_entity_id uuid, _items jsonb, _origin_type text DEFAULT 'FORM_SUBMISSION'::text, _summary text DEFAULT NULL::text, _effective_date date DEFAULT NULL::date, _source_submission_id uuid DEFAULT NULL::uuid, _source_form_version_id uuid DEFAULT NULL::uuid, _application_id uuid DEFAULT NULL::uuid, _regulatory_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_cs record; v_item jsonb; v_seq int := 0; v_baseline int;
BEGIN
  PERFORM public.wb_require('entity_structure','propose', _entity_id, 'submit_structural_form');
  SELECT structure_version INTO v_baseline FROM public.licensees WHERE id = _entity_id;
  IF v_baseline IS NULL THEN RAISE EXCEPTION 'Entity not found'; END IF;

  INSERT INTO public.entity_change_sets (entity_id, origin_type, application_id, regulatory_request_id,
    source_submission_id, source_form_version_id, summary, effective_date, baseline_version, created_by,
    status)
  VALUES (_entity_id, _origin_type, _application_id, _regulatory_request_id, _source_submission_id,
    _source_form_version_id, _summary, _effective_date, v_baseline, public.workflow_effect_actor(), 'DRAFT')
  RETURNING * INTO v_cs;

  FOR v_item IN SELECT * FROM jsonb_array_elements(COALESCE(_items,'[]'::jsonb)) LOOP
    v_seq := v_seq + 1;
    INSERT INTO public.entity_change_items (change_set_id, change_type, operation, data_concept_id,
      target_table, target_record_id, current_value, proposed_value, effective_from, effective_to,
      source_submission_id, form_field_definition_id, sequence)
    VALUES (v_cs.id, v_item->>'change_type', COALESCE(v_item->>'operation','UPSERT'),
      NULLIF(v_item->>'data_concept_id','')::uuid, v_item->>'target_table',
      NULLIF(v_item->>'target_record_id','')::uuid, v_item->'current_value',
      COALESCE(v_item->'proposed_value','{}'::jsonb),
      NULLIF(v_item->>'effective_from','')::timestamptz, NULLIF(v_item->>'effective_to','')::timestamptz,
      _source_submission_id, NULLIF(v_item->>'form_field_definition_id','')::uuid, v_seq);
  END LOOP;

  PERFORM public.create_audit_log(public.workflow_effect_actor(),'entity.change_set.created','entity_change_set',v_cs.id::text,NULL,
    jsonb_build_object('entity_id',_entity_id,'items',v_seq,'origin',_origin_type),NULL);
  RETURN jsonb_build_object('success',true,'change_set_id',v_cs.id,'items',v_seq);
END $function$;
CREATE OR REPLACE FUNCTION public.entity_onboarding_activity(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v jsonb;
BEGIN
  IF NOT public.onboarding_can_view_audit(auth.uid()) THEN
    RAISE EXCEPTION 'Not permitted to read onboarding activity' USING ERRCODE='42501';
  END IF;
  SELECT jsonb_build_object(
    'identity_matches', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'event_reference', e.event_reference, 'occurred_at', e.occurred_at,
        'searched_legal_name', e.searched_legal_name, 'outcome', e.resolution_outcome,
        'match_basis', e.match_basis, 'journey_type', e.journey_type,
        'user_email', COALESCE(p.email, plu.email), 'follow_up_action', e.follow_up_action)
        ORDER BY e.occurred_at DESC)
      FROM public.entity_identity_resolution_events e
      LEFT JOIN public.profiles p ON p.id = e.user_id
      LEFT JOIN public.pre_license_users plu ON plu.id = e.user_id
      WHERE e.matched_entity_id = _entity_id OR _entity_id = ANY(e.candidate_entity_ids)), '[]'::jsonb),
    'membership_requests', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', m.id, 'status', m.status, 'requested_at', m.requested_at, 'approved_at', m.approved_at,
        'user_email', COALESCE(p.email, plu.email), 'role', r.label) ORDER BY m.requested_at DESC)
      FROM public.entity_user_memberships m
      LEFT JOIN public.entity_membership_roles r ON r.id = m.membership_role_id
      LEFT JOIN public.profiles p ON p.id = m.user_id
      LEFT JOIN public.pre_license_users plu ON plu.id = m.user_id
      WHERE m.entity_id = _entity_id), '[]'::jsonb),
    'resolution_cases', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('id', c.id, 'case_number', c.case_number, 'status', c.status,
        'outcome', c.outcome, 'subject_name', c.subject_name, 'created_at', c.created_at) ORDER BY c.created_at DESC)
      FROM public.entity_resolution_cases c WHERE c.resolved_entity_id = _entity_id), '[]'::jsonb))
  INTO v;
  RETURN v;
END $function$;
CREATE OR REPLACE FUNCTION public.entity_identifier_register(_entity_id uuid, _identifier_type_key text, _identifier_value text, _jurisdiction_id uuid DEFAULT NULL::uuid, _issuer_key text DEFAULT NULL::text, _is_primary boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  u uuid := auth.uid();
  t public.entity_identifier_types%ROWTYPE;
  st_label text;
  new_id uuid := gen_random_uuid();
  v_status text;
  v_reg uuid;
BEGIN
  IF u IS NULL OR NOT public.is_internal_staff(u) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF NOT public.e360_section_allowed(u, 'identity') THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO t FROM public.entity_identifier_types
  WHERE key = _identifier_type_key AND is_active;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'unknown_or_inactive_identifier_type: %', _identifier_type_key USING ERRCODE = '22023';
  END IF;

  IF _identifier_value IS NULL OR btrim(_identifier_value) = '' THEN
    RAISE EXCEPTION 'identifier_value_required' USING ERRCODE = '22023';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.licensees WHERE id = _entity_id) THEN
    RAISE EXCEPTION 'entity_not_found' USING ERRCODE = '22023';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.entity_identifiers i
    WHERE i.entity_id = _entity_id
      AND i.identifier_type_id = t.id
      AND i.effective_to IS NULL
  ) THEN
    RAISE EXCEPTION 'duplicate_active_identifier_for_type' USING ERRCODE = '23505';
  END IF;

  -- Regulator-scoped identifiers key off the canonical regulator BODY only.
  IF t.uniqueness_scope = 'REGULATOR' THEN
    BEGIN
      v_reg := (public.entity_regulator_body_resolve(_entity_id, CURRENT_DATE, NULL, NULL)->>'regulator_id')::uuid;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'identifier_regulator_unresolved' USING ERRCODE = '22023',
        DETAIL = 'This entity requires a regulator body for a regulator-scoped identifier and none can be resolved unambiguously.';
    END;
    IF v_reg IS NULL THEN
      RAISE EXCEPTION 'identifier_regulator_unresolved' USING ERRCODE = '22023';
    END IF;
  END IF;

  SELECT s.label INTO st_label
  FROM public.licensees l
  LEFT JOIN public.entity_identity_statuses s ON s.id = l.identity_status_id
  WHERE l.id = _entity_id;

  v_status := CASE st_label
    WHEN 'Verified' THEN 'VERIFIED'
    WHEN 'Provisional' THEN 'PROVISIONAL'
    WHEN 'Disputed' THEN 'DISPUTED'
    ELSE 'UNVERIFIED'
  END;

  IF _is_primary THEN
    UPDATE public.entity_identifiers
    SET is_primary = false, updated_at = now()
    WHERE entity_id = _entity_id AND is_primary AND effective_to IS NULL;
  END IF;

  INSERT INTO public.entity_identifiers (
    id, entity_id, identifier_type_id, identifier_value, normalized_value,
    uniqueness_scope, jurisdiction_id, issuer_key, regulator_id,
    is_primary, verification_status, effective_from, source_type, source_reference
  ) VALUES (
    new_id, _entity_id, t.id, _identifier_value,
    CASE t.normalization_strategy
      WHEN 'DIGITS_ONLY' THEN regexp_replace(_identifier_value, '\D', '', 'g')
      WHEN 'UPPER_ALPHANUMERIC' THEN upper(regexp_replace(_identifier_value, '[^A-Za-z0-9]', '', 'g'))
      WHEN 'UPPER_TRIM' THEN upper(btrim(_identifier_value))
      ELSE upper(btrim(_identifier_value))
    END,
    t.uniqueness_scope, _jurisdiction_id, _issuer_key, v_reg,
    _is_primary, v_status, now(), 'MANUAL', 'E360-IDENTITY-UI'
  );

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (u, 'ENTITY_IDENTIFIER_REGISTERED', 'entity_identifiers', new_id::text,
          jsonb_build_object('entity_id', _entity_id, 'identifier_type', _identifier_type_key,
                             'identifier_value', _identifier_value, 'is_primary', _is_primary,
                             'verification_status', v_status, 'regulator_id', v_reg),
          jsonb_build_object('source', 'entity360_identity_section'));

  RETURN jsonb_build_object('id', new_id, 'verification_status', v_status, 'regulator_id', v_reg);
END $function$;
CREATE OR REPLACE FUNCTION public.entity_conduct_summary(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _res jsonb;
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  SELECT jsonb_build_object(
    'open_items', count(*) FILTER (WHERE NOT i.is_terminal),
    'breached_items', count(*) FILTER (WHERE NOT i.is_terminal AND i.sla_state = 'breached'),
    'complaints_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'COMPLAINT'),
    'complaints_total', count(*) FILTER (WHERE i.kind = 'COMPLAINT'),
    'alerts_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'ALERT'),
    'investigations_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'INVESTIGATION'),
    'findings_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'FINDING'),
    'remediation_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'ACTION'),
    'items', coalesce(jsonb_agg(jsonb_build_object(
        'kind', i.kind, 'kind_label', i.kind_label, 'reference', i.reference,
        'subject', i.subject, 'stage_label', i.stage_label, 'sla_state', i.sla_state,
        'assigned_to_name', i.assigned_to_name, 'last_activity_at', i.last_activity_at,
        'canonical_href', i.canonical_href)
      ORDER BY i.last_activity_at DESC) FILTER (WHERE NOT i.is_terminal), '[]'::jsonb))
    INTO _res
  FROM public.v_conduct_work_items i
  WHERE i.entity_id = _entity_id;
  RETURN coalesce(_res, '{}'::jsonb);
END; $function$;
CREATE OR REPLACE FUNCTION public.fee_can_view_payment(_uid uuid, _payment_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.payments p
     WHERE p.id = _payment_id
       AND (
         public.is_internal_staff_user(_uid)
         OR p.user_id = _uid
         OR (p.application_id IS NOT NULL
             AND public.fee_can_view_application_finance(_uid, p.application_id))
         OR public.external_can_access_payment(_uid, _payment_id, 'can_view_status')
       )
  )
$function$;
CREATE OR REPLACE FUNCTION public.evaluate_stress_indicators_for_filing(_return_filing_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  ent_id uuid;
  ent_sector uuid;
  ent_sub uuid;
  v_version_id uuid;
  new_events jsonb := '[]'::jsonb;
  updated_events jsonb := '[]'::jsonb;
  ind RECORD;
  fact RECORD;
  match boolean;
  ins_id uuid;
  was_new boolean;
BEGIN
  IF NOT (public.is_super_admin(auth.uid())
          OR public.has_permission(auth.uid(), 'prudential_supervision', 'edit')) THEN
    RAISE EXCEPTION 'not authorised to evaluate stress indicators';
  END IF;

  SELECT w.entity_id, COALESCE(w.accepted_version_id, w.current_version_id)
    INTO ent_id, v_version_id
    FROM public.v_return_filing_workflow_state w
   WHERE w.filing_id = _return_filing_id
     AND w.status <> 'WITHDRAWN';

  IF ent_id IS NULL OR v_version_id IS NULL THEN
    RETURN jsonb_build_object('new_events','[]'::jsonb,'updated_events','[]'::jsonb);
  END IF;

  SELECT l.sector_id, l.sub_sector_id INTO ent_sector, ent_sub
    FROM public.licensees l WHERE l.id = ent_id;

  FOR ind IN
    SELECT * FROM public.prudential_stress_indicators
    WHERE is_active = true
      AND (sector_id IS NULL OR sector_id = ent_sector)
      AND (sub_sector_id IS NULL OR sub_sector_id = ent_sub)
  LOOP
    FOR fact IN
      SELECT mv.value_numeric AS value
        FROM public.return_metric_values mv
        JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
       WHERE mv.return_filing_version_id = v_version_id
         AND mv.value_numeric IS NOT NULL
         AND upper(m.code) = upper(ind.metric_key)
    LOOP
      match := CASE ind.direction
        WHEN 'gt'  THEN fact.value >  ind.threshold_value
        WHEN 'gte' THEN fact.value >= ind.threshold_value
        WHEN 'lt'  THEN fact.value <  ind.threshold_value
        WHEN 'lte' THEN fact.value <= ind.threshold_value
        WHEN 'eq'  THEN fact.value =  ind.threshold_value
        ELSE false END;
      IF match THEN
        WITH up AS (
          INSERT INTO public.prudential_stress_events
            (indicator_id, entity_id, return_filing_id, return_filing_version_id, observed_value)
          VALUES (ind.id, ent_id, _return_filing_id, v_version_id, fact.value)
          ON CONFLICT (indicator_id, return_filing_id) WHERE return_filing_id IS NOT NULL
          DO UPDATE SET observed_value = EXCLUDED.observed_value,
                        return_filing_version_id = EXCLUDED.return_filing_version_id
          RETURNING id, (xmax = 0) AS inserted
        )
        SELECT id, inserted INTO ins_id, was_new FROM up;
        IF was_new THEN
          new_events := new_events || jsonb_build_object(
            'event_id', ins_id, 'indicator_id', ind.id, 'metric_key', ind.metric_key,
            'label', ind.label, 'severity', ind.severity, 'observed_value', fact.value,
            'threshold_value', ind.threshold_value, 'direction', ind.direction,
            'escalate', ind.escalate, 'entity_id', ent_id,
            'return_filing_id', _return_filing_id, 'return_filing_version_id', v_version_id
          );
        ELSE
          updated_events := updated_events || jsonb_build_object(
            'event_id', ins_id, 'indicator_id', ind.id, 'metric_key', ind.metric_key,
            'label', ind.label, 'severity', ind.severity, 'observed_value', fact.value,
            'threshold_value', ind.threshold_value, 'direction', ind.direction,
            'escalate', ind.escalate, 'entity_id', ent_id,
            'return_filing_id', _return_filing_id, 'return_filing_version_id', v_version_id
          );
        END IF;
      END IF;
    END LOOP;
  END LOOP;

  RETURN jsonb_build_object('new_events', new_events, 'updated_events', updated_events);
END;
$function$;
CREATE OR REPLACE FUNCTION public.fee_can_view_application_finance(_uid uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL AND (
    public.is_internal_staff_user(_uid)
    OR EXISTS (SELECT 1 FROM public.applications a
                WHERE a.id = _application_id AND a.applicant_id = _uid)
    OR public.external_can_access_application(_uid, _application_id, 'view')
  );
$function$;
CREATE OR REPLACE FUNCTION public.fp_application_link_allowed(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.applications a
     WHERE a.id = _application_id
       AND COALESCE(a.status,'') NOT IN ('approved','rejected','draft','cancelled','withdrawn')
       AND (public.is_super_admin(_user)
            OR public.can_read_application(_user, a.id)
            OR (public.has_permission(_user,'fit_and_proper_initiation','initiate_assessment')
                AND a.regulator_id IS NOT NULL
                AND a.regulator_id = ANY (public.sec_user_regulators(_user)))));
$function$;
CREATE OR REPLACE FUNCTION public.fee_totals_by_currency(_regulator_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(currency text, assessed numeric, collected numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT upper(x.currency), ROUND(sum(x.assessed),2), ROUND(sum(x.collected),2)
    FROM (
      SELECT a.currency, COALESCE(a.assessed_total,0) AS assessed, 0::numeric AS collected, ap.regulator_id
        FROM public.fee_assessments a
        JOIN public.applications ap ON ap.id = a.application_id
       WHERE a.status <> 'VOID'
      UNION ALL
      SELECT al.currency, 0::numeric, COALESCE(al.amount,0), COALESCE(ap2.regulator_id, al.regulator_id)
        FROM public.fee_payment_allocations al
        LEFT JOIN public.fee_assessments fa2 ON fa2.id = al.assessment_id
        LEFT JOIN public.applications ap2 ON ap2.id = fa2.application_id
       WHERE al.reversed_at IS NULL
    ) x
   WHERE (_regulator_id IS NULL OR x.regulator_id = _regulator_id)
     AND (public.is_super_admin(auth.uid())
          OR ((public.has_permission(auth.uid(),'fee_management','view') OR public.has_permission(auth.uid(),'fee_management','edit'))
              AND x.regulator_id = ANY (public.sec_user_regulators(auth.uid()))))
   GROUP BY 1 ORDER BY 1;
$function$;
CREATE OR REPLACE FUNCTION public.fee_arrears_report(_regulator_id uuid DEFAULT NULL::uuid, _as_of date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_sa boolean := public.is_super_admin(auth.uid());
  v_regs uuid[] := public.sec_user_regulators(auth.uid());
  v_as_of date := COALESCE(_as_of, CURRENT_DATE);
  v_out jsonb;
BEGIN
  IF v_uid IS NULL OR NOT (v_sa OR ((public.has_permission(v_uid,'fee_management','view')
                                     OR public.has_permission(v_uid,'fee_management','edit'))
                                    AND cardinality(v_regs) > 0)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF _regulator_id IS NOT NULL AND NOT v_sa AND NOT (_regulator_id = ANY (v_regs)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF v_as_of > CURRENT_DATE THEN
    RAISE EXCEPTION 'INVALID_AS_OF_DATE' USING ERRCODE='22023';
  END IF;

  WITH scoped AS (
    SELECT fa.id, fa.assessment_number, upper(fa.currency) AS currency, fa.assessed_total, fa.assessed_at,
           COALESCE(fa.request_kind, 'INITIAL') AS request_kind, fa.matter_kind,
           a.id AS application_id, a.application_number, a.status AS application_status,
           a.regulator_id, rg.name AS regulator_name, a.entity_id,
           COALESCE(NULLIF(btrim(le.name),''), NULLIF(btrim(pl.entity_name),''), NULLIF(btrim(pl.full_name),''), NULLIF(btrim(pr.full_name),''), NULLIF(btrim(pr.email),''), 'Not recorded') AS party_name,
           ((fa.assessed_at AT TIME ZONE 'UTC')::date
              + COALESCE((SELECT max(b.due_days) FROM public.fee_assessment_lines l
                            JOIN public.license_fee_bindings b ON b.id = l.binding_id
                           WHERE l.assessment_id = fa.id), 0)) AS due_date,
           COALESCE((SELECT ROUND(GREATEST(sum(l.amount),0),2) FROM public.fee_ledger_entries l
                      WHERE l.assessment_id = fa.id
                        AND (l.created_at AT TIME ZONE 'UTC')::date <= v_as_of), 0) AS outstanding,
           COALESCE((SELECT ROUND(sum(p.amount),2) FROM public.payments p
                      WHERE p.application_id = a.id AND p.status = 'pending_verification'), 0) AS awaiting_finance
      FROM public.fee_assessments fa
      JOIN public.applications a ON a.id = fa.application_id
      LEFT JOIN public.regulators rg ON rg.id = a.regulator_id
      LEFT JOIN public.licensees le ON le.id = a.entity_id
      LEFT JOIN public.profiles pr ON pr.id = a.applicant_id
      LEFT JOIN public.pre_license_users pl ON pl.id = a.applicant_id
     WHERE fa.status <> 'VOID'
       AND (fa.assessed_at AT TIME ZONE 'UTC')::date <= v_as_of
       AND (_regulator_id IS NULL OR a.regulator_id = _regulator_id)
       AND (v_sa OR a.regulator_id = ANY (v_regs))
  ), unpaid AS (
    SELECT s.*, (v_as_of - s.due_date) AS days_overdue,
           public.fee_age_bucket(v_as_of - s.due_date) AS bucket
      FROM scoped s WHERE s.outstanding > 0
  ), open_items AS (
    SELECT * FROM unpaid WHERE lower(COALESCE(application_status,'')) NOT IN ('cancelled','withdrawn','rejected')
  ), alloc AS (
    -- Scope follows the application's regulator; the stamped regulator is used only when the
    -- allocation has no application, so a record moved between regulators never shows twice.
    SELECT COALESCE(ap.regulator_id, al.regulator_id) AS regulator_id, upper(al.currency) AS currency,
           al.amount, al.base_amount, al.base_currency, al.reporting_amount, al.reporting_currency,
           -- Money paid back out of this payment for this fee, up to the position date.
           LEAST(al.amount, COALESCE((SELECT sum(l.amount) FROM public.fee_ledger_entries l
                      WHERE l.entry_type = 'REFUND' AND l.payment_id = al.payment_id
                        AND l.assessment_id = al.assessment_id
                        AND (l.created_at AT TIME ZONE 'UTC')::date <= v_as_of), 0)) AS refunded
      FROM public.fee_payment_allocations al
      LEFT JOIN public.fee_assessments fa ON fa.id = al.assessment_id
      LEFT JOIN public.applications ap ON ap.id = fa.application_id
     WHERE al.reversed_at IS NULL
       AND (al.allocated_at AT TIME ZONE 'UTC')::date <= v_as_of
       AND (_regulator_id IS NULL OR COALESCE(ap.regulator_id, al.regulator_id) = _regulator_id)
       AND (v_sa OR COALESCE(ap.regulator_id, al.regulator_id) = ANY (v_regs))
  )
  SELECT jsonb_build_object(
    'as_of', v_as_of,
    'generated_at', now(),
    'row_count', (SELECT count(*) FROM open_items),
    'excluded_closed', (SELECT count(*) FROM unpaid) - (SELECT count(*) FROM open_items),
    'rows', COALESCE((SELECT jsonb_agg(to_jsonb(r) ORDER BY r.days_overdue DESC, r.assessment_number)
                        FROM (SELECT o.id AS assessment_id, o.assessment_number, o.application_id, o.application_number,
                                     o.application_status, o.request_kind, o.matter_kind, o.regulator_name,
                                     o.party_name, o.entity_id, o.currency, o.assessed_total, o.outstanding,
                                     o.awaiting_finance, o.assessed_at, o.due_date, o.days_overdue, o.bucket
                                FROM open_items o ORDER BY o.days_overdue DESC, o.assessment_number LIMIT 500) r), '[]'::jsonb),
    'totals_by_currency', COALESCE((SELECT jsonb_agg(to_jsonb(t) ORDER BY t.currency)
                        FROM (SELECT o.currency, count(*) AS assessments, ROUND(sum(o.outstanding),2) AS outstanding,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'CURRENT'),0),2) AS current,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D1_30'),0),2) AS d1_30,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D31_60'),0),2) AS d31_60,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D61_90'),0),2) AS d61_90,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D90_PLUS'),0),2) AS d90_plus
                                FROM open_items o GROUP BY o.currency) t), '[]'::jsonb),
    'balances_by_party', COALESCE((SELECT jsonb_agg(to_jsonb(b) ORDER BY b.outstanding DESC, b.party_name)
                        FROM (SELECT o.party_name, o.entity_id, o.regulator_name, o.currency, count(*) AS assessments,
                                     ROUND(sum(o.outstanding),2) AS outstanding, max(o.days_overdue) AS oldest_days_overdue
                                FROM open_items o GROUP BY o.party_name, o.entity_id, o.regulator_name, o.currency
                               ORDER BY sum(o.outstanding) DESC LIMIT 200) b), '[]'::jsonb),
    'collections', COALESCE((SELECT jsonb_agg(to_jsonb(c) ORDER BY c.regulator_name, c.currency)
                        FROM (SELECT COALESCE(rg.name,'Not recorded') AS regulator_name, x.currency,
                                     count(*) AS allocations, ROUND(sum(x.amount),2) AS collected,
                                     ROUND(COALESCE(sum(x.refunded),0),2) AS refunded,
                                     ROUND(sum(x.amount) - COALESCE(sum(x.refunded),0),2) AS net_collected,
                                     mc.base_currency, mc.reporting_currency,
                                     ROUND(COALESCE(sum(CASE WHEN x.base_currency = mc.base_currency THEN x.base_amount
                                                             WHEN x.currency = mc.base_currency THEN x.amount END),0),2) AS base_amount,
                                     ROUND(COALESCE(sum(CASE WHEN x.reporting_currency = mc.reporting_currency THEN x.reporting_amount
                                                             WHEN x.currency = mc.reporting_currency THEN x.amount
                                                             WHEN x.base_currency = mc.reporting_currency THEN x.base_amount END),0),2) AS reporting_amount,
                                     count(*) FILTER (WHERE x.reporting_currency IS DISTINCT FROM mc.reporting_currency
                                                        AND x.currency <> mc.reporting_currency
                                                        AND x.base_currency IS DISTINCT FROM mc.reporting_currency) AS unconverted_allocations
                                FROM alloc x
                                LEFT JOIN public.regulators rg ON rg.id = x.regulator_id
                                CROSS JOIN LATERAL public.monetary_config_resolve(x.regulator_id) mc
                               GROUP BY rg.name, x.currency, mc.base_currency, mc.reporting_currency) c), '[]'::jsonb)
  ) INTO v_out;
  RETURN v_out;
END $function$;
CREATE OR REPLACE FUNCTION public.examination_create_from_plan(_item_id uuid, _payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _i public.supervisory_plan_item; _p public.supervisory_plan; _name text; _r jsonb; _id uuid; _lead uuid;
BEGIN
  _uid := public.conduct_require('prudential_supervision','manage_examination');
  SELECT * INTO _i FROM public.supervisory_plan_item WHERE id = _item_id FOR UPDATE;
  IF _i.id IS NULL THEN RAISE EXCEPTION 'not_found: planned activity' USING ERRCODE='22023'; END IF;
  SELECT * INTO _p FROM public.supervisory_plan WHERE id = _i.plan_id;
  IF NOT public.supervisory_plan_scope_permits(_uid, _p.entity_ids, _p.regulator_id) THEN
    RAISE EXCEPTION 'not_authorized: plan outside your supervisory scope' USING ERRCODE='42501'; END IF;
  IF upper(COALESCE(_p.domain_code,'PRUDENTIAL')) <> 'PRUDENTIAL' THEN
    RAISE EXCEPTION 'unsupported_plan: only prudential plans open examinations here' USING ERRCODE='22023'; END IF;
  IF _p.status NOT IN ('APPROVED','ACTIVE') THEN
    RAISE EXCEPTION 'plan_not_approved: the plan must be approved before an examination is opened from it' USING ERRCODE='22023'; END IF;
  IF _i.entity_id IS NULL OR _i.engagement_type IS NULL THEN
    RAISE EXCEPTION 'activity_not_examinable: this activity names no institution or activity type' USING ERRCODE='22023'; END IF;
  IF _i.examination_id IS NOT NULL THEN
    RAISE EXCEPTION 'examination_already_opened: this activity already has an examination' USING ERRCODE='22023'; END IF;
  IF _i.status IN ('COMPLETED','CANCELLED') THEN
    RAISE EXCEPTION 'activity_closed: this activity is completed or cancelled' USING ERRCODE='22023'; END IF;
  _lead := NULLIF(_payload->>'lead_examiner_id','')::uuid;
  IF _lead IS NULL THEN RAISE EXCEPTION 'lead_examiner_required: choose the lead examiner' USING ERRCODE='22023'; END IF;
  SELECT name INTO _name FROM public.licensees WHERE id = _i.entity_id;
  _r := public.examination_create(jsonb_build_object(
          'entity_id', _i.entity_id, 'engagement_type', _i.engagement_type,
          'title', COALESCE(NULLIF(btrim(_payload->>'title'),''), _name || ' - ' || COALESCE(_p.period_label,'') || ' planned examination'),
          'lead_examiner_id', _lead,
          'period_under_review_start', _payload->>'period_under_review_start', 'period_under_review_end', _payload->>'period_under_review_end',
          'fieldwork_start', _payload->>'fieldwork_start', 'fieldwork_end', _payload->>'fieldwork_end'));
  _id := (_r->>'id')::uuid;
  UPDATE public.examinations SET plan_id = _p.id, plan_item_id = _i.id WHERE id = _id;
  UPDATE public.supervisory_plan_item SET examination_id = _id, status = 'IN_PROGRESS', updated_at = now() WHERE id = _i.id;
  INSERT INTO public.supervisory_plan_event(plan_id, event_type, rationale, detail, actor_id)
  VALUES (_p.id, 'EXAMINATION_OPENED', 'Examination ' || COALESCE(_r->>'reference','') || ' opened for ' || COALESCE(_name,'the institution') || '.',
          jsonb_build_object('item_id', _i.id, 'examination_id', _id, 'reference', _r->>'reference', 'lead_examiner_id', _lead), _uid);
  INSERT INTO public.examination_events(examination_id, event_type, actor_id, notes, metadata)
  VALUES (_id, 'opened_from_plan', _uid, 'Opened from supervisory plan ' || COALESCE(_p.reference,''),
          jsonb_build_object('plan_id', _p.id, 'plan_reference', _p.reference, 'plan_item_id', _i.id));
  PERFORM public.create_notification(_lead, 'Examination assigned',
    'You are lead examiner of ' || COALESCE(_r->>'reference','an examination') || ' (' || COALESCE(_name,'') || '), opened from plan ' || COALESCE(_p.reference,'') || '.',
    'info', 'examination', _id::text);
  RETURN jsonb_build_object('id', _id, 'reference', _r->>'reference', 'plan_id', _p.id);
END $function$;
CREATE OR REPLACE FUNCTION public.examination_child_write_allowed(_uid uuid, _examination_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT NOT public.examination_is_prudential(_examination_id)
      OR (NOT EXISTS (SELECT 1 FROM public.examinations x WHERE x.id = _examination_id AND x.stage IN ('closed','cancelled'))
          AND (public.is_super_admin(_uid)
               OR ((public.examination_action_allowed(_uid, _examination_id, 'edit', false)
                    OR public.examination_action_allowed(_uid, _examination_id, 'workflow_action', false))
                   AND EXISTS (SELECT 1 FROM public.examinations e
                                WHERE e.id = _examination_id
                                  AND public.can_read_examination(_uid, e.entity_id)
                                  AND public.supervisory_entity_scope_permits(_uid, e.entity_id)))));
$function$;
CREATE OR REPLACE FUNCTION public.examination_child_read_allowed(_uid uuid, _examination_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT NOT public.examination_is_prudential(_examination_id)
      OR NOT public.is_internal_staff(_uid)
      OR public.is_super_admin(_uid)
      OR EXISTS (SELECT 1 FROM public.examinations e
                  WHERE e.id = _examination_id
                    AND public.can_read_examination_in_domain(_uid, e.entity_id, e.domain_code));
$function$;
CREATE OR REPLACE FUNCTION public.external_can_access_complaint_values(_user_id uuid, _complainant_id uuid, _license_holder_id uuid, _capability text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _complainant_id = _user_id
     AND (
       (_license_holder_id IS NULL AND public.has_portal_capability(_user_id, NULL, 'complaints'::public.portal_area, _capability))
       OR (_license_holder_id IS NOT NULL AND public.has_portal_capability(_user_id, _license_holder_id, 'complaints'::public.portal_area, _capability))
     );
$function$;
CREATE OR REPLACE FUNCTION public.evaluate_return_validations(_return_id uuid, _form_data jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_cfg uuid; v_rules jsonb;
BEGIN
  SELECT rf.return_configuration_id INTO v_cfg FROM public.returns_filed rf WHERE rf.id = _return_id;
  IF v_cfg IS NULL THEN
    RETURN jsonb_build_object('return_id', _return_id, 'rules', '[]'::jsonb, 'form_data', COALESCE(_form_data,'{}'::jsonb));
  END IF;
  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.severity DESC, r.name), '[]'::jsonb)
  INTO v_rules FROM public.return_validation_rules r
  WHERE r.return_config_id = v_cfg AND r.is_active = true;
  RETURN jsonb_build_object('return_id', _return_id, 'return_config_id', v_cfg, 'rules', v_rules, 'form_data', COALESCE(_form_data,'{}'::jsonb));
END; $function$;
CREATE OR REPLACE FUNCTION public.examination_action_allowed(_user_id uuid, _examination_id uuid, _action text, _require_case_team boolean DEFAULT true)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_entity uuid;
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;
  IF NOT public.can_act_on_examination(_user_id, _action) THEN RETURN false; END IF;

  SELECT entity_id INTO v_entity FROM public.examinations WHERE id=_examination_id;
  IF v_entity IS NOT NULL
     AND NOT public.regulatory_scope_allows(_user_id,'inspection_management',_action,
                                            NULL,NULL,NULL,v_entity,NULL) THEN
    RETURN false;
  END IF;

  IF _require_case_team
     AND public.examination_case_team_role(_user_id,_examination_id) IS NULL THEN
    RETURN false;
  END IF;
  RETURN true;
END; $function$;
CREATE OR REPLACE FUNCTION public.get_form_version_usage_counts(_template_id uuid)
 RETURNS TABLE(version_id uuid, in_progress_count bigint, submitted_response_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHORIZED' USING ERRCODE = 'insufficient_privilege';
  END IF;
  IF NOT (public.has_role(v_uid,'super_admin'::app_role)
       OR public.has_role(v_uid,'admin'::app_role)
       OR public.has_role(v_uid,'supervisor'::app_role)
       OR public.has_role(v_uid,'licensing_officer'::app_role)
       OR public.has_role(v_uid,'analyst'::app_role)) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = 'insufficient_privilege';
  END IF;

  RETURN QUERY
  WITH vs AS (
    SELECT id FROM public.form_versions WHERE template_id = _template_id
  ),
  app_counts AS (
    SELECT
      COALESCE(NULLIF(v.k,'')::uuid, a.form_version_id) AS vid,
      count(*)::bigint AS cnt
    FROM public.applications a
    LEFT JOIN LATERAL jsonb_each_text(COALESCE(a.data->'form_version_ids','{}'::jsonb)) v(k, val)
      ON val::uuid IN (SELECT id FROM vs)
    WHERE a.status IN ('draft','in_progress','resubmission_requested','query_raised','submitted')
      AND (
        a.form_version_id IN (SELECT id FROM vs)
        OR val::uuid IN (SELECT id FROM vs)
      )
    GROUP BY 1
  ),
  resp_counts AS (
    SELECT fr.version_id AS vid, count(*)::bigint AS cnt
    FROM public.form_responses fr
    WHERE fr.version_id IN (SELECT id FROM vs)
      AND fr.status = 'submitted'
    GROUP BY 1
  )
  SELECT
    vs.id,
    COALESCE((SELECT cnt FROM app_counts WHERE vid = vs.id), 0),
    COALESCE((SELECT cnt FROM resp_counts WHERE vid = vs.id), 0)
  FROM vs;
END;
$function$;
CREATE OR REPLACE FUNCTION public.fp_staff_covers(_user uuid, _regulators uuid[], _any boolean DEFAULT false)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _user IS NOT NULL AND (
    public.is_super_admin(_user)
    OR (cardinality(COALESCE(_regulators,'{}'::uuid[])) > 0
        AND CASE WHEN _any THEN _regulators && public.sec_user_regulators(_user)
                 ELSE _regulators <@ public.sec_user_regulators(_user) END));
$function$;
CREATE OR REPLACE FUNCTION public.fp_assessment_initiate_for_application(_individual_id uuid, _application_ref text, _declaration_data jsonb DEFAULT '{}'::jsonb, _role_id uuid DEFAULT NULL::uuid, _licensee_id uuid DEFAULT NULL::uuid, _role_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _ref text := btrim(COALESCE(_application_ref, ''));
  _app record;
  _created jsonb;
  _assessment_id uuid;
  _link_id uuid;
BEGIN
  PERFORM public.enforce_permission('fit_and_proper_initiation','initiate_assessment');

  IF _ref = '' THEN
    RAISE EXCEPTION 'application reference is required' USING ERRCODE = '22023';
  END IF;

  SELECT a.id, a.application_number, a.regulator_id, a.status, a.entity_id
    INTO _app
    FROM public.applications a
   WHERE a.application_number = _ref
      OR (_ref ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' AND a.id = _ref::uuid)
   LIMIT 1;

  -- One answer for "does not exist" and "not yours to see".
  IF _app.id IS NULL OR NOT (public.can_read_application(_uid, _app.id)
                            OR public.fp_application_link_allowed(_uid, _app.id)) THEN
    RAISE EXCEPTION 'application % was not found', _ref USING ERRCODE = '22023';
  END IF;
  IF _app.status IN ('approved','rejected','draft','cancelled','withdrawn') THEN
    RAISE EXCEPTION 'application % is % and cannot take a new fit and proper case', _app.application_number, _app.status
      USING ERRCODE = '22023';
  END IF;

  IF _licensee_id IS NOT NULL AND _licensee_id IS DISTINCT FROM _app.entity_id THEN RAISE EXCEPTION 'Institution does not match the linked application' USING ERRCODE='22023'; END IF; _created := public.fp_assessment_initiate(
    _individual_id,
    'initial',
    COALESCE(_declaration_data, '{}'::jsonb)
      || jsonb_build_object('linked_application_id', _app.application_number),
    _role_id,
    _app.entity_id,
    _app.regulator_id);
  _assessment_id := (_created->>'id')::uuid;

  INSERT INTO public.application_fp_links (application_id, assessment_id, role_note, is_required, linked_by)
  VALUES (_app.id, _assessment_id, NULLIF(btrim(COALESCE(_role_note, '')), ''), true, _uid)
  RETURNING id INTO _link_id;

  PERFORM public.fp_audit_event(
    'fp.assessment.application_linked', 'fp_assessment', _assessment_id, NULL,
    jsonb_build_object('application_id', _app.id, 'application_number', _app.application_number, 'link_id', _link_id),
    jsonb_build_object('individual_id', _individual_id, 'assessment_id', _assessment_id, 'application_id', _app.id),
    NULL, 'CREATE');

  RETURN _created || jsonb_build_object('application_id', _app.id, 'application_link_id', _link_id);
END;
$function$;
CREATE OR REPLACE FUNCTION public.fp_regulator_positions(_individual_id uuid)
 RETURNS TABLE(regulator_id uuid, regulator_name text, determination_id uuid, outcome text, rationale text, determined_by uuid, determined_at timestamp with time zone, effective_from date, condition_count integer, coordination_state text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_distinct integer;
  v_regulators integer;
  v_pending boolean;
  v_state text;
BEGIN
  CREATE TEMP TABLE _fp_pos ON COMMIT DROP AS
  SELECT d.regulator_id, d.id AS determination_id, d.outcome, d.rationale,
         d.determined_by, d.determined_at, d.effective_from
  FROM public.fp_determinations d
  WHERE d.individual_id = _individual_id AND d.is_current;

  SELECT count(DISTINCT p.outcome), count(DISTINCT p.regulator_id) INTO v_distinct, v_regulators FROM _fp_pos p;

  SELECT EXISTS (
    SELECT 1 FROM public.coordination_cases c
    WHERE c.subject_type = 'fp_individual' AND c.subject_id = _individual_id
      AND c.status <> 'closed'
  ) INTO v_pending;

  IF v_regulators <= 1 THEN
    v_state := 'SINGLE_REGULATOR';
  ELSIF v_distinct > 1 THEN
    v_state := CASE WHEN v_pending THEN 'COORDINATION_PENDING' ELSE 'DISAGREEMENT' END;
  ELSE
    v_state := 'ALIGNED';
  END IF;

  RETURN QUERY
  SELECT p.regulator_id,
         r.name::text,
         p.determination_id, p.outcome, p.rationale, p.determined_by,
         p.determined_at, p.effective_from,
         (SELECT count(*)::int FROM public.fp_conditions fc WHERE fc.determination_id = p.determination_id),
         v_state
  FROM _fp_pos p
  LEFT JOIN public.regulators r ON r.id = p.regulator_id
  WHERE public.fp_regulator_visible(p.regulator_id)
  ORDER BY p.determined_at DESC NULLS LAST;
END;
$function$;
CREATE OR REPLACE FUNCTION public.import_return_form_data(_return_id uuid, _strategy text, _rows jsonb)
 RETURNS TABLE(values_written integer, forms_touched uuid[])
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_row JSONB;
  v_form_id UUID;
  v_version_id UUID;
  v_field_id TEXT;
  v_field_name TEXT;
  v_field_value TEXT;
  v_existing TEXT;
  v_written INT := 0;
  v_forms UUID[] := '{}';
  v_authorized BOOLEAN;
BEGIN
  IF _strategy NOT IN ('replace','fill_blanks') THEN
    RAISE EXCEPTION 'invalid strategy %', _strategy USING ERRCODE = '22023';
  END IF;

  SELECT EXISTS(
    SELECT 1 FROM public.returns_filed r
    LEFT JOIN public.profiles p ON p.id = auth.uid()
    WHERE r.id = _return_id
      AND (
        (p.licensee_id IS NOT NULL
          AND (p.licensee_id = r.entity_id OR p.licensee_id = r.on_behalf_of_licensee_id))
        OR r.entity_id IN (SELECT ppoc_mapped_licensee_ids(auth.uid()))
        OR r.on_behalf_of_licensee_id IN (SELECT ppoc_mapped_licensee_ids(auth.uid()))
        OR public.external_can_access_return_filed(auth.uid(), r.id, 'can_submit_returns')
        OR has_role(auth.uid(), 'admin'::app_role)
        OR has_role(auth.uid(), 'super_admin'::app_role)
      )
  ) INTO v_authorized;

  IF NOT v_authorized THEN
    RAISE EXCEPTION 'not authorized to import into this return' USING ERRCODE = '42501';
  END IF;

  FOR v_row IN SELECT * FROM jsonb_array_elements(_rows)
  LOOP
    v_form_id := (v_row->>'form_id')::UUID;
    v_version_id := NULLIF(v_row->>'form_version_id','')::UUID;
    v_field_id := v_row->>'field_id';
    v_field_name := v_row->>'field_name';
    v_field_value := v_row->>'field_value';

    IF v_form_id IS NULL OR v_field_id IS NULL OR v_field_name IS NULL THEN
      CONTINUE;
    END IF;

    IF _strategy = 'fill_blanks' THEN
      SELECT field_value INTO v_existing
      FROM public.return_form_data
      WHERE return_id = _return_id AND form_id = v_form_id AND field_id = v_field_id;
      IF v_existing IS NOT NULL AND v_existing <> '' THEN
        CONTINUE;
      END IF;
    END IF;

    INSERT INTO public.return_form_data
      (return_id, form_id, field_id, field_name, field_value, form_version_id)
    VALUES
      (_return_id, v_form_id, v_field_id, v_field_name, COALESCE(v_field_value,''), v_version_id)
    ON CONFLICT (return_id, form_id, field_id)
    DO UPDATE SET
      field_value = EXCLUDED.field_value,
      field_name = EXCLUDED.field_name,
      form_version_id = COALESCE(EXCLUDED.form_version_id, public.return_form_data.form_version_id),
      updated_at = now();

    v_written := v_written + 1;
    IF NOT (v_form_id = ANY(v_forms)) THEN
      v_forms := array_append(v_forms, v_form_id);
    END IF;
  END LOOP;

  values_written := v_written;
  forms_touched := v_forms;
  RETURN NEXT;
END;
$function$;
CREATE OR REPLACE FUNCTION public.fp_regulator_visible(_row_regulator_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(auth.uid())
      OR (_row_regulator_id IS NOT NULL
          AND _row_regulator_id = ANY(public.sec_user_regulators(auth.uid())));
$function$;
CREATE OR REPLACE FUNCTION public.get_application_actions(_application_id uuid)
 RETURNS TABLE(id uuid, application_id uuid, action text, comments text, actor_id uuid, actor_email text, actor_name text, created_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_is_internal boolean;
  v_owner uuid;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHORIZED' USING ERRCODE = 'insufficient_privilege';
  END IF;

  v_is_internal := public.has_role(v_uid, 'super_admin'::app_role)
                OR public.has_role(v_uid, 'admin'::app_role)
                OR public.has_role(v_uid, 'supervisor'::app_role)
                OR public.has_role(v_uid, 'licensing_officer'::app_role)
                OR public.has_role(v_uid, 'analyst'::app_role);

  SELECT a.applicant_id INTO v_owner
  FROM public.applications a
  WHERE a.id = _application_id;

  IF v_owner IS NULL THEN
    RETURN;
  END IF;
  IF NOT v_is_internal AND v_owner <> v_uid THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = 'insufficient_privilege';
  END IF;

  RETURN QUERY
  SELECT
    aa.id,
    aa.application_id,
    aa.action,
    aa.comments,
    aa.actor_id,
    COALESCE(p.email, pl.email)         AS actor_email,
    COALESCE(p.full_name, pl.full_name) AS actor_name,
    aa.created_at
  FROM public.approval_actions aa
  LEFT JOIN public.profiles          p  ON p.id  = aa.actor_id
  LEFT JOIN public.pre_license_users pl ON pl.id = aa.actor_id
  WHERE aa.application_id = _application_id
  ORDER BY aa.created_at ASC;
END;
$function$;
CREATE OR REPLACE FUNCTION public.fp_record_committee_decision(_assessment_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_committee public.fp_committees;
  v_assessment public.fp_assessments;
  v_roster jsonb;
  v_tally jsonb;
  v_approve numeric := 0;
  v_reject numeric := 0;
  v_abstain numeric := 0;
  v_conditional numeric := 0;
  v_votes integer := 0;
  v_entitled integer := 0;
  v_total numeric := 0;
  v_pct numeric := 0;
  v_quorum_met boolean;
  v_outcome text;
  v_id uuid;
  v_recused integer := 0;
  v_proposals jsonb;
BEGIN
  IF NOT (public.is_super_admin(auth.uid())
          OR public.has_permission(auth.uid(), 'fit_and_proper', 'edit')) THEN
    RAISE EXCEPTION 'Not authorized to record a committee decision' USING ERRCODE = 'insufficient_privilege';
  END IF;

  SELECT * INTO v_assessment FROM public.fp_assessments WHERE id = _assessment_id;
  IF v_assessment.id IS NULL THEN
    RAISE EXCEPTION 'Assessment % not found', _assessment_id USING ERRCODE = 'no_data_found';
  END IF;
  IF v_assessment.committee_id IS NULL THEN
    RAISE EXCEPTION 'Assessment % has no committee assigned', _assessment_id USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM public.fp_committee_decision_snapshots WHERE assessment_id = _assessment_id) THEN
    RAISE EXCEPTION 'Committee decision already snapshotted for assessment %', _assessment_id
      USING ERRCODE = 'unique_violation';
  END IF;

  SELECT * INTO v_committee FROM public.fp_committees WHERE id = v_assessment.committee_id;

  SELECT coalesce(jsonb_agg(jsonb_build_object(
           'member_id', m.id, 'user_id', m.user_id, 'member_role', m.member_role,
           'vote_weight', m.vote_weight, 'is_active', m.is_active,
           'vote', v.vote, 'justification', v.justification, 'voted_at', v.voted_at,
           'proposed_conditions', v.proposed_conditions,
           'recused', rc.id IS NOT NULL, 'recusal_reason', rc.reason, 'recused_at', rc.recorded_at
         ) ORDER BY m.added_at), '[]'::jsonb)
    INTO v_roster
  FROM public.fp_committee_members m
  LEFT JOIN public.fp_committee_votes v
    ON v.member_id = m.id AND v.assessment_id = _assessment_id
  LEFT JOIN public.fp_committee_recusals rc
    ON rc.member_id = m.id AND rc.assessment_id = _assessment_id
  WHERE m.committee_id = v_committee.id AND m.is_active;

  SELECT count(*)::int INTO v_recused
  FROM public.fp_committee_recusals rc WHERE rc.assessment_id = _assessment_id;

  SELECT coalesce(jsonb_agg(p.value || jsonb_build_object('member_id', v.member_id)), '[]'::jsonb)
    INTO v_proposals
  FROM public.fp_committee_votes v
  CROSS JOIN LATERAL jsonb_array_elements(
    CASE WHEN jsonb_typeof(v.proposed_conditions) = 'array' THEN v.proposed_conditions ELSE '[]'::jsonb END) p
  WHERE v.assessment_id = _assessment_id AND v.vote = 'conditional';

  SELECT count(*)::int INTO v_entitled
  FROM public.fp_committee_members m
  WHERE m.committee_id = v_committee.id AND m.is_active
    AND NOT EXISTS (SELECT 1 FROM public.fp_committee_recusals rc
                     WHERE rc.member_id = m.id AND rc.assessment_id = _assessment_id);

  -- Only votes cast by entitled (active) members of this committee count.
  SELECT count(*)::int,
         coalesce(sum(CASE WHEN v.vote = 'approve' THEN coalesce(v.weight,1) ELSE 0 END),0),
         coalesce(sum(CASE WHEN v.vote = 'reject' THEN coalesce(v.weight,1) ELSE 0 END),0),
         coalesce(sum(CASE WHEN v.vote = 'abstain' THEN coalesce(v.weight,1) ELSE 0 END),0),
         coalesce(sum(CASE WHEN v.vote = 'conditional' THEN coalesce(v.weight,1) ELSE 0 END),0)
    INTO v_votes, v_approve, v_reject, v_abstain, v_conditional
  FROM public.fp_committee_votes v
  JOIN public.fp_committee_members m
    ON m.id = v.member_id AND m.committee_id = v_committee.id AND m.is_active
  WHERE v.assessment_id = _assessment_id
    AND NOT EXISTS (SELECT 1 FROM public.fp_committee_recusals rc
                     WHERE rc.member_id = m.id AND rc.assessment_id = _assessment_id);

  -- "Approve with conditions" is a favourable vote. Recused members are outside the count;
  -- the configured minimum quorum itself is never reduced.
  -- Abstentions are recorded but excluded from the approval denominator.
  v_total := v_approve + v_reject + v_conditional;
  v_pct := CASE WHEN v_total > 0 THEN round(((v_approve + v_conditional) / v_total) * 100, 2) ELSE 0 END;
  v_quorum_met := v_votes >= coalesce(v_committee.quorum, 1);

  IF NOT v_quorum_met THEN
    v_outcome := 'insufficient_quorum';
  ELSIF v_total = 0 THEN
    -- quorum reached but every vote was an abstention: no decision can be taken
    v_outcome := 'insufficient_quorum';
    v_quorum_met := false;
  ELSIF v_pct >= coalesce(v_committee.approval_threshold_pct, 50) THEN
    v_outcome := CASE WHEN v_conditional > 0 THEN 'approved_with_conditions' ELSE 'approved' END;
  ELSE
    v_outcome := 'rejected';
  END IF;

  v_tally := jsonb_build_object(
    'votes', v_votes,
    'entitled_members', v_entitled,
    'total_weight', v_total,
    'approve_weight', v_approve,
    'reject_weight', v_reject,
    'abstain_weight', v_abstain,
    'conditional_weight', v_conditional,
    'favourable_weight', v_approve + v_conditional,
    'recused_members', v_recused,
    'proposed_conditions', v_proposals,
    'approval_pct', v_pct
  );

  INSERT INTO public.fp_committee_decision_snapshots (
    assessment_id, committee_id, regulator_id, quorum, approval_threshold_pct,
    member_roster, tally, outcome, quorum_met, taken_by
  ) VALUES (
    _assessment_id, v_committee.id, coalesce(v_assessment.regulator_id, v_committee.regulator_id),
    coalesce(v_committee.quorum, 1), coalesce(v_committee.approval_threshold_pct, 50),
    v_roster, v_tally, v_outcome, v_quorum_met, auth.uid()
  ) RETURNING id INTO v_id;

  RETURN v_id;
END;
$function$;
CREATE OR REPLACE FUNCTION public.fp_find_duplicate_candidates(_full_name text, _date_of_birth date DEFAULT NULL::date, _national_id text DEFAULT NULL::text, _limit integer DEFAULT 10)
 RETURNS TABLE(id uuid, full_name text, date_of_birth date, national_id text, status text, name_similarity numeric, dob_match boolean, id_match boolean, match_score numeric, match_reason text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT i.id, i.full_name, i.date_of_birth, i.national_id, i.status,
         round(similarity(lower(coalesce(i.full_name,'')), lower(coalesce(_full_name,'')))::numeric, 3) AS name_similarity,
         (_date_of_birth IS NOT NULL AND i.date_of_birth = _date_of_birth) AS dob_match,
         (_national_id IS NOT NULL AND nullif(trim(_national_id),'') IS NOT NULL
            AND lower(trim(i.national_id)) = lower(trim(_national_id))) AS id_match,
         round((
           0.6 * similarity(lower(coalesce(i.full_name,'')), lower(coalesce(_full_name,'')))::numeric
           + CASE WHEN _date_of_birth IS NOT NULL AND i.date_of_birth = _date_of_birth THEN 0.25 ELSE 0 END
           + CASE WHEN _national_id IS NOT NULL AND nullif(trim(_national_id),'') IS NOT NULL
                    AND lower(trim(i.national_id)) = lower(trim(_national_id)) THEN 0.15 ELSE 0 END
         )::numeric, 3) AS match_score,
         concat_ws(' + ',
           CASE WHEN similarity(lower(coalesce(i.full_name,'')), lower(coalesce(_full_name,''))) >= 0.35
                THEN 'similar name' END,
           CASE WHEN _date_of_birth IS NOT NULL AND i.date_of_birth = _date_of_birth THEN 'same date of birth' END,
           CASE WHEN _national_id IS NOT NULL AND nullif(trim(_national_id),'') IS NOT NULL
                     AND lower(trim(i.national_id)) = lower(trim(_national_id)) THEN 'same identifier' END
         ) AS match_reason
  FROM public.fp_individuals i
  WHERE public.fp_staff_covers_individual(auth.uid(), i.id)
    AND (
      similarity(lower(coalesce(i.full_name,'')), lower(coalesce(_full_name,''))) >= 0.35
      OR (_date_of_birth IS NOT NULL AND i.date_of_birth = _date_of_birth)
      OR (_national_id IS NOT NULL AND nullif(trim(_national_id),'') IS NOT NULL
          AND lower(trim(i.national_id)) = lower(trim(_national_id)))
    )
  ORDER BY match_score DESC, i.full_name
  LIMIT greatest(coalesce(_limit,10), 1);
$function$;
CREATE OR REPLACE FUNCTION public.get_fp_determination_audit_log(_determination_id uuid)
 RETURNS TABLE(id uuid, action text, user_id uuid, actor_name text, created_at timestamp with time zone, metadata jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT al.id, al.action, al.user_id, p.full_name, al.created_at, al.metadata
  FROM public.audit_logs al
  LEFT JOIN public.profiles p ON p.id = al.user_id
  WHERE al.entity_type = 'fp_determination'
    AND al.entity_id = _determination_id::text
    AND public.is_fp_staff(auth.uid())
  ORDER BY al.created_at DESC
  LIMIT 100;
$function$;
CREATE OR REPLACE FUNCTION public.fp_assessment_comparison(_assessment_id uuid)
 RETURNS TABLE(check_type text, title text, change_class text, current_severity text, prior_severity text, current_finding_id uuid, prior_finding_id uuid, prior_assessment_id uuid)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_individual uuid;
  v_created timestamptz;
  v_prior uuid;
BEGIN
  SELECT a.individual_id, a.created_at INTO v_individual, v_created
  FROM public.fp_assessments a
  WHERE a.id = _assessment_id
    AND public.fp_staff_covers_assessment(auth.uid(), a.id);
  IF v_individual IS NULL THEN
    RETURN;
  END IF;

  SELECT a.id INTO v_prior
  FROM public.fp_assessments a
  WHERE a.individual_id = v_individual
    AND a.id <> _assessment_id
    AND a.created_at < v_created
  ORDER BY a.created_at DESC
  LIMIT 1;

  RETURN QUERY
  WITH sev AS (
    SELECT * FROM (VALUES ('high',3),('medium',2),('low',1),('none',0)) s(name, rank)
  ),
  cur AS (
    SELECT f.id, coalesce(f.check_type,'other') AS check_type, coalesce(f.title,'(untitled)') AS title,
           coalesce(f.severity,'none') AS severity
    FROM public.fp_findings f WHERE f.assessment_id = _assessment_id
  ),
  pri AS (
    SELECT f.id, coalesce(f.check_type,'other') AS check_type, coalesce(f.title,'(untitled)') AS title,
           coalesce(f.severity,'none') AS severity
    FROM public.fp_findings f WHERE v_prior IS NOT NULL AND f.assessment_id = v_prior
  )
  SELECT coalesce(c.check_type, p.check_type),
         coalesce(c.title, p.title),
         CASE
           WHEN p.id IS NULL THEN 'new'
           WHEN c.id IS NULL THEN 'resolved'
           WHEN (SELECT rank FROM sev WHERE name = c.severity) >
                (SELECT rank FROM sev WHERE name = p.severity) THEN 'worsened'
           WHEN c.severity IS DISTINCT FROM p.severity THEN 'changed'
           ELSE 'unchanged'
         END,
         c.severity, p.severity, c.id, p.id, v_prior
  FROM cur c
  FULL OUTER JOIN pri p ON p.check_type = c.check_type AND p.title = c.title
  ORDER BY 1, 2;
END;
$function$;
CREATE OR REPLACE FUNCTION public.has_portal_capability(_user_id uuid, _entity_id uuid, _area portal_area, _capability text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_module text;
  v_action text;
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;
  IF auth.uid() IS NOT NULL AND auth.uid() <> _user_id AND NOT public.is_internal_staff_user(auth.uid()) THEN
    RETURN false;
  END IF;
  IF public.is_internal_staff_user(_user_id) OR public.has_role(_user_id, 'super_admin'::app_role) THEN
    RETURN true;
  END IF;

  v_module := CASE _area
    WHEN 'licensing'        THEN 'licensing'
    WHEN 'returns'          THEN 'returns_management'
    WHEN 'complaints'       THEN 'complaint_management'
    WHEN 'fp_declarations'  THEN 'fit_and_proper'
  END;

  v_action := CASE _capability
    WHEN 'can_submit'                  THEN 'submit'
    WHEN 'can_submit_returns'          THEN 'submit'
    WHEN 'can_submit_complaints'       THEN 'submit'
    WHEN 'can_submit_fp_declarations'  THEN 'submit'
    WHEN 'can_upload_documents'        THEN 'upload_documents'
    WHEN 'can_view_status'             THEN 'view_status'
    WHEN 'can_respond_rfi'             THEN 'respond_rfi'
    ELSE _capability
  END;

  RETURN public.sec_has_permission(_user_id, v_module, v_action);
END;
$function$;
CREATE OR REPLACE FUNCTION public.legacy_return_review_decision(_return_id uuid, _decision text, _comments text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _before jsonb; _after jsonb; _target text; _status text;
BEGIN
  IF _decision NOT IN ('approve','request_edit','reject') THEN
    RAISE EXCEPTION 'Invalid decision %', _decision USING ERRCODE='22023';
  END IF;
  PERFORM public.returns_require(CASE WHEN _decision='approve' THEN 'approve' ELSE 'review' END);
  _uid := auth.uid();
  SELECT to_jsonb(r) INTO _before FROM public.returns_filed r WHERE r.id=_return_id;
  IF _before IS NULL THEN RAISE EXCEPTION 'Return not found' USING ERRCODE='P0002'; END IF;
  _status := upper(coalesce(_before->>'workflow_status',''));
  IF _status NOT IN ('SUB','TBR') THEN
    RAISE EXCEPTION 'Return is not awaiting review (status %)', _status USING ERRCODE='22023';
  END IF;
  IF _decision <> 'approve' AND coalesce(length(btrim(_comments)),0) < 10 THEN
    RAISE EXCEPTION 'A rationale of at least 10 characters is required' USING ERRCODE='22023';
  END IF;
  _target := CASE _decision WHEN 'approve' THEN 'VAL' WHEN 'request_edit' THEN 'TBR' ELSE 'REJ' END;
  UPDATE public.returns_filed SET workflow_status=_target, updated_by=_uid, updated_at=now()
  WHERE id=_return_id RETURNING to_jsonb(returns_filed) INTO _after;
  PERFORM public.log_compliance_audit(
    (CASE WHEN _decision='approve' THEN 'APPROVE' WHEN _decision='reject' THEN 'REJECT' ELSE 'WORKFLOW_TRANSITION' END)::compliance_audit_action,
    'legacy_return',_return_id::text,_before,_after,_comments);
  RETURN _after;
END; $function$;
CREATE OR REPLACE FUNCTION public.license_condition_create(_license_id uuid, _category text, _description text, _application_id uuid DEFAULT NULL::uuid, _due_date date DEFAULT NULL::date, _monitoring_owner text DEFAULT NULL::text, _notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _row record;
BEGIN
  PERFORM public.enforce_permission('license_management','manage_conditions');
  IF _description IS NULL OR length(btrim(_description)) < 5 THEN
    RAISE EXCEPTION 'condition description is required' USING ERRCODE='22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.licenses WHERE id = _license_id) THEN
    RAISE EXCEPTION 'license not found' USING ERRCODE='22023';
  END IF;
  INSERT INTO public.license_conditions (license_id, application_id, category, description,
    due_date, monitoring_owner, notes, status, created_by)
  VALUES (_license_id, _application_id, COALESCE(NULLIF(btrim(_category),''),'other'),
          btrim(_description), _due_date, NULLIF(btrim(_monitoring_owner),''),
          NULLIF(btrim(_notes),''), 'open', _uid)
  RETURNING * INTO _row;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (_uid,'license.condition.created','license_condition',_row.id,
          jsonb_build_object('license_id',_license_id,'after',to_jsonb(_row)));
  RETURN to_jsonb(_row);
END; $function$;
CREATE OR REPLACE FUNCTION public.license_case(_license_id uuid, _audience text DEFAULT 'internal'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  l record; ent record; pol jsonb;
  v_internal boolean;
  v_open_conditions int; v_overdue_conditions int;
  v_matter record; v_renewal record;
  v_days numeric; v_sla_state text; v_stage text; v_waiting text;
  v_priority text; v_priority_reason text;
  v_blockers jsonb := '[]'::jsonb; v_next jsonb;
  v_last timestamptz;
  v_owner_id uuid; v_owner_name text; v_team text;
  v_sa_supervisor uuid;
  v_actions jsonb := '[]'::jsonb;
BEGIN
  v_internal := public.is_super_admin(auth.uid()) OR public.has_permission(auth.uid(),'license_management','view');

  SELECT * INTO l FROM public.licenses WHERE id = _license_id;
  IF l IS NULL THEN RAISE EXCEPTION 'LICENSE_NOT_FOUND' USING ERRCODE = '22023'; END IF;

  IF NOT v_internal AND l.holder_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO ent FROM public.licensees WHERE id = public.entity_for_license(l.id) LIMIT 1;
  pol := public.license_lifecycle_policy(l.sector_id, l.sub_sector_id, l.category_id);

  SELECT count(*) FILTER (WHERE status IN ('open','in_progress')),
         count(*) FILTER (WHERE status IN ('open','in_progress') AND due_date < current_date)
    INTO v_open_conditions, v_overdue_conditions
    FROM public.license_conditions WHERE license_id = l.id;

  SELECT * INTO v_matter FROM public.license_lifecycle_matters
   WHERE license_id = l.id AND status = 'open'
   ORDER BY CASE matter_kind WHEN 'revocation' THEN 1 WHEN 'suspension' THEN 2 WHEN 'renewal' THEN 3 ELSE 4 END, opened_at
   LIMIT 1;

  SELECT * INTO v_renewal FROM public.license_renewals
   WHERE license_id = l.id AND status NOT IN ('approved','refused','withdrawn')
   ORDER BY created_at DESC LIMIT 1;

  v_days := CASE WHEN l.valid_until IS NULL THEN NULL
                 ELSE EXTRACT(EPOCH FROM (l.valid_until - now())) / 86400 END;

  v_sla_state := CASE
    WHEN l.status IN ('revoked','surrendered') THEN 'closed'
    WHEN v_days IS NULL THEN 'on_track'
    WHEN v_days < 0 THEN 'breached'
    WHEN v_days <= COALESCE((pol->>'renewal_window_days')::int, 90) THEN 'due_soon'
    ELSE 'on_track' END;

  v_stage := CASE
    WHEN l.status = 'revoked' THEN 'REVOKED'
    WHEN l.status = 'surrendered' THEN 'SURRENDERED'
    WHEN l.status = 'expired' THEN 'EXPIRY_REVIEW'
    WHEN l.status = 'suspended' THEN 'SUSPENDED'
    WHEN v_matter.matter_kind = 'revocation' THEN 'REVOCATION_REVIEW'
    WHEN v_matter.matter_kind = 'suspension' THEN 'SUSPENSION_REVIEW'
    WHEN v_matter.matter_kind = 'surrender' THEN 'SURRENDER_REVIEW'
    WHEN v_matter.matter_kind = 'variation' THEN 'VARIATION'
    WHEN v_renewal.id IS NOT NULL THEN 'RENEWAL'
    WHEN v_sla_state = 'breached' THEN 'EXPIRY_REVIEW'
    WHEN v_sla_state = 'due_soon' THEN 'RENEWAL_DUE'
    WHEN v_open_conditions > 0 THEN 'ACTIVE_WITH_CONDITIONS'
    WHEN l.status = 'active' THEN 'ACTIVE'
    ELSE upper(COALESCE(l.status,'UNKNOWN')) END;

  v_waiting := COALESCE(
    CASE WHEN v_renewal.status = 'information_requested' THEN 'entity' END,
    v_matter.waiting_on,
    CASE WHEN v_open_conditions > 0 THEN 'entity' ELSE 'regulator' END);

  IF l.status IN ('revoked','surrendered') THEN
    v_priority := 'low'; v_priority_reason := 'Licence closed';
  ELSIF l.status = 'suspended' OR v_matter.matter_kind IN ('revocation','suspension') THEN
    v_priority := 'critical'; v_priority_reason := 'Adverse lifecycle action in progress';
  ELSIF v_sla_state = 'breached' OR v_overdue_conditions > 0 THEN
    v_priority := 'high'; v_priority_reason := CASE WHEN v_sla_state = 'breached' THEN 'Licence past expiry' ELSE 'Overdue licence conditions' END;
  ELSIF v_sla_state = 'due_soon' THEN
    v_priority := 'medium'; v_priority_reason := 'Renewal window open';
  ELSE
    v_priority := 'low'; v_priority_reason := 'No open lifecycle matter';
  END IF;

  IF v_overdue_conditions > 0 THEN
    v_blockers := v_blockers || jsonb_build_object('key','overdue_conditions','label', v_overdue_conditions || ' overdue condition(s)','href','/licenses/' || l.id || '?tab=conditions');
  END IF;
  IF v_sla_state = 'breached' AND l.status = 'active' THEN
    v_blockers := v_blockers || jsonb_build_object('key','past_expiry','label','Licence term has elapsed','href','/licenses/' || l.id || '?tab=renewal');
  END IF;

  v_next := CASE
    WHEN l.status IN ('revoked','surrendered') THEN NULL
    WHEN v_renewal.id IS NOT NULL AND v_renewal.status = 'information_requested'
      THEN jsonb_build_object('key','AWAIT_RENEWAL_INFORMATION','label','Awaiting renewal information','href','/licenses/' || l.id || '?tab=renewal','permission','license_management.view')
    WHEN v_renewal.id IS NOT NULL
      THEN jsonb_build_object('key','APPROVE_RENEWAL','label','Decide renewal','href','/licenses/' || l.id || '?tab=renewal','permission','license_management.approve')
    WHEN v_matter.matter_kind = 'suspension'
      THEN jsonb_build_object('key','SUSPEND','label','Conclude suspension review','href','/licenses/' || l.id || '?tab=adverse','permission','license_management.manage_license_actions')
    WHEN v_matter.matter_kind = 'revocation'
      THEN jsonb_build_object('key','REVOKE','label','Conclude revocation review','href','/licenses/' || l.id || '?tab=adverse','permission','license_management.manage_license_actions')
    WHEN v_matter.matter_kind = 'surrender'
      THEN jsonb_build_object('key','ACCEPT_SURRENDER','label','Decide surrender','href','/licenses/' || l.id || '?tab=adverse','permission','license_management.manage_license_actions')
    WHEN l.status = 'suspended'
      THEN jsonb_build_object('key','REINSTATE','label','Consider reinstatement','href','/licenses/' || l.id || '?tab=adverse','permission','license_management.manage_license_actions')
    WHEN v_sla_state = 'breached' AND l.status = 'active'
      THEN jsonb_build_object('key','MARK_EXPIRED','label','Complete expiry review','href','/licenses/' || l.id || '?tab=renewal','permission','license_management.manage_license_actions')
    WHEN v_sla_state = 'due_soon'
      THEN jsonb_build_object('key','START_RENEWAL','label','Start renewal','href','/licenses/' || l.id || '?tab=renewal','permission','license_management.workflow_action')
    WHEN v_overdue_conditions > 0
      THEN jsonb_build_object('key','REVIEW_CONDITIONS','label','Review overdue conditions','href','/licenses/' || l.id || '?tab=conditions','permission','license_management.manage_conditions')
    ELSE NULL END;

  SELECT max(created_at) INTO v_last FROM public.license_actions WHERE license_id = l.id;

  -- owner / team resolution (honest nulls when team-owned only)
  v_owner_id := COALESCE(ent.regulator_officer_id, ent.assigned_supervisor_id);
  SELECT sa.supervisor_id, sa.supervisor_name, sa.team
    INTO v_sa_supervisor, v_owner_name, v_team
    FROM public.entity_supervision_assignments sa
   WHERE ent.id IS NOT NULL AND sa.entity_id = ent.id
     AND COALESCE(sa.status,'active') = 'active'
   ORDER BY sa.effective_from DESC NULLS LAST LIMIT 1;
  IF v_owner_id IS NULL THEN v_owner_id := v_sa_supervisor; END IF;
  IF v_owner_id IS NOT NULL AND (v_owner_name IS NULL OR v_sa_supervisor IS DISTINCT FROM v_owner_id) THEN
    SELECT p.full_name INTO v_owner_name FROM public.profiles p WHERE p.id = v_owner_id;
  END IF;

  IF v_internal THEN
    v_actions := public.license_lifecycle_available_actions(l.id);
  END IF;

  RETURN jsonb_build_object(
    'header', jsonb_build_object(
      'license_id', l.id,
      'reference', l.license_number,
      'subject', COALESCE(ent.name, l.license_type),
      'entity_id', ent.id,
      'case_type', l.license_type,
      'stage', v_stage,
      'status', l.status,
      'pending_status', l.pending_status,
      'pending_status_effective_date', l.pending_status_effective_date,
      'owner_id', v_owner_id,
      'owner_name', v_owner_name,
      'team', v_team,
      'priority', v_priority,
      'priority_reason', v_priority_reason,
      'sla_due_at', l.valid_until,
      'sla_state', v_sla_state,
      'waiting_on', v_waiting,
      'blockers', v_blockers,
      'next_action', v_next,
      'available_actions', v_actions,
      'last_activity_at', COALESCE(v_last, l.updated_at, l.created_at),
      'issued_at', l.issued_at,
      'valid_from', l.valid_from,
      'valid_until', l.valid_until,
      'application_id', l.application_id,
      'sector_id', l.sector_id,
      'sub_sector_id', l.sub_sector_id,
      'category_id', l.category_id
    ),
    'policy', pol,
    'available_actions', v_actions,
    'counts', jsonb_build_object('open_conditions', v_open_conditions, 'overdue_conditions', v_overdue_conditions),
    'open_matter', CASE WHEN v_matter.id IS NULL THEN NULL ELSE to_jsonb(v_matter) END,
    'matters', COALESCE((SELECT jsonb_agg(to_jsonb(m) ORDER BY m.opened_at DESC) FROM public.license_lifecycle_matters m WHERE m.license_id = l.id), '[]'::jsonb),
    'renewals', COALESCE((SELECT jsonb_agg(to_jsonb(r) ORDER BY r.created_at DESC) FROM public.license_renewals r WHERE r.license_id = l.id), '[]'::jsonb),
    'conditions', COALESCE((SELECT jsonb_agg(to_jsonb(c) ORDER BY c.due_date NULLS LAST) FROM public.license_conditions c WHERE c.license_id = l.id), '[]'::jsonb),
    'history', CASE WHEN v_internal THEN COALESCE((SELECT jsonb_agg(to_jsonb(a) ORDER BY a.created_at DESC) FROM public.license_actions a WHERE a.license_id = l.id), '[]'::jsonb) ELSE '[]'::jsonb END,
    'appeals', COALESCE((SELECT jsonb_agg(jsonb_build_object('id',ap.id,'reference',ap.appeal_reference,'status',ap.status,'filed_at',ap.filed_at,'decision',ap.decision) ORDER BY ap.filed_at DESC) FROM public.license_appeals ap WHERE ap.license_id = l.id), '[]'::jsonb),
    'enforcement', CASE WHEN ent.id IS NULL THEN '[]'::jsonb ELSE COALESCE((SELECT jsonb_agg(jsonb_build_object('id',e.id,'case_number',e.case_number,'status',e.status,'stage',e.stage,'source_kind',e.source_kind) ORDER BY e.created_at DESC) FROM public.enforcement_actions e WHERE e.entity_id = ent.id), '[]'::jsonb) END,
    'audience', CASE WHEN v_internal THEN 'internal' ELSE 'external' END
  );
END $function$;
CREATE OR REPLACE FUNCTION public.legacy_return_can_file(_uid uuid, _entity_id uuid, _on_behalf uuid DEFAULT NULL::uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _uid IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_uid) THEN RETURN true; END IF;
  IF public.has_permission(_uid, 'returns_management', 'submit') THEN RETURN true; END IF;
  IF _entity_id IS NOT NULL AND _entity_id = ANY (COALESCE(public.external_user_entity_ids(_uid), ARRAY[]::uuid[]))
     AND public.returns_entitlement_ok(_uid, _entity_id) THEN RETURN true; END IF;
  IF _on_behalf IS NOT NULL AND _on_behalf = ANY (COALESCE(public.ppoc_mapped_licensee_ids(_uid), ARRAY[]::uuid[]))
     AND public.returns_entitlement_ok(_uid, _on_behalf) THEN RETURN true; END IF;
  IF _entity_id IS NOT NULL AND _entity_id = ANY (COALESCE(public.ppoc_mapped_licensee_ids(_uid), ARRAY[]::uuid[]))
     AND public.returns_entitlement_ok(_uid, _entity_id) THEN RETURN true; END IF;
  RETURN false;
END; $function$;
CREATE OR REPLACE FUNCTION public.license_fee_ledger(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'assessments', COALESCE((SELECT jsonb_agg(to_jsonb(a) ORDER BY a.assessed_at DESC)
                               FROM public.license_fee_assessments a WHERE a.license_id = _license_id), '[]'::jsonb),
    'summary', COALESCE((SELECT jsonb_build_object(
                    'outstanding', count(*) FILTER (WHERE status IN ('due','paid')),
                    'outstanding_amount', COALESCE(sum(amount) FILTER (WHERE status IN ('due','paid')), 0),
                    'verified', count(*) FILTER (WHERE status='verified'),
                    'waived', count(*) FILTER (WHERE status='waived'))
                  FROM public.license_fee_assessments WHERE license_id = _license_id),
                 jsonb_build_object('outstanding',0,'outstanding_amount',0,'verified',0,'waived',0)),
    'gates', public.license_lifecycle_gates(_license_id, NULL)
  ) WHERE public.is_internal_staff_user(auth.uid());
$function$;
CREATE OR REPLACE FUNCTION public.license_lifecycle_available_actions(_license_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  l record; pol jsonb; m record; r record; am record;
  v_open_conditions int; v_overdue_conditions int;
  v_days numeric; v_expired boolean;
  out_actions jsonb := '[]'::jsonb;
  can_workflow boolean; can_approve boolean; can_adverse boolean; can_conditions boolean;
  cfg jsonb; pre jsonb; pre_progress jsonb; v_notice record;
  v_kind_label text; v_decide_key text; v_decide_label text;
BEGIN
  SELECT * INTO l FROM public.licenses WHERE id = _license_id;
  IF l IS NULL THEN RAISE EXCEPTION 'LICENSE_NOT_FOUND' USING ERRCODE='22023'; END IF;
  IF uid IS NULL THEN RETURN '[]'::jsonb; END IF;

  can_workflow   := public.is_super_admin(uid) OR public.has_permission(uid,'license_management','workflow_action');
  can_approve    := public.is_super_admin(uid) OR public.has_permission(uid,'license_management','approve');
  can_adverse    := public.is_super_admin(uid) OR public.has_permission(uid,'license_management','manage_license_actions');
  can_conditions := public.is_super_admin(uid) OR public.has_permission(uid,'license_management','manage_conditions');
  IF NOT (can_workflow OR can_approve OR can_adverse OR can_conditions) THEN RETURN '[]'::jsonb; END IF;

  pol := public.license_lifecycle_policy(l.sector_id, l.sub_sector_id, l.category_id);

  SELECT count(*) FILTER (WHERE status IN ('open','in_progress','evidence_due')),
         count(*) FILTER (WHERE status IN ('open','in_progress','evidence_due') AND due_date < current_date)
    INTO v_open_conditions, v_overdue_conditions
    FROM public.license_conditions WHERE license_id = l.id;

  SELECT * INTO m FROM public.license_lifecycle_matters
   WHERE license_id = l.id AND status = 'open'
   ORDER BY CASE matter_kind WHEN 'revocation' THEN 1 WHEN 'suspension' THEN 2 WHEN 'renewal' THEN 3 ELSE 4 END, opened_at
   LIMIT 1;

  SELECT * INTO r FROM public.license_renewals
   WHERE license_id = l.id AND status NOT IN ('approved','refused','withdrawn')
   ORDER BY created_at DESC LIMIT 1;

  v_days := CASE WHEN l.valid_until IS NULL THEN NULL ELSE EXTRACT(EPOCH FROM (l.valid_until - now()))/86400 END;
  v_expired := v_days IS NOT NULL AND v_days < 0;

  IF l.status IN ('revoked','surrendered') THEN RETURN '[]'::jsonb; END IF;

  -- ---------------- renewal -----------------------------------------
  IF r.id IS NOT NULL THEN
    IF can_workflow AND r.status <> 'information_requested' THEN
      out_actions := out_actions || jsonb_build_array(jsonb_build_object(
        'key','REQUEST_RENEWAL_INFORMATION','label','Request renewal information',
        'permission','license_management.workflow_action','adverse',false,'requires_reason',true,
        'blockers','[]'::jsonb,'section','renewal'));
    END IF;
    IF can_approve THEN
      out_actions := out_actions || jsonb_build_array(
        jsonb_build_object('key','APPROVE_RENEWAL','label','Approve renewal',
          'permission','license_management.approve','adverse',false,'requires_reason',false,
          'blockers', CASE WHEN v_overdue_conditions > 0
                           THEN jsonb_build_array(jsonb_build_object('key','overdue_conditions',
                                'label', v_overdue_conditions || ' overdue condition(s) outstanding',
                                'href','/licenses/' || l.id || '?tab=conditions'))
                           ELSE '[]'::jsonb END,
          'section','renewal'),
        jsonb_build_object('key','REFUSE_RENEWAL','label','Refuse renewal',
          'permission','license_management.approve','adverse',true,'requires_reason',true,
          'blockers','[]'::jsonb,'section','renewal'));
    END IF;
  ELSIF can_workflow AND l.status IN ('active','restricted','expired') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','START_RENEWAL','label','Start renewal',
      'permission','license_management.workflow_action','adverse',false,'requires_reason',false,
      'blockers','[]'::jsonb,'section','renewal'));
  END IF;

  -- ---------------- variation ---------------------------------------
  IF m.matter_kind = 'variation' THEN
    IF can_approve THEN
      out_actions := out_actions || jsonb_build_array(jsonb_build_object(
        'key','APPROVE_VARIATION','label','Approve variation',
        'permission','license_management.approve','adverse',false,'requires_reason',false,
        'blockers','[]'::jsonb,'section','variation'));
    END IF;
  ELSIF can_workflow AND l.status = 'active' THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','APPLY_VARIATION','label','Open variation matter',
      'permission','license_management.workflow_action','adverse',false,'requires_reason',false,
      'blockers','[]'::jsonb,'section','variation'));
  END IF;

  -- ============ A.9–A.13 adverse lifecycle, stage driven =============
  FOR am IN
    SELECT * FROM public.license_lifecycle_matters
     WHERE license_id = l.id AND status = 'open'
       AND matter_kind IN ('suspension','revocation','reinstatement','surrender','expiry')
     ORDER BY opened_at
  LOOP
    IF NOT can_adverse THEN CONTINUE; END IF;
    cfg := public.license_lifecycle_config_resolve(l.id, am.matter_kind);
    pre := public.license_matter_prerequisites(am.id);
    pre_progress := COALESCE((SELECT jsonb_agg(b) FROM jsonb_array_elements(pre) b
                               WHERE b->>'key' NOT IN ('NOTICE_NOT_ISSUED','REPRESENTATION_WINDOW_OPEN',
                                                       'EVIDENCE_REVIEW_INCOMPLETE','VERIFICATION_INCOMPLETE',
                                                       'SURRENDER_REVIEW_INCOMPLETE','MAKER_CHECKER',
                                                       'DECISION_AUTHORITY','LEGAL_BASIS')), '[]'::jsonb);
    v_kind_label := replace(initcap(am.matter_kind),'_',' ');

    SELECT * INTO v_notice FROM public.license_matter_notices
     WHERE matter_id = am.id AND notice_kind='proposed_action' ORDER BY issued_at DESC LIMIT 1;

    -- Every open adverse matter can be concluded without adverse action.
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','CLOSE_MATTER_NO_ACTION','label','Close matter — no further action',
      'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse','matter_id', am.id, 'matter_kind', am.matter_kind,
      'stage', am.stage));

    IF am.matter_kind IN ('suspension','revocation') THEN
      v_decide_key := CASE am.matter_kind WHEN 'suspension' THEN 'SUSPEND' ELSE 'REVOKE' END;
      v_decide_label := CASE am.matter_kind WHEN 'suspension' THEN 'Suspend licence' ELSE 'Revoke licence' END;

      IF am.stage = 'OPEN' AND COALESCE((cfg->>'notice_required')::boolean,true) THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key','ISSUE_NOTICE','label','Issue notice of proposed ' || lower(am.matter_kind),
          'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
          'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,
          'stage', am.stage));
      ELSIF am.stage IN ('NOTICE_OF_PROPOSED_ACTION','REPRESENTATION_WINDOW') THEN
        out_actions := out_actions || jsonb_build_array(
          jsonb_build_object('key','RECORD_REPRESENTATION','label','Record representation received',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',false,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage),
          jsonb_build_object('key','CLOSE_REPRESENTATION_WINDOW','label','Close representation period',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',false,
            'blockers', CASE WHEN v_notice.representation_deadline IS NOT NULL
                              AND v_notice.representation_deadline > now()
                              AND NOT EXISTS (SELECT 1 FROM public.license_matter_representations x WHERE x.matter_id = am.id)
                         THEN jsonb_build_array(jsonb_build_object('key','REPRESENTATION_WINDOW_OPEN',
                              'label','Representation period closes ' || to_char(v_notice.representation_deadline,'DD Mon YYYY'),
                              'href','/licenses/' || l.id || '?tab=adverse'))
                         ELSE '[]'::jsonb END,
            'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
        IF COALESCE((cfg->>'representation_waiver_allowed')::boolean,true) THEN
          out_actions := out_actions || jsonb_build_array(jsonb_build_object(
            'key','WAIVE_REPRESENTATION_PERIOD','label','Record waiver of representation period',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
        END IF;
      ELSIF am.stage = 'EVIDENCE_REVIEW' OR (am.stage = 'OPEN' AND NOT COALESCE((cfg->>'notice_required')::boolean,true)) THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key','COMPLETE_EVIDENCE_REVIEW','label','Conclude evidence review',
          'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
          'blockers', pre_progress,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
        IF COALESCE((cfg->>'late_representation_allowed')::boolean,true) THEN
          out_actions := out_actions || jsonb_build_array(jsonb_build_object(
            'key','RECORD_REPRESENTATION','label','Record late representation',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',false,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
        END IF;
      ELSIF am.stage = 'DECISION_READY' THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key', v_decide_key,'label', v_decide_label,
          'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
          'blockers', pre,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      END IF;

    ELSIF am.matter_kind = 'reinstatement' THEN
      IF am.stage IN ('OPEN','VERIFICATION') THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key','COMPLETE_REINSTATEMENT_VERIFICATION','label','Complete reinstatement verification',
          'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
          'blockers', pre_progress,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      ELSIF am.stage = 'DECISION_READY' THEN
        out_actions := out_actions || jsonb_build_array(
          jsonb_build_object('key','REINSTATE','label','Reinstate licence',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
            'blockers', pre,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage),
          jsonb_build_object('key','REFUSE_REINSTATEMENT','label','Refuse reinstatement',
            'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      END IF;

    ELSIF am.matter_kind = 'surrender' THEN
      IF am.stage IN ('OPEN','SURRENDER_REVIEW') THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key','COMPLETE_SURRENDER_REVIEW','label','Conclude surrender review',
          'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
          'blockers', pre_progress,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      ELSIF am.stage = 'DECISION_READY' THEN
        out_actions := out_actions || jsonb_build_array(
          jsonb_build_object('key','ACCEPT_SURRENDER','label','Accept surrender',
            'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
            'blockers', pre,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage),
          jsonb_build_object('key','REFUSE_SURRENDER','label','Refuse surrender',
            'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      END IF;

    ELSIF am.matter_kind = 'expiry' THEN
      out_actions := out_actions || jsonb_build_array(jsonb_build_object(
        'key','MARK_EXPIRED','label','Confirm lapse (mark expired)',
        'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
        'blockers', pre,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
    END IF;
  END LOOP;

  -- ---------------- entry points (no open matter of that kind) -------
  IF can_adverse AND l.status IN ('active','restricted')
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='suspension') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_SUSPENSION','label','Begin suspension review',
      'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  IF can_adverse AND l.status IN ('active','restricted','suspended')
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='revocation') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_REVOCATION','label','Begin revocation review',
      'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  IF can_adverse AND l.status = 'suspended'
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='reinstatement') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_REINSTATEMENT','label','Begin reinstatement review',
      'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  IF can_workflow AND l.status IN ('active','restricted','suspended')
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='surrender') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_SURRENDER','label','Open surrender matter',
      'permission','license_management.workflow_action','adverse',false,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  IF can_adverse AND v_expired AND l.status IN ('active','restricted')
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='expiry') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_EXPIRY_REVIEW','label','Open expiry review',
      'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  RETURN out_actions;
END
$function$;
CREATE OR REPLACE FUNCTION public.license_adverse_matter_case(_license_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  can_view boolean;
  v_matters jsonb := '[]'::jsonb;
  v_actions jsonb := '[]'::jsonb;
  m record; tl jsonb; n record; rp record; d record; pre jsonb; cfg jsonb;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;
  can_view := public.is_super_admin(uid)
           OR public.has_permission(uid,'license_management','view')
           OR EXISTS (SELECT 1 FROM public.licenses l WHERE l.id=_license_id AND l.holder_id=uid);
  IF NOT can_view THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;

  FOR m IN
    SELECT * FROM public.license_lifecycle_matters
     WHERE license_id = _license_id
       AND matter_kind IN ('suspension','revocation','reinstatement','surrender','expiry')
     ORDER BY (status='open') DESC, opened_at DESC
  LOOP
    cfg := public.license_lifecycle_config_resolve(_license_id, m.matter_kind);
    pre := CASE WHEN m.status='open' THEN public.license_matter_prerequisites(m.id) ELSE '[]'::jsonb END;

    tl := jsonb_build_array(jsonb_build_object(
      'key','matter_opened','label','Matter opened','at', m.opened_at,
      'detail', COALESCE(m.reason, m.title),
      'actor', (SELECT full_name FROM public.profiles p WHERE p.id = m.opened_by),
      'state','done'));

    FOR n IN SELECT * FROM public.license_matter_notices WHERE matter_id=m.id ORDER BY issued_at LOOP
      tl := tl || jsonb_build_array(
        jsonb_build_object('key','notice','label','Notice issued — ' || COALESCE(n.notice_reference,'unreferenced'),
          'at', n.issued_at, 'detail', n.subject,
          'actor', (SELECT full_name FROM public.profiles p WHERE p.id = n.issued_by), 'state','done',
          'meta', jsonb_build_object('delivery_channel', n.delivery_channel,
                                     'representation_deadline', n.representation_deadline,
                                     'legal_basis', n.legal_basis)),
        jsonb_build_object('key','notice_delivery','label','Delivery evidence',
          'at', n.delivery_confirmed_at, 'detail',
          CASE WHEN n.delivery_confirmed_at IS NOT NULL
               THEN 'Delivery confirmed via ' || COALESCE(n.delivery_channel,'unknown channel')
               ELSE 'Delivery not yet confirmed' END,
          'state', CASE WHEN n.delivery_confirmed_at IS NOT NULL THEN 'done' ELSE 'pending' END,
          'meta', jsonb_build_object('evidence', n.delivery_evidence)),
        jsonb_build_object('key','representation_window','label','Representation period',
          'at', n.representation_deadline,
          'detail', CASE WHEN n.representation_deadline IS NULL THEN 'No representation period configured'
                         WHEN n.representation_deadline > now() THEN 'Open until ' || to_char(n.representation_deadline,'DD Mon YYYY')
                         ELSE 'Closed ' || to_char(n.representation_deadline,'DD Mon YYYY') END,
          'state', CASE WHEN n.representation_deadline IS NULL THEN 'skipped'
                        WHEN n.representation_deadline > now() THEN 'current' ELSE 'done' END));
    END LOOP;

    FOR rp IN SELECT * FROM public.license_matter_representations WHERE matter_id=m.id ORDER BY received_at LOOP
      tl := tl || jsonb_build_array(jsonb_build_object(
        'key', CASE WHEN rp.is_waiver THEN 'representation_waived' ELSE 'representation_received' END,
        'label', CASE WHEN rp.is_waiver THEN 'Representation period waived' ELSE 'Representation received' END,
        'at', rp.received_at,
        'detail', COALESCE(rp.summary, rp.waiver_reason),
        'actor', COALESCE(rp.submitter_name, (SELECT full_name FROM public.profiles p WHERE p.id = rp.recorded_by)),
        'state','done',
        'meta', jsonb_build_object('received_via', rp.received_via, 'is_late', rp.is_late,
                                   'documents', rp.documents)));
    END LOOP;

    tl := tl || jsonb_build_array(jsonb_build_object(
      'key','evidence_review','label','Evidence review',
      'at', COALESCE(m.metadata->'complete_evidence_review'->>'at',
                     m.metadata->'complete_surrender_review'->>'at',
                     m.metadata->'complete_reinstatement_verification'->>'at'),
      'detail', COALESCE(m.metadata->'complete_evidence_review'->>'note',
                         m.metadata->'complete_surrender_review'->>'note',
                         m.metadata->'complete_reinstatement_verification'->>'note'),
      'state', CASE WHEN m.stage IN ('DECISION_READY','DECIDED','CLOSED') THEN 'done'
                    WHEN m.stage IN ('EVIDENCE_REVIEW','VERIFICATION','SURRENDER_REVIEW','EXPIRY_REVIEW') THEN 'current'
                    ELSE 'pending' END));

    FOR d IN SELECT * FROM public.license_decisions WHERE matter_id=m.id ORDER BY decided_at LOOP
      tl := tl || jsonb_build_array(
        jsonb_build_object('key','decision','label','Decision — ' || d.decision_reference,
          'at', d.decided_at, 'detail', d.rationale,
          'actor', (SELECT full_name FROM public.profiles p WHERE p.id = d.actor_id), 'state','done',
          'meta', jsonb_build_object('decision', d.decision, 'authority', d.authority,
                                     'from_status', d.from_status, 'to_status', d.to_status,
                                     'legal_basis', d.legal_basis)),
        jsonb_build_object('key','effective','label','Effective date', 'at', d.effective_date,
          'detail', NULL, 'state', CASE WHEN d.effective_date IS NULL THEN 'skipped'
                                       WHEN d.effective_date > current_date THEN 'pending' ELSE 'done' END),
        jsonb_build_object('key','appeal','label','Appeal rights',
          'at', d.appeal_deadline,
          'detail', CASE WHEN NOT d.appealable THEN 'Decision is not appealable'
                         ELSE 'Appealable until ' || to_char(d.appeal_deadline,'DD Mon YYYY') END,
          'state', CASE WHEN NOT d.appealable THEN 'skipped'
                        WHEN d.appeal_deadline > now() THEN 'current' ELSE 'done' END));
    END LOOP;

    tl := tl || jsonb_build_array(jsonb_build_object(
      'key','closure','label','Matter closed', 'at', m.closed_at,
      'detail', CASE WHEN m.closed_at IS NULL THEN 'Matter is open' ELSE m.decision END,
      'actor', (SELECT full_name FROM public.profiles p WHERE p.id = m.closed_by),
      'state', CASE WHEN m.closed_at IS NULL THEN 'pending' ELSE 'done' END));

    v_matters := v_matters || jsonb_build_array(jsonb_build_object(
      'id', m.id, 'matter_reference', m.matter_reference, 'matter_kind', m.matter_kind,
      'title', m.title, 'stage', m.stage, 'status', m.status,
      'source_kind', m.source_kind, 'source_reference', m.source_reference, 'source_id', m.source_id,
      'legal_basis', m.legal_basis, 'reason', m.reason,
      'owner_user_id', m.owner_user_id,
      'owner_name', (SELECT full_name FROM public.profiles p WHERE p.id = m.owner_user_id),
      'team', m.team, 'sla_due_at', m.sla_due_at, 'due_at', m.due_at,
      'sla_state', CASE WHEN m.status <> 'open' THEN 'closed'
                        WHEN m.sla_due_at IS NULL THEN 'none'
                        WHEN m.sla_due_at < now() THEN 'breached'
                        WHEN m.sla_due_at < now() + interval '3 days' THEN 'at_risk'
                        ELSE 'on_track' END,
      'waiting_on', m.waiting_on, 'opened_at', m.opened_at, 'closed_at', m.closed_at,
      'effective_date', m.effective_date, 'related_matter_id', m.related_matter_id,
      'related_matter_reference', (SELECT x.matter_reference FROM public.license_lifecycle_matters x WHERE x.id = m.related_matter_id),
      'blockers', pre,
      'config', cfg,
      'timeline', tl,
      'notices', COALESCE((SELECT jsonb_agg(to_jsonb(n2) ORDER BY n2.issued_at)
                             FROM public.license_matter_notices n2 WHERE n2.matter_id=m.id), '[]'::jsonb),
      'representations', COALESCE((SELECT jsonb_agg(to_jsonb(r2) ORDER BY r2.received_at)
                             FROM public.license_matter_representations r2 WHERE r2.matter_id=m.id), '[]'::jsonb),
      'decisions', COALESCE((SELECT jsonb_agg(to_jsonb(d2) ORDER BY d2.decided_at)
                             FROM public.license_decisions d2 WHERE d2.matter_id=m.id), '[]'::jsonb)
    ));
  END LOOP;

  SELECT COALESCE(jsonb_agg(a || jsonb_build_object('input_requirements',
            public.license_action_input_requirements(_license_id, a->>'key', a->>'matter_kind'))), '[]'::jsonb)
    INTO v_actions
    FROM jsonb_array_elements(public.license_lifecycle_available_actions(_license_id)) a;

  RETURN jsonb_build_object(
    'license_id', _license_id,
    'matters', v_matters,
    'actions', v_actions,
    'decisions', COALESCE((SELECT jsonb_agg(to_jsonb(d3) ORDER BY d3.decided_at DESC)
                             FROM public.license_decisions d3 WHERE d3.license_id=_license_id), '[]'::jsonb),
    'generated_at', now());
END $function$;
CREATE OR REPLACE FUNCTION public.license_adverse_matters(_license_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE l record; res jsonb;
BEGIN
  SELECT * INTO l FROM public.licenses WHERE id = _license_id;
  IF l IS NULL THEN RAISE EXCEPTION 'LICENSE_NOT_FOUND' USING ERRCODE='22023'; END IF;
  IF NOT (public.is_super_admin(auth.uid())
          OR public.has_permission(auth.uid(),'license_management','view')
          OR l.holder_id = auth.uid()) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501';
  END IF;

  SELECT COALESCE(jsonb_agg(x ORDER BY x->>'opened_at' DESC), '[]'::jsonb) INTO res
  FROM (
    SELECT jsonb_build_object(
      'matter_id', m.id, 'matter_reference', m.matter_reference, 'matter_kind', m.matter_kind,
      'stage', m.stage, 'status', m.status, 'title', m.title, 'reason', m.reason,
      'legal_basis', m.legal_basis, 'source_kind', m.source_kind, 'source_id', m.source_id,
      'source_reference', m.source_reference, 'related_matter_id', m.related_matter_id,
      'waiting_on', m.waiting_on, 'owner_user_id', m.owner_user_id, 'team', m.team,
      'sla_due_at', COALESCE(m.sla_due_at, m.due_at), 'opened_at', m.opened_at, 'opened_by', m.opened_by,
      'closed_at', m.closed_at, 'decision', m.decision, 'effective_date', m.effective_date,
      'prerequisites', public.license_matter_prerequisites(m.id),
      'notices', COALESCE((
        SELECT jsonb_agg(jsonb_build_object(
          'id', n.id, 'notice_kind', n.notice_kind, 'notice_reference', n.notice_reference,
          'subject', n.subject, 'body', n.body, 'legal_basis', n.legal_basis, 'issued_at', n.issued_at,
          'issued_by', n.issued_by, 'representation_deadline', n.representation_deadline,
          'delivery_channel', n.delivery_channel, 'delivery_evidence', n.delivery_evidence,
          'delivery_confirmed_at', n.delivery_confirmed_at,
          'correspondence_thread_id', n.correspondence_thread_id) ORDER BY n.issued_at DESC)
        FROM public.license_matter_notices n WHERE n.matter_id = m.id), '[]'::jsonb),
      'representations', COALESCE((
        SELECT jsonb_agg(jsonb_build_object(
          'id', r.id, 'received_at', r.received_at, 'received_via', r.received_via,
          'submitter_name', r.submitter_name, 'summary', r.summary, 'documents', r.documents,
          'is_late', r.is_late, 'is_waiver', r.is_waiver, 'waiver_reason', r.waiver_reason)
          ORDER BY r.received_at DESC)
        FROM public.license_matter_representations r WHERE r.matter_id = m.id), '[]'::jsonb),
      'decision_record', (
        SELECT jsonb_build_object(
          'decision_id', d.id, 'decision_reference', d.decision_reference,
          'decision_type', d.decision_type, 'decision', d.decision, 'authority', d.authority,
          'actor_id', d.actor_id, 'decided_at', d.decided_at, 'effective_date', d.effective_date,
          'rationale', d.rationale, 'legal_basis', d.legal_basis,
          'artifact_reference', d.artifact_reference, 'appealable', d.appealable,
          'appeal_deadline', d.appeal_deadline, 'matter_id', d.matter_id)
        FROM public.license_decisions d WHERE d.matter_id = m.id
        ORDER BY d.decided_at DESC LIMIT 1)
    ) AS x
    FROM public.license_lifecycle_matters m
    WHERE m.license_id = l.id
      AND m.matter_kind IN ('suspension','revocation','reinstatement','surrender','expiry')
  ) s;

  RETURN res;
END $function$;
CREATE OR REPLACE FUNCTION public.license_decision_appeal_view(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'appeal', to_jsonb(ap),
           'decision', jsonb_build_object('id', d.id, 'reference', d.decision_reference,
             'decision_type', d.decision_type, 'decision', d.decision, 'decided_at', d.decided_at,
             'effective_date', d.effective_date, 'appeal_deadline', d.appeal_deadline,
             'appealable', d.appealable, 'rationale', d.rationale)
         ) ORDER BY ap.lodged_at DESC), '[]'::jsonb)
    FROM public.license_decision_appeals ap
    JOIN public.license_decisions d ON d.id = ap.decision_id
   WHERE ap.license_id = _license_id AND (NOT public.has_external_role(auth.uid())
          AND (public.is_internal_staff_user(auth.uid())
               OR (public.sec_is_internal_user(auth.uid())
                   AND public.has_permission(auth.uid(),'license_management','view')))
          AND public.can_read_license(auth.uid(), _license_id));
$function$;
CREATE OR REPLACE FUNCTION public.license_fee_assess(_license_id uuid, _matter_id uuid, _matter_kind text, _action_key text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); f jsonb; created int := 0;
BEGIN
  FOR f IN SELECT value FROM jsonb_array_elements(public.license_fee_resolve(_license_id, _matter_kind, _action_key)) LOOP
    IF EXISTS (SELECT 1 FROM public.license_fee_assessments a
                WHERE a.license_id = _license_id
                  AND a.matter_id IS NOT DISTINCT FROM _matter_id
                  AND COALESCE(a.fee_type_code,'') = COALESCE(f->>'fee_type_code','')
                  AND a.status <> 'void') THEN CONTINUE; END IF;
    INSERT INTO public.license_fee_assessments(
      license_id, matter_id, binding_id, matter_kind, fee_type_code, description, amount, currency,
      blocking, payment_verification_required, due_date, binding_snapshot, assessed_by)
    VALUES (_license_id, _matter_id, (f->>'binding_id')::uuid, _matter_kind, f->>'fee_type_code',
      f->>'description', COALESCE((f->>'amount')::numeric,0), COALESCE(f->>'currency',public.monetary_base_currency()),
      COALESCE((f->>'blocking')::boolean,true), COALESCE((f->>'payment_verification_required')::boolean,true),
      current_date + COALESCE((f->>'due_days')::int,30), f, uid);
    created := created + 1;
  END LOOP;
  RETURN jsonb_build_object('assessed', created);
END $function$;
CREATE OR REPLACE FUNCTION public.license_appealable_decisions(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'id', d.id, 'reference', d.decision_reference, 'decision_type', d.decision_type,
           'decision', d.decision, 'decided_at', d.decided_at, 'appeal_deadline', d.appeal_deadline)
         ORDER BY d.decided_at DESC), '[]'::jsonb)
    FROM public.license_decisions d
   WHERE d.license_id = _license_id
     AND COALESCE(d.appealable,false)
     AND (d.appeal_deadline IS NULL OR d.appeal_deadline >= current_date)
     AND NOT EXISTS (SELECT 1 FROM public.license_decision_appeals a
                      WHERE a.decision_id = d.id AND a.status NOT IN ('withdrawn','determined'))
     AND (NOT public.has_external_role(auth.uid())
          AND (public.is_internal_staff_user(auth.uid())
               OR (public.sec_is_internal_user(auth.uid())
                   AND public.has_permission(auth.uid(),'license_management','view')))
          AND public.can_read_license(auth.uid(), _license_id));
$function$;
CREATE OR REPLACE FUNCTION public.license_lifecycle_action(_license_id uuid, _action_key text, _payload jsonb DEFAULT '{}'::jsonb, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  l record; pol jsonb; cfg jsonb; m record; r record; am record; v_notice record;
  new_status text; old_status text;
  adverse boolean;
  v_matter_id uuid; v_renewal_id uuid; v_close_matter uuid; v_decision_id uuid;
  v_new_until timestamptz; v_deadline timestamptz;
  v_avail jsonb; v_offer jsonb;
  v_prev_term record; v_term_id uuid; v_term_no int;
  v_kind text; v_ent uuid; v_effective date; v_legal text;
  v_pending_status text;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;

  SELECT * INTO l FROM public.licenses WHERE id = _license_id FOR UPDATE;
  IF l IS NULL THEN RAISE EXCEPTION 'LICENSE_NOT_FOUND' USING ERRCODE='22023'; END IF;
  old_status := l.status;
  pol := public.license_lifecycle_policy(l.sector_id, l.sub_sector_id, l.category_id);
  cfg := public.license_lifecycle_config_resolve(l.id, 'renewal');
  SELECT id INTO v_ent FROM public.licensees WHERE id = public.entity_for_license(l.id) LIMIT 1;
  v_effective := COALESCE(NULLIF(_payload->>'effective_date','')::date, current_date);

  adverse := _action_key IN ('REFUSE_RENEWAL','BEGIN_SUSPENSION','SUSPEND','BEGIN_REVOCATION','REVOKE',
                             'ACCEPT_SURRENDER','MARK_EXPIRED','REFUSE_SURRENDER','REFUSE_REINSTATEMENT');

  IF _action_key IN ('IMPOSE_CONDITION','VARY_CONDITION','SATISFY_CONDITION') THEN
    PERFORM public.enforce_permission('license_management','manage_conditions');
  ELSIF _action_key IN ('APPROVE_RENEWAL','REFUSE_RENEWAL') THEN
    PERFORM public.enforce_permission('license_management','approve');
  ELSIF _action_key IN ('ISSUE_NOTICE','RECORD_REPRESENTATION','CLOSE_REPRESENTATION_WINDOW',
                        'WAIVE_REPRESENTATION_PERIOD','COMPLETE_EVIDENCE_REVIEW','COMPLETE_SURRENDER_REVIEW',
                        'COMPLETE_REINSTATEMENT_VERIFICATION','CLOSE_MATTER_NO_ACTION','BEGIN_REINSTATEMENT',
                        'BEGIN_EXPIRY_REVIEW','REINSTATE') OR adverse THEN
    PERFORM public.enforce_permission('license_management','manage_license_actions');
  ELSE
    PERFORM public.enforce_permission('license_management','workflow_action');
  END IF;

  -- single authority: the action must be currently offered by the server
  IF _action_key NOT IN ('IMPOSE_CONDITION','VARY_CONDITION','SATISFY_CONDITION') THEN
    v_avail := public.license_lifecycle_available_actions(l.id);
    SELECT a INTO v_offer FROM jsonb_array_elements(v_avail) a
     WHERE a->>'key' = _action_key
       AND (_payload->>'matter_id' IS NULL OR a->>'matter_id' IS NULL OR a->>'matter_id' = _payload->>'matter_id')
     LIMIT 1;
    IF v_offer IS NULL THEN
      RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023',
        DETAIL = 'Action ' || _action_key || ' is not available for this licence in its current state.';
    END IF;
    IF COALESCE((v_offer->>'requires_reason')::boolean,false) AND COALESCE(length(btrim(_reason)),0) < 10 THEN
      RAISE EXCEPTION 'REASON_REQUIRED' USING ERRCODE='22023';
    END IF;
    -- Due-process blockers on adverse decisions can never be overridden.
    IF jsonb_array_length(COALESCE(v_offer->'blockers','[]'::jsonb)) > 0
       AND (COALESCE((v_offer->>'adverse')::boolean,false)
            OR _action_key IN ('REINSTATE','COMPLETE_EVIDENCE_REVIEW','COMPLETE_SURRENDER_REVIEW',
                               'COMPLETE_REINSTATEMENT_VERIFICATION','CLOSE_REPRESENTATION_WINDOW')
            OR NOT COALESCE((_payload->>'override_blockers')::boolean,false)) THEN
      RAISE EXCEPTION 'BLOCKED' USING ERRCODE='22023', DETAIL = v_offer->>'blockers';
    END IF;
  END IF;

  IF adverse AND COALESCE(length(btrim(_reason)),0) < 10 THEN
    RAISE EXCEPTION 'REASON_REQUIRED' USING ERRCODE='22023';
  END IF;

  IF l.status IN ('revoked','surrendered') THEN
    RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023';
  END IF;

  -- resolve the adverse matter this action belongs to (server-side)
  IF v_offer ? 'matter_id' AND NULLIF(v_offer->>'matter_id','') IS NOT NULL THEN
    SELECT * INTO am FROM public.license_lifecycle_matters
     WHERE id = (v_offer->>'matter_id')::uuid FOR UPDATE;
  END IF;

  SELECT * INTO m FROM public.license_lifecycle_matters
   WHERE license_id = l.id AND status = 'open' ORDER BY opened_at LIMIT 1;

  IF _action_key = 'START_RENEWAL' THEN
    IF l.status NOT IN ('active','restricted','expired') THEN RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023'; END IF;
    IF EXISTS (SELECT 1 FROM public.license_renewals x WHERE x.license_id = l.id AND x.status NOT IN ('approved','refused','withdrawn')) THEN
      RAISE EXCEPTION 'RENEWAL_ALREADY_OPEN' USING ERRCODE='22023';
    END IF;
    INSERT INTO public.license_renewals(license_id, initiated_by, status, previous_valid_until, notes)
    VALUES (l.id, uid, 'in_progress', l.valid_until, _reason) RETURNING id INTO v_renewal_id;
    INSERT INTO public.license_lifecycle_matters(license_id, matter_kind, title, reason, renewal_id, opened_by, due_at, waiting_on, metadata)
    VALUES (l.id, 'renewal', 'Licence renewal', _reason, v_renewal_id, uid, l.valid_until, 'regulator',
            jsonb_build_object('config_id', cfg->>'config_id', 'policy_snapshot', cfg))
    RETURNING id INTO v_matter_id;

  ELSIF _action_key = 'REQUEST_RENEWAL_INFORMATION' THEN
    SELECT * INTO r FROM public.license_renewals WHERE license_id = l.id AND status NOT IN ('approved','refused','withdrawn') ORDER BY created_at DESC LIMIT 1;
    IF r IS NULL THEN RAISE EXCEPTION 'NO_OPEN_RENEWAL' USING ERRCODE='22023'; END IF;
    UPDATE public.license_renewals SET status='information_requested', notes=COALESCE(_reason, notes), updated_at=now() WHERE id=r.id;
    UPDATE public.license_lifecycle_matters SET waiting_on='entity', reason=COALESCE(_reason, reason) WHERE license_id=l.id AND status='open' AND matter_kind='renewal';
    v_renewal_id := r.id;

  ELSIF _action_key IN ('APPROVE_RENEWAL','REFUSE_RENEWAL') THEN
    SELECT * INTO r FROM public.license_renewals WHERE license_id = l.id AND status NOT IN ('approved','refused','withdrawn') ORDER BY created_at DESC LIMIT 1;
    IF r IS NULL THEN RAISE EXCEPTION 'NO_OPEN_RENEWAL' USING ERRCODE='22023'; END IF;
    v_renewal_id := r.id;
    SELECT * INTO v_prev_term FROM public.license_terms WHERE license_id = l.id AND is_current LIMIT 1;

    IF _action_key = 'APPROVE_RENEWAL' THEN
      v_new_until := COALESCE((_payload->>'new_valid_until')::timestamptz,
                              GREATEST(COALESCE(l.valid_until, now()), now())
                                + make_interval(days => COALESCE(NULLIF(cfg->>'period_days','')::int,
                                                                 NULLIF(pol->>'period_days','')::int, 365)));
      UPDATE public.license_renewals SET status='approved', reviewed_by=uid, reviewed_at=now(),
             new_valid_until=v_new_until, decision_reason=_reason, updated_at=now() WHERE id=r.id;

      SELECT COALESCE(max(term_number),0) + 1 INTO v_term_no FROM public.license_terms WHERE license_id = l.id;
      IF v_prev_term.id IS NOT NULL THEN
        UPDATE public.license_terms SET is_current = false WHERE id = v_prev_term.id;
      END IF;
      INSERT INTO public.license_terms(license_id, term_number, term_kind, effective_from, effective_until,
        source_decision, renewal_id, matter_id, decision_actor, decision_at, conditions_snapshot, is_current, metadata)
      VALUES (l.id, v_term_no, 'renewal',
              COALESCE(v_prev_term.effective_until, l.valid_until, now()), v_new_until,
              'APPROVE_RENEWAL', r.id,
              (SELECT id FROM public.license_lifecycle_matters WHERE license_id=l.id AND status='open' AND matter_kind='renewal' ORDER BY opened_at LIMIT 1),
              uid, now(),
              COALESCE((SELECT jsonb_agg(jsonb_build_object('id',c.id,'category',c.category,'description',c.description,'status',c.status,'due_date',c.due_date))
                          FROM public.license_conditions c
                         WHERE c.license_id = l.id AND c.status NOT IN ('closed')), '[]'::jsonb),
              true,
              jsonb_build_object('policy_snapshot', cfg, 'decision_reason', _reason))
      RETURNING id INTO v_term_id;
      IF v_prev_term.id IS NOT NULL THEN
        UPDATE public.license_terms SET superseded_by = v_term_id, superseded_at = now() WHERE id = v_prev_term.id;
      END IF;

      UPDATE public.licenses SET valid_until=v_new_until,
             status = CASE WHEN status='expired' THEN 'active' ELSE status END, updated_at=now() WHERE id=l.id;
      new_status := (SELECT status FROM public.licenses WHERE id=l.id);
    ELSE
      UPDATE public.license_renewals SET status='refused', reviewed_by=uid, reviewed_at=now(), decision_reason=_reason, updated_at=now() WHERE id=r.id;
      UPDATE public.license_lifecycle_matters
         SET metadata = COALESCE(metadata,'{}'::jsonb) || jsonb_build_object(
               'refusal', jsonb_build_object('decided_by', uid, 'decided_at', now(),
                                             'rationale', _reason,
                                             'preserved_term_id', v_prev_term.id,
                                             'preserved_valid_until', l.valid_until))
       WHERE license_id = l.id AND status = 'open' AND matter_kind = 'renewal';
    END IF;
    UPDATE public.license_lifecycle_matters SET status='closed', closed_at=now(), closed_by=uid,
           stage='DECIDED', decision = _action_key WHERE license_id=l.id AND status='open' AND matter_kind='renewal';

  -- ================= A.9–A.13 matter entry points ====================
  ELSIF _action_key IN ('BEGIN_SUSPENSION','BEGIN_REVOCATION','BEGIN_SURRENDER','BEGIN_REINSTATEMENT',
                        'BEGIN_EXPIRY_REVIEW','APPLY_VARIATION') THEN
    v_kind := CASE _action_key WHEN 'BEGIN_SUSPENSION' THEN 'suspension'
                               WHEN 'BEGIN_REVOCATION' THEN 'revocation'
                               WHEN 'BEGIN_SURRENDER' THEN 'surrender'
                               WHEN 'BEGIN_REINSTATEMENT' THEN 'reinstatement'
                               WHEN 'BEGIN_EXPIRY_REVIEW' THEN 'expiry'
                               ELSE 'variation' END;
    cfg := public.license_lifecycle_config_resolve(l.id, v_kind);
    INSERT INTO public.license_lifecycle_matters(license_id, matter_kind, title, reason, opened_by, due_at,
      waiting_on, metadata, stage, source_kind, source_id, source_reference, legal_basis, owner_user_id, team,
      sla_due_at, related_matter_id, config_id, effective_date)
    VALUES (l.id, v_kind,
            COALESCE(NULLIF(_payload->>'title',''), initcap(replace(v_kind,'_',' ')) || ' review'),
            _reason, uid, (_payload->>'due_at')::timestamptz,
            CASE WHEN _action_key IN ('APPLY_VARIATION','BEGIN_SURRENDER') THEN 'entity' ELSE 'regulator' END,
            jsonb_build_object('policy_snapshot', cfg, 'payload', COALESCE(_payload,'{}'::jsonb)),
            CASE v_kind WHEN 'reinstatement' THEN 'VERIFICATION'
                        WHEN 'surrender' THEN 'SURRENDER_REVIEW'
                        WHEN 'expiry' THEN 'EXPIRY_REVIEW'
                        ELSE 'OPEN' END,
            NULLIF(_payload->>'source_kind',''), NULLIF(_payload->>'source_id','')::uuid,
            NULLIF(_payload->>'source_reference',''), NULLIF(_payload->>'legal_basis',''),
            COALESCE(NULLIF(_payload->>'owner_user_id','')::uuid, uid), NULLIF(_payload->>'team',''),
            (_payload->>'due_at')::timestamptz, NULLIF(_payload->>'related_matter_id','')::uuid,
            NULLIF(cfg->>'config_id','')::uuid, NULLIF(_payload->>'effective_date','')::date)
    RETURNING id INTO v_matter_id;

  -- ================= due process steps ===============================
  ELSIF _action_key = 'ISSUE_NOTICE' THEN
    cfg := public.license_lifecycle_config_resolve(l.id, am.matter_kind);
    v_deadline := COALESCE(NULLIF(_payload->>'representation_deadline','')::timestamptz,
                           now() + make_interval(days => COALESCE((cfg->>'representation_period_days')::int, 14)));
    INSERT INTO public.license_matter_notices(matter_id, license_id, notice_kind, notice_reference, subject, body,
      legal_basis, issued_by, representation_deadline, correspondence_thread_id, delivery_channel,
      delivery_evidence, delivery_confirmed_at, metadata)
    VALUES (am.id, l.id, 'proposed_action', NULLIF(_payload->>'notice_reference',''),
            COALESCE(NULLIF(_payload->>'subject',''), 'Notice of proposed ' || am.matter_kind),
            COALESCE(NULLIF(_payload->>'body',''), _reason),
            COALESCE(NULLIF(_payload->>'legal_basis',''), am.legal_basis), uid, v_deadline,
            NULLIF(_payload->>'correspondence_thread_id','')::uuid,
            COALESCE(NULLIF(_payload->>'delivery_channel',''),'email'),
            COALESCE(_payload->'delivery_evidence','[]'::jsonb),
            NULLIF(_payload->>'delivery_confirmed_at','')::timestamptz,
            jsonb_build_object('payload', COALESCE(_payload,'{}'::jsonb)));
    UPDATE public.license_lifecycle_matters
       SET stage = CASE WHEN COALESCE((cfg->>'representation_period_days')::int,14) > 0
                        THEN 'REPRESENTATION_WINDOW' ELSE 'EVIDENCE_REVIEW' END,
           waiting_on = 'entity',
           legal_basis = COALESCE(NULLIF(_payload->>'legal_basis',''), legal_basis),
           sla_due_at = v_deadline, due_at = COALESCE(due_at, v_deadline)
     WHERE id = am.id;
    v_matter_id := am.id;

  ELSIF _action_key = 'RECORD_REPRESENTATION' THEN
    SELECT * INTO v_notice FROM public.license_matter_notices
     WHERE matter_id = am.id AND notice_kind='proposed_action' ORDER BY issued_at DESC LIMIT 1;
    INSERT INTO public.license_matter_representations(matter_id, license_id, notice_id, received_at, received_via,
      submitter_name, submitted_by, summary, documents, is_late, recorded_by, metadata)
    VALUES (am.id, l.id, v_notice.id,
            COALESCE(NULLIF(_payload->>'received_at','')::timestamptz, now()),
            COALESCE(NULLIF(_payload->>'received_via',''),'email'),
            NULLIF(_payload->>'submitter_name',''), NULLIF(_payload->>'submitted_by','')::uuid,
            COALESCE(NULLIF(_payload->>'summary',''), _reason),
            COALESCE(_payload->'documents','[]'::jsonb),
            (v_notice.representation_deadline IS NOT NULL
             AND COALESCE(NULLIF(_payload->>'received_at','')::timestamptz, now()) > v_notice.representation_deadline),
            uid, jsonb_build_object('payload', COALESCE(_payload,'{}'::jsonb)));
    UPDATE public.license_lifecycle_matters SET waiting_on='regulator' WHERE id = am.id;
    v_matter_id := am.id;

  ELSIF _action_key IN ('CLOSE_REPRESENTATION_WINDOW','WAIVE_REPRESENTATION_PERIOD') THEN
    IF _action_key = 'WAIVE_REPRESENTATION_PERIOD' THEN
      SELECT * INTO v_notice FROM public.license_matter_notices
       WHERE matter_id = am.id AND notice_kind='proposed_action' ORDER BY issued_at DESC LIMIT 1;
      INSERT INTO public.license_matter_representations(matter_id, license_id, notice_id, received_via,
        summary, is_waiver, waiver_reason, recorded_by)
      VALUES (am.id, l.id, v_notice.id, 'waiver', 'Representation period waived', true, _reason, uid);
    END IF;
    UPDATE public.license_lifecycle_matters SET stage='EVIDENCE_REVIEW', waiting_on='regulator' WHERE id = am.id;
    v_matter_id := am.id;

  ELSIF _action_key IN ('COMPLETE_EVIDENCE_REVIEW','COMPLETE_SURRENDER_REVIEW','COMPLETE_REINSTATEMENT_VERIFICATION') THEN
    UPDATE public.license_lifecycle_matters
       SET stage='DECISION_READY', waiting_on='regulator',
           legal_basis = COALESCE(NULLIF(_payload->>'legal_basis',''), legal_basis),
           metadata = COALESCE(metadata,'{}'::jsonb) || jsonb_build_object(
             lower(_action_key), jsonb_build_object('by', uid, 'at', now(), 'note', _reason))
     WHERE id = am.id;
    v_matter_id := am.id;

  ELSIF _action_key = 'CLOSE_MATTER_NO_ACTION' THEN
    v_close_matter := am.id; v_matter_id := am.id;
    v_kind := am.matter_kind;

  -- ================= decisions =======================================
  ELSIF _action_key = 'SUSPEND' THEN
    IF l.status NOT IN ('active','restricted') THEN RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023'; END IF;
    new_status := 'suspended'; v_close_matter := am.id; v_matter_id := am.id; v_kind := 'suspension';
    -- DEF-E3-71 (owner decision 2026-12-21): a suspension dated after today is decided now and
    -- takes effect on its date; the licence keeps its status until then.
    IF v_effective > current_date THEN v_pending_status := 'suspended'; new_status := NULL; END IF;
  ELSIF _action_key = 'REVOKE' THEN
    new_status := 'revoked'; v_close_matter := am.id; v_matter_id := am.id; v_kind := 'revocation';
  ELSIF _action_key = 'REINSTATE' THEN
    IF l.status NOT IN ('suspended','restricted') THEN RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023'; END IF;
    new_status := 'active'; v_close_matter := am.id; v_matter_id := am.id; v_kind := 'reinstatement';
  ELSIF _action_key = 'REFUSE_REINSTATEMENT' THEN
    v_close_matter := am.id; v_matter_id := am.id; v_kind := 'reinstatement';
  ELSIF _action_key = 'ACCEPT_SURRENDER' THEN
    new_status := 'surrendered'; v_close_matter := am.id; v_matter_id := am.id; v_kind := 'surrender';
  ELSIF _action_key = 'REFUSE_SURRENDER' THEN
    v_close_matter := am.id; v_matter_id := am.id; v_kind := 'surrender';
  ELSIF _action_key = 'MARK_EXPIRED' THEN
    IF l.valid_until IS NULL OR l.valid_until > now() THEN RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023'; END IF;
    new_status := 'expired'; v_close_matter := am.id; v_matter_id := am.id; v_kind := 'expiry';

  ELSIF _action_key = 'APPROVE_VARIATION' THEN
    UPDATE public.license_lifecycle_matters SET status='closed', closed_at=now(), closed_by=uid,
           stage='DECIDED', decision='APPROVED'
     WHERE license_id=l.id AND status='open' AND matter_kind='variation';
  ELSE
    RAISE EXCEPTION 'UNKNOWN_ACTION' USING ERRCODE='22023';
  END IF;

  -- ---------------- decision record + matter closure -----------------
  IF v_close_matter IS NOT NULL THEN
    cfg := public.license_lifecycle_config_resolve(l.id, v_kind);
    SELECT COALESCE(NULLIF(am.legal_basis,''),
                    (SELECT n.legal_basis FROM public.license_matter_notices n
                      WHERE n.matter_id = am.id ORDER BY n.issued_at DESC LIMIT 1))
      INTO v_legal;

    INSERT INTO public.license_decisions(matter_id, license_id, entity_id, decision_type, decision, authority,
      actor_id, maker_id, checker_id, effective_date, rationale, legal_basis, conditions, remediation,
      artifact_reference, appealable, appeal_deadline, from_status, to_status, metadata)
    VALUES (am.id, l.id, v_ent, v_kind,
            CASE _action_key WHEN 'CLOSE_MATTER_NO_ACTION' THEN 'no_action' ELSE lower(_action_key) END,
            NULLIF(cfg->>'decision_authority',''), uid, am.opened_by, uid,
            v_effective, _reason, v_legal,
            COALESCE(_payload->'conditions','[]'::jsonb), COALESCE(_payload->'remediation','[]'::jsonb),
            NULLIF(_payload->>'artifact_reference',''),
            (_action_key IN ('SUSPEND','REVOKE','ACCEPT_SURRENDER','MARK_EXPIRED','REFUSE_SURRENDER','REFUSE_REINSTATEMENT')
              AND COALESCE((cfg->>'appealable')::boolean,true)),
            CASE WHEN _action_key IN ('SUSPEND','REVOKE','ACCEPT_SURRENDER','MARK_EXPIRED','REFUSE_SURRENDER','REFUSE_REINSTATEMENT')
                      AND COALESCE((cfg->>'appealable')::boolean,true)
                 THEN now() + make_interval(days => COALESCE((cfg->>'appeal_window_days')::int,30)) END,
            old_status, COALESCE(new_status, v_pending_status, old_status),
            jsonb_build_object('payload', COALESCE(_payload,'{}'::jsonb), 'config_id', cfg->>'config_id'))
    RETURNING id INTO v_decision_id;

    UPDATE public.license_lifecycle_matters
       SET status='closed', closed_at=now(), closed_by=uid, stage='DECIDED',
           decision=_action_key, decision_id=v_decision_id,
           effective_date = COALESCE(effective_date, v_effective),
           legal_basis = COALESCE(legal_basis, v_legal)
     WHERE id = v_close_matter;
  END IF;

  IF new_status IS NOT NULL AND new_status <> old_status THEN
    UPDATE public.licenses SET status = new_status, pending_status = NULL, pending_status_effective_date = NULL,
           pending_decision_id = NULL, updated_at = now() WHERE id = l.id;
  END IF;

  IF v_pending_status IS NOT NULL THEN
    UPDATE public.licenses SET pending_status = v_pending_status, pending_status_effective_date = v_effective,
           pending_decision_id = v_decision_id, updated_at = now() WHERE id = l.id;
  END IF;

  INSERT INTO public.license_actions(license_id, action_type, actor_id, reason, old_status, new_status, metadata)
  VALUES (l.id, lower(_action_key), uid, _reason, old_status, COALESCE(new_status, old_status),
          jsonb_build_object('payload', COALESCE(_payload,'{}'::jsonb), 'pending_status', v_pending_status, 'matter_id', v_matter_id,
                             'renewal_id', v_renewal_id, 'term_id', v_term_id, 'decision_id', v_decision_id));

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, metadata)
  VALUES (uid, 'license.lifecycle.' || lower(_action_key), 'license', l.id,
          jsonb_build_object('from', old_status, 'to', COALESCE(new_status, old_status), 'reason', _reason,
                             'term_id', v_term_id, 'matter_id', v_matter_id, 'decision_id', v_decision_id,
                             'payload', COALESCE(_payload,'{}'::jsonb)));

  RETURN public.license_case(l.id, 'internal');
END $function$;
CREATE OR REPLACE FUNCTION public.license_variation_case(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'variation', to_jsonb(v),
           'items', COALESCE((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.created_at)
                                FROM public.license_variation_items i WHERE i.variation_id = v.id), '[]'::jsonb)
         ) ORDER BY v.requested_at DESC), '[]'::jsonb)
    FROM public.license_variations v
   WHERE v.license_id = _license_id
     AND (NOT public.has_external_role(auth.uid())
          AND (public.is_internal_staff_user(auth.uid())
               OR (public.sec_is_internal_user(auth.uid())
                   AND public.has_permission(auth.uid(),'license_management','view')))
          AND public.can_read_license(auth.uid(), _license_id));
$function$;
CREATE OR REPLACE FUNCTION public.payment_finance_can_read(_uid uuid, _payment_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _uid IS NOT NULL
     AND public.has_permission(_uid, 'fee_management', 'verify_payment')
     AND EXISTS (
       SELECT 1
         FROM public.payments p
         LEFT JOIN public.applications a ON a.id = p.application_id
         LEFT JOIN public.enforcement_actions ea
                ON p.application_id IS NULL
               AND p.subject_type = 'enforcement_penalty'
               AND ea.id = p.subject_id
        WHERE p.id = _payment_id
          AND COALESCE(a.regulator_id, ea.penalty_regulator_id) IS NOT NULL
          AND public.sec_actor_covers_regulators(_uid, ARRAY[COALESCE(a.regulator_id, ea.penalty_regulator_id)])
     );
$function$;
CREATE OR REPLACE FUNCTION public.notification_regulator_permission_holders(_regulator_id uuid, _module text, _action text)
 RETURNS TABLE(user_id uuid, basis text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH attached AS (
    SELECT p.id
      FROM public.profiles p
     WHERE _regulator_id IS NOT NULL
       AND lower(COALESCE(p.status, 'active')) = 'active'
       AND public.is_internal_staff(p.id)
       AND (p.regulator_id = _regulator_id
            OR EXISTS (SELECT 1 FROM public.staff_portfolios sp
                        WHERE sp.user_id = p.id AND sp.regulator_id = _regulator_id
                          AND lower(COALESCE(sp.status, '')) = 'active'
                          AND sp.effective_from <= now()
                          AND (sp.effective_to IS NULL OR sp.effective_to > now())))
  ), holders AS (
    SELECT a.id FROM attached a WHERE public.has_permission(a.id, _module, _action)
  ), admins AS (
    SELECT p.id
      FROM public.profiles p
     WHERE _regulator_id IS NOT NULL
       AND p.regulator_id = _regulator_id
       AND lower(COALESCE(p.status, 'active')) = 'active'
       AND p.id IN (SELECT public.notification_recipients_for_role('admin'))
  )
  SELECT h.id, 'permission_holder'::text FROM holders h
  UNION ALL
  SELECT ad.id, 'regulator_admin_fallback'::text FROM admins ad
   WHERE NOT EXISTS (SELECT 1 FROM holders);
$function$;
CREATE OR REPLACE FUNCTION public.licensing_provisioning_task_list(_status text DEFAULT NULL::text)
 RETURNS TABLE(id uuid, application_id uuid, application_number text, task_key text, status text, attempts integer, max_attempts integer, last_error text, last_attempt_at timestamp with time zone, next_attempt_at timestamp with time zone, succeeded_at timestamp with time zone, created_at timestamp with time zone, replay_count integer, replayed_at timestamp with time zone, replay_note text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT (public.is_super_admin(auth.uid())
       OR public.has_permission(auth.uid(), 'integration_management', 'view')
       OR public.has_permission(auth.uid(), 'settings', 'view')) THEN
    RAISE EXCEPTION 'not_authorized_provisioning_tasks' USING ERRCODE = '42501';
  END IF;
  RETURN QUERY
  SELECT o.id, o.application_id, a.application_number, o.task_key, o.status, o.attempts, o.max_attempts,
         o.last_error, o.last_attempt_at, o.next_attempt_at, o.succeeded_at, o.created_at,
         o.replay_count, o.replayed_at, o.replay_note
    FROM public.licensing_provisioning_outbox o
    JOIN public.applications a ON a.id = o.application_id
   WHERE (_status IS NULL OR o.status = _status)
   ORDER BY (o.status = 'succeeded'), o.updated_at DESC, o.id
   LIMIT 500;
END; $function$;
CREATE OR REPLACE FUNCTION public.licensee_read_all(_user uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  IF public.has_permission(_user, 'licensee_management', 'view_all_entities')
     OR public.has_permission(_user, 'license_management', 'view_all_entities') THEN
    RETURN true;
  END IF;
  IF public.has_external_role(_user) THEN RETURN false; END IF;
  RETURN (public.has_permission(_user, 'licensee_management', 'view')
          AND public.user_scope_for(_user, 'licensee_management', 'view') ->> 'scope' = 'all')
      OR (public.has_permission(_user, 'license_management', 'view')
          AND public.user_scope_for(_user, 'license_management', 'view') ->> 'scope' = 'all');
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
  RETURN public.has_permission(_user, 'license_management', 'view')
     AND public.user_scope_for(_user, 'license_management', 'view') ->> 'scope' = 'all';
END;
$function$;
CREATE OR REPLACE FUNCTION public.license_verification_case_view(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'case', to_jsonb(c),
           'items', COALESCE((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.created_at)
                                FROM public.license_verification_items i WHERE i.case_id = c.id), '[]'::jsonb)
         ) ORDER BY c.started_at DESC), '[]'::jsonb)
    FROM public.license_verification_cases c
   WHERE c.license_id = _license_id AND public.is_internal_staff_user(auth.uid());
$function$;
CREATE OR REPLACE FUNCTION public.license_register_page(_search text DEFAULT NULL::text, _status text DEFAULT NULL::text, _sector_id uuid DEFAULT NULL::uuid, _sla_state text DEFAULT NULL::text, _page integer DEFAULT 0, _page_size integer DEFAULT 25, _sort_by text DEFAULT 'valid_until'::text, _sort_dir text DEFAULT 'asc'::text)
 RETURNS TABLE(license_id uuid, license_number text, entity_id uuid, entity_name text, license_type text, status text, issued_at timestamp with time zone, valid_from timestamp with time zone, valid_until timestamp with time zone, sla_state text, days_to_expiry numeric, open_conditions integer, overdue_conditions integer, open_matter_kind text, next_action text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_internal boolean; v_off int;
BEGIN
  v_internal := public.is_super_admin(auth.uid()) OR public.has_permission(auth.uid(),'license_management','view');
  _page_size := LEAST(GREATEST(COALESCE(_page_size,25),1),200);
  v_off := GREATEST(COALESCE(_page,0),0) * _page_size;

  RETURN QUERY
  WITH base AS (
    SELECT l.*, le.id AS ent_id, le.name AS ent_name,
      CASE WHEN l.valid_until IS NULL THEN NULL ELSE EXTRACT(EPOCH FROM (l.valid_until - now()))/86400 END AS d2e,
      COALESCE((public.license_lifecycle_policy(l.sector_id,l.sub_sector_id,l.category_id)->>'renewal_window_days')::int, 90) AS win
    FROM public.licenses l
    LEFT JOIN public.licensees le ON le.id = public.entity_for_license(l.id)
    WHERE (v_internal OR l.holder_id = auth.uid())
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
CREATE OR REPLACE FUNCTION public.license_related_cases(_license_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); l record;
BEGIN
  IF uid IS NULL OR NOT public.is_internal_staff_user(uid) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;
  SELECT * INTO l FROM public.licenses WHERE id = _license_id;
  IF l IS NULL THEN RAISE EXCEPTION 'LICENSE_NOT_FOUND' USING ERRCODE='22023'; END IF;

  RETURN jsonb_build_object(
    'originating_application', (
      SELECT jsonb_build_object('id', a.id, 'status', a.status, 'created_at', a.created_at,
                                'href', '/applications/' || a.id)
        FROM public.applications a WHERE a.id = l.application_id),
    'lifecycle_matters', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', m.id, 'matter_kind', m.matter_kind,
              'stage', m.stage, 'status', m.status, 'source_kind', m.source_kind,
              'created_at', m.created_at) ORDER BY m.created_at DESC), '[]'::jsonb)
        FROM public.license_lifecycle_matters m WHERE m.license_id = l.id),
    'conditions', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', c.id, 'status', c.status,
              'description', LEFT(COALESCE(c.description,''), 160)) ORDER BY c.created_at DESC), '[]'::jsonb)
        FROM public.license_conditions c WHERE c.license_id = l.id),
    'fp_roles', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', r.id, 'person_id', r.individual_id,
              'href', '/fpa/individuals/' || r.individual_id) ORDER BY r.created_at DESC), '[]'::jsonb)
        FROM public.fp_individual_roles r WHERE r.license_id = l.id),
    'fp_appeals', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', ap.id, 'status', ap.status) ORDER BY ap.created_at DESC), '[]'::jsonb)
        FROM public.fp_appeals ap WHERE ap.license_id = l.id),
    'supervisory_plans', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', sp.id, 'status', sp.status) ORDER BY sp.created_at DESC), '[]'::jsonb)
        FROM public.supervisory_plans sp WHERE sp.license_id = l.id),
    'enforcement', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', e.id, 'case_number', e.case_number,
              'status', e.status, 'href', '/enforcement/' || e.id) ORDER BY e.created_at DESC), '[]'::jsonb)
        FROM public.enforcement_actions e
       WHERE e.source_type = 'license' AND e.source_id = l.id),
    'decision_appeals', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', da.id, 'status', da.status) ORDER BY da.created_at DESC), '[]'::jsonb)
        FROM public.license_decision_appeals da
        JOIN public.license_decisions d ON d.id = da.decision_id
       WHERE d.license_id = l.id),
    'correspondence', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', t.id, 'subject', t.subject,
              'status', t.status, 'thread_type', t.thread_type, 'created_at', t.created_at,
              'href', '/correspondence/' || t.id) ORDER BY t.created_at DESC), '[]'::jsonb)
        FROM public.correspondence_threads t
       WHERE t.source_type = 'license' AND t.source_id = l.id));
END $function$;
CREATE OR REPLACE FUNCTION public.my_work_queue(_limit integer DEFAULT 25)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_lim integer := LEAST(GREATEST(coalesce(_limit,25), 1), 100);
  v_items jsonb := '[]'::jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED');
  END IF;

  -- Provider identities only ever see their own scoped work packages.
  IF NOT public.is_internal_staff(v_uid) THEN
    IF NOT public.is_provider_member(v_uid) THEN
      RETURN jsonb_build_object('items','[]'::jsonb,'counts','{}'::jsonb,
        'context','none','read_model','my_work_queue','is_authoritative_source',false);
    END IF;
    SELECT coalesce(jsonb_agg(x ORDER BY x->>'due_at' NULLS LAST),'[]'::jsonb) INTO v_items
      FROM (SELECT jsonb_build_object('source','provider_work_package','id', w.id,
                     'reference', w.reference, 'title', coalesce(t.name, w.subject_module),
                     'status', w.state, 'due_at', w.due_at,
                     'route', '/provider/work-packages/' || w.id) x
              FROM public.provider_work_packages w
              LEFT JOIN public.regulatory_service_tasks t ON t.id = w.service_task_id
             WHERE public.provider_can_access_work_package(v_uid, w.id)
             ORDER BY w.due_at NULLS LAST LIMIT v_lim) s;
    RETURN jsonb_build_object('items', v_items,
      'counts', jsonb_build_object('provider_work_packages', jsonb_array_length(v_items)),
      'context','provider','read_model','my_work_queue','is_authoritative_source',false);
  END IF;

  SELECT coalesce(jsonb_agg(x),'[]'::jsonb) INTO v_items FROM (
    SELECT jsonb_build_object('source','application','id', a.id, 'reference', a.application_number,
             'title', a.license_type, 'status', a.status, 'due_at', NULL,
             'priority', a.priority, 'route', '/licensing/applications/' || a.id) x,
           a.updated_at AS ord
      FROM public.applications a
     WHERE a.assigned_to = v_uid AND a.status NOT IN ('draft','approved','rejected','cancelled')
     ORDER BY a.updated_at DESC LIMIT v_lim
  ) s;

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','complaint','id', c.id, 'reference', c.complaint_number,
               'title', c.subject, 'status', c.status, 'due_at', c.sla_due_at,
               'priority', c.priority, 'route', '/complaints/' || c.id) x
        FROM public.complaints c
       WHERE c.investigator_id = v_uid AND c.closed_at IS NULL
       ORDER BY c.sla_due_at NULLS LAST LIMIT v_lim) s);

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','complaint_task','id', t.id, 'reference', NULL,
               'title', t.title, 'status', t.status, 'due_at', t.due_date,
               'priority', t.priority, 'route', '/complaints/' || t.complaint_id) x
        FROM public.complaint_investigation_tasks t
       WHERE t.owner_id = v_uid AND upper(t.status) NOT IN ('COMPLETED','CANCELLED')
       ORDER BY t.due_date NULLS LAST LIMIT v_lim) s);

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','conduct_attention','id', ai.id, 'reference', ai.reference,
               'title', ai.title, 'status', ai.status, 'due_at', ai.target_review_date,
               'priority', coalesce(ai.confirmed_priority, ai.calculated_priority),
               'route', '/conduct/attention/' || ai.id) x
        FROM public.conduct_attention_items ai
       WHERE ai.owner_id = v_uid AND ai.closed_at IS NULL
       ORDER BY ai.target_review_date NULLS LAST LIMIT v_lim) s);

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','conduct_intervention','id', iv.id, 'reference', iv.reference,
               'title', iv.title, 'status', iv.status, 'due_at', iv.planned_end,
               'priority', NULL, 'route', '/conduct/interventions/' || iv.id) x
        FROM public.conduct_interventions iv
       WHERE iv.owner_id = v_uid AND iv.completed_at IS NULL
       ORDER BY iv.planned_end NULLS LAST LIMIT v_lim) s);

  v_items := v_items || (
    SELECT coalesce(jsonb_agg(x),'[]'::jsonb) FROM (
      SELECT jsonb_build_object('source','provider_work_package','id', w.id, 'reference', w.reference,
               'title', 'Provider submission awaiting internal acceptance', 'status', w.state,
               'due_at', w.due_at, 'priority', NULL,
               'route', '/admin/people-access?provider_package=' || w.id) x
        FROM public.provider_work_packages w
       WHERE w.state IN ('SUBMITTED','INTERNAL_REVIEW')
       ORDER BY w.submitted_at DESC NULLS LAST LIMIT v_lim) s);

  RETURN jsonb_build_object(
    'items', v_items,
    'counts', (SELECT coalesce(jsonb_object_agg(src, n),'{}'::jsonb)
                 FROM (SELECT it->>'source' AS src, count(*) AS n
                         FROM jsonb_array_elements(v_items) it GROUP BY 1) c),
    'context','internal',
    'read_model','my_work_queue',
    'is_authoritative_source', false);
END;
$function$;
CREATE OR REPLACE FUNCTION public.notification_source_route(_entity_type text, _entity_id text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _entity_type IS NULL OR coalesce(_entity_id, '') = '' THEN NULL
    WHEN _entity_id !~ '^[A-Za-z0-9._-]+$' THEN NULL
    ELSE (
      SELECT CASE lower(_entity_type)
        WHEN 'application'            THEN '/applications/'   || _entity_id
        WHEN 'applications'           THEN '/applications/'   || _entity_id
        WHEN 'registration'           THEN '/admin/registrations/' || _entity_id
        WHEN 'license'                THEN '/licenses/'       || _entity_id
        WHEN 'licensee'               THEN '/admin/licensees/' || _entity_id
        WHEN 'licensee_web_users'     THEN '/admin/licensees/' || _entity_id || '?tab=web-users'
        WHEN 'license_appeal'         THEN '/admin/license-appeals?appeal=' || _entity_id
        WHEN 'return'                 THEN '/returns-mgmt/'   || _entity_id
        WHEN 'return_filed'           THEN '/returns-mgmt/'   || _entity_id
        WHEN 'returns_filed'          THEN '/returns-mgmt/'   || _entity_id
        WHEN 'compliance_return'      THEN '/compliance/'     || _entity_id
        WHEN 'complaint'              THEN '/complaints/'     || _entity_id
        WHEN 'correspondence'         THEN '/correspondence/manager?thread=' || _entity_id
        WHEN 'correspondence_thread'  THEN '/correspondence/manager?thread=' || _entity_id
        WHEN 'escalation'             THEN '/escalations?escalation=' || _entity_id
        WHEN 'fp_individual'          THEN '/fit-and-proper/individuals/' || _entity_id
        WHEN 'fp_assessment'          THEN '/fit-and-proper/assessments/' || _entity_id
        WHEN 'prudential_assessment'  THEN '/prudential/assessments/' || _entity_id
        WHEN 'enforcement_action'     THEN '/enforcement/'    || _entity_id
        WHEN 'inspection'             THEN '/inspections/'    || _entity_id
        WHEN 'payment'                THEN '/payments/'       || _entity_id
        WHEN 'report'                 THEN '/reports/'        || _entity_id
        WHEN 'form_template'          THEN '/admin/forms/'    || _entity_id
        ELSE NULL
      END
    )
  END;
$function$;
CREATE OR REPLACE FUNCTION public.log_validation_run(_return_id uuid, _results jsonb, _context text DEFAULT 'submit'::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _batch uuid := gen_random_uuid(); _r jsonb;
BEGIN
  FOR _r IN SELECT jsonb_array_elements(_results) LOOP
    INSERT INTO public.return_validation_run_log(batch_id, return_id, rule_id, rule_version, rule_name, severity, passed, message, context, executed_by)
    VALUES (_batch, _return_id, NULLIF(_r->>'rule_id','')::uuid, NULLIF(_r->>'rule_version','')::int,
            _r->>'rule_name', COALESCE(_r->>'severity','error'), COALESCE((_r->>'passed')::boolean, false),
            _r->>'message', _context, auth.uid());
  END LOOP;
  UPDATE public.returns_filed SET latest_validation_batch_id = _batch WHERE id = _return_id;
  PERFORM public.log_compliance_audit('UPDATE','returns_filed', _return_id::text, NULL,
    jsonb_build_object('batch_id',_batch,'count',jsonb_array_length(_results)),
    'Validation executed', NULL, NULL, jsonb_build_object('event','RETURN_VALIDATED','context',_context));
  RETURN _batch;
END $function$;
CREATE OR REPLACE FUNCTION public.prudential_visible_entities(_user uuid)
 RETURNS TABLE(id uuid, name text, sector_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH flags AS (
    SELECT
      _user IS NOT NULL AND NOT public.has_external_role(_user) AS internal,
      _user IS NOT NULL AND (
        public.is_super_admin(_user)
        OR public.has_permission(_user, 'prudential_supervision', 'view_all_entities')
      ) AS view_all,
      _user IS NOT NULL AND public.has_permission(_user, 'prudential_supervision', 'view') AS can_view
  )
  SELECT l.id, l.name, l.sector_id
    FROM public.licensees l, flags f
   WHERE f.internal
     AND (
       f.view_all
       OR (
         f.can_view
         AND (
           l.lead_regulator_id = _user
           OR l.regulator_officer_id = _user
           OR l.alternate_regulator_id = _user
           OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                       WHERE (eua.entity_id = l.id AND eua.user_id = _user) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))
         )
       )
     );
$function$;
CREATE OR REPLACE FUNCTION public.payment_finance_decide(_payment_id uuid, _decision text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  p public.payments; v_prev public.payments;
  v_app record; v_reg uuid; v_settled boolean; v_cur text; v_reason text := NULLIF(btrim(COALESCE(_reason,'')),'');
  v_proofs int; v_invoice jsonb; v_prov jsonb; v_ref text; v_route text; v_payload jsonb; v_receipt text;
  v_can boolean;
BEGIN
  SELECT NULL::uuid AS id, NULL::text AS status, NULL::uuid AS regulator_id, NULL::text AS application_number,
         NULL::uuid AS applicant_id, NULL::text AS request_kind INTO v_app;
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'code','UNAUTHORIZED','message','You must be signed in.');
  END IF;
  IF _decision IS NULL OR _decision NOT IN ('verify','not_received','flag_discrepancy') THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID','message','Choose Verify Payment or Mark as Not Received.');
  END IF;

  SELECT * INTO p FROM public.payments WHERE id = _payment_id FOR UPDATE;
  IF p.id IS NOT NULL AND p.application_id IS NOT NULL THEN
    SELECT a.id, a.status, a.regulator_id, a.application_number, a.applicant_id, a.request_kind
      INTO v_app FROM public.applications a WHERE a.id = p.application_id;
    v_reg := v_app.regulator_id;
  ELSIF p.id IS NOT NULL AND p.subject_type = 'enforcement_penalty' THEN
    SELECT ea.penalty_regulator_id INTO v_reg FROM public.enforcement_actions ea WHERE ea.id = p.subject_id;
  END IF;

  -- Regulator-scoped Finance authority; unknown and out-of-scope payments are refused identically.
  v_can := public.is_super_admin(v_uid)
        OR (public.has_permission(v_uid, 'fee_management', 'verify_payment')
            AND v_reg IS NOT NULL
            AND public.sec_actor_covers_regulators(v_uid, ARRAY[v_reg]));
  IF p.id IS NULL OR NOT v_can THEN
    RETURN jsonb_build_object('ok', false, 'code','FORBIDDEN','message','You are not authorised to verify this payment.');
  END IF;
  IF p.user_id = v_uid THEN
    RETURN jsonb_build_object('ok', false, 'code','SELF_VERIFICATION','message','A payment cannot be verified by the person who made it.');
  END IF;

  v_settled := lower(COALESCE(p.status,'')) IN ('success','completed','paid','verified','held_duplicate');
  v_cur := COALESCE(p.finance_status,
                    CASE WHEN v_settled OR p.status = 'pending_verification' THEN 'pending' END);
  v_ref := COALESCE(NULLIF(p.receipt_number,''), p.transaction_ref, v_app.application_number);
  v_route := CASE WHEN p.application_id IS NULL THEN '/payments/' || p.id ELSE '/applications/' || p.application_id END;

  -- Repeats return the stored outcome: no second receipt, notice or institution.
  IF p.finance_status = 'verified' AND _decision = 'verify' THEN
    IF v_app.id IS NOT NULL AND v_app.status = 'approved' AND COALESCE(v_app.request_kind,'INITIAL') <> 'POST_LICENSE'
       AND NOT EXISTS (SELECT 1 FROM public.licenses l WHERE l.application_id = v_app.id) THEN
      BEGIN
        v_prov := public.provision_application_entity(v_app.id);
        IF COALESCE((v_prov->>'success')::boolean, false) THEN PERFORM public.licensing_provisioning_enqueue(v_app.id); END IF;
      EXCEPTION WHEN OTHERS THEN
        v_prov := jsonb_build_object('success', false, 'code', 'PROVISION_FAILED', 'detail', SQLERRM);
      END;
    END IF;
    RETURN jsonb_build_object('ok', true, 'idempotent', true, 'payment_id', p.id, 'finance_status', p.finance_status,
      'status', p.status, 'decided_at', p.finance_decided_at, 'provision', v_prov);
  END IF;
  IF p.finance_status = 'not_received' AND _decision = 'not_received' THEN
    RETURN jsonb_build_object('ok', true, 'idempotent', true, 'payment_id', p.id, 'finance_status', p.finance_status,
      'status', p.status, 'decided_at', p.finance_decided_at);
  END IF;
  IF p.finance_status = 'under_reconciliation' AND _decision = 'flag_discrepancy' THEN
    RETURN jsonb_build_object('ok', true, 'idempotent', true, 'payment_id', p.id, 'finance_status', p.finance_status,
      'status', p.status, 'decided_at', p.finance_decided_at);
  END IF;
  IF p.finance_status IN ('verified','not_received') THEN
    RETURN jsonb_build_object('ok', false, 'code','ALREADY_DECIDED', 'finance_status', p.finance_status,
      'message','Finance has already decided this payment.');
  END IF;
  IF v_cur IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE',
      'message','This payment is not ready for Finance review.');
  END IF;

  v_prev := p;

  IF _decision = 'verify' THEN
    IF p.status = 'pending_verification' THEN
      SELECT count(*) INTO v_proofs FROM public.payment_attachments WHERE payment_id = p.id;
      IF v_proofs = 0 THEN
        RETURN jsonb_build_object('ok', false, 'code','PROOF_REQUIRED',
          'message','Proof of payment must be attached before this payment can be verified.');
      END IF;
      BEGIN
        UPDATE public.payments
           SET finance_status = 'verified', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason,
               status = 'completed', verification_status = 'approved', paid_at = COALESCE(paid_at, now()),
               verified_by = v_uid, verified_at = now()
         WHERE id = p.id RETURNING * INTO p;
      EXCEPTION WHEN unique_violation THEN
        RETURN jsonb_build_object('ok', false, 'code','ALREADY_SETTLED',
          'message','Another payment has already settled this application. This declaration cannot also be verified.');
      END;
    ELSIF p.status = 'held_duplicate' THEN
      RETURN jsonb_build_object('ok', false, 'code','HELD_DUPLICATE',
        'message','This payment was received after another payment had settled the application. It is held for reconciliation and cannot be verified against this fee.');
    ELSIF v_settled THEN
      IF NOT public.payment_satisfies_requirement(p.payment_method, p.created_at) THEN
        RETURN jsonb_build_object('ok', false, 'code','SIMULATED_NOT_ACCEPTED',
          'message','A simulated payment cannot be verified as money received.');
      END IF;
      UPDATE public.payments
         SET finance_status = 'verified', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason,
             verified_by = COALESCE(verified_by, v_uid), verified_at = COALESCE(verified_at, now())
       WHERE id = p.id RETURNING * INTO p;
    ELSE
      RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE','message','This payment is not ready for Finance review.');
    END IF;

    BEGIN
      v_invoice := public.issue_payment_invoice(p.id, NULL, 0);
    EXCEPTION WHEN OTHERS THEN
      v_invoice := jsonb_build_object('ok', false, 'code', 'NO_RECEIPT');
    END;
    SELECT receipt_number INTO v_receipt FROM public.payment_receipts WHERE payment_id = p.id AND voided_at IS NULL ORDER BY created_at LIMIT 1;

  ELSIF _decision = 'not_received' THEN
    IF v_reason IS NULL OR length(v_reason) < 10 THEN
      RETURN jsonb_build_object('ok', false, 'code','REASON_REQUIRED','message','Give a reason of at least 10 characters.');
    END IF;
    IF p.status <> 'pending_verification' THEN
      RETURN jsonb_build_object('ok', false, 'code','CONFIRMED_PAYMENT_PRESERVED',
        'message','A payment that has been confirmed as received cannot be marked as not received. Hold it for reconciliation instead.');
    END IF;
    UPDATE public.payments
       SET finance_status = 'not_received', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason,
           status = 'not_received', verification_status = 'rejected', verified_by = v_uid, verified_at = now()
     WHERE id = p.id RETURNING * INTO p;
    -- The fee stays outstanding; the reference is released so the payer can declare again.
    DELETE FROM public.fee_payment_references WHERE payment_id = p.id;

  ELSE -- flag_discrepancy
    IF v_reason IS NULL OR length(v_reason) < 10 THEN
      RETURN jsonb_build_object('ok', false, 'code','REASON_REQUIRED','message','Give a reason of at least 10 characters.');
    END IF;
    IF NOT v_settled THEN
      RETURN jsonb_build_object('ok', false, 'code','INVALID_STATE',
        'message','Only a payment already confirmed as received can be held for reconciliation.');
    END IF;
    UPDATE public.payments
       SET finance_status = 'under_reconciliation', finance_decided_by = v_uid, finance_decided_at = now(), finance_reason = v_reason
     WHERE id = p.id RETURNING * INTO p;
  END IF;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid,
          CASE _decision WHEN 'verify' THEN 'payment_finance_verified'
                         WHEN 'not_received' THEN 'payment_finance_not_received'
                         ELSE 'payment_finance_reconciliation_hold' END,
          'payment', p.id::text,
          jsonb_build_object('status', v_prev.status, 'finance_status', v_prev.finance_status, 'gateway_status', v_prev.gateway_status),
          jsonb_build_object('status', p.status, 'finance_status', p.finance_status, 'gateway_status', p.gateway_status,
                             'reason', v_reason, 'application_id', p.application_id, 'regulator_id', v_reg,
                             'amount', p.amount, 'currency', p.currency, 'receipt_number', v_receipt));

  IF _decision IN ('verify','not_received') THEN
    v_payload := jsonb_build_object(
      'application_number', COALESCE(v_app.application_number, ''), 'application_id', p.application_id,
      'amount', p.amount, 'currency', p.currency,
      'payment_reference', COALESCE(p.transaction_ref, ''), 'receipt_number', COALESCE(v_receipt, ''),
      'payment_method', COALESCE(NULLIF(replace(COALESCE(p.offline_method, p.payment_method, ''), '_', ' '), ''), 'payment'),
      'reason', COALESCE(v_reason, ''), 'payer_user_id', p.user_id, 'applicant_id', COALESCE(v_app.applicant_id, p.user_id));
    PERFORM public.notif_enqueue(
      CASE _decision WHEN 'verify' THEN 'payment.finance_verified' ELSE 'payment.finance_not_received' END,
      'payment', p.id, v_ref, v_route, v_payload, 'finance_decision');
  END IF;

  -- Institution creation: approval AND full Finance verification, in either order, exactly once.
  IF _decision = 'verify' AND v_app.id IS NOT NULL AND v_app.status = 'approved'
     AND COALESCE(v_app.request_kind,'INITIAL') <> 'POST_LICENSE' THEN
    BEGIN
      v_prov := public.provision_application_entity(v_app.id);
      IF COALESCE((v_prov->>'success')::boolean, false) THEN
        PERFORM public.licensing_provisioning_enqueue(v_app.id);
        IF NOT COALESCE((v_prov->>'idempotent')::boolean, false) THEN
          INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
          VALUES (v_uid, 'entity_created_after_payment_verification', 'application', v_app.id::text,
                  jsonb_build_object('license_id', v_prov->>'license_id', 'license_number', v_prov->>'license_number',
                                     'licensee_id', v_prov->>'licensee_id', 'payment_id', p.id));
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      v_prov := jsonb_build_object('success', false, 'code', 'PROVISION_FAILED', 'detail', SQLERRM);
      INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
      VALUES (v_uid, 'entity_creation_failed_after_payment_verification', 'application', v_app.id::text,
              jsonb_build_object('detail', SQLERRM, 'payment_id', p.id, 'retry', 'Verify Payment may be repeated safely'));
    END;
  END IF;

  RETURN jsonb_build_object('ok', true, 'payment_id', p.id, 'status', p.status, 'finance_status', p.finance_status,
    'verification_status', p.verification_status, 'decided_at', p.finance_decided_at,
    'invoice', v_invoice, 'provision', v_prov,
    'application_status', v_app.status);
END $function$;
CREATE OR REPLACE FUNCTION public.perform_final_workflow_approval(_application_id uuid, _instance_id uuid, _step_id uuid, _comments text, _actor_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record; v_instance record; v_step record;
  v_steps_total int; v_current_idx int;
  v_auth jsonb;
  v_allowed_actions text[];
  v_now timestamptz := now();
  v_provision jsonb;
  v_license_id uuid; v_license_number text; v_licensee_id uuid;
  v_readiness jsonb;
  v_plan jsonb;
  v_is_f5 boolean := false;
  v_effect jsonb;
  v_effect_rows int;
BEGIN
  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);

  BEGIN
    _actor_id := public.workflow_resolve_actor(_actor_id);
  EXCEPTION WHEN insufficient_privilege THEN
    RETURN jsonb_build_object('error', SQLERRM, 'code', SQLERRM,
                              'http', CASE WHEN SQLERRM = 'UNAUTHORIZED' THEN 401 ELSE 403 END);
  END;

  IF _actor_id IS NULL THEN
    RETURN jsonb_build_object('error','UNAUTHORIZED','code','UNAUTHORIZED','http',401);
  END IF;
  PERFORM set_config('app.workflow_actor_id', _actor_id::text, true);

  IF _comments IS NULL OR length(trim(_comments)) = 0 THEN
    RETURN jsonb_build_object('error','Remarks are mandatory for approval','code','REMARKS_REQUIRED','http',422);
  END IF;

  SELECT id, applicant_id, application_number, status, license_type,
         regulator_id, workflow_id, data, approved_at
    INTO v_app FROM public.applications WHERE id=_application_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Application not found','code','NOT_FOUND','http',404);
  END IF;

  -- Canonical F4 / F5 classification: licence + service binding only.
  v_plan := public.post_license_effect_plan(_application_id);
  v_is_f5 := COALESCE((v_plan->>'is_post_license')::boolean, false);

  IF v_app.status = 'approved' THEN
    IF v_is_f5 THEN
      v_effect := public.apply_post_license_effect(_application_id);
      RETURN jsonb_build_object('success',true,'http',200,'already_processed',true,
        'post_license', true,
        'application_id',_application_id,
        'applicant_id',v_app.applicant_id,
        'effect', v_effect,
        'effect_plan', v_plan);
    END IF;
    v_provision := public.provision_application_entity(_application_id);
    PERFORM public.assert_license_term_integrity(NULLIF(v_provision->>'license_id','')::uuid, _actor_id);
    RETURN jsonb_build_object('success',true,'http',200,'already_processed',true,
      'application_id',_application_id,
      'applicant_id',v_app.applicant_id,
      'provision', v_provision);
  END IF;

  IF v_app.status NOT IN ('submitted','in_progress') THEN
    RETURN jsonb_build_object('error',format('Cannot approve application in ''%s'' status', v_app.status),
                              'code','INVALID_STATUS','http',409);
  END IF;

  SELECT id, workflow_id, current_step_id, status INTO v_instance
    FROM public.workflow_instances
   WHERE entity_id=_application_id AND entity_type='application' AND status='active'
   ORDER BY created_at DESC LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','No active workflow instance','code','NO_ACTIVE_INSTANCE','http',409);
  END IF;
  IF _instance_id IS NOT NULL AND _instance_id<>v_instance.id THEN
    RETURN jsonb_build_object('error','Stale workflow instance','code','STALE_INSTANCE','http',409);
  END IF;
  IF _step_id IS NOT NULL AND _step_id<>v_instance.current_step_id THEN
    RETURN jsonb_build_object('error','Stale step','code','STALE_STEP','http',409);
  END IF;

  SELECT id, step_order, approver_role, approver_role_id, allowed_actions
    INTO v_step FROM public.approval_steps WHERE id=v_instance.current_step_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Current step not found','code','STEP_NOT_FOUND','http',409);
  END IF;

  SELECT count(*),
         (SELECT count(*) FROM public.approval_steps s2
          WHERE s2.workflow_id=v_instance.workflow_id AND s2.step_order<v_step.step_order)
    INTO v_steps_total, v_current_idx
    FROM public.approval_steps WHERE workflow_id=v_instance.workflow_id;

  IF v_current_idx <> v_steps_total - 1 THEN
    RETURN jsonb_build_object('error','Final approval requires last workflow step','code','NOT_LAST_STEP','http',422);
  END IF;

  v_auth := public.user_can_act_on_workflow_step(_actor_id, v_step.id);
  IF NOT (v_auth->>'can_act')::boolean THEN
    PERFORM public.log_workflow_authz_denial(_actor_id, v_step.id, 'approve', COALESCE(v_auth->>'reason','WRONG_APPROVER'), v_auth);
    RETURN jsonb_build_object('error',
      format('Only %s can act on this step', COALESCE(v_auth->>'required_role_name', v_step.approver_role::text)),
      'code','WRONG_APPROVER','http',403,
      'diagnostic', v_auth);
  END IF;

  v_allowed_actions := ARRAY(SELECT jsonb_array_elements_text(COALESCE(v_step.allowed_actions, '[]'::jsonb)));
  IF NOT ('approve' = ANY(v_allowed_actions)) THEN
    RETURN jsonb_build_object('error','Approve is not allowed on this step','code','ACTION_NOT_ALLOWED','http',422);
  END IF;

  -- ============ F4-B: server-authoritative licensing readiness ============
  -- Readiness itself stays read-only; reconcile filed responses first, in this transaction.
  PERFORM public.application_reconcile_form_requirements(_application_id);
  v_readiness := public.application_licensing_readiness(_application_id);
  IF COALESCE(v_readiness->>'state','') <> 'PASS' THEN
    PERFORM public.create_audit_log(_actor_id, 'application_final_approval_blocked', 'application',
      _application_id::text, NULL, jsonb_build_object('readiness', v_readiness), NULL);
    RETURN jsonb_build_object(
      'error','Licensing prerequisites are not satisfied for this application',
      'code', CASE WHEN v_readiness->>'state' = 'BUSINESS_CONFIGURATION_REQUIRED'
                   THEN 'BUSINESS_CONFIGURATION_REQUIRED' ELSE 'LICENSING_READINESS_BLOCKED' END,
      'http',422,
      'readiness', v_readiness);
  END IF;

  -- ================== F5-B3: governed post-approval effect ==================
  IF v_is_f5 THEN
    -- F5-B3 fail-closed: a NEW post-licensing decision may only be approved when
    -- the canonical effect plan is READY. Every other state is refused with a
    -- governed, machine-readable blocked result (never a generic success).
    IF COALESCE(v_plan->>'state','') <> 'READY' THEN
      PERFORM public.create_audit_log(_actor_id, 'post_license.effect.blocked', 'application',
        _application_id::text, NULL, jsonb_build_object('effect_plan', v_plan), NULL);
      RETURN jsonb_build_object(
        'success', false,
        'blocked', true,
        'error','The governed post-licensing effect cannot be applied for this request',
        'code', COALESCE(v_plan->>'code','POST_LICENSE_EFFECT_BLOCKED'),
        'http',422,
        'application_id', _application_id,
        'plan_state', v_plan->>'state',
        'plan_code', v_plan->>'code',
        'blockers', COALESCE(v_plan->'blockers','[]'::jsonb),
        'effect_plan', v_plan,
        'readiness', v_readiness);
    END IF;

    UPDATE public.applications SET status='approved', approved_at=v_now, updated_at=v_now WHERE id=_application_id;
    UPDATE public.workflow_instances SET status='completed', completed_at=v_now, updated_at=v_now WHERE id=v_instance.id;

    -- Same transaction as the approval. Any failure aborts the whole decision.
    v_effect := public.apply_post_license_effect(_application_id);
    IF NOT COALESCE((v_effect->>'success')::boolean,false) THEN
      RAISE EXCEPTION 'POST_LICENSE_EFFECT_FAILED' USING ERRCODE='22023';
    END IF;

    SELECT count(*) INTO v_effect_rows FROM public.post_license_effects
     WHERE application_id = _application_id AND state = 'APPLIED';
    IF v_effect_rows <> 1 THEN
      RAISE EXCEPTION 'POST_LICENSE_EFFECT_LEDGER_INVALID' USING ERRCODE='22023';
    END IF;

    INSERT INTO public.approval_actions (application_id, step_id, workflow_instance_id, actor_id,
      action, action_type, comments, responded_at)
    VALUES (_application_id, v_step.id, v_instance.id, _actor_id,
      'approve_final', 'approve', NULLIF(trim(_comments),''), v_now)
    ON CONFLICT (application_id) WHERE action='approve_final' DO NOTHING;

    PERFORM public.create_audit_log(_actor_id, 'post_license.application_final_approved', 'application',
      _application_id::text, NULL,
      jsonb_build_object('effect', v_effect, 'effect_plan', v_plan,
                         'auth', v_auth, 'readiness', v_readiness), NULL);

    PERFORM public.create_notification(v_app.applicant_id,
      'Request Approved: ' || v_app.application_number,
      'Your post-licensing request has been approved and the regulatory record has been updated.',
      'success', 'application', _application_id::text);

    RETURN jsonb_build_object('success',true,'http',200,
      'post_license', true,
      'application_id',_application_id,
      'applicant_id',v_app.applicant_id,
      'effect', v_effect,
      'effect_plan', v_plan,
      'readiness', v_readiness);
  END IF;

  -- ===================== F4 initial licensing (frozen path) =================
  UPDATE public.applications SET status='approved', approved_at=v_now, updated_at=v_now WHERE id=_application_id;
  UPDATE public.workflow_instances SET status='completed', completed_at=v_now, updated_at=v_now WHERE id=v_instance.id;

  v_provision := public.provision_application_entity(_application_id);
  v_license_id    := NULLIF(v_provision->>'license_id','')::uuid;
  v_license_number := v_provision->>'license_number';
  v_licensee_id   := NULLIF(v_provision->>'licensee_id','')::uuid;

  -- ===== F4-B5 / DEF-F4-C-04: issuance is invalid without an opening term =====
  PERFORM public.assert_license_term_integrity(v_license_id, _actor_id);

  INSERT INTO public.approval_actions (application_id, step_id, workflow_instance_id, actor_id,
    action, action_type, comments, responded_at)
  VALUES (_application_id, v_step.id, v_instance.id, _actor_id,
    'approve_final', 'approve', NULLIF(trim(_comments),''), v_now)
  ON CONFLICT (application_id) WHERE action='approve_final' DO NOTHING;

  PERFORM public.create_audit_log(_actor_id, 'application_final_approved', 'application',
    _application_id::text, NULL,
    jsonb_build_object('license_id',v_license_id,'license_number',v_license_number,
                       'licensee_id',v_licensee_id, 'auth', v_auth,
                       'provision', v_provision, 'readiness', v_readiness), NULL);

  PERFORM public.create_notification(v_app.applicant_id,
    'Application Approved: ' || v_app.application_number,
    CASE WHEN v_license_number IS NOT NULL
         THEN 'Your application has been approved. License Number: ' || v_license_number
         ELSE 'Your application has been approved. Your license will be issued once payment is verified.' END,
    'success', 'application', _application_id::text);

  RETURN jsonb_build_object('success',true,'http',200,
    'application_id',_application_id,
    'license_id',v_license_id,
    'license_number',v_license_number,
    'licensee_id',v_licensee_id,
    'applicant_id',v_app.applicant_id,
    'readiness', v_readiness,
    'provision', v_provision);
END;
$function$;
CREATE OR REPLACE FUNCTION public.prudential_risk_of_record_can_read(_user uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _user IS NOT NULL AND (
    public.is_super_admin(_user)
    OR (public.is_internal_staff(_user) AND (
          public.has_permission(_user,'prudential_supervision','view_all_entities')
          OR (public.has_permission(_user,'prudential_supervision','view')
              AND public.user_has_entity_assignment(_user, _entity_id,
                    public.regulatory_function_for_module('prudential_supervision')))
       ))
  );
$function$;
CREATE OR REPLACE FUNCTION public.prudential_enforce(_action text, _entity_id uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_sector uuid;
BEGIN
  IF _entity_id IS NOT NULL THEN
    SELECT sector_id INTO v_sector FROM public.licensees WHERE id = _entity_id;
  END IF;
  PERFORM public.enforce_scoped_permission('prudential_supervision', _action, _entity_id, v_sector, NULL);
END; $function$;
CREATE OR REPLACE FUNCTION public.prudential_dashboard_metrics()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
BEGIN
  IF _uid IS NULL OR public.has_external_role(_uid) OR NOT (public.is_super_admin(_uid)
       OR public.has_permission(_uid, 'prudential_supervision', 'view')
       OR public.has_permission(_uid, 'prudential_supervision', 'view_all_entities')) THEN
    RAISE EXCEPTION 'permission denied: prudential_supervision.view' USING ERRCODE = '42501';
  END IF;
  RETURN (
    WITH scope AS MATERIALIZED (
      SELECT l.id FROM public.licensees l WHERE public.can_read_prudential_entity(_uid, l.id)
    )
    SELECT jsonb_build_object(
      'total_entities', (SELECT count(*) FROM scope),
      'open_actions', (SELECT count(*) FROM public.prudential_actions a WHERE a.status IN ('open','in_progress') AND a.entity_id IN (SELECT id FROM scope)),
      'overdue_actions', (SELECT count(*) FROM public.prudential_actions a WHERE a.status = 'overdue' AND a.entity_id IN (SELECT id FROM scope)),
      'recent_breaches', (SELECT count(*) FROM public.return_threshold_breaches b WHERE b.detected_at > now() - interval '30 days' AND b.entity_id IN (SELECT id FROM scope)),
      'stress_events_30d', (SELECT count(*) FROM public.prudential_stress_events e WHERE e.triggered_at > now() - interval '30 days' AND e.entity_id IN (SELECT id FROM scope)),
      'open_escalations', (SELECT count(*) FROM public.prudential_escalations e WHERE e.status IN ('open','under_review') AND e.entity_id IN (SELECT id FROM scope)),
      'assessments_draft', (SELECT count(*) FROM public.prudential_assessments p WHERE p.status = 'draft' AND p.entity_id IN (SELECT id FROM scope)),
      'assessments_approved_30d', (SELECT count(*) FROM public.prudential_assessments p WHERE p.status = 'approved' AND p.approved_at > now() - interval '30 days' AND p.entity_id IN (SELECT id FROM scope))
    )
  );
END;
$function$;
