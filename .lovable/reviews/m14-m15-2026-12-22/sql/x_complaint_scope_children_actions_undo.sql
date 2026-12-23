-- Undo copy for the two complaint scope changes of 2026-12-23 (children + actions/list).
-- Restores the earlier routine bodies, removes the added rules and helper routines. Not applied.

CREATE OR REPLACE FUNCTION public.complaint_blockers(_complaint_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _c record; _out jsonb := '[]'::jsonb; _open_rfis int;
BEGIN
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
  WHERE c.id = _complaint_id;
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
     WHERE (NULLIF(_filters->>'date_from','') IS NULL OR c.created_at >= (_filters->>'date_from')::timestamptz)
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
     WHERE (NULLIF(_scope->>'regulator_id','') IS NULL OR c.regulator_id = (_scope->>'regulator_id')::uuid)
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
    WHERE (public.is_super_admin(v_uid) OR public.regulatory_scope_allows(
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
    WHERE (public.is_super_admin(v_uid) OR public.regulatory_scope_allows(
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

CREATE OR REPLACE FUNCTION public.assign_complaint(_id uuid, _assignee uuid, _expected_updated_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_prev uuid;
BEGIN
  PERFORM public.convergence_work_gate('complaint_management',
    (SELECT c.regulator_id FROM public.complaints c WHERE c.id = _id),
    NULL::uuid,
    (SELECT c.licensee_id FROM public.complaints c WHERE c.id = _id), _id::text);
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  IF NOT public.has_complaint_perm(v_uid,'triage') THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;
  PERFORM public._assert_complaint_fresh(_id, _expected_updated_at);
  SELECT investigator_id INTO v_prev FROM public.complaints WHERE id = _id;
  UPDATE public.complaints SET investigator_id = _assignee, updated_at = now() WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid,'complaint.assigned','complaint',_id, jsonb_build_object('from',v_prev,'to',_assignee));
END; $function$;

CREATE OR REPLACE FUNCTION public.assign_complaint(_id uuid, _investigator uuid DEFAULT NULL::uuid, _team text DEFAULT NULL::text, _reason text DEFAULT NULL::text)
 RETURNS complaints
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  before_row public.complaints%ROWTYPE;
  after_row public.complaints%ROWTYPE;
BEGIN
  PERFORM public.convergence_work_gate('complaint_management',
    (SELECT c.regulator_id FROM public.complaints c WHERE c.id = _id),
    NULL::uuid,
    (SELECT c.licensee_id FROM public.complaints c WHERE c.id = _id), _id::text);
  IF actor IS NULL THEN RAISE EXCEPTION 'not authenticated' USING ERRCODE='28000'; END IF;
  IF NOT public.has_complaint_perm(actor, 'assign') THEN
    RAISE EXCEPTION 'permission denied: complaint_management.assign' USING ERRCODE='42501';
  END IF;
  SELECT * INTO before_row FROM public.complaints WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'complaint not found' USING ERRCODE='P0002'; END IF;

  UPDATE public.complaints
     SET investigator_id = COALESCE(_investigator, investigator_id),
         assigned_team   = COALESCE(_team, assigned_team),
         updated_at      = now()
   WHERE id = _id
  RETURNING * INTO after_row;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'complaint.assigned', 'complaint', _id,
          jsonb_build_object('investigator_id', before_row.investigator_id, 'assigned_team', before_row.assigned_team),
          jsonb_build_object('investigator_id', after_row.investigator_id, 'assigned_team', after_row.assigned_team, 'reason', _reason));
  RETURN after_row;
END;
$function$;

CREATE OR REPLACE FUNCTION public.close_complaint(_id uuid, _reason text, _category text DEFAULT NULL::text, _expected_updated_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_status text;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  IF NOT public.has_complaint_perm(v_uid, 'close') THEN
    RAISE EXCEPTION 'Not permitted to close complaints' USING ERRCODE = '42501';
  END IF;
  IF _reason IS NULL OR length(trim(_reason)) < 5 THEN
    RAISE EXCEPTION 'Closure reason (min 5 chars) is required' USING ERRCODE = '22023';
  END IF;
  IF _category IS NULL OR length(trim(_category)) = 0 THEN
    RAISE EXCEPTION 'Closure category is required' USING ERRCODE = '22023';
  END IF;
  PERFORM public._assert_complaint_fresh(_id, _expected_updated_at);
  SELECT status INTO v_status FROM public.complaints WHERE id = _id;
  IF v_status IS NULL THEN RAISE EXCEPTION 'Complaint not found' USING ERRCODE = 'P0002'; END IF;
  IF v_status = 'closed' THEN RETURN; END IF;
  UPDATE public.complaints
     SET status='closed', closed_at=now(), closed_by=v_uid,
         closure_reason=_reason, closure_category=_category, updated_at=now()
   WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid, 'complaint.closed', 'complaint', _id,
          jsonb_build_object('reason',_reason,'category',_category,'from_status',v_status));
END; $function$;

CREATE OR REPLACE FUNCTION public.detect_complaint_duplicates(_complaint_id uuid DEFAULT NULL::uuid, _window_days integer DEFAULT 30)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_inserted int := 0; r record;
BEGIN
  IF v_uid IS NOT NULL AND NOT (public.has_complaint_perm(v_uid,'triage') OR public.has_complaint_perm(v_uid,'view_all')) THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;
  FOR r IN SELECT id FROM public.complaints
     WHERE created_at >= now() - make_interval(days => _window_days)
       AND (_complaint_id IS NULL OR id = _complaint_id)
     ORDER BY created_at LOOP
    v_inserted := v_inserted + COALESCE(public.generate_complaint_duplicate_candidates(r.id), 0);
  END LOOP;
  RETURN jsonb_build_object('detected', v_inserted, 'ran_at', now());
END; $function$;

CREATE OR REPLACE FUNCTION public.escalate_complaint_to_enforcement(_id uuid, _findings text)
 RETURNS TABLE(complaint_id uuid, enforcement_id uuid, case_number text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  c public.complaints%ROWTYPE;
  new_ea_id uuid;
  new_case_number text;
BEGIN
  IF actor IS NULL THEN RAISE EXCEPTION 'not authenticated' USING ERRCODE='28000'; END IF;
  IF NOT public.has_complaint_perm(actor, 'escalate') THEN
    RAISE EXCEPTION 'permission denied: complaint_management.escalate' USING ERRCODE='42501';
  END IF;
  IF _findings IS NULL OR length(btrim(_findings)) < 10 THEN
    RAISE EXCEPTION 'findings required (min 10 chars)' USING ERRCODE='22023';
  END IF;

  SELECT * INTO c FROM public.complaints WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'complaint not found' USING ERRCODE='P0002'; END IF;
  IF c.licensee_id IS NULL THEN
    RAISE EXCEPTION 'complaint must be linked to a licensee before escalation' USING ERRCODE='22023';
  END IF;

  INSERT INTO public.enforcement_actions AS ea
    (entity_id, enforcement_type, status, description, findings, opened_by, source_type, source_reference_id)
  VALUES
    (c.licensee_id, 'complaint_escalation', 'open',
     format('Escalated from complaint %s: %s'||E'\n\nFindings: %s', c.complaint_number, c.subject, btrim(_findings)),
     btrim(_findings), actor, 'complaint', c.id)
  RETURNING ea.id, ea.case_number INTO new_ea_id, new_case_number;

  UPDATE public.complaints
     SET enforcement_action_id = new_ea_id, updated_at = now()
   WHERE id = _id;

  INSERT INTO public.enforcement_case_events (case_id, event_type, note, detail, actor_id)
  VALUES (new_ea_id, 'opened',
          format('Auto-opened from complaint %s', c.complaint_number),
          jsonb_build_object('complaint_id', c.id), actor);

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'complaint.escalated_to_enforcement', 'complaint', _id,
          jsonb_build_object('enforcement_action_id', c.enforcement_action_id),
          jsonb_build_object('enforcement_action_id', new_ea_id, 'case_number', new_case_number, 'findings', btrim(_findings)));

  complaint_id := _id;
  enforcement_id := new_ea_id;
  case_number := new_case_number;
  RETURN NEXT;
END;
$function$;

CREATE OR REPLACE FUNCTION public.execute_complaint_workflow_action(_complaint_id uuid, _action_key text, _payload jsonb DEFAULT '{}'::jsonb, _expected_updated_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_complaint public.complaints%ROWTYPE;
  v_instance public.workflow_instances%ROWTYPE;
  v_step public.approval_steps%ROWTYPE;
  v_action public.approval_step_actions%ROWTYPE;
  v_next_step public.approval_steps%ROWTYPE;
  v_user_role text; v_kind text;
  v_history_id uuid := gen_random_uuid();
  v_correlation uuid := gen_random_uuid();
  v_enf_id uuid; v_next_assignee uuid; v_next_role text;
  v_before jsonb; v_after jsonb; v_req jsonb;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED'; END IF;
  SELECT * INTO v_complaint FROM public.complaints WHERE id=_complaint_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'COMPLAINT_NOT_FOUND'; END IF;
  IF NOT (public.is_super_admin(v_user) OR public.has_complaint_perm(v_user, 'edit')) THEN RAISE EXCEPTION 'FORBIDDEN'; END IF;

  SELECT * INTO v_instance FROM public.workflow_instances
    WHERE entity_type='complaint' AND entity_id=_complaint_id AND status IN ('active','paused')
    ORDER BY started_at DESC LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'NO_ACTIVE_WORKFLOW'; END IF;

  IF _expected_updated_at IS NOT NULL AND v_instance.updated_at IS DISTINCT FROM _expected_updated_at THEN
    RAISE EXCEPTION 'STALE_STATE';
  END IF;

  SELECT * INTO v_step FROM public.approval_steps WHERE id=v_instance.current_step_id;
  SELECT * INTO v_action FROM public.approval_step_actions
    WHERE step_id=v_step.id AND action_key=_action_key AND is_enabled=true;
  IF NOT FOUND THEN RAISE EXCEPTION 'ACTION_NOT_ALLOWED_AT_STEP'; END IF;

  SELECT role::text INTO v_user_role FROM public.user_roles WHERE user_id=v_user LIMIT 1;
  IF array_length(v_action.allowed_role_slugs,1)>0
     AND NOT (v_action.allowed_role_slugs && public.user_workflow_role_slugs(v_user))
     AND NOT public.has_role(v_user,'super_admin'::app_role) THEN
    RAISE EXCEPTION 'ROLE_NOT_PERMITTED';
  END IF;

  FOR v_req IN SELECT * FROM jsonb_array_elements(v_action.required_fields) LOOP
    IF (v_req->>'required')::boolean IS TRUE AND (_payload -> (v_req->>'key')) IS NULL THEN
      RAISE EXCEPTION 'MISSING_REQUIRED_FIELD:%', v_req->>'key';
    END IF;
  END LOOP;

  v_kind := v_action.mutation_spec->>'kind';
  v_before := to_jsonb(v_complaint);

  IF v_kind='complaint_status' THEN
    UPDATE public.complaints SET status=v_action.mutation_spec->>'status', updated_at=now() WHERE id=_complaint_id;
  ELSIF v_kind='assign_investigator' THEN
    UPDATE public.complaints SET investigator_id=(_payload->>'investigator_id')::uuid, status='under_investigation', updated_at=now() WHERE id=_complaint_id;
  ELSIF v_kind='resolve_complaint' THEN
    UPDATE public.complaints SET status='resolved', resolution=COALESCE(_payload->>'resolution',resolution), resolution_notes=COALESCE(_payload->>'resolution',resolution_notes), resolved_at=now(), updated_at=now() WHERE id=_complaint_id;
  ELSIF v_kind='close_complaint' THEN
    UPDATE public.complaints SET status='closed', closure_reason=_payload->>'closure_reason', closed_at=now(), closed_by=v_user, updated_at=now() WHERE id=_complaint_id;
  ELSIF v_kind='escalate_to_enforcement' THEN
    IF (_payload->>'licensee_id') IS NOT NULL THEN
      UPDATE public.complaints SET licensee_id=(_payload->>'licensee_id')::uuid WHERE id=_complaint_id;
    END IF;
    INSERT INTO public.enforcement_actions (entity_id, case_number, enforcement_type, date_opened, status, description, findings, source_type, source_reference_id, opened_by)
    VALUES (
      (SELECT licensee_id FROM public.complaints WHERE id=_complaint_id),
      'ENF-'||to_char(now(),'YYYY')||'-'||lpad(nextval('public.enforcement_actions_seq')::text,5,'0'),
      'complaint_escalation', current_date,'open',
      'Escalated from complaint '||v_complaint.complaint_number,
      _payload->>'findings','complaint',_complaint_id,v_user
    ) RETURNING id INTO v_enf_id;
    UPDATE public.complaints SET enforcement_action_id=v_enf_id, updated_at=now() WHERE id=_complaint_id;
    INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'case_opened',v_user,_payload->>'findings');
  ELSIF v_kind IN ('enforcement_notice','enforcement_response','enforcement_decision','enforcement_payment','enforcement_appeal','enforcement_close','enforcement_withdraw') THEN
    v_enf_id := v_complaint.enforcement_action_id;
    IF v_enf_id IS NULL THEN RAISE EXCEPTION 'NO_ENFORCEMENT_CASE'; END IF;
    IF v_kind='enforcement_notice' THEN
      UPDATE public.enforcement_actions SET status='notice_issued', notice_issued_at=now(), updated_at=now() WHERE id=v_enf_id;
      INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'notice_issued',v_user,_payload->>'note');
    ELSIF v_kind='enforcement_response' THEN
      UPDATE public.enforcement_actions SET status='response_received', response_received_at=now(), response_summary=_payload->>'response_summary', updated_at=now() WHERE id=v_enf_id;
      INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'response_received',v_user,_payload->>'response_summary');
    ELSIF v_kind='enforcement_decision' THEN
      UPDATE public.enforcement_actions SET status='decided', decision_at=now(), decision_outcome=_payload->>'decision_outcome', decision_rationale=_payload->>'decision_rationale', penalty_amount=NULLIF(_payload->>'penalty_amount','')::numeric, updated_at=now() WHERE id=v_enf_id;
      INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'decision_recorded',v_user,_payload->>'decision_rationale');
    ELSIF v_kind='enforcement_payment' THEN
      UPDATE public.enforcement_actions SET penalty_paid_amount=COALESCE(penalty_paid_amount,0)+COALESCE(NULLIF(_payload->>'penalty_paid_amount','')::numeric,0), updated_at=now() WHERE id=v_enf_id;
      INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'payment_received',v_user,_payload->>'penalty_paid_amount');
    ELSIF v_kind='enforcement_appeal' THEN
      UPDATE public.enforcement_actions SET status='appealed', updated_at=now() WHERE id=v_enf_id;
      INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'appeal_filed',v_user,_payload->>'note');
    ELSIF v_kind='enforcement_close' THEN
      UPDATE public.enforcement_actions SET status='closed', closed_at=now(), closed_by=v_user, resolution_date=current_date, updated_at=now() WHERE id=v_enf_id;
      INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'case_closed',v_user,_payload->>'note');
      UPDATE public.complaints SET status='closed', closed_at=now(), closed_by=v_user, closure_reason=_payload->>'note', updated_at=now() WHERE id=_complaint_id;
    ELSIF v_kind='enforcement_withdraw' THEN
      UPDATE public.enforcement_actions SET status='withdrawn', closed_at=now(), closed_by=v_user, updated_at=now() WHERE id=v_enf_id;
      INSERT INTO public.enforcement_case_events(case_id,event_type,actor_id,note) VALUES(v_enf_id,'case_withdrawn',v_user,_payload->>'note');
      UPDATE public.complaints SET status='closed', closed_at=now(), closed_by=v_user, closure_reason=_payload->>'note', updated_at=now() WHERE id=_complaint_id;
    END IF;
  END IF;

  SELECT * INTO v_complaint FROM public.complaints WHERE id=_complaint_id;
  v_after := to_jsonb(v_complaint);

  IF v_action.next_step_id IS NOT NULL THEN
    SELECT * INTO v_next_step FROM public.approval_steps WHERE id=v_action.next_step_id;

    IF v_action.next_assignee_rule->>'kind'='payload_user' THEN
      v_next_assignee := (_payload->>(v_action.next_assignee_rule->>'field'))::uuid;
    ELSIF v_action.next_assignee_rule->>'kind'='role' THEN
      v_next_role := v_action.next_assignee_rule->>'role';
    ELSIF v_action.next_assignee_rule->>'kind'='inherit_step' THEN
      IF v_next_step.assignment_rule->>'kind'='investigator' THEN
        v_next_assignee := v_complaint.investigator_id;
      ELSIF v_next_step.assignment_rule->>'kind'='role' THEN
        v_next_role := v_next_step.assignment_rule->>'role';
      END IF;
    END IF;

    UPDATE public.workflow_instances
      SET current_step_id=v_next_step.id, current_step_key=v_next_step.step_key,
          assigned_user_id=v_next_assignee, assigned_role=COALESCE(v_next_role,assigned_role),
          due_at=CASE WHEN v_next_step.sla_hours>0 THEN now()+(v_next_step.sla_hours||' hours')::interval ELSE NULL END,
          status=CASE WHEN v_next_step.is_terminal THEN 'completed' ELSE 'active' END,
          completed_at=CASE WHEN v_next_step.is_terminal THEN now() ELSE NULL END,
          updated_at=now()
      WHERE id=v_instance.id;
  END IF;

  INSERT INTO public.approval_actions (id, workflow_instance_id, step_id, action, action_type, actor_id, comments, entity_type, entity_id, responded_at)
  VALUES (v_history_id, v_instance.id, v_step.id, v_action.action_key, v_action.action_type, v_user, _payload->>'comments','complaint',_complaint_id, now());

  INSERT INTO public.audit_logs (entity_type, entity_id, action, user_id, metadata)
  VALUES ('complaint',_complaint_id,'complaint.'||_action_key,v_user,
    jsonb_build_object('before',v_before,'after',v_after,'action_key',_action_key,'workflow_instance',v_instance.id,'correlation_id',v_correlation,'payload',_payload));

  IF v_action.notification_event_key IS NOT NULL THEN
    IF v_action.complainant_visible AND v_complaint.complainant_id IS NOT NULL THEN
      INSERT INTO public.notification_outbox(event_key,entity_type,entity_id,recipient_user_id,channel,subject,body,payload,action_history_id,correlation_id)
      VALUES(v_action.notification_event_key,'complaint',_complaint_id,v_complaint.complainant_id,'in_app',
             'Complaint update: '||v_action.label,
             'Your complaint '||v_complaint.complaint_number||' — '||v_action.label,
             _payload,v_history_id,v_correlation)
      ON CONFLICT DO NOTHING;
      IF v_complaint.email IS NOT NULL THEN
        INSERT INTO public.notification_outbox(event_key,entity_type,entity_id,recipient_email,channel,subject,body,payload,action_history_id,correlation_id)
        VALUES(v_action.notification_event_key,'complaint',_complaint_id,v_complaint.email,'email',
               'Update on your complaint '||v_complaint.complaint_number,
               'Status: '||v_action.label,
               _payload,v_history_id,v_correlation)
        ON CONFLICT DO NOTHING;
      END IF;
    END IF;

    IF v_next_assignee IS NOT NULL THEN
      INSERT INTO public.notification_outbox(event_key,entity_type,entity_id,recipient_user_id,channel,subject,body,payload,action_history_id,correlation_id)
      VALUES(v_action.notification_event_key,'complaint',_complaint_id,v_next_assignee,'in_app',
             'Complaint assigned to you: '||v_complaint.complaint_number,v_action.label,
             _payload,v_history_id,v_correlation)
      ON CONFLICT DO NOTHING;
    END IF;

    IF v_action.licensee_visible AND v_complaint.licensee_id IS NOT NULL THEN
      INSERT INTO public.notification_outbox(event_key,entity_type,entity_id,recipient_user_id,channel,subject,body,payload,action_history_id,correlation_id)
      SELECT v_action.notification_event_key,'complaint',_complaint_id,p.id,'in_app',
             'Complaint update: '||v_complaint.complaint_number,v_action.label,
             _payload,v_history_id,v_correlation
      FROM public.profiles p WHERE p.licensee_id=v_complaint.licensee_id
      ON CONFLICT DO NOTHING;
    END IF;
  END IF;

  RETURN jsonb_build_object('ok',true,'complaint_id',_complaint_id,'action_key',_action_key,
    'new_status',v_complaint.status,'enforcement_action_id',v_complaint.enforcement_action_id,
    'workflow_instance_id',v_instance.id,'action_history_id',v_history_id);
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_complaint_available_actions(_complaint_id uuid)
 RETURNS TABLE(action_key text, label text, action_type text, require_comments boolean, required_fields jsonb, target_step_key text, sort_order integer, mutation_kind text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_user uuid := auth.uid(); v_complaint public.complaints%ROWTYPE; v_user_role text; v_step_id uuid;
BEGIN
  IF v_user IS NULL THEN RETURN; END IF;
  SELECT * INTO v_complaint FROM public.complaints WHERE id=_complaint_id;
  IF NOT FOUND OR NOT public.has_complaint_perm(v_user,'view') THEN RETURN; END IF;

  SELECT current_step_id INTO v_step_id FROM public.workflow_instances
    WHERE entity_type='complaint' AND entity_id=_complaint_id AND status IN ('active','paused')
    ORDER BY started_at DESC LIMIT 1;
  IF v_step_id IS NULL THEN RETURN; END IF;

  SELECT role::text INTO v_user_role FROM public.user_roles WHERE user_id=v_user LIMIT 1;

  RETURN QUERY
  SELECT a.action_key, a.label, a.action_type, a.require_comments, a.required_fields,
         ns.step_key, a.sort_order, a.mutation_spec->>'kind'
  FROM public.approval_step_actions a
  LEFT JOIN public.approval_steps ns ON ns.id=a.next_step_id
  WHERE a.step_id=v_step_id AND a.is_enabled=true AND a.action_key IS NOT NULL
    AND (array_length(a.allowed_role_slugs,1) IS NULL OR array_length(a.allowed_role_slugs,1)=0
         OR a.allowed_role_slugs && public.user_workflow_role_slugs(v_user) OR public.has_role(v_user,'super_admin'::app_role))
  ORDER BY a.sort_order;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_complaint_tracking(_complaint_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_user uuid := auth.uid(); v_complaint public.complaints%ROWTYPE; v_is_internal boolean;
  v_instance public.workflow_instances%ROWTYPE; v_current_step public.approval_steps%ROWTYPE;
  v_steps jsonb; v_events jsonb; v_assignee_name text; v_staff boolean;
BEGIN
  IF v_user IS NULL THEN RETURN jsonb_build_object('error','AUTH_REQUIRED'); END IF;
  SELECT * INTO v_complaint FROM public.complaints WHERE id=_complaint_id;
  v_staff := public.has_complaint_perm(v_user,'view');
  IF NOT FOUND OR NOT (v_staff OR public.external_can_access_complaint(v_user, _complaint_id, 'view')) THEN
    RETURN jsonb_build_object('error','FORBIDDEN');
  END IF;

  v_is_internal := v_staff AND public.is_internal_staff(v_user);

  SELECT * INTO v_instance FROM public.workflow_instances
    WHERE entity_type='complaint' AND entity_id=_complaint_id ORDER BY started_at DESC LIMIT 1;

  IF v_instance.id IS NOT NULL THEN
    SELECT * INTO v_current_step FROM public.approval_steps WHERE id=v_instance.current_step_id;
    SELECT full_name INTO v_assignee_name FROM public.profiles WHERE id=v_instance.assigned_user_id;
  END IF;

  SELECT jsonb_agg(jsonb_build_object('step_key',s.step_key,'label',COALESCE(s.public_label,s.name),
    'order',s.step_order,'is_current',s.id=v_instance.current_step_id,
    'is_terminal',s.is_terminal,'is_start',s.is_start) ORDER BY s.step_order) INTO v_steps
  FROM public.approval_steps s WHERE s.workflow_id=v_instance.workflow_id
    AND (v_is_internal OR s.complainant_visible OR s.licensee_visible);

  SELECT jsonb_agg(evt ORDER BY (evt->>'when') DESC) INTO v_events FROM (
    SELECT jsonb_build_object('source','workflow','when',aa.responded_at,
      'title',COALESCE(a.label,aa.action),
      'note',CASE WHEN v_is_internal THEN aa.comments ELSE NULL END,
      'actor',CASE WHEN v_is_internal THEN p.full_name ELSE NULL END) AS evt
    FROM public.approval_actions aa
    LEFT JOIN public.approval_step_actions a ON a.step_id=aa.step_id AND a.action_key=aa.action
    LEFT JOIN public.profiles p ON p.id=aa.actor_id
    WHERE aa.entity_type='complaint' AND aa.entity_id=_complaint_id
      AND (v_is_internal OR a.complainant_visible=true OR a.licensee_visible=true)
    UNION ALL
    SELECT jsonb_build_object('source','enforcement','when',e.created_at,
      'title',initcap(replace(e.event_type,'_',' ')),
      'note',CASE WHEN v_is_internal THEN e.note ELSE NULL END,
      'actor',CASE WHEN v_is_internal THEN p.full_name ELSE NULL END)
    FROM public.enforcement_case_events e LEFT JOIN public.profiles p ON p.id=e.actor_id
    WHERE e.case_id=v_complaint.enforcement_action_id
  ) x;

  RETURN jsonb_build_object(
    'complaint_number',v_complaint.complaint_number,'status',v_complaint.status,
    'current_step_key',v_current_step.step_key,
    'current_step_label',COALESCE(v_current_step.public_label,v_current_step.name),
    'assigned_user_name',CASE WHEN v_is_internal THEN v_assignee_name ELSE NULL END,
    'assigned_role',CASE WHEN v_is_internal THEN v_instance.assigned_role ELSE NULL END,
    'due_at',v_instance.due_at,'sla_status',v_instance.sla_status,
    'instance_updated_at',v_instance.updated_at,
    'steps',COALESCE(v_steps,'[]'::jsonb),
    'events',COALESCE(v_events,'[]'::jsonb),
    'is_internal',v_is_internal);
END;
$function$;

CREATE OR REPLACE FUNCTION public.link_complaint_licensee(_complaint_id uuid, _licensee_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  v_old uuid;
  v_name text;
BEGIN
  IF actor IS NULL THEN RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '42501'; END IF;
  IF NOT (public.has_complaint_perm(actor, 'triage') OR public.has_complaint_perm(actor, 'escalate') OR public.has_complaint_perm(actor, 'assign')) THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;
  IF _licensee_id IS NULL THEN RAISE EXCEPTION 'Licensee is required'; END IF;
  SELECT name INTO v_name FROM public.licensees WHERE id = _licensee_id;
  IF v_name IS NULL THEN RAISE EXCEPTION 'Licensee not found'; END IF;

  SELECT licensee_id INTO v_old FROM public.complaints WHERE id = _complaint_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Complaint not found'; END IF;

  UPDATE public.complaints
     SET licensee_id = _licensee_id,
         updated_at = now()
   WHERE id = _complaint_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'licensee_linked', 'complaint', _complaint_id,
          jsonb_build_object('licensee_id', v_old),
          jsonb_build_object('licensee_id', _licensee_id, 'licensee_name', v_name));
END;
$function$;

CREATE OR REPLACE FUNCTION public.manual_escalate_complaint(_complaint_id uuid, _rule_key text, _target_tier text DEFAULT 'supervisor'::text, _severity text DEFAULT 'medium'::text, _notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_case_id uuid;
BEGIN
  IF NOT public.has_complaint_perm(auth.uid(), 'triage')
     AND NOT public.has_complaint_perm(auth.uid(), 'escalate') THEN
    RAISE EXCEPTION 'permission_denied' USING ERRCODE = '42501';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.complaints WHERE id = _complaint_id) THEN
    RAISE EXCEPTION 'complaint_not_found' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.complaint_escalation_cases
    (complaint_id, rule_key, rule_label, target_tier, severity, trigger_reason, status)
  VALUES
    (_complaint_id, _rule_key, initcap(replace(_rule_key,'_',' ')), _target_tier, _severity,
     COALESCE(_notes, 'Manual escalation'), 'pending')
  ON CONFLICT (complaint_id, rule_key)
  WHERE status IN ('pending','acknowledged','escalated')
  DO UPDATE SET updated_at = now(), notes = COALESCE(EXCLUDED.trigger_reason, complaint_escalation_cases.notes)
  RETURNING id INTO v_case_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (auth.uid(), 'manual_escalate', 'complaint_escalation_cases', v_case_id::text,
          jsonb_build_object('status', 'pending'),
          jsonb_build_object('complaint_id', _complaint_id, 'rule_key', _rule_key, 'target_tier', _target_tier));

  RETURN v_case_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.resolve_complaint(_id uuid, _resolution text)
 RETURNS complaints
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  before_row public.complaints%ROWTYPE;
  after_row public.complaints%ROWTYPE;
BEGIN
  IF actor IS NULL THEN RAISE EXCEPTION 'not authenticated' USING ERRCODE='28000'; END IF;
  IF NOT public.has_complaint_perm(actor, 'resolve') THEN
    RAISE EXCEPTION 'permission denied: complaint_management.resolve' USING ERRCODE='42501';
  END IF;
  IF _resolution IS NULL OR length(btrim(_resolution)) < 5 THEN
    RAISE EXCEPTION 'resolution notes required (min 5 chars)' USING ERRCODE='22023';
  END IF;
  SELECT * INTO before_row FROM public.complaints WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'complaint not found' USING ERRCODE='P0002'; END IF;
  IF before_row.status NOT IN ('submitted','under_investigation','resolved') THEN
    RAISE EXCEPTION 'invalid transition from % to resolved', before_row.status USING ERRCODE='22023';
  END IF;

  UPDATE public.complaints
     SET status = 'resolved',
         resolution = btrim(_resolution),
         resolved_at = COALESCE(resolved_at, now()),
         updated_at = now()
   WHERE id = _id
  RETURNING * INTO after_row;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'complaint.resolved', 'complaint', _id,
          jsonb_build_object('status', before_row.status),
          jsonb_build_object('status', after_row.status, 'resolution', after_row.resolution));
  RETURN after_row;
END;
$function$;

CREATE OR REPLACE FUNCTION public.resolve_complaint(_id uuid, _resolution text, _expected_updated_at timestamp with time zone)
 RETURNS complaints
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  before_row public.complaints%ROWTYPE;
  after_row  public.complaints%ROWTYPE;
BEGIN
  IF actor IS NULL THEN RAISE EXCEPTION 'not authenticated' USING ERRCODE='28000'; END IF;
  IF NOT public.has_complaint_perm(actor, 'resolve') THEN
    RAISE EXCEPTION 'permission denied: complaint_management.resolve' USING ERRCODE='42501';
  END IF;
  IF _resolution IS NULL OR length(btrim(_resolution)) < 5 THEN
    RAISE EXCEPTION 'resolution notes required (min 5 chars)' USING ERRCODE='22023';
  END IF;
  PERFORM public._assert_complaint_fresh(_id, _expected_updated_at);
  SELECT * INTO before_row FROM public.complaints WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'complaint not found' USING ERRCODE='P0002'; END IF;
  IF before_row.status NOT IN ('submitted','under_investigation','resolved') THEN
    RAISE EXCEPTION 'invalid transition from % to resolved', before_row.status USING ERRCODE='22023';
  END IF;

  UPDATE public.complaints
     SET status = 'resolved',
         resolution = btrim(_resolution),
         resolved_at = COALESCE(resolved_at, now()),
         updated_at = now()
   WHERE id = _id
  RETURNING * INTO after_row;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'complaint.resolved', 'complaint', _id,
          jsonb_build_object('status', before_row.status),
          jsonb_build_object('status', after_row.status, 'resolution', after_row.resolution));
  RETURN after_row;
