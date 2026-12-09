-- Rollback for drizzle migration 0094_prudential_risk_of_record_and_maker_checker.
-- Restores the previous assessment routines and entity state reader. The risk-of-record table is kept
-- (read-only history); drop it manually only after confirming nothing reads it.

-- previous definition from supabase/migrations/20260820154835_cbb56456-b46c-446b-ba48-cab9c971ba7b.sql
CREATE OR REPLACE FUNCTION public.prudential_assessment_create(
  _entity_id uuid, _period_start date, _period_end date,
  _return_filing_id uuid DEFAULT NULL, _return_filing_version_id uuid DEFAULT NULL,
  _ratings jsonb DEFAULT '{}'::jsonb, _rationale text DEFAULT NULL,
  _signal_snapshot jsonb DEFAULT '{}'::jsonb, _auto_suggested_rating text DEFAULT NULL)
RETURNS public.prudential_assessments LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_row public.prudential_assessments; v_period uuid; v_legacy uuid;
BEGIN
  PERFORM public.prudential_enforce('record_camels_assessment', _entity_id);
  IF _entity_id IS NULL OR _period_start IS NULL OR _period_end IS NULL THEN
    RAISE EXCEPTION 'entity and assessment period are required' USING ERRCODE='22023';
  END IF;
  IF _return_filing_id IS NOT NULL THEN
    SELECT reporting_period_id, legacy_return_filed_id INTO v_period, v_legacy
    FROM public.return_filings WHERE id = _return_filing_id;
  END IF;
  INSERT INTO public.prudential_assessments(
    entity_id, return_id, return_filing_id, return_filing_version_id, reporting_period_id,
    period_start, period_end, ratings, rationale, signal_snapshot, auto_suggested_rating, status, created_by)
  VALUES (_entity_id, v_legacy, _return_filing_id, _return_filing_version_id, v_period,
    _period_start, _period_end, COALESCE(_ratings,'{}'::jsonb), _rationale,
    COALESCE(_signal_snapshot,'{}'::jsonb), _auto_suggested_rating, 'draft', auth.uid())
  RETURNING * INTO v_row;
  PERFORM public.prudential_audit_event('prudential_assessment_created','prudential_assessment',v_row.id,
    NULL, to_jsonb(v_row), jsonb_build_object('entity_id',_entity_id,'return_filing_id',_return_filing_id), _rationale, 'CREATE');
  RETURN v_row;
END; $fn$;

-- previous definition from supabase/migrations/20260820154835_cbb56456-b46c-446b-ba48-cab9c971ba7b.sql
CREATE OR REPLACE FUNCTION public.prudential_assessment_save_draft(_assessment_id uuid, _patch jsonb)
RETURNS public.prudential_assessments LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_before public.prudential_assessments; v_after public.prudential_assessments; v_clean jsonb;
BEGIN
  SELECT * INTO v_before FROM public.prudential_assessments WHERE id = _assessment_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'assessment % not found', _assessment_id USING ERRCODE='P0002'; END IF;
  PERFORM public.prudential_enforce('record_camels_assessment', v_before.entity_id);
  IF v_before.status NOT IN ('draft','returned_for_revision') THEN
    RAISE EXCEPTION 'assessment % is not editable in status %', _assessment_id, v_before.status USING ERRCODE='55000';
  END IF;
  v_clean := COALESCE(_patch,'{}'::jsonb) - 'id' - 'status' - 'entity_id' - 'created_by'
    - 'approved_by' - 'approved_at' - 'reviewed_by' - 'reviewed_at' - 'submitted_at' - 'closed_at' - 'created_at' - 'updated_at';
  v_clean := jsonb_strip_nulls(jsonb_build_object(
    'overall_rating', v_clean->>'overall_rating',
    'ratings', v_clean->'ratings',
    'rationale', v_clean->>'rationale',
    'evidence_refs', v_clean->'evidence_refs',
    'conclusion', v_clean->>'conclusion',
    'recommended_response', v_clean->>'recommended_response',
    'override_reason', v_clean->>'override_reason',
    'auto_suggested_rating', v_clean->>'auto_suggested_rating',
    'signal_snapshot', v_clean->'signal_snapshot',
    'period_start', v_clean->>'period_start',
    'period_end', v_clean->>'period_end',
    'return_filing_id', v_clean->>'return_filing_id',
    'return_filing_version_id', v_clean->>'return_filing_version_id'));
  IF (v_clean ? 'overall_rating')
     AND v_before.auto_suggested_rating IS NOT NULL
     AND (v_clean->>'overall_rating') IS DISTINCT FROM v_before.auto_suggested_rating THEN
    PERFORM public.prudential_require_rationale(COALESCE(v_clean->>'override_reason', v_before.override_reason), 10, 'override justification');
  END IF;
  UPDATE public.prudential_assessments a
  SET overall_rating = COALESCE(v_clean->>'overall_rating', a.overall_rating),
      ratings = COALESCE(v_clean->'ratings', a.ratings),
      rationale = COALESCE(v_clean->>'rationale', a.rationale),
      evidence_refs = COALESCE(v_clean->'evidence_refs', a.evidence_refs),
      conclusion = COALESCE(v_clean->>'conclusion', a.conclusion),
      recommended_response = COALESCE(v_clean->>'recommended_response', a.recommended_response),
      override_reason = COALESCE(v_clean->>'override_reason', a.override_reason),
      auto_suggested_rating = COALESCE(v_clean->>'auto_suggested_rating', a.auto_suggested_rating),
      signal_snapshot = COALESCE(v_clean->'signal_snapshot', a.signal_snapshot),
      period_start = COALESCE((v_clean->>'period_start')::date, a.period_start),
      period_end = COALESCE((v_clean->>'period_end')::date, a.period_end),
      return_filing_id = COALESCE((v_clean->>'return_filing_id')::uuid, a.return_filing_id),
      return_filing_version_id = COALESCE((v_clean->>'return_filing_version_id')::uuid, a.return_filing_version_id),
      updated_at = now()
  WHERE a.id = _assessment_id
  RETURNING * INTO v_after;
  PERFORM public.prudential_audit_event('prudential_assessment_draft_saved','prudential_assessment',_assessment_id,
    to_jsonb(v_before), to_jsonb(v_after), jsonb_build_object('entity_id',v_before.entity_id), v_after.rationale, 'UPDATE');
  RETURN v_after;
