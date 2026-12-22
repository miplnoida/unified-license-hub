-- Module 14: reopening a closed finding needs the same authority as closing it; the institution is told in-app when a corrective action is requested.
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
  IF _to IN ('ISSUED','CLOSED','WITHDRAWN','SUPERSEDED','REOPENED') THEN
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

  IF _row.confidentiality <> 'CONFIDENTIAL' THEN
    PERFORM public.supervisory_finding_notify_institution(_row.entity_id, 'Corrective action requested',
      'A corrective action was requested on finding ' || _row.reference
        || COALESCE(', due ' || to_char(_target_date, 'YYYY-MM-DD'), '') || '. Open Supervisory Actions to submit your action plan.', _finding_id);
  END IF;

  PERFORM public.log_compliance_audit('CREATE','supervisory_remediation_action', _id, NULL,
    jsonb_build_object('finding_id',_finding_id), 'Corrective action opened');
  RETURN _id;
END $function$;