END;
$function$;

CREATE OR REPLACE FUNCTION public.resolve_complaint_entity_context(_complaint_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_c record;
  v_lic record;
  v_plu record;
  v_app record;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501';
  END IF;

  SELECT id, licensee_id, complainant_id INTO v_c
  FROM public.complaints WHERE id = _complaint_id;
  IF v_c.id IS NULL THEN
    RETURN jsonb_build_object('kind','none','source','not_found');
  END IF;

  IF NOT (
    public.has_complaint_perm(v_uid, 'view')
    OR public.external_can_access_complaint(v_uid, _complaint_id, 'view')
  ) THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;

  IF v_c.licensee_id IS NOT NULL THEN
    SELECT l.id, l.name, li.license_number
      INTO v_lic
      FROM public.licensees l
      LEFT JOIN public.licenses li ON li.id = l.license_id
     WHERE l.id = v_c.licensee_id;
    RETURN jsonb_build_object(
      'kind','licensed',
      'source','complaint.licensee_id',
      'licensee_id', v_c.licensee_id,
      'entity_name', v_lic.name,
      'license_number', v_lic.license_number
    );
  END IF;

  IF v_c.complainant_id IS NOT NULL THEN
    -- Licensed entity linked to the submitter's own profile
    SELECT l.id, l.name, li.license_number
      INTO v_lic
      FROM public.profiles p
      JOIN public.licensees l ON l.id = p.licensee_id
      LEFT JOIN public.licenses li ON li.id = l.license_id
     WHERE p.id = v_c.complainant_id
     LIMIT 1;

    IF v_lic.id IS NOT NULL THEN
      RETURN jsonb_build_object(
        'kind','licensed',
        'source','profile.licensee_id',
        'licensee_id', v_lic.id,
        'entity_name', v_lic.name,
        'license_number', v_lic.license_number
      );
    END IF;

    -- Licensed entity created from this applicant's approved application
    SELECT l.id, l.name, li.license_number
      INTO v_lic
      FROM public.licensees l
      LEFT JOIN public.licenses li ON li.id = l.license_id
     WHERE l.applicant_id = v_c.complainant_id
     ORDER BY (l.status = 'active') DESC, l.created_at DESC
     LIMIT 1;

    IF v_lic.id IS NOT NULL THEN
      RETURN jsonb_build_object(
        'kind','licensed',
        'source','licensee.applicant_id',
        'licensee_id', v_lic.id,
        'entity_name', v_lic.name,
        'license_number', v_lic.license_number
      );
    END IF;

    SELECT u.full_name, u.entity_name, u.status
      INTO v_plu
      FROM public.pre_license_users u
     WHERE u.id = v_c.complainant_id;

    IF v_plu.entity_name IS NOT NULL OR v_plu.full_name IS NOT NULL THEN
      SELECT a.application_number, a.status
        INTO v_app
        FROM public.applications a
       WHERE a.applicant_id = v_c.complainant_id
       ORDER BY (a.status = 'approved') DESC, a.created_at DESC
       LIMIT 1;

      RETURN jsonb_build_object(
        'kind','applicant',
        'source','pre_license_user',
        'entity_name', COALESCE(v_plu.entity_name, v_plu.full_name),
        'application_number', v_app.application_number,
        'application_status', v_app.status
      );
    END IF;
  END IF;

  RETURN jsonb_build_object('kind','none','source','unresolved');
END;
$function$;

CREATE OR REPLACE FUNCTION public.retry_complaint_triage(_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  IF NOT public.has_complaint_perm(v_uid,'triage') THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;
  -- Mark for reprocessing; the edge function scheduler picks these up.
  UPDATE public.complaints
     SET triage_source = 'manual_retry', updated_at = now()
   WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid,'complaint.triage_retry_requested','complaint',_id, '{}'::jsonb);
END; $function$;

CREATE OR REPLACE FUNCTION public.start_complaint_investigation(_id uuid)
 RETURNS complaints
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  before_row public.complaints%ROWTYPE;
  after_row public.complaints%ROWTYPE;
BEGIN
  IF actor IS NULL THEN RAISE EXCEPTION 'not authenticated' USING ERRCODE='28000'; END IF;
  IF NOT public.has_complaint_perm(actor, 'investigate') THEN
    RAISE EXCEPTION 'permission denied: complaint_management.investigate' USING ERRCODE='42501';
  END IF;
  SELECT * INTO before_row FROM public.complaints WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'complaint not found' USING ERRCODE='P0002'; END IF;
  IF before_row.status NOT IN ('submitted','under_investigation') THEN
    RAISE EXCEPTION 'invalid transition from % to under_investigation', before_row.status USING ERRCODE='22023';
  END IF;

  UPDATE public.complaints
     SET status = 'under_investigation',
         investigator_id = COALESCE(investigator_id, actor),
         acknowledged_at = COALESCE(acknowledged_at, now()),
         updated_at = now()
   WHERE id = _id
  RETURNING * INTO after_row;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'complaint.investigation_started', 'complaint', _id,
          jsonb_build_object('status', before_row.status),
          jsonb_build_object('status', after_row.status, 'investigator_id', after_row.investigator_id));
  RETURN after_row;