END; $fn$;

-- previous definition from supabase/migrations/20260820154835_cbb56456-b46c-446b-ba48-cab9c971ba7b.sql
CREATE OR REPLACE FUNCTION public.prudential_assessment_transition(
  _assessment_id uuid, _to_status text, _reason text DEFAULT NULL)
RETURNS public.prudential_assessments LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_before public.prudential_assessments; v_after public.prudential_assessments; v_uid uuid := auth.uid();
BEGIN
  SELECT * INTO v_before FROM public.prudential_assessments WHERE id = _assessment_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'assessment % not found', _assessment_id USING ERRCODE='P0002'; END IF;
  IF _to_status NOT IN ('submitted','reviewed','returned_for_revision','approved','closed') THEN
    RAISE EXCEPTION 'unsupported assessment transition target %', _to_status USING ERRCODE='22023';
  END IF;

  IF _to_status = 'submitted' THEN
    PERFORM public.prudential_enforce('record_camels_assessment', v_before.entity_id);
    IF v_before.status NOT IN ('draft','returned_for_revision') THEN
      RAISE EXCEPTION 'cannot submit assessment in status %', v_before.status USING ERRCODE='55000'; END IF;
  ELSE
    PERFORM public.prudential_enforce('workflow_action', v_before.entity_id);
    IF _to_status IN ('reviewed','returned_for_revision') AND v_before.status <> 'submitted' THEN
      RAISE EXCEPTION 'assessment must be submitted before review (current %)', v_before.status USING ERRCODE='55000'; END IF;
    IF _to_status = 'approved' AND v_before.status NOT IN ('submitted','reviewed') THEN
      RAISE EXCEPTION 'assessment must be submitted or reviewed before approval (current %)', v_before.status USING ERRCODE='55000'; END IF;
    IF _to_status = 'closed' AND v_before.status <> 'approved' THEN
      RAISE EXCEPTION 'only approved assessments can be closed (current %)', v_before.status USING ERRCODE='55000'; END IF;
    IF _to_status = 'approved' AND v_before.created_by IS NOT NULL AND v_before.created_by = v_uid THEN
      RAISE EXCEPTION 'the assessment author cannot approve their own assessment' USING ERRCODE='42501'; END IF;
  END IF;

  IF _to_status IN ('returned_for_revision','approved','closed') THEN
    PERFORM public.prudential_require_rationale(_reason, 10, 'decision rationale');
  END IF;

  UPDATE public.prudential_assessments a
  SET status = _to_status,
      submitted_at = CASE WHEN _to_status='submitted' THEN now() ELSE a.submitted_at END,
      reviewed_at = CASE WHEN _to_status IN ('reviewed','returned_for_revision') THEN now() ELSE a.reviewed_at END,
      reviewed_by = CASE WHEN _to_status IN ('reviewed','returned_for_revision') THEN v_uid ELSE a.reviewed_by END,
      approved_at = CASE WHEN _to_status='approved' THEN now() ELSE a.approved_at END,
      approved_by = CASE WHEN _to_status='approved' THEN v_uid ELSE a.approved_by END,
      closed_at = CASE WHEN _to_status='closed' THEN now() ELSE a.closed_at END,
      review_notes = COALESCE(_reason, a.review_notes),
      updated_at = now()
  WHERE a.id = _assessment_id
  RETURNING * INTO v_after;

  PERFORM public.prudential_audit_event('prudential_assessment_'||_to_status,'prudential_assessment',_assessment_id,
    to_jsonb(v_before), to_jsonb(v_after),
    jsonb_build_object('entity_id',v_before.entity_id,'from_status',v_before.status,'to_status',_to_status),
    _reason,
    CASE WHEN _to_status='approved' THEN 'APPROVE'::public.compliance_audit_action
         WHEN _to_status='returned_for_revision' THEN 'REJECT'::public.compliance_audit_action
         ELSE 'WORKFLOW_TRANSITION'::public.compliance_audit_action END);
  RETURN v_after;
