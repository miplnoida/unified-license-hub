
-- Module 14 (owner decision 2026-12-22): independent issue, verification and closure; institution-side response.
CREATE OR REPLACE FUNCTION public.supervisory_remediation_actor_involved(_action_id uuid, _uid uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.supervisory_remediation_action a WHERE a.id = _action_id AND a.created_by = _uid)
      OR EXISTS (SELECT 1 FROM public.supervisory_remediation_event e
                  WHERE e.action_id = _action_id AND e.actor_id = _uid
                    AND e.event_type IN ('CREATED','STATUS_CHANGE')
                    AND COALESCE(e.to_status,'') NOT IN ('EFFECTIVE','PARTIALLY_EFFECTIVE','INEFFECTIVE','CLOSED','REOPENED'));
$f$;
REVOKE ALL ON FUNCTION public.supervisory_remediation_actor_involved(uuid, uuid) FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION public.supervisory_remediation_actor_involved(uuid, uuid) IS 'True when the officer raised or progressed the corrective action; such an officer cannot verify or close it.';

CREATE OR REPLACE FUNCTION public.supervisory_finding_notify_institution(_entity_id uuid, _title text, _message text, _finding_id uuid)
 RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE _u record; _n integer := 0;
BEGIN
  FOR _u IN SELECT p.id FROM public.profiles p
             WHERE p.status = 'active' AND public.has_external_role(p.id)
               AND EXISTS (SELECT 1 FROM public.external_user_entity_ids(p.id) e WHERE e = _entity_id) LOOP
    PERFORM public.create_notification(_u.id, _title, _message, 'info', 'supervisory_finding', _finding_id::text);
    _n := _n + 1;
  END LOOP;
  RETURN _n;
END $f$;
REVOKE ALL ON FUNCTION public.supervisory_finding_notify_institution(uuid, text, text, uuid) FROM PUBLIC, anon, authenticated;

-- What an institution user may read: issued, non-confidential findings of their own institution and the corrective actions on them.
CREATE OR REPLACE FUNCTION public.entity_supervisory_findings()
 RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'id', f.id, 'reference', f.reference, 'title', f.title, 'observation', f.observation,
      'required_action', f.required_action, 'severity', f.severity, 'status', f.status,
      'issued_at', f.issued_at, 'due_date', f.due_date, 'closed_at', f.closed_at,
      'entity_id', f.entity_id, 'entity_name', l.name,
      'actions', COALESCE((SELECT jsonb_agg(jsonb_build_object(
          'id', a.id, 'reference', a.reference, 'description', a.description, 'required_outcome', a.required_outcome,
          'target_date', a.target_date, 'status', a.status, 'entity_response', a.entity_response,
          'evidence', a.evidence, 'closed_at', a.closed_at,
          'history', COALESCE((SELECT jsonb_agg(jsonb_build_object(
              'at', e.created_at, 'from_status', e.from_status, 'to_status', e.to_status,
              'by_institution', COALESCE(e.detail->>'submitted_by','') = 'INSTITUTION',
              'response', CASE WHEN COALESCE(e.detail->>'submitted_by','') = 'INSTITUTION' THEN e.detail->>'entity_response' END,
              'evidence', CASE WHEN COALESCE(e.detail->>'submitted_by','') = 'INSTITUTION' THEN e.detail->'evidence' END,
              'regulator_note', CASE WHEN COALESCE(e.detail->>'submitted_by','') <> 'INSTITUTION'
                                       AND e.to_status IN ('OPEN','ACCEPTED') AND e.from_status IN ('ACTION_PLAN_SUBMITTED','UNDER_REVIEW')
                                     THEN NULLIF(e.rationale,'') END) ORDER BY e.created_at, e.id)
            FROM public.supervisory_remediation_event e
           WHERE e.action_id = a.id AND e.event_type IN ('CREATED','STATUS_CHANGE')), '[]'::jsonb)) ORDER BY a.created_at, a.id)
        FROM public.supervisory_remediation_action a WHERE a.finding_id = f.id), '[]'::jsonb))
      ORDER BY f.issued_at DESC NULLS LAST, f.id), '[]'::jsonb)
    FROM public.supervisory_finding f
    JOIN public.licensees l ON l.id = f.entity_id
   WHERE auth.uid() IS NOT NULL AND public.has_external_role(auth.uid())
     AND f.entity_id IN (SELECT public.external_user_entity_ids(auth.uid()))
     AND f.confidentiality <> 'CONFIDENTIAL'
     AND f.status NOT IN ('DRAFT','REVIEW','WITHDRAWN','SUPERSEDED');