END;
$function$;

CREATE OR REPLACE FUNCTION public.start_complaint_investigation(_id uuid, _expected_updated_at timestamp with time zone)
 RETURNS complaints
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  actor uuid := auth.uid();
  before_row public.complaints%ROWTYPE;
  after_row  public.complaints%ROWTYPE;
BEGIN
  IF actor IS NULL THEN RAISE EXCEPTION 'not authenticated' USING ERRCODE='28000'; END IF;
  IF NOT public.has_complaint_perm(actor, 'investigate') THEN
    RAISE EXCEPTION 'permission denied: complaint_management.investigate' USING ERRCODE='42501';
  END IF;
  PERFORM public._assert_complaint_fresh(_id, _expected_updated_at);
  SELECT * INTO before_row FROM public.complaints WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'complaint not found' USING ERRCODE='P0002'; END IF;
  IF before_row.status NOT IN ('submitted','under_investigation') THEN
    RAISE EXCEPTION 'invalid transition from % to under_investigation', before_row.status USING ERRCODE='22023';
  END IF;

  UPDATE public.complaints
     SET status = 'under_investigation',
         investigator_id = COALESCE(investigator_id, actor),
         acknowledged_at = COALESCE(acknowledged_at, now()),
         updated_at = now()
   WHERE id = _id
  RETURNING * INTO after_row;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (actor, 'complaint.investigation_started', 'complaint', _id,
          jsonb_build_object('status', before_row.status),
          jsonb_build_object('status', after_row.status, 'investigator_id', after_row.investigator_id));
  RETURN after_row;
