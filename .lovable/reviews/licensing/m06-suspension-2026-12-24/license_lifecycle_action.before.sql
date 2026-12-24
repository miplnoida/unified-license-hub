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
END $function$
;