$f$;
REVOKE ALL ON FUNCTION public.entity_supervisory_findings() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.entity_supervisory_findings() TO authenticated;
COMMENT ON FUNCTION public.entity_supervisory_findings() IS 'Institution self-service: issued, non-confidential findings of the caller''s own institution with their corrective actions. Never returns confidential findings, root cause, internal rationale or validation notes.';

CREATE OR REPLACE FUNCTION public.supervisory_finding_lifecycle(_finding_id uuid, _to_status text, _rationale text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _row public.supervisory_finding; _to text; _allowed boolean; _material boolean;
        _open text; _partial text;
BEGIN
  _to := upper(COALESCE(_to_status,''));
  IF _to IN ('ISSUED','CLOSED','WITHDRAWN','SUPERSEDED') THEN
    _uid := public.supervisory_spine_require(ARRAY['aml_supervision.approve','supervisory_spine.approve',
              'prudential_supervision.initiate_supervisory_action','market_conduct.approve']);
  ELSE
    _uid := public.supervisory_spine_require(ARRAY['aml_supervision.finding_manage','aml_supervision.review',
              'supervisory_spine.edit','prudential_supervision.manage_remediation',
              'market_conduct.approve','inspection_management.edit']);
  END IF;

  SELECT * INTO _row FROM public.supervisory_finding WHERE id = _finding_id;
  IF _row.id IS NULL THEN RAISE EXCEPTION 'not_found: finding' USING ERRCODE='22023'; END IF;
  PERFORM public.supervisory_entity_scope_check(_uid, _row.entity_id);
  _material := _row.severity IN ('HIGH','CRITICAL');

  _allowed := CASE _row.status
    WHEN 'DRAFT'                 THEN _to IN ('REVIEW','WITHDRAWN')
    WHEN 'REVIEW'                THEN _to IN ('ISSUED','DRAFT','WITHDRAWN')
    WHEN 'ISSUED'                THEN _to IN ('MANAGEMENT_RESPONSE','REMEDIATION_REQUIRED','WITHDRAWN','SUPERSEDED')
    WHEN 'MANAGEMENT_RESPONSE'   THEN _to IN ('REMEDIATION_REQUIRED','CLOSED','WITHDRAWN')
    WHEN 'REMEDIATION_REQUIRED'  THEN _to IN ('VALIDATION','CLOSED')
    WHEN 'VALIDATION'            THEN _to IN ('CLOSED','REMEDIATION_REQUIRED')
    WHEN 'CLOSED'                THEN _to = 'REOPENED'
    WHEN 'REOPENED'              THEN _to IN ('REMEDIATION_REQUIRED','VALIDATION')
    ELSE false END;
  IF NOT _allowed THEN
    RAISE EXCEPTION 'transition_not_permitted: % -> %', _row.status, _to USING ERRCODE='22023'; END IF;

  IF _to IN ('ISSUED','CLOSED','WITHDRAWN','SUPERSEDED','REOPENED')
     AND length(btrim(COALESCE(_rationale,''))) < 10 THEN
    RAISE EXCEPTION 'a decision rationale of at least 10 characters is required' USING ERRCODE='22023'; END IF;

  -- Owner decision 2026-12-22: no finding is issued without independent approval, whatever its severity.
  IF _to = 'ISSUED' AND NOT public.is_super_admin(_uid) AND _row.created_by = _uid THEN
    RAISE EXCEPTION 'not_authorized: a finding cannot be issued by the officer who raised it; an independent officer must approve the issue'
      USING ERRCODE='42501'; END IF;
  IF _to = 'CLOSED' AND NOT public.is_super_admin(_uid) AND _row.created_by = _uid THEN
    RAISE EXCEPTION 'not_authorized: a finding cannot be closed by the officer who raised it; an independent officer must close it'
      USING ERRCODE='42501'; END IF;
  IF _to = 'CLOSED' AND _material AND NOT public.is_super_admin(_uid)
     AND EXISTS (SELECT 1 FROM public.supervisory_remediation_validation v
                  WHERE v.finding_id = _finding_id AND v.validated_by = _uid) THEN
    RAISE EXCEPTION 'not_authorized: the validator of a high or critical finding cannot also close it'
      USING ERRCODE='42501'; END IF;
  IF _to = 'CLOSED' AND _row.status IN ('REMEDIATION_REQUIRED','VALIDATION','REOPENED')
     AND NOT EXISTS (SELECT 1 FROM public.supervisory_remediation_validation v WHERE v.finding_id = _finding_id) THEN
    RAISE EXCEPTION 'closure_blocked: a governed remediation validation is required before closure'
      USING ERRCODE='22023'; END IF;

  IF _to = 'CLOSED' THEN
    SELECT string_agg(a.reference || ' (' || a.status || ')', ', ' ORDER BY a.reference)
      INTO _open
      FROM public.supervisory_remediation_action a
     WHERE a.finding_id = _finding_id
       AND a.status NOT IN ('EFFECTIVE','PARTIALLY_EFFECTIVE','CLOSED');
    IF _open IS NOT NULL THEN
      RAISE EXCEPTION 'closure_blocked: unresolved corrective action(s): %', _open USING ERRCODE='22023';
    END IF;

    -- a partially effective outcome is an accepted residual risk or it is unresolved
    SELECT string_agg(a.reference, ', ' ORDER BY a.reference)
      INTO _partial
      FROM public.supervisory_remediation_action a
     WHERE a.finding_id = _finding_id
       AND a.status = 'PARTIALLY_EFFECTIVE'
       AND NOT EXISTS (SELECT 1 FROM public.supervisory_residual_acceptance ra WHERE ra.action_id = a.id);
    IF _partial IS NOT NULL THEN
      RAISE EXCEPTION 'closure_blocked: partially effective corrective action(s) require a recorded residual acceptance: %', _partial
        USING ERRCODE='22023';
    END IF;
  END IF;

  UPDATE public.supervisory_finding SET
    status = _to,
    reviewed_by = CASE WHEN _to='REVIEW' THEN _uid ELSE reviewed_by END,
    reviewed_at = CASE WHEN _to='REVIEW' THEN now() ELSE reviewed_at END,
    issued_by = CASE WHEN _to='ISSUED' THEN _uid ELSE issued_by END,
    issued_at = CASE WHEN _to='ISSUED' THEN now() ELSE issued_at END,
    closed_by = CASE WHEN _to='CLOSED' THEN _uid ELSE closed_by END,
    closed_at = CASE WHEN _to='CLOSED' THEN now() ELSE closed_at END,
    closure_rationale = CASE WHEN _to='CLOSED' THEN btrim(_rationale) ELSE closure_rationale END,
    updated_at = now()
  WHERE id = _finding_id;

  INSERT INTO public.supervisory_finding_event(finding_id, event_type, from_status, to_status, rationale, actor_id)
  VALUES (_finding_id,
          CASE _to WHEN 'ISSUED' THEN 'ISSUE' WHEN 'CLOSED' THEN 'CLOSURE' ELSE 'STATUS_CHANGE' END,
          _row.status, _to, btrim(COALESCE(_rationale,'')), _uid);

  PERFORM public.log_compliance_audit(
    CASE WHEN _to IN ('ISSUED','CLOSED') THEN 'APPROVE' ELSE 'WORKFLOW_TRANSITION' END,
    'supervisory_finding', _finding_id,
    jsonb_build_object('status',_row.status), jsonb_build_object('status',_to),
    'Supervisory finding ' || _row.reference || ': ' || _row.status || ' -> ' || _to);

  IF _to = 'ISSUED' AND _row.confidentiality <> 'CONFIDENTIAL' THEN
    PERFORM public.supervisory_finding_notify_institution(_row.entity_id, 'Supervisory finding issued',
      'Finding ' || _row.reference || ' (' || _row.title || ') has been issued to your institution. Open Supervisory Actions to read it.', _finding_id);
  END IF;

  RETURN jsonb_build_object('id',_finding_id,'reference',_row.reference,
    'from_status',_row.status,'to_status',_to);
END $function$;

CREATE OR REPLACE FUNCTION public.supervisory_remediation_transition(_action_id uuid, _to_status text, _rationale text DEFAULT NULL::text, _entity_response text DEFAULT NULL::text, _evidence jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _row public.supervisory_remediation_action;
        _to text; _allowed boolean; _entity_side boolean; _internal boolean; _inst boolean; _f public.supervisory_finding;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE='42501'; END IF;
  _to := upper(COALESCE(_to_status,''));
  SELECT * INTO _row FROM public.supervisory_remediation_action WHERE id = _action_id;
  IF _row.id IS NULL THEN RAISE EXCEPTION 'not_found: remediation action' USING ERRCODE='22023'; END IF;

  _entity_side := _to IN ('ACTION_PLAN_SUBMITTED','EVIDENCE_SUBMITTED');
  _internal := public.is_super_admin(_uid) OR public.has_any_permission(_uid, ARRAY[
      'aml_supervision.remediation_manage','supervisory_spine.edit',
      'prudential_supervision.manage_remediation','market_conduct.approve','inspection_management.edit']);

  SELECT * INTO _f FROM public.supervisory_finding WHERE id = _row.finding_id;
  -- the institution itself: an external portal user linked to this institution
  _inst := NOT _internal AND public.has_external_role(_uid)
           AND EXISTS (SELECT 1 FROM public.external_user_entity_ids(_uid) e WHERE e = _row.entity_id);
  IF _internal THEN
    -- regulator staff act only on institutions inside their supervisory scope
    PERFORM public.supervisory_entity_scope_check(_uid, _row.entity_id);
  ELSE
    IF NOT (_entity_side AND _inst)
       OR _f.confidentiality = 'CONFIDENTIAL' OR _f.status IN ('DRAFT','REVIEW','WITHDRAWN','SUPERSEDED') THEN
      RAISE EXCEPTION 'not_authorized: this step is reserved to the regulator, or the corrective action is not addressed to your institution'
        USING ERRCODE='42501';
    END IF;
    IF length(btrim(COALESCE(_entity_response,''))) < 10 THEN
      RAISE EXCEPTION 'response_required: write a response of at least 10 characters' USING ERRCODE='22023'; END IF;
    IF _to = 'EVIDENCE_SUBMITTED' AND COALESCE(jsonb_array_length(NULLIF(_evidence,'null'::jsonb)),0) = 0 THEN
      RAISE EXCEPTION 'evidence_required: attach at least one supporting document' USING ERRCODE='22023'; END IF;
  END IF;

  _allowed := CASE _row.status
    WHEN 'OPEN'                  THEN _to IN ('ACTION_PLAN_SUBMITTED','UNDER_REVIEW')
    WHEN 'ACTION_PLAN_SUBMITTED' THEN _to IN ('UNDER_REVIEW','OPEN')
    WHEN 'UNDER_REVIEW'          THEN _to IN ('ACCEPTED','OPEN')
    WHEN 'ACCEPTED'              THEN _to = 'IMPLEMENTING'
    WHEN 'IMPLEMENTING'          THEN _to = 'EVIDENCE_SUBMITTED'
    WHEN 'EVIDENCE_SUBMITTED'    THEN _to = 'VALIDATION'
    WHEN 'VALIDATION'            THEN _to IN ('EFFECTIVE','PARTIALLY_EFFECTIVE','INEFFECTIVE')
    WHEN 'EFFECTIVE'             THEN _to IN ('CLOSED','REOPENED')
    WHEN 'PARTIALLY_EFFECTIVE'   THEN _to IN ('IMPLEMENTING','REOPENED','CLOSED')
    WHEN 'INEFFECTIVE'           THEN _to IN ('IMPLEMENTING','REOPENED')
    WHEN 'REOPENED'              THEN _to IN ('IMPLEMENTING','UNDER_REVIEW')
    ELSE false END;
  IF NOT _allowed THEN
    RAISE EXCEPTION 'transition_not_permitted: % -> %', _row.status, _to USING ERRCODE='22023'; END IF;

  IF _to IN ('EFFECTIVE','PARTIALLY_EFFECTIVE','INEFFECTIVE')
     AND current_setting('app.supervisory_validation_writer', true) IS DISTINCT FROM 'validation' THEN
    RAISE EXCEPTION 'validation_required: use supervisory_remediation_validate to conclude effectiveness'
      USING ERRCODE='22023'; END IF;

  IF _to = 'OPEN' AND _row.status IN ('ACTION_PLAN_SUBMITTED','UNDER_REVIEW')
     AND length(btrim(COALESCE(_rationale,''))) < 10 THEN
    RAISE EXCEPTION 'reason_required: give the institution a reason of at least 10 characters for returning its response'
      USING ERRCODE='22023'; END IF;

  -- Owner decision 2026-12-22: closure belongs to an independent officer.
  IF _to = 'CLOSED' AND NOT public.is_super_admin(_uid)
     AND public.supervisory_remediation_actor_involved(_action_id, _uid) THEN
    RAISE EXCEPTION 'not_authorized: a corrective action is closed by an independent officer who did not raise or progress it'
      USING ERRCODE='42501'; END IF;

  IF _to = 'CLOSED' THEN
    IF _row.status NOT IN ('EFFECTIVE','PARTIALLY_EFFECTIVE') THEN
      RAISE EXCEPTION 'closure_blocked: remediation must be validated before closure' USING ERRCODE='22023';
    END IF;
    IF _row.status = 'PARTIALLY_EFFECTIVE'
       AND NOT EXISTS (SELECT 1 FROM public.supervisory_residual_acceptance ra WHERE ra.action_id = _action_id) THEN
      RAISE EXCEPTION 'closure_blocked: % is only partially effective and no residual acceptance has been recorded', _row.reference
        USING ERRCODE='22023';
    END IF;
  END IF;

  UPDATE public.supervisory_remediation_action SET
    status = _to,
    entity_response = COALESCE(_entity_response, entity_response),
    evidence = COALESCE(_evidence, evidence),
    supervisor_decision = CASE WHEN _to IN ('ACCEPTED','OPEN') AND _internal THEN _to ELSE supervisor_decision END,
    decision_by = CASE WHEN _to = 'ACCEPTED' THEN _uid ELSE decision_by END,
    decision_at = CASE WHEN _to = 'ACCEPTED' THEN now() ELSE decision_at END,
    decision_rationale = CASE WHEN _to = 'ACCEPTED' THEN btrim(COALESCE(_rationale,'')) ELSE decision_rationale END,
    completed_at = CASE WHEN _to = 'EVIDENCE_SUBMITTED' THEN now() ELSE completed_at END,
    closed_at = CASE WHEN _to = 'CLOSED' THEN now() ELSE closed_at END,
    closed_by = CASE WHEN _to = 'CLOSED' THEN _uid ELSE closed_by END,
    updated_at = now()
  WHERE id = _action_id;

  INSERT INTO public.supervisory_remediation_event(action_id, event_type, from_status, to_status, rationale, actor_id, detail)
  VALUES (_action_id, 'STATUS_CHANGE', _row.status, _to, btrim(COALESCE(_rationale,'')), _uid,
          jsonb_strip_nulls(jsonb_build_object(
            'submitted_by', CASE WHEN _inst THEN 'INSTITUTION' ELSE 'REGULATOR' END,
            'entity_response', NULLIF(btrim(COALESCE(_entity_response,'')),''),
            'evidence', NULLIF(_evidence,'null'::jsonb))));

  IF _inst THEN
    IF COALESCE(_row.owner_id, _row.created_by) IS NOT NULL THEN
      PERFORM public.create_notification(COALESCE(_row.owner_id, _row.created_by), 'Institution response received',
        'The institution submitted ' || CASE WHEN _to = 'EVIDENCE_SUBMITTED' THEN 'evidence' ELSE 'an action plan' END
          || ' for corrective action ' || _row.reference || '.', 'info', 'supervisory_finding', _row.finding_id::text);
    END IF;
  ELSIF _f.confidentiality <> 'CONFIDENTIAL' AND _to IN ('OPEN','ACCEPTED')
        AND _row.status IN ('ACTION_PLAN_SUBMITTED','UNDER_REVIEW') THEN
    PERFORM public.supervisory_finding_notify_institution(_row.entity_id,
      CASE WHEN _to = 'OPEN' THEN 'Corrective action response returned' ELSE 'Corrective action plan accepted' END,
      'Corrective action ' || _row.reference || CASE WHEN _to = 'OPEN' THEN ' was returned for correction: ' || btrim(COALESCE(_rationale,''))
           ELSE ' - your action plan was accepted.' END, _row.finding_id);
  END IF;

  PERFORM public.log_compliance_audit('WORKFLOW_TRANSITION','supervisory_remediation_action', _action_id,
    jsonb_build_object('status',_row.status), jsonb_build_object('status',_to),
    'Remediation ' || _row.reference || ': ' || _row.status || ' -> ' || _to);

  RETURN jsonb_build_object('id',_action_id,'from_status',_row.status,'to_status',_to);
END $function$;

CREATE OR REPLACE FUNCTION public.supervisory_remediation_validate(_action_id uuid, _conclusion text, _evidence_reviewed text, _procedure_applied text, _rationale text, _next_step text DEFAULT NULL::text, _workpaper_id uuid DEFAULT NULL::uuid, _document_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _row public.supervisory_remediation_action; _f public.supervisory_finding;
        _c text; _vid uuid;
BEGIN
  _uid := public.supervisory_spine_require(ARRAY['aml_supervision.remediation_manage',
            'aml_supervision.approve','supervisory_spine.approve',
            'prudential_supervision.manage_remediation','market_conduct.approve',
            'inspection_management.edit']);
  SELECT * INTO _row FROM public.supervisory_remediation_action WHERE id = _action_id;
  IF _row.id IS NULL THEN RAISE EXCEPTION 'not_found: remediation action' USING ERRCODE='22023'; END IF;
  SELECT * INTO _f FROM public.supervisory_finding WHERE id = _row.finding_id;
  PERFORM public.supervisory_entity_scope_check(_uid, _row.entity_id);

  _c := upper(COALESCE(_conclusion,''));
  IF _c NOT IN ('EFFECTIVE','PARTIALLY_EFFECTIVE','INEFFECTIVE') THEN
    RAISE EXCEPTION 'invalid_conclusion: %', _c USING ERRCODE='22023'; END IF;
  IF _row.status <> 'VALIDATION' THEN
    RAISE EXCEPTION 'validation_not_open: remediation is %', _row.status USING ERRCODE='22023'; END IF;
  IF length(btrim(COALESCE(_evidence_reviewed,''))) < 5 OR length(btrim(COALESCE(_procedure_applied,''))) < 5
     OR length(btrim(COALESCE(_rationale,''))) < 10 THEN
    RAISE EXCEPTION 'validation requires the evidence reviewed, the procedure applied and a rationale'
      USING ERRCODE='22023'; END IF;
  -- the entity's own action owner may not validate their own remediation
  -- Owner decision 2026-12-22: verification belongs to an independent officer, whatever the severity.
  IF NOT public.is_super_admin(_uid)
     AND (_row.owner_id = _uid OR public.supervisory_remediation_actor_involved(_action_id, _uid)) THEN
    RAISE EXCEPTION 'not_authorized: validation is recorded by an independent officer who did not raise, own or progress this corrective action'
      USING ERRCODE='42501'; END IF;

  INSERT INTO public.supervisory_remediation_validation(
    action_id, finding_id, evidence_reviewed, procedure_applied, conclusion, rationale,
    next_step, workpaper_id, document_id, validated_by)
  VALUES (_action_id, _row.finding_id, btrim(_evidence_reviewed), btrim(_procedure_applied),
          _c, btrim(_rationale), _next_step, _workpaper_id, _document_id, _uid)
  RETURNING id INTO _vid;

  PERFORM set_config('app.supervisory_validation_writer','validation', true);
  PERFORM public.supervisory_remediation_transition(_action_id, _c,
    'Validation concluded: ' || _c || ' — ' || btrim(_rationale));
  PERFORM set_config('app.supervisory_validation_writer','', true);

  UPDATE public.supervisory_remediation_action
     SET effectiveness = _c, updated_at = now() WHERE id = _action_id;
  UPDATE public.supervisory_finding
     SET validation_conclusion = _c,
         status = CASE WHEN status IN ('REMEDIATION_REQUIRED','REOPENED') THEN 'VALIDATION' ELSE status END,
         updated_at = now()
   WHERE id = _row.finding_id;

  INSERT INTO public.supervisory_finding_event(finding_id, event_type, rationale, actor_id, detail)
  VALUES (_row.finding_id, 'VALIDATION', btrim(_rationale), _uid,
          jsonb_build_object('action_id',_action_id,'conclusion',_c,'validation_id',_vid));

  RETURN jsonb_build_object('validation_id',_vid,'action_id',_action_id,'conclusion',_c);
END $function$;

CREATE OR REPLACE FUNCTION public.supervisory_remediation_escalate(_action_id uuid, _reason text, _materiality text DEFAULT 'high'::text, _urgency text DEFAULT 'high'::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _row public.supervisory_remediation_action; _f public.supervisory_finding;
        _attention uuid; _overdue boolean;
BEGIN
  _uid := public.supervisory_spine_require(ARRAY['aml_supervision.remediation_manage',
            'supervisory_spine.edit','prudential_supervision.manage_remediation',
            'market_conduct.approve']);
  SELECT * INTO _row FROM public.supervisory_remediation_action WHERE id = _action_id FOR UPDATE;
  IF _row.id IS NULL THEN RAISE EXCEPTION 'not_found: remediation action' USING ERRCODE='22023'; END IF;
  SELECT * INTO _f FROM public.supervisory_finding WHERE id = _row.finding_id;
  PERFORM public.supervisory_entity_scope_check(_uid, _row.entity_id);
  IF length(btrim(COALESCE(_reason,''))) < 20 THEN
    RAISE EXCEPTION 'an escalation basis of at least 20 characters is required' USING ERRCODE='22023'; END IF;

  _overdue := _row.target_date IS NOT NULL AND _row.target_date < current_date
              AND _row.status NOT IN ('EFFECTIVE','CLOSED');
  IF NOT _overdue AND _row.status NOT IN ('INEFFECTIVE','PARTIALLY_EFFECTIVE','REOPENED') THEN
    RAISE EXCEPTION 'escalation_not_available: the action is neither materially overdue nor ineffective'
      USING ERRCODE='22023'; END IF;

  -- a breach escalates once: a second request never opens a second record
  IF _row.escalated_attention_id IS NOT NULL THEN
    RAISE EXCEPTION 'already_escalated: this corrective action was already escalated on %', to_char(_row.escalated_at, 'YYYY-MM-DD')
      USING ERRCODE='22023'; END IF;

  _attention := (public.supervisory_attention_open(
    _title := 'Unresolved remediation: ' || _f.reference || ' (' || _row.reference || ')',
    _domain_code := _row.domain_code,
    _supervisory_basis := btrim(_reason),
    _origin_kind := 'UNRESOLVED_REMEDIATION',
    _entity_ids := ARRAY[_row.entity_id],
    _assessment_id := _f.assessment_id,
    _assessment_dimension_id := _f.assessment_dimension_id,
    _examination_id := _f.examination_id,
    _external_reference := _row.reference,
    _materiality := lower(_materiality),
    _urgency := lower(_urgency)) ->> 'id')::uuid;

  UPDATE public.supervisory_remediation_action
     SET escalated_attention_id = _attention,
         escalated_at = now(),
         escalation_reason = btrim(_reason),
         updated_at = now()
   WHERE id = _action_id;

  INSERT INTO public.supervisory_remediation_event(action_id, event_type, from_status, to_status, rationale, actor_id)
  VALUES (_action_id, 'ESCALATED', _row.status, _row.status, btrim(_reason), _uid);

  RETURN _attention;
END; $function$;