END;
$function$;

CREATE OR REPLACE FUNCTION public.transition_complaint_status(_id uuid, _new_status text, _reason text DEFAULT NULL::text, _expected_updated_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_current text;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  IF _new_status NOT IN ('submitted','under_investigation','resolved','closed') THEN
    RAISE EXCEPTION 'Invalid status' USING ERRCODE = '22023';
  END IF;
  IF NOT (public.has_complaint_perm(v_uid,'triage') OR public.has_complaint_perm(v_uid,'investigate') OR public.has_complaint_perm(v_uid,'close')) THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;
  PERFORM public._assert_complaint_fresh(_id, _expected_updated_at);
  SELECT status INTO v_current FROM public.complaints WHERE id = _id;
  IF v_current IS NULL THEN RAISE EXCEPTION 'Complaint not found' USING ERRCODE = 'P0002'; END IF;
  IF v_current = _new_status THEN RETURN; END IF;
  UPDATE public.complaints SET status = _new_status, updated_at = now() WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid, 'complaint.status_changed','complaint',_id,
          jsonb_build_object('from',v_current,'to',_new_status,'reason',_reason));
END; $function$;

CREATE OR REPLACE FUNCTION public.update_complaint_severity(_id uuid, _severity text, _reason text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_current text;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  IF _severity NOT IN ('low','medium','high','critical') THEN
    RAISE EXCEPTION 'Invalid severity: %', _severity USING ERRCODE = '22023';
  END IF;
  IF NOT public.has_complaint_perm(v_uid, 'triage') AND NOT public.has_complaint_perm(v_uid, 'investigate') THEN
    RAISE EXCEPTION 'Not permitted to change severity' USING ERRCODE = '42501';
  END IF;
  SELECT severity INTO v_current FROM public.complaints WHERE id = _id;
  IF v_current IS NULL THEN RAISE EXCEPTION 'Complaint not found' USING ERRCODE = 'P0002'; END IF;
  IF v_current = _severity THEN RETURN; END IF;
  IF _reason IS NULL OR length(trim(_reason)) < 5 THEN
    RAISE EXCEPTION 'Severity override reason (min 5 chars) is required' USING ERRCODE = '22023';
  END IF;
  UPDATE public.complaints
     SET severity = _severity,
         severity_override_reason = _reason,
         severity_overridden_by = v_uid,
         severity_overridden_at = now(),
         updated_at = now()
   WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid, 'complaint.severity_updated', 'complaint', _id,
          jsonb_build_object('from', v_current, 'to', _severity, 'reason', _reason));