END; $fn$;

-- previous definition from supabase/migrations/20260820154835_cbb56456-b46c-446b-ba48-cab9c971ba7b.sql
CREATE OR REPLACE FUNCTION public.prudential_component_rating_save(
  _assessment_id uuid, _component_code text, _rating text,
  _narrative text DEFAULT NULL, _component_id uuid DEFAULT NULL,
  _evidence jsonb DEFAULT '[]'::jsonb, _auto_suggested_rating text DEFAULT NULL,
  _suggestion_source jsonb DEFAULT NULL, _override_justification text DEFAULT NULL)
RETURNS public.prudential_assessment_component_ratings LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_a public.prudential_assessments; v_before public.prudential_assessment_component_ratings; v_after public.prudential_assessment_component_ratings;
BEGIN
  SELECT * INTO v_a FROM public.prudential_assessments WHERE id = _assessment_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'assessment % not found', _assessment_id USING ERRCODE='P0002'; END IF;
  PERFORM public.prudential_enforce('record_camels_assessment', v_a.entity_id);
  IF v_a.status NOT IN ('draft','returned_for_revision','submitted') THEN
    RAISE EXCEPTION 'component ratings cannot change once the assessment is %', v_a.status USING ERRCODE='55000';
  END IF;
  IF _rating IS NOT NULL THEN
    PERFORM public.prudential_require_rationale(_narrative, 10, 'component narrative');
  END IF;
  IF _auto_suggested_rating IS NOT NULL AND _rating IS NOT NULL AND _rating <> _auto_suggested_rating THEN
    PERFORM public.prudential_require_rationale(_override_justification, 10, 'override justification');
  END IF;

  SELECT * INTO v_before FROM public.prudential_assessment_component_ratings
   WHERE assessment_id = _assessment_id AND component_code = _component_code;

  IF v_before.id IS NULL THEN
    INSERT INTO public.prudential_assessment_component_ratings(
      assessment_id, component_id, component_code, rating, narrative, evidence,
      auto_suggested_rating, suggestion_source, override_justification, created_by, updated_by)
    VALUES (_assessment_id, _component_id, _component_code, _rating, _narrative, COALESCE(_evidence,'[]'::jsonb),
      _auto_suggested_rating, _suggestion_source, _override_justification, auth.uid(), auth.uid())
    RETURNING * INTO v_after;
  ELSE
    UPDATE public.prudential_assessment_component_ratings r
    SET component_id = COALESCE(_component_id, r.component_id),
        rating = _rating,
        narrative = COALESCE(_narrative, r.narrative),
        evidence = COALESCE(_evidence, r.evidence),
        auto_suggested_rating = COALESCE(_auto_suggested_rating, r.auto_suggested_rating),
        suggestion_source = COALESCE(_suggestion_source, r.suggestion_source),
        override_justification = COALESCE(_override_justification, r.override_justification),
        updated_by = auth.uid(), updated_at = now()
    WHERE r.id = v_before.id
    RETURNING * INTO v_after;
  END IF;

  PERFORM public.prudential_audit_event('prudential_component_rating_saved','prudential_assessment',_assessment_id,
    to_jsonb(v_before), to_jsonb(v_after),
    jsonb_build_object('entity_id',v_a.entity_id,'component_code',_component_code), COALESCE(_override_justification,_narrative), 'UPDATE');
  RETURN v_after;
END; $fn$;

