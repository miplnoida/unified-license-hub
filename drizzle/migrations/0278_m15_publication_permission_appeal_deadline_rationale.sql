-- Dedicated enforcement publication authority, separate from decision authority.
-- It is not assigned to any role here: a Super Administrator assigns it to the approved publication roles.
INSERT INTO public.sec_permissions (module_id, key, label, description, sort_order, is_sensitive, is_enforced, is_system, is_active)
SELECT m.id, 'publish', 'Authorise Enforcement Publication',
       'Authorise, refuse or withdraw publication of an enforcement outcome. Separate from decision authority; the requester, referrer and decision maker of a case can never authorise its publication.',
       65, true, true, true, true
FROM public.sec_modules m WHERE m.key = 'enforcement_management'
ON CONFLICT (module_id, key) DO NOTHING;

CREATE OR REPLACE FUNCTION public.enforcement_publication_action(_case_id uuid, _action text, _payload jsonb DEFAULT '{}'::jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE
  v_uid uuid := auth.uid();
  v_case enforcement_actions;
  v_act text := upper(coalesce(_action, ''));
  v_summary text := nullif(btrim(_payload->>'public_summary'), '');
  v_note text := nullif(btrim(_payload->>'note'), '');
  v_new text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_case FROM enforcement_actions WHERE id = _case_id FOR UPDATE;
  IF v_case.id IS NULL THEN
    RAISE EXCEPTION 'Enforcement case not found' USING ERRCODE = 'P0002';
  END IF;
  IF NOT public.can_read_enforcement(v_uid, v_case.entity_id) THEN
    RAISE EXCEPTION 'You are not authorised for this enforcement case' USING ERRCODE = '42501';
  END IF;

  IF v_act = 'REQUEST' THEN
    IF NOT public.has_permission(v_uid, 'enforcement_management', 'workflow_action') THEN
      RAISE EXCEPTION 'You do not hold the authority required to request publication' USING ERRCODE = '42501';
    END IF;
    IF v_case.decision_at IS NULL OR v_case.withdrawn_at IS NOT NULL THEN
      RAISE EXCEPTION 'Only a decided enforcement case can be put forward for publication' USING ERRCODE = '22023';
    END IF;
    IF v_case.publication_state IN ('requested','published') THEN
      RAISE EXCEPTION 'Publication is already % for this case', v_case.publication_state USING ERRCODE = '22023';
    END IF;
    IF v_summary IS NULL OR length(v_summary) < 20 THEN
      RAISE EXCEPTION 'A public summary of at least 20 characters is required' USING ERRCODE = '22023';
    END IF;
    v_new := 'requested';
    PERFORM set_config('app.enforcement_publication', 'on', true);
    UPDATE enforcement_actions SET publication_state = v_new, public_summary = v_summary,
      publication_requested_by = v_uid, publication_requested_at = now(),
      publication_decided_by = NULL, publication_decided_at = NULL, publication_decision_note = NULL,
      updated_at = now()
     WHERE id = _case_id;

  ELSIF v_act IN ('AUTHORISE','REFUSE') THEN
    IF NOT public.has_permission(v_uid, 'enforcement_management', 'publish') THEN
      RAISE EXCEPTION 'You do not hold the publication authority required to authorise publication' USING ERRCODE = '42501';
    END IF;
    IF v_case.publication_state <> 'requested' THEN
      RAISE EXCEPTION 'There is no publication request awaiting authorisation on this case' USING ERRCODE = '22023';
    END IF;
    -- Independent authorisation, no Super Administrator exemption.
    IF v_uid IN (coalesce(v_case.publication_requested_by, '00000000-0000-0000-0000-000000000000'::uuid),
                 coalesce(v_case.referred_by, '00000000-0000-0000-0000-000000000000'::uuid),
                 coalesce(v_case.opened_by, '00000000-0000-0000-0000-000000000000'::uuid),
                 coalesce(v_case.decision_authority, '00000000-0000-0000-0000-000000000000'::uuid)) THEN
      RAISE EXCEPTION 'Independent authorisation: the officer who requested publication, referred the case or took the decision cannot authorise its publication'
        USING ERRCODE = '42501';
    END IF;
    IF v_act = 'REFUSE' AND (v_note IS NULL OR length(v_note) < 10) THEN
      RAISE EXCEPTION 'A reason of at least 10 characters is required to refuse publication' USING ERRCODE = '22023';
    END IF;
    v_new := CASE WHEN v_act = 'AUTHORISE' THEN 'published' ELSE 'refused' END;
    PERFORM set_config('app.enforcement_publication', 'on', true);
    UPDATE enforcement_actions SET publication_state = v_new,
      publication_decided_by = v_uid, publication_decided_at = now(), publication_decision_note = v_note,
      updated_at = now()
     WHERE id = _case_id;

  ELSIF v_act = 'WITHDRAW' THEN
    IF NOT public.has_permission(v_uid, 'enforcement_management', 'publish') THEN
      RAISE EXCEPTION 'You do not hold the publication authority required to withdraw publication' USING ERRCODE = '42501';
    END IF;
    IF v_case.publication_state <> 'published' THEN
      RAISE EXCEPTION 'This case is not published' USING ERRCODE = '22023';
    END IF;
    IF v_note IS NULL OR length(v_note) < 10 THEN
      RAISE EXCEPTION 'A reason of at least 10 characters is required to withdraw publication' USING ERRCODE = '22023';
    END IF;
    v_new := 'withdrawn';
    PERFORM set_config('app.enforcement_publication', 'on', true);
    UPDATE enforcement_actions SET publication_state = v_new,
      publication_decided_by = v_uid, publication_decided_at = now(), publication_decision_note = v_note,
      updated_at = now()
     WHERE id = _case_id;
  ELSE
    RAISE EXCEPTION 'Unknown publication action %', _action USING ERRCODE = '22023';
  END IF;
  PERFORM set_config('app.enforcement_publication', 'off', true);

  INSERT INTO enforcement_case_events (case_id, event_type, actor_id, note, detail)
  VALUES (_case_id, 'PUBLICATION_' || v_act, v_uid, coalesce(v_note, v_summary),
          jsonb_build_object('from_state', v_case.publication_state, 'to_state', v_new));

  PERFORM public.log_compliance_audit_as_actor(
    v_uid, 'WORKFLOW_TRANSITION'::compliance_audit_action, 'enforcement_actions', _case_id::text,
    jsonb_build_object('publication_state', v_case.publication_state),
    jsonb_build_object('publication_state', v_new),
    coalesce(v_note, v_summary), NULL, NULL, NULL,
    jsonb_build_object('process', 'P11', 'action', 'PUBLICATION_' || v_act));

  RETURN jsonb_build_object('case_id', _case_id, 'publication_state', v_new);
END $fn$;

-- Appeal period applies to staff as well as institutions.
CREATE OR REPLACE FUNCTION public.enforcement_case_action(_case_id uuid, _action text, _payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_case enforcement_actions;
  v_t enforcement_workflow_transitions;
  v_rationale text := nullif(btrim(_payload->>'rationale'), '');
  v_before jsonb;
  v_child uuid;
  v_amount numeric;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_case FROM enforcement_actions WHERE id = _case_id FOR UPDATE;
  IF v_case.id IS NULL THEN
    RAISE EXCEPTION 'Enforcement case not found' USING ERRCODE = 'P0002';
  END IF;
  IF NOT public.can_read_enforcement(v_uid, v_case.entity_id) THEN
    RAISE EXCEPTION 'You are not authorised for this enforcement case' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_t FROM enforcement_workflow_transitions
   WHERE version = 1 AND is_active AND action_code = upper(_action) AND from_stage = v_case.stage;
  IF v_t.id IS NULL THEN
    RAISE EXCEPTION 'Action % is not available at stage %', _action, v_case.stage USING ERRCODE = '22023';
  END IF;

  IF NOT public.has_permission(v_uid, 'enforcement_management', v_t.permission_action) THEN
    RAISE EXCEPTION 'You do not hold the % authority required for this action', v_t.permission_action
      USING ERRCODE = '42501';
  END IF;

  IF v_t.requires_rationale AND (v_rationale IS NULL OR length(v_rationale) < v_t.min_rationale_length) THEN
    RAISE EXCEPTION 'A rationale of at least % characters is required', v_t.min_rationale_length
      USING ERRCODE = '22023';
  END IF;

  -- maker/checker: the decision maker may not be the officer who proposed the case stage
  IF v_t.requires_maker_checker AND v_uid IN (
       coalesce(v_case.referred_by, '00000000-0000-0000-0000-000000000000'::uuid),
       coalesce(v_case.opened_by,   '00000000-0000-0000-0000-000000000000'::uuid)
     ) THEN
    RAISE EXCEPTION 'Maker/checker separation: the referring officer cannot take this decision'
      USING ERRCODE = '42501';
  END IF;

  v_before := to_jsonb(v_case);

  -- action specific prerequisites and record keeping
  IF upper(_action) = 'ISSUE_NOTICE' THEN
    IF nullif(btrim(_payload->>'notice_reference'), '') IS NULL THEN
      RAISE EXCEPTION 'A notice reference is required to issue an enforcement notice' USING ERRCODE = '22023';
    END IF;
    IF v_case.legal_basis IS NULL AND nullif(btrim(_payload->>'legal_basis'), '') IS NULL THEN
      RAISE EXCEPTION 'The legal basis must be recorded before a notice can be issued' USING ERRCODE = '22023';
    END IF;
    IF v_t.requires_evidence AND v_case.findings IS NULL
       AND nullif(btrim(_payload->>'findings'), '') IS NULL THEN
      RAISE EXCEPTION 'Assessment findings must be recorded before a notice can be issued' USING ERRCODE = '22023';
    END IF;
    UPDATE enforcement_actions SET
      notice_issued_at = now(),
      notice_reference = _payload->>'notice_reference',
      notice_recipient = nullif(btrim(_payload->>'notice_recipient'), ''),
      notice_dispatch_method = nullif(btrim(_payload->>'notice_dispatch_method'), ''),
      representation_deadline = coalesce(nullif(_payload->>'representation_deadline','')::date,
                                        (CURRENT_DATE + 21)),
      legal_basis = coalesce(nullif(btrim(_payload->>'legal_basis'), ''), legal_basis),
      findings = coalesce(nullif(btrim(_payload->>'findings'), ''), findings)
     WHERE id = _case_id;

  ELSIF upper(_action) = 'BEGIN_ASSESSMENT' THEN
    UPDATE enforcement_actions SET
      findings = coalesce(nullif(btrim(_payload->>'findings'), ''), findings),
      legal_basis = coalesce(nullif(btrim(_payload->>'legal_basis'), ''), legal_basis),
      severity = coalesce(nullif(btrim(_payload->>'severity'), ''), severity)
     WHERE id = _case_id;

  ELSIF upper(_action) = 'RECORD_REPRESENTATION' THEN
    INSERT INTO enforcement_representations (case_id, received_from, channel, summary,
                                             attachment_reference, recorded_by)
    VALUES (_case_id, nullif(btrim(_payload->>'received_from'), ''),
            nullif(btrim(_payload->>'channel'), ''), v_rationale,
            nullif(btrim(_payload->>'attachment_reference'), ''), v_uid)
    RETURNING id INTO v_child;
    UPDATE enforcement_actions SET
      response_received_at = coalesce(response_received_at, now()),
      response_summary = v_rationale
     WHERE id = _case_id;

  ELSIF upper(_action) = 'COMPLETE_EVIDENCE_REVIEW' THEN
    UPDATE enforcement_actions SET
      representations_closed_at = now(), evidence_review_at = now(), evidence_review_note = v_rationale
     WHERE id = _case_id;

  ELSIF upper(_action) IN ('MAKE_DECISION','CLOSE_NO_ACTION') THEN
    IF nullif(btrim(_payload->>'decision_outcome'), '') IS NULL THEN
      RAISE EXCEPTION 'A decision outcome is required' USING ERRCODE = '22023';
    END IF;
    UPDATE enforcement_actions SET
      decision_at = now(),
      decision_outcome = _payload->>'decision_outcome',
      decision_rationale = v_rationale,
      decision_authority = v_uid,
      legal_basis = coalesce(nullif(btrim(_payload->>'legal_basis'), ''), legal_basis),
      closed_at = CASE WHEN upper(_action) = 'CLOSE_NO_ACTION' THEN now() ELSE closed_at END,
      closed_by = CASE WHEN upper(_action) = 'CLOSE_NO_ACTION' THEN v_uid ELSE closed_by END,
      closure_rationale = CASE WHEN upper(_action) = 'CLOSE_NO_ACTION' THEN v_rationale ELSE closure_rationale END
     WHERE id = _case_id;

  ELSIF upper(_action) IN ('IMPOSE_SANCTION','ISSUE_DIRECTIVE') THEN
    IF v_case.decision_at IS NULL THEN
      RAISE EXCEPTION 'A sanction can only follow a recorded enforcement decision' USING ERRCODE = '22023';
    END IF;
    v_amount := coalesce(nullif(_payload->>'penalty_amount','')::numeric, 0);
    IF v_amount < 0 THEN
      RAISE EXCEPTION 'A monetary penalty cannot be negative' USING ERRCODE = '22023';
    END IF;
    UPDATE enforcement_actions SET
      sanction_imposed_at = now(),
      sanction_type = coalesce(nullif(btrim(_payload->>'sanction_type'), ''),
                               CASE WHEN upper(_action) = 'ISSUE_DIRECTIVE' THEN 'directive' ELSE sanction_type END),
      sanction_detail = coalesce(nullif(btrim(_payload->>'sanction_detail'), ''), v_rationale),
      directive_detail = CASE WHEN upper(_action) = 'ISSUE_DIRECTIVE'
                              THEN coalesce(nullif(btrim(_payload->>'directive_detail'), ''), v_rationale)
                              ELSE directive_detail END,
      penalty_amount = CASE WHEN v_amount > 0 THEN v_amount ELSE penalty_amount END,
      penalty_currency = coalesce(nullif(btrim(_payload->>'penalty_currency'), ''), penalty_currency),
      effective_date = coalesce(nullif(_payload->>'effective_date','')::date, CURRENT_DATE),
      appeal_deadline = coalesce(nullif(_payload->>'appeal_deadline','')::date, CURRENT_DATE + 30),
      monitoring_state = 'monitoring'
     WHERE id = _case_id;

  ELSIF upper(_action) = 'RECORD_OBLIGATION' THEN
    INSERT INTO enforcement_obligations (case_id, obligation, detail, deadline, status, created_by)
    VALUES (_case_id, coalesce(nullif(btrim(_payload->>'obligation'), ''), v_rationale),
            nullif(btrim(_payload->>'detail'), ''),
            nullif(_payload->>'deadline','')::date, 'outstanding', v_uid)
    RETURNING id INTO v_child;

  ELSIF upper(_action) = 'REVIEW_REMEDIATION' THEN
    UPDATE enforcement_actions SET
      non_compliance_flag = coalesce((_payload->>'non_compliant')::boolean, false),
      non_compliance_note = CASE WHEN coalesce((_payload->>'non_compliant')::boolean, false)
                                 THEN v_rationale ELSE non_compliance_note END,
      monitoring_state = CASE WHEN coalesce((_payload->>'non_compliant')::boolean, false)
                              THEN 'non_compliant' ELSE 'monitoring' END
     WHERE id = _case_id;

  ELSIF upper(_action) = 'RECORD_PAYMENT' THEN
    v_amount := coalesce(nullif(_payload->>'amount','')::numeric, 0);
    IF v_amount <= 0 THEN
      RAISE EXCEPTION 'A payment amount greater than zero is required' USING ERRCODE = '22023';
    END IF;
    IF lower(coalesce(_payload->>'kind','payment')) = 'waiver'
       AND NOT public.has_permission(v_uid, 'enforcement_management', 'decide') THEN
      RAISE EXCEPTION 'Only an enforcement decision maker can waive a penalty' USING ERRCODE = '42501';
    END IF;
    IF coalesce(v_case.penalty_amount, 0) = 0 THEN
      RAISE EXCEPTION 'This case has no monetary penalty to settle' USING ERRCODE = '22023';
    END IF;
    IF coalesce(v_case.penalty_paid_amount,0) + coalesce(v_case.penalty_waived_amount,0) + v_amount
       > coalesce(v_case.penalty_amount,0) THEN
      RAISE EXCEPTION 'Recorded settlement cannot exceed the imposed penalty' USING ERRCODE = '22023';
    END IF;
    INSERT INTO enforcement_penalty_payments (case_id, amount, currency, payment_reference, paid_on, kind, note, recorded_by)
    VALUES (_case_id, v_amount, coalesce(nullif(btrim(_payload->>'currency'),''), coalesce(v_case.penalty_currency,public.monetary_base_currency())),
            nullif(btrim(_payload->>'payment_reference'), ''),
            coalesce(nullif(_payload->>'paid_on','')::date, CURRENT_DATE),
            lower(coalesce(_payload->>'kind','payment')), v_rationale, v_uid)
    RETURNING id INTO v_child;
    UPDATE enforcement_actions SET
      penalty_paid_amount = coalesce(penalty_paid_amount,0)
        + CASE WHEN lower(coalesce(_payload->>'kind','payment')) = 'payment' THEN v_amount ELSE 0 END,
      penalty_waived_amount = coalesce(penalty_waived_amount,0)
        + CASE WHEN lower(coalesce(_payload->>'kind','payment')) = 'waiver' THEN v_amount ELSE 0 END
     WHERE id = _case_id;

  ELSIF upper(_action) = 'LODGE_APPEAL' THEN
    -- The appeal period applies to staff and institutions alike; there is no late-appeal exception route.
    IF v_case.appeal_deadline IS NOT NULL AND CURRENT_DATE > v_case.appeal_deadline THEN
      RAISE EXCEPTION 'The appeal period for this decision has ended' USING ERRCODE = '22023';
    END IF;
    IF nullif(_payload->>'lodged_at','') IS NOT NULL AND (_payload->>'lodged_at')::timestamptz > now() THEN
      RAISE EXCEPTION 'The appeal lodging date cannot be in the future' USING ERRCODE = '22023';
    END IF;
    IF EXISTS (SELECT 1 FROM enforcement_appeals a WHERE a.case_id = _case_id AND a.status = 'lodged') THEN
      RAISE EXCEPTION 'An appeal is already lodged and awaiting determination on this case' USING ERRCODE = '23505';
    END IF;
    INSERT INTO enforcement_appeals (case_id, appellant, grounds, review_body, lodged_by,
                                     lodged_at, status)
    VALUES (_case_id, nullif(btrim(_payload->>'appellant'), ''), v_rationale,
            nullif(btrim(_payload->>'review_body'), ''), v_uid,
            coalesce(nullif(_payload->>'lodged_at','')::timestamptz, now()), 'lodged')
    RETURNING id INTO v_child;

  ELSIF upper(_action) = 'DECIDE_APPEAL' THEN
    -- Independent review: the officer who took the original decision never determines its appeal
    -- (no Super Administrator exemption).
    IF v_case.decision_authority IS NOT NULL AND v_case.decision_authority = v_uid THEN
      RAISE EXCEPTION 'Independent review: the officer who took the original decision cannot determine its appeal'
        USING ERRCODE = '42501';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM enforcement_appeals a WHERE a.case_id = _case_id AND a.status = 'lodged') THEN
      RAISE EXCEPTION 'There is no lodged appeal to determine on this case' USING ERRCODE = '22023';
    END IF;
    IF nullif(btrim(_payload->>'appeal_decision'), '') IS NULL THEN
      RAISE EXCEPTION 'An appeal decision is required' USING ERRCODE = '22023';
    END IF;
    UPDATE enforcement_appeals SET
      status = 'decided', decision = _payload->>'appeal_decision',
      decision_rationale = v_rationale, decision_at = now(), decided_by = v_uid,
      effect_on_action = nullif(btrim(_payload->>'effect_on_action'), '')
     WHERE case_id = _case_id AND status = 'lodged';

  ELSIF upper(_action) = 'CLOSE' THEN
    IF EXISTS (SELECT 1 FROM enforcement_obligations o
                WHERE o.case_id = _case_id AND o.status NOT IN ('complied','waived')) THEN
      RAISE EXCEPTION 'All compliance obligations must be discharged or waived before closure' USING ERRCODE = '22023';
    END IF;
    IF coalesce(v_case.penalty_amount,0) >
       coalesce(v_case.penalty_paid_amount,0) + coalesce(v_case.penalty_waived_amount,0) THEN
      RAISE EXCEPTION 'The monetary penalty is not fully settled or waived' USING ERRCODE = '22023';
    END IF;
    UPDATE enforcement_actions SET
      closed_at = now(), closed_by = v_uid, closure_rationale = v_rationale,
      resolution_date = CURRENT_DATE, monitoring_state = 'closed'
     WHERE id = _case_id;

  ELSIF upper(_action) = 'WITHDRAW' THEN
    UPDATE enforcement_actions SET
      withdrawn_at = now(), withdrawal_reason = v_rationale, closed_at = now(), closed_by = v_uid
     WHERE id = _case_id;
  END IF;

  -- governed stage/status advance
  -- Once an appeal is determined the case stops reading "appealed": it returns to the state the
  -- original decision left it in (the decision itself and the appeal record are kept unchanged).
  UPDATE enforcement_actions SET
    stage = v_t.to_stage,
    status = CASE WHEN upper(_action) = 'DECIDE_APPEAL'
                  THEN CASE WHEN sanction_imposed_at IS NOT NULL THEN 'active' ELSE 'decided' END
                  ELSE coalesce(v_t.to_status, status) END,
    updated_at = now()
   WHERE id = _case_id;

  INSERT INTO enforcement_case_events (case_id, event_type, actor_id, note, detail)
  VALUES (_case_id, upper(_action), v_uid, v_rationale,
          jsonb_build_object('from_stage', v_case.stage, 'to_stage', v_t.to_stage,
                             'child_id', v_child, 'payload', _payload - 'rationale'));

  PERFORM public.log_compliance_audit_as_actor(
    v_uid, 'WORKFLOW_TRANSITION'::compliance_audit_action, 'enforcement_actions', _case_id::text,
    v_before, (SELECT to_jsonb(e) FROM enforcement_actions e WHERE e.id = _case_id),
    v_rationale, NULL, NULL, NULL,
    jsonb_build_object('process', 'P11', 'action', upper(_action),
                       'from_stage', v_case.stage, 'to_stage', v_t.to_stage));

  RETURN jsonb_build_object('case_id', _case_id, 'action', upper(_action),
                            'from_stage', v_case.stage, 'to_stage', v_t.to_stage);
END;
$function$;

-- Institutions read the formally issued decision rationale of their own case.
CREATE OR REPLACE FUNCTION public.enforcement_institution_cases()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;
  -- Only formally issued material: nothing before a notice is issued, no internal assessment,
  -- evidence review notes, internal rationale, referral source or officer identities.
  RETURN coalesce((
    SELECT jsonb_agg(jsonb_build_object(
      'id', ea.id,
      'case_number', ea.case_number,
      'institution', l.name,
      'enforcement_type', ea.enforcement_type,
      'notice_reference', ea.notice_reference,
      'notice_issued_at', ea.notice_issued_at,
      'legal_basis', ea.legal_basis,
      'representation_deadline', ea.representation_deadline,
      'can_submit_representation', (ea.stage IN ('NOTICE','REPRESENTATIONS') AND ea.representations_closed_at IS NULL
          AND (ea.representation_deadline IS NULL OR CURRENT_DATE <= ea.representation_deadline)),
      'decision', CASE WHEN ea.decision_at IS NULL THEN NULL ELSE jsonb_build_object(
          'decision_at', ea.decision_at, 'outcome', ea.decision_outcome,
          'sanction_type', ea.sanction_type, 'sanction_detail', ea.sanction_detail,
          'directive_detail', ea.directive_detail, 'effective_date', ea.effective_date,
          'rationale', ea.decision_rationale,
          'appeal_deadline', ea.appeal_deadline) END,
      'can_lodge_appeal', (ea.stage IN ('SANCTION','REMEDIATION_MONITORING')
          AND (ea.appeal_deadline IS NULL OR CURRENT_DATE <= ea.appeal_deadline)
          AND NOT EXISTS (SELECT 1 FROM enforcement_appeals a WHERE a.case_id = ea.id AND a.status = 'lodged')),
      'closed_at', ea.closed_at,
      'representations', coalesce((SELECT jsonb_agg(jsonb_build_object(
            'received_at', r.received_at, 'summary', r.summary, 'channel', r.channel) ORDER BY r.received_at)
          FROM enforcement_representations r WHERE r.case_id = ea.id), '[]'::jsonb),
      'obligations', coalesce((SELECT jsonb_agg(jsonb_build_object(
            'obligation', o.obligation, 'deadline', o.deadline, 'status', o.status) ORDER BY o.created_at)
          FROM enforcement_obligations o WHERE o.case_id = ea.id), '[]'::jsonb),
      'appeals', coalesce((SELECT jsonb_agg(jsonb_build_object(
            'lodged_at', a.lodged_at, 'grounds', a.grounds, 'status', a.status,
            'decision', a.decision, 'decision_at', a.decision_at, 'effect_on_action', a.effect_on_action) ORDER BY a.lodged_at)
          FROM enforcement_appeals a WHERE a.case_id = ea.id), '[]'::jsonb)
    ) ORDER BY ea.notice_issued_at DESC)
    FROM enforcement_actions ea
    JOIN licensees l ON l.id = ea.entity_id
    WHERE ea.notice_issued_at IS NOT NULL
      AND public.enforcement_institution_is_member(v_uid, ea.entity_id)), '[]'::jsonb);
END $fn$;