END;
$function$;

CREATE OR REPLACE FUNCTION public.update_complaint_severity(_id uuid, _severity text, _reason text, _expected_updated_at timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_current text;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  IF _severity NOT IN ('low','medium','high','critical') THEN
    RAISE EXCEPTION 'Invalid severity: %', _severity USING ERRCODE = '22023';
  END IF;
  IF NOT public.has_complaint_perm(v_uid, 'triage') AND NOT public.has_complaint_perm(v_uid, 'investigate') THEN
    RAISE EXCEPTION 'Not permitted to change severity' USING ERRCODE = '42501';
  END IF;
  PERFORM public._assert_complaint_fresh(_id, _expected_updated_at);
  SELECT severity INTO v_current FROM public.complaints WHERE id = _id;
  IF v_current IS NULL THEN RAISE EXCEPTION 'Complaint not found' USING ERRCODE = 'P0002'; END IF;
  IF v_current = _severity THEN RETURN; END IF;
  IF _reason IS NULL OR length(trim(_reason)) < 5 THEN
    RAISE EXCEPTION 'Severity override reason (min 5 chars) is required' USING ERRCODE = '22023';
  END IF;
  UPDATE public.complaints
     SET severity = _severity,
         severity_override_reason = _reason,
         severity_overridden_by = v_uid,
         severity_overridden_at = now(),
         updated_at = now()
   WHERE id = _id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid, 'complaint.severity_updated', 'complaint', _id,
          jsonb_build_object('from', v_current, 'to', _severity, 'reason', _reason));