-- previous definition from supabase/migrations/20260821103029_a7e5de1b-38f6-4df4-b614-d9c08f244813.sql
CREATE OR REPLACE FUNCTION public.prudential_entity_state(_entity_id uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $fn$
WITH q AS (
  SELECT * FROM public.prudential_work_queue(_entity_id => _entity_id, _limit => 100000)
),
asg AS (
  SELECT supervisor_id, supervisor_name, team, supervisory_cycle, cycle_start, cycle_end
    FROM public.entity_supervision_assignments
   WHERE entity_id = _entity_id AND status = 'active'
   ORDER BY effective_from DESC NULLS LAST LIMIT 1
),
latest_assessment AS (
  SELECT id, status, overall_rating, period_end, approved_at, updated_at
    FROM public.prudential_assessments
   WHERE entity_id = _entity_id
   ORDER BY coalesce(period_end, created_at::date) DESC, updated_at DESC LIMIT 1
),
latest_period AS (
  SELECT rp.period_label, rp.period_end, f.id AS filing_id, f.filing_reference AS reference
    FROM public.return_filings f
    JOIN public.reporting_periods rp ON rp.id = f.reporting_period_id
   WHERE f.entity_id = _entity_id AND upper(f.status) = 'ACCEPTED'
   ORDER BY rp.period_end DESC LIMIT 1
)
SELECT jsonb_build_object(
  'entity_id', _entity_id,
  'generated_at', now(),
  'allowed', public.can_read_prudential_entity(auth.uid(), _entity_id),
  'overall_rating', (SELECT overall_rating FROM latest_assessment),
  'latest_accepted_period', (SELECT jsonb_build_object('period_label', period_label, 'period_end', period_end,
                                                       'filing_id', filing_id, 'reference', reference)
                               FROM latest_period),
  'signals', jsonb_build_object(
    'breaches', (SELECT count(*) FROM q WHERE work_item_type = 'BREACH'),
    'unacknowledged_breaches', (SELECT count(*) FROM q WHERE work_item_type = 'BREACH' AND status = 'unacknowledged'),
    'ewis', (SELECT count(*) FROM q WHERE work_item_type = 'EWI'),
    'stress_events', (SELECT count(*) FROM q WHERE work_item_type = 'STRESS_EVENT')
  ),
  'actions', jsonb_build_object(
    'open', (SELECT count(*) FROM q WHERE work_item_type = 'SUPERVISORY_ACTION'),
    'overdue', (SELECT count(*) FROM q WHERE work_item_type = 'SUPERVISORY_ACTION' AND sla_state = 'breached'),
    'awaiting_review', (SELECT count(*) FROM q WHERE work_item_type = 'SUPERVISORY_ACTION' AND detail->>'review_status' = 'awaiting_review')
  ),
  'escalations_open', (SELECT count(*) FROM q WHERE work_item_type = 'ESCALATION'),
  'plan_actions_open', (SELECT count(*) FROM q WHERE work_item_type = 'PLAN_ACTION'),
  'examinations_active', (SELECT count(*) FROM q WHERE work_item_type = 'EXAMINATION'),
  'current_assessment', (SELECT jsonb_build_object('id', id, 'status', status, 'overall_rating', overall_rating,
                                                   'period_end', period_end, 'approved_at', approved_at)
                           FROM latest_assessment),
  'supervisor', (SELECT jsonb_build_object('user_id', supervisor_id, 'name', supervisor_name, 'team', team,
                                           'cycle', supervisory_cycle, 'cycle_start', cycle_start, 'cycle_end', cycle_end)
                   FROM asg),
  'next_required_action', (SELECT jsonb_build_object(
                                   'work_item_type', work_item_type, 'work_item_id', work_item_id,
                                   'label', next_action_label, 'href', next_action_href,
                                   'permission', next_action_permission, 'title', title,
                                   'sla_due_at', sla_due_at, 'sla_state', sla_state, 'priority', priority)
                             FROM q
                            ORDER BY CASE priority WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END,
                                     CASE sla_state WHEN 'breached' THEN 0 WHEN 'due_soon' THEN 1 ELSE 2 END,
                                     sla_due_at NULLS LAST
                            LIMIT 1),
  'work_items', coalesce((SELECT jsonb_agg(jsonb_build_object(
                             'work_item_type', work_item_type, 'work_item_id', work_item_id,
                             'title', title, 'reference', reference, 'stage_label', stage_label,
                             'status_label', status_label, 'priority', priority, 'sla_due_at', sla_due_at,
                             'sla_state', sla_state, 'owner_name', owner_name,
                             'next_action_label', next_action_label, 'next_action_href', next_action_href,
                             'detail', detail))
                            FROM q), '[]'::jsonb)
);
$fn$;

DROP FUNCTION IF EXISTS public.prudential_risk_of_record_publish(public.prudential_assessments);
DROP FUNCTION IF EXISTS public.prudential_assessment_signal_snapshot(uuid);
DROP FUNCTION IF EXISTS public.prudential_assessment_check_evidence(uuid, uuid, uuid);
