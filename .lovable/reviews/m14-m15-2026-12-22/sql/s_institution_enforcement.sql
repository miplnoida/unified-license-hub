-- Institutions read their own formally issued enforcement notices and decisions, and may answer them.
CREATE OR REPLACE FUNCTION public.enforcement_institution_is_member(_uid uuid, _entity_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT EXISTS (
    SELECT 1 FROM public.entity_user_memberships m
     WHERE m.user_id = _uid AND m.entity_id = _entity_id AND m.status = 'APPROVED'
       AND public.entity_membership_current(m.status, m.effective_from, m.effective_to));
$fn$;
REVOKE ALL ON FUNCTION public.enforcement_institution_is_member(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.enforcement_institution_is_member(uuid, uuid) TO service_role;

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
REVOKE ALL ON FUNCTION public.enforcement_institution_cases() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.enforcement_institution_cases() TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.enforcement_institution_submit(_case_id uuid, _kind text, _payload jsonb DEFAULT '{}'::jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE
  v_uid uuid := auth.uid();
  v_case enforcement_actions;
  v_kind text := upper(coalesce(_kind, ''));
  v_text text := nullif(btrim(_payload->>'text'), '');
  v_name text;
  v_child uuid;
  v_to text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_case FROM enforcement_actions WHERE id = _case_id FOR UPDATE;
  -- Same answer for "not found" and "not yours", so case existence is never disclosed.
  IF v_case.id IS NULL OR v_case.notice_issued_at IS NULL
     OR NOT public.enforcement_institution_is_member(v_uid, v_case.entity_id) THEN
    RAISE EXCEPTION 'Enforcement case not found' USING ERRCODE = '42501';
  END IF;
  IF v_text IS NULL OR length(v_text) < 20 THEN
    RAISE EXCEPTION 'Please provide at least 20 characters' USING ERRCODE = '22023';
  END IF;
  SELECT name INTO v_name FROM licensees WHERE id = v_case.entity_id;

  IF v_kind = 'REPRESENTATION' THEN
    IF v_case.stage NOT IN ('NOTICE','REPRESENTATIONS') OR v_case.representations_closed_at IS NOT NULL THEN
      RAISE EXCEPTION 'Representations are not open on this case' USING ERRCODE = '22023';
    END IF;
    IF v_case.representation_deadline IS NOT NULL AND CURRENT_DATE > v_case.representation_deadline THEN
      RAISE EXCEPTION 'The representation period for this notice has ended' USING ERRCODE = '22023';
    END IF;
    INSERT INTO enforcement_representations (case_id, received_from, channel, summary, recorded_by)
    VALUES (_case_id, v_name, 'portal', v_text, v_uid) RETURNING id INTO v_child;
    v_to := 'REPRESENTATIONS';
    UPDATE enforcement_actions SET
      response_received_at = coalesce(response_received_at, now()), response_summary = v_text,
      stage = v_to, status = CASE WHEN v_case.stage = 'NOTICE' THEN 'response_received' ELSE status END,
      updated_at = now()
     WHERE id = _case_id;
    INSERT INTO enforcement_case_events (case_id, event_type, actor_id, note, detail)
    VALUES (_case_id, 'RECORD_REPRESENTATION', v_uid, v_text,
            jsonb_build_object('from_stage', v_case.stage, 'to_stage', v_to, 'child_id', v_child,
                               'submitted_by_institution', true));

  ELSIF v_kind = 'APPEAL' THEN
    IF v_case.stage NOT IN ('SANCTION','REMEDIATION_MONITORING') THEN
      RAISE EXCEPTION 'An appeal cannot be lodged at this point of the case' USING ERRCODE = '22023';
    END IF;
    IF v_case.appeal_deadline IS NOT NULL AND CURRENT_DATE > v_case.appeal_deadline THEN
      RAISE EXCEPTION 'The appeal period for this decision has ended' USING ERRCODE = '22023';
    END IF;
    IF EXISTS (SELECT 1 FROM enforcement_appeals a WHERE a.case_id = _case_id AND a.status = 'lodged') THEN
      RAISE EXCEPTION 'An appeal is already lodged and awaiting determination on this case' USING ERRCODE = '23505';
    END IF;
    INSERT INTO enforcement_appeals (case_id, appellant, grounds, lodged_by, lodged_at, status)
    VALUES (_case_id, v_name, v_text, v_uid, now(), 'lodged') RETURNING id INTO v_child;
    v_to := 'APPEAL';
    UPDATE enforcement_actions SET stage = v_to, status = 'appealed', updated_at = now() WHERE id = _case_id;
    INSERT INTO enforcement_case_events (case_id, event_type, actor_id, note, detail)
    VALUES (_case_id, 'LODGE_APPEAL', v_uid, v_text,
            jsonb_build_object('from_stage', v_case.stage, 'to_stage', v_to, 'child_id', v_child,
                               'submitted_by_institution', true));
  ELSE
    RAISE EXCEPTION 'Unknown submission type %', _kind USING ERRCODE = '22023';
  END IF;

  RETURN jsonb_build_object('case_id', _case_id, 'kind', v_kind, 'to_stage', v_to);
END $fn$;
REVOKE ALL ON FUNCTION public.enforcement_institution_submit(uuid, text, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.enforcement_institution_submit(uuid, text, jsonb) TO authenticated, service_role;