END;
$function$;

CREATE OR REPLACE FUNCTION public.confirm_complaint_duplicate(_pair_id uuid, _parent_id uuid, _notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_pair record;
  v_child_regulator uuid;
  v_parent_regulator uuid;
BEGIN
  IF NOT public.complaint_duplicate_decision_allowed(auth.uid(), _pair_id) THEN
    RAISE EXCEPTION 'permission_denied' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_pair FROM public.complaint_duplicate_pairs WHERE id = _pair_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'pair_not_found' USING ERRCODE = 'P0002';
  END IF;

  IF _parent_id NOT IN (v_pair.primary_complaint_id, v_pair.candidate_complaint_id) THEN
    RAISE EXCEPTION 'parent_must_be_in_pair' USING ERRCODE = '22023';
  END IF;

  SELECT regulator_id INTO v_child_regulator FROM public.complaints
    WHERE id = CASE WHEN _parent_id = v_pair.primary_complaint_id THEN v_pair.candidate_complaint_id ELSE v_pair.primary_complaint_id END;
  SELECT regulator_id INTO v_parent_regulator FROM public.complaints WHERE id = _parent_id;

  IF v_child_regulator IS DISTINCT FROM v_parent_regulator THEN
    RAISE EXCEPTION 'regulator_mismatch' USING ERRCODE = '42501';
  END IF;

  UPDATE public.complaints
     SET parent_complaint_id = _parent_id,
         status = 'duplicate',
         updated_at = now()
   WHERE id = CASE WHEN _parent_id = v_pair.primary_complaint_id THEN v_pair.candidate_complaint_id ELSE v_pair.primary_complaint_id END;

  UPDATE public.complaint_duplicate_pairs
     SET status = 'confirmed',
         decided_at = now(),
         decided_by = auth.uid(),
         updated_at = now()
   WHERE id = _pair_id;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (auth.uid(), 'confirm_duplicate', 'complaint_duplicate_pairs', _pair_id::text,
          jsonb_build_object('status', 'confirmed'),
          jsonb_build_object('parent_complaint_id', _parent_id, 'notes', _notes));

  RETURN jsonb_build_object('pair_id', _pair_id, 'parent_complaint_id', _parent_id, 'status', 'confirmed');
END;
$function$;

CREATE OR REPLACE FUNCTION public.list_complaints(_filters jsonb DEFAULT '{}'::jsonb, _sort text DEFAULT 'created_at.desc'::text, _page integer DEFAULT 1, _page_size integer DEFAULT 25, _search text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_offset int; v_limit int; v_sort_col text; v_sort_dir text;
  v_total bigint; v_rows jsonb; v_is_internal boolean;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501'; END IF;
  v_is_internal := public.has_complaint_perm(v_uid,'view_all') OR public.has_complaint_perm(v_uid,'triage');
  v_limit := LEAST(GREATEST(COALESCE(_page_size,25),1),200);
  v_offset := GREATEST((COALESCE(_page,1)-1)*v_limit, 0);
  v_sort_col := split_part(_sort,'.',1);
  v_sort_dir := LOWER(COALESCE(NULLIF(split_part(_sort,'.',2),''),'desc'));
  IF v_sort_col NOT IN ('created_at','updated_at','severity','status','sla_due_at','complaint_number','priority') THEN
    v_sort_col := 'created_at';
  END IF;
  IF v_sort_dir NOT IN ('asc','desc') THEN v_sort_dir := 'desc'; END IF;

  WITH filtered AS (
    SELECT c.* FROM public.complaints c
     WHERE (v_is_internal OR c.complainant_id = v_uid)
       AND (NULLIF(_filters->>'status','') IS NULL
            OR (_filters->>'status'='open' AND c.status IN ('submitted','under_investigation'))
            OR c.status = _filters->>'status')
       AND (NULLIF(_filters->>'severity','') IS NULL OR c.severity = _filters->>'severity')
       AND (NULLIF(_filters->>'priority','') IS NULL OR c.priority = _filters->>'priority')
       AND (NULLIF(_filters->>'complaint_type_id','') IS NULL OR c.complaint_type_id = (_filters->>'complaint_type_id')::uuid)
       AND (NULLIF(_filters->>'product_id','') IS NULL OR c.product_id = (_filters->>'product_id')::uuid)
       AND (NULLIF(_filters->>'channel_id','') IS NULL OR c.channel_id = (_filters->>'channel_id')::uuid)
       AND (NULLIF(_filters->>'conduct_risk_category_id','') IS NULL OR c.conduct_risk_category_id = (_filters->>'conduct_risk_category_id')::uuid)
       AND (NULLIF(_filters->>'assigned_team','') IS NULL OR c.assigned_team = _filters->>'assigned_team')
       AND (NULLIF(_filters->>'intake_source','') IS NULL OR c.intake_source = _filters->>'intake_source')
       AND (NULLIF(_filters->>'triage_override_status','') IS NULL OR c.triage_override_status = _filters->>'triage_override_status')
       AND (NULLIF(_filters->>'vulnerability_indicator','') IS NULL OR c.vulnerability_indicator = (_filters->>'vulnerability_indicator')::boolean)
       AND (NULLIF(_filters->>'licensee_id','') IS NULL OR c.licensee_id = (_filters->>'licensee_id')::uuid)
       AND (NULLIF(_filters->>'regulator_id','') IS NULL OR c.regulator_id = (_filters->>'regulator_id')::uuid)
       AND (NULLIF(_filters->>'date_from','') IS NULL OR c.created_at >= (_filters->>'date_from')::timestamptz)
       AND (NULLIF(_filters->>'date_to','')   IS NULL OR c.created_at <= (_filters->>'date_to')::timestamptz)
       AND (NULLIF(_filters->>'sla','') IS NULL
            OR public.complaint_sla_status(c.created_at,c.sla_due_at,c.sla_days,c.resolved_at) = _filters->>'sla')
       AND (NULLIF(_search,'') IS NULL
            OR c.complaint_number ILIKE '%'||_search||'%'
            OR c.subject ILIKE '%'||_search||'%'
            OR c.description ILIKE '%'||_search||'%'
            OR COALESCE(c.email,'') ILIKE '%'||_search||'%')
  ), paged AS (
    SELECT f.*, public.complaint_sla_status(f.created_at,f.sla_due_at,f.sla_days,f.resolved_at) AS sla_status
      FROM filtered f
     ORDER BY
       CASE WHEN v_sort_col='created_at' AND v_sort_dir='asc'  THEN f.created_at END ASC NULLS LAST,
       CASE WHEN v_sort_col='created_at' AND v_sort_dir='desc' THEN f.created_at END DESC NULLS LAST,
       CASE WHEN v_sort_col='updated_at' AND v_sort_dir='asc'  THEN f.updated_at END ASC NULLS LAST,
       CASE WHEN v_sort_col='updated_at' AND v_sort_dir='desc' THEN f.updated_at END DESC NULLS LAST,
       CASE WHEN v_sort_col='severity'   AND v_sort_dir='asc'  THEN f.severity   END ASC NULLS LAST,
       CASE WHEN v_sort_col='severity'   AND v_sort_dir='desc' THEN f.severity   END DESC NULLS LAST,
       CASE WHEN v_sort_col='status'     AND v_sort_dir='asc'  THEN f.status     END ASC NULLS LAST,
       CASE WHEN v_sort_col='status'     AND v_sort_dir='desc' THEN f.status     END DESC NULLS LAST,
       CASE WHEN v_sort_col='sla_due_at' AND v_sort_dir='asc'  THEN f.sla_due_at END ASC NULLS LAST,
       CASE WHEN v_sort_col='sla_due_at' AND v_sort_dir='desc' THEN f.sla_due_at END DESC NULLS LAST,
       CASE WHEN v_sort_col='complaint_number' AND v_sort_dir='asc'  THEN f.complaint_number END ASC NULLS LAST,
       CASE WHEN v_sort_col='complaint_number' AND v_sort_dir='desc' THEN f.complaint_number END DESC NULLS LAST,
       CASE WHEN v_sort_col='priority'   AND v_sort_dir='asc'  THEN f.priority END ASC NULLS LAST,
       CASE WHEN v_sort_col='priority'   AND v_sort_dir='desc' THEN f.priority END DESC NULLS LAST
     LIMIT v_limit OFFSET v_offset
  )
  SELECT (SELECT count(*) FROM filtered), COALESCE(jsonb_agg(to_jsonb(p.*)), '[]'::jsonb)
    INTO v_total, v_rows FROM paged p;

  RETURN jsonb_build_object('total',v_total,'page',GREATEST(_page,1),'page_size',v_limit,'rows',v_rows);
END;
$function$;

CREATE OR REPLACE FUNCTION public.complaint_triage_gate_ok(_complaint_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.complaint_jurisdiction_assessments a
     WHERE a.complaint_id = _complaint_id
       AND a.status = 'DECIDED'
       AND a.decision_outcome IN ('ACCEPTED','PARTIALLY_ACCEPTED')
  );
$function$;

CREATE OR REPLACE FUNCTION public.complaint_read_within_portfolio(_uid uuid, _regulator_id uuid, _licensee_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.staff_portfolio_allows(
           _uid, _regulator_id, public.regulatory_function_for_module('complaint_management'),
           (SELECT l.sector_id FROM public.licensees l WHERE l.id = _licensee_id),
           (SELECT l.sub_sector_id FROM public.licensees l WHERE l.id = _licensee_id),
           _licensee_id);
$function$;

DROP POLICY IF EXISTS complaint_allegation_history_follow_complaint_scope ON public.complaint_allegation_history;
DROP POLICY IF EXISTS complaint_allegations_follow_complaint_scope ON public.complaint_allegations;
DROP POLICY IF EXISTS complaint_contact_preferences_follow_complaint_scope ON public.complaint_contact_preferences;
DROP POLICY IF EXISTS complaint_correspondence_follow_complaint_scope ON public.complaint_correspondence;
DROP POLICY IF EXISTS complaint_escalation_cases_follow_complaint_scope ON public.complaint_escalation_cases;
DROP POLICY IF EXISTS complaint_escalation_log_follow_complaint_scope ON public.complaint_escalation_log;
DROP POLICY IF EXISTS complaint_evidence_follow_complaint_scope ON public.complaint_evidence;
DROP POLICY IF EXISTS complaint_intake_details_follow_complaint_scope ON public.complaint_intake_details;
DROP POLICY IF EXISTS complaint_investigation_plans_follow_complaint_scope ON public.complaint_investigation_plans;
DROP POLICY IF EXISTS complaint_investigation_tasks_follow_complaint_scope ON public.complaint_investigation_tasks;
DROP POLICY IF EXISTS complaint_jurisdiction_assessments_follow_complaint_scope ON public.complaint_jurisdiction_assessments;
DROP POLICY IF EXISTS complaint_jurisdiction_factors_follow_complaint_scope ON public.complaint_jurisdiction_factors;
DROP POLICY IF EXISTS complaint_jurisdiction_info_requests_follow_complaint_scope ON public.complaint_jurisdiction_info_requests;
DROP POLICY IF EXISTS complaint_parties_follow_complaint_scope ON public.complaint_parties;
DROP POLICY IF EXISTS complaint_referrals_follow_complaint_scope ON public.complaint_referrals;
DROP POLICY IF EXISTS complaint_representation_events_follow_complaint_scope ON public.complaint_representation_events;
DROP POLICY IF EXISTS complaint_representations_follow_complaint_scope ON public.complaint_representations;
DROP POLICY IF EXISTS complaint_respondents_follow_complaint_scope ON public.complaint_respondents;
DROP POLICY IF EXISTS complaint_rfis_follow_complaint_scope ON public.complaint_rfis;
DROP POLICY IF EXISTS complaint_triage_evaluations_follow_complaint_scope ON public.complaint_triage_evaluations;
DROP POLICY IF EXISTS complaint_vulnerability_assessments_follow_complaint_scope ON public.complaint_vulnerability_assessments;
DROP POLICY IF EXISTS complaint_evidence_allegations_follow_complaint_scope ON public.complaint_evidence_allegations;
DROP POLICY IF EXISTS complaint_representation_allegations_follow_complaint_scope ON public.complaint_representation_allegations;
DROP POLICY IF EXISTS complaint_rfi_allegations_follow_complaint_scope ON public.complaint_rfi_allegations;
DROP POLICY IF EXISTS complaint_rfi_items_follow_complaint_scope ON public.complaint_rfi_items;
DROP POLICY IF EXISTS complaint_rfi_responses_follow_complaint_scope ON public.complaint_rfi_responses;
DROP POLICY IF EXISTS complaint_duplicate_pairs_follow_complaint_scope ON public.complaint_duplicate_pairs;
DROP POLICY IF EXISTS complaint_duplicate_clusters_follow_complaint_scope ON public.complaint_duplicate_clusters;
DROP POLICY IF EXISTS complaint_import_batches_follow_regulator_scope ON public.complaint_import_batches;
DROP POLICY IF EXISTS complaint_import_rows_follow_regulator_scope ON public.complaint_import_rows;

DROP FUNCTION IF EXISTS public.complaint_scope_require(uuid);
DROP FUNCTION IF EXISTS public.complaint_staff_regulator_ok(uuid);
DROP FUNCTION IF EXISTS public.complaint_child_row_allowed(uuid);
DROP FUNCTION IF EXISTS public.complaint_caller_can_read(uuid);
DROP FUNCTION IF EXISTS public.complaint_id_for(text, uuid);
