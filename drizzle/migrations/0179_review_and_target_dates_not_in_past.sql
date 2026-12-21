CREATE OR REPLACE FUNCTION public.supervisory_risk_monitoring_reschedule(_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _entity uuid := NULLIF(_payload->>'entity_id','')::uuid;
  _d text := upper(COALESCE(NULLIF(_payload->>'domain_code',''),'AML_CFT'));
  _rationale text := btrim(COALESCE(_payload->>'rationale',''));
  _disposition text := upper(COALESCE(NULLIF(_payload->>'disposition',''),'RESCHEDULED'));
  _revised date := NULLIF(_payload->>'revised_due_date','')::date;
  _v jsonb; _act jsonb; _key text; _reg uuid; _id uuid;
  _existing public.supervisory_risk_monitoring_decision;
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE = '42501';
  END IF;
  IF _entity IS NULL THEN
    RAISE EXCEPTION 'entity_id is required' USING ERRCODE = '22023';
  END IF;
  IF length(_rationale) < 20 THEN
    RAISE EXCEPTION 'rationale_required: a written supervisory rationale of at least 20 characters is required' USING ERRCODE = '22023';
  END IF;
  IF _disposition = 'WAIVED' THEN
    RAISE EXCEPTION 'unsupported_disposition: waiving an AML/CFT review is not supported - no canonical regulator authority exists' USING ERRCODE = '22023';
  END IF;
  IF _disposition NOT IN ('RESCHEDULED','DEFERRED') THEN
    RAISE EXCEPTION 'unsupported_disposition: %', _disposition USING ERRCODE = '22023';
  END IF;
  IF _revised IS NULL THEN
    RAISE EXCEPTION 'revised_due_date is required for a governed schedule decision' USING ERRCODE = '22023';
  END IF;
  -- DEF-M11-06: a review cannot be scheduled for a date that has already passed
  IF _revised < current_date THEN
    RAISE EXCEPTION 'revised_due_date_in_past: the revised review date must be today or later' USING ERRCODE = '22023';
  END IF;
  PERFORM public.supervisory_entity_scope_check(_uid, _entity);

  _v := public.supervisory_risk_monitoring_view(_entity, _d);
  SELECT a INTO _act FROM jsonb_array_elements(_v->'permitted_actions') a
   WHERE a->>'action' = 'RESCHEDULE_REVIEW';
  IF NOT COALESCE((_act->>'available')::boolean,false) THEN
    RAISE EXCEPTION 'action_blocked: % (%)', _act->>'reason', _act->>'reason_code' USING ERRCODE = '42501';
  END IF;

  _key := md5(concat_ws('|','RESCHEDULE', _uid::text, _entity::text, _d, _disposition,
    _revised::text, COALESCE(NULLIF(_payload->>'idempotency_key',''), _rationale)));
  SELECT * INTO _existing FROM public.supervisory_risk_monitoring_decision WHERE idempotency_key = _key;
  IF _existing.id IS NOT NULL THEN
    RETURN jsonb_build_object('created', false, 'idempotent', true, 'decision_id', _existing.id,
      'revised_due_date', _existing.revised_due_date, 'disposition', _existing.disposition);
  END IF;

  SELECT l.lead_regulator_id INTO _reg FROM public.licensees l WHERE l.id = _entity;

  PERFORM set_config('app.supervisory_risk_monitoring_writer','governed', true);
  INSERT INTO public.supervisory_risk_monitoring_decision(
    entity_id, domain_code, regulator_id, decision_kind, monitoring_state, due_date_basis,
    basis_source_kind, basis_source_id, programme_id, programme_code, programme_version,
    original_due_date, revised_due_date, disposition,
    risk_state_id, publication_id, assessment_id, rationale, lineage, idempotency_key, decided_by)
  VALUES (_entity, _d, _reg, 'RESCHEDULE', _v->>'monitoring_state',
    _v->'schedule'->>'due_date_basis', _v->'schedule'->>'basis_source_kind',
    NULLIF(_v->'schedule'->>'basis_source_id','')::uuid,
    NULLIF(_v->'schedule'->'programme'->>'id','')::uuid,
    _v->'schedule'->'programme'->>'programme_code',
    _v->'schedule'->'programme'->>'set_version',
    NULLIF(_v->'schedule'->>'next_review_date','')::date, _revised, _disposition,
    NULLIF(_v->'risk'->>'risk_state_id','')::uuid,
    NULLIF(_v->'risk'->>'publication_id','')::uuid,
    NULLIF(_v->'risk'->>'assessment_id','')::uuid,
    _rationale, _v->'lineage', _key, _uid)
  RETURNING id INTO _id;
  PERFORM set_config('app.supervisory_risk_monitoring_writer','', true);

  PERFORM public.log_compliance_audit('WORKFLOW_TRANSITION'::public.compliance_audit_action,
    'supervisory_risk_monitoring_decision', _id::text, NULL::jsonb,
    jsonb_build_object('entity_id', _entity, 'domain_code', _d, 'disposition', _disposition,
      'original_due_date', _v->'schedule'->>'next_review_date', 'revised_due_date', _revised),
    _rationale, NULL::text, NULL::text, _v->'lineage');

  RETURN jsonb_build_object('created', true, 'decision_id', _id,
    'disposition', _disposition, 'original_due_date', _v->'schedule'->>'next_review_date',
    'revised_due_date', _revised);
END $function$
;
CREATE OR REPLACE FUNCTION public.supervisory_remediation_open(_finding_id uuid, _description text, _required_outcome text DEFAULT NULL::text, _owner_id uuid DEFAULT NULL::uuid, _responsible_party text DEFAULT NULL::text, _target_date date DEFAULT NULL::date)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _row public.supervisory_finding; _id uuid;
BEGIN
  _uid := public.supervisory_spine_require(ARRAY['aml_supervision.remediation_manage',
            'supervisory_spine.edit','prudential_supervision.manage_remediation',
            'market_conduct.approve','inspection_management.edit']);
  SELECT * INTO _row FROM public.supervisory_finding WHERE id = _finding_id;
  IF _row.id IS NULL THEN RAISE EXCEPTION 'not_found: finding' USING ERRCODE='22023'; END IF;
  PERFORM public.supervisory_entity_scope_check(_uid, _row.entity_id);
  IF _row.status NOT IN ('ISSUED','MANAGEMENT_RESPONSE','REMEDIATION_REQUIRED','REOPENED') THEN
    RAISE EXCEPTION 'remediation_not_open: finding is %', _row.status USING ERRCODE='22023'; END IF;
  IF length(btrim(COALESCE(_description,''))) < 10 THEN
    RAISE EXCEPTION 'a corrective action description of at least 10 characters is required' USING ERRCODE='22023'; END IF;
  -- DEF-M11-07: a new corrective action cannot be born overdue
  IF _target_date IS NOT NULL AND _target_date < current_date THEN
    RAISE EXCEPTION 'target_date_in_past: the target date of a new corrective action must be today or later' USING ERRCODE='22023'; END IF;

  INSERT INTO public.supervisory_remediation_action(
    reference, finding_id, entity_id, domain_code, description, required_outcome,
    owner_id, responsible_party, target_date, status, created_by)
  VALUES ('RA-' || to_char(current_date,'YYYY') || '-'
            || lpad(nextval('public.supervisory_remediation_seq')::text, 5, '0'),
          _finding_id, _row.entity_id, _row.domain_code, btrim(_description), _required_outcome,
          _owner_id, _responsible_party, _target_date, 'OPEN', _uid)
  RETURNING id INTO _id;

  IF _row.status IN ('ISSUED','MANAGEMENT_RESPONSE') THEN
    UPDATE public.supervisory_finding SET status = 'REMEDIATION_REQUIRED', updated_at = now()
     WHERE id = _finding_id;
    INSERT INTO public.supervisory_finding_event(finding_id, event_type, from_status, to_status, rationale, actor_id)
    VALUES (_finding_id, 'STATUS_CHANGE', _row.status, 'REMEDIATION_REQUIRED',
            'Corrective action required', _uid);
  END IF;

  INSERT INTO public.supervisory_remediation_event(action_id, event_type, to_status, rationale, actor_id)
  VALUES (_id, 'CREATED', 'OPEN', 'Corrective action opened', _uid);

  PERFORM public.log_compliance_audit('CREATE','supervisory_remediation_action', _id, NULL,
    jsonb_build_object('finding_id',_finding_id), 'Corrective action opened');
  RETURN _id;
END $function$
;
