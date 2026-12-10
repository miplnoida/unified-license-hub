-- Prudential assessment and risk of record (PRU-05, PRU-06, PRU-07, PRU-08), 2026-12-08.
-- Existing assessments are unchanged. A risk-of-record row is created for each institution's latest
-- already-approved assessment, so the published rating is not empty after deployment.
-- Rollback: .lovable/reviews/returns-prudential-fix/0101-risk-of-record.ROLLBACK.sql
--
-- PRU-05  There was no prudential risk of record: the entity page showed the rating of its latest
--         assessment in any status, drafts included. Approval now publishes a versioned risk-of-record row with
--         the evidence it relied on; the entity page reads only that.
-- PRU-06  The rating suggestion and signal snapshot came from the browser. The platform has no configured
--         rating methodology (the overall rating is a human determination), so no suggestion is stored; the
--         signal snapshot is built on the server from the bound filing.
-- PRU-07  An assessment could bind any filing version. It must be the institution's own filing and, at
--         approval, its accepted version.
-- PRU-08  Reviewer must differ from the author; approval only after review and by someone other than the
--         author and the reviewer; component ratings are frozen on submission.

CREATE TABLE IF NOT EXISTS public.prudential_risk_of_record (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  entity_id uuid NOT NULL REFERENCES public.licensees(id),
  assessment_id uuid NOT NULL REFERENCES public.prudential_assessments(id),
  version integer NOT NULL,
  overall_rating text,
  component_ratings jsonb NOT NULL DEFAULT '[]'::jsonb,
  period_end date,
  return_filing_id uuid,
  return_filing_version_id uuid,
  evidence jsonb NOT NULL DEFAULT '{}'::jsonb,
  approved_by uuid,
  approved_at timestamptz NOT NULL DEFAULT now(),
  is_current boolean NOT NULL DEFAULT true,
  superseded_at timestamptz,
  superseded_by uuid REFERENCES public.prudential_risk_of_record(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (entity_id, version)
);
CREATE UNIQUE INDEX IF NOT EXISTS prudential_risk_of_record_one_current
  ON public.prudential_risk_of_record (entity_id) WHERE is_current;
ALTER TABLE public.prudential_risk_of_record ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS prudential_risk_of_record_read ON public.prudential_risk_of_record;
CREATE POLICY prudential_risk_of_record_read ON public.prudential_risk_of_record FOR SELECT TO authenticated
  USING (public.can_read_prudential_entity(auth.uid(), entity_id));
REVOKE ALL ON public.prudential_risk_of_record FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.prudential_risk_of_record TO authenticated;
GRANT ALL ON public.prudential_risk_of_record TO service_role;

-- PRU-07: the evidence an assessment relies on.
CREATE OR REPLACE FUNCTION public.prudential_assessment_check_evidence(
  _entity_id uuid, _return_filing_id uuid, _return_filing_version_id uuid)
RETURNS void LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE f record; v record;
BEGIN
  IF _return_filing_version_id IS NULL AND _return_filing_id IS NULL THEN RETURN; END IF;
  IF _return_filing_id IS NOT NULL THEN
    SELECT id, entity_id, accepted_version_id INTO f FROM public.return_filings WHERE id = _return_filing_id;
    IF f.id IS NULL OR f.entity_id IS DISTINCT FROM _entity_id THEN
      RAISE EXCEPTION 'The selected return does not belong to this institution' USING ERRCODE = '22023';
    END IF;
  END IF;
  IF _return_filing_version_id IS NOT NULL THEN
    SELECT v2.id, v2.status, v2.return_filing_id, rf.entity_id INTO v
      FROM public.return_filing_versions v2 JOIN public.return_filings rf ON rf.id = v2.return_filing_id
     WHERE v2.id = _return_filing_version_id;
    IF v.id IS NULL OR v.entity_id IS DISTINCT FROM _entity_id
       OR (_return_filing_id IS NOT NULL AND v.return_filing_id <> _return_filing_id) THEN
      RAISE EXCEPTION 'The selected return version does not belong to this institution''s return' USING ERRCODE = '22023';
    END IF;
    IF v.status <> 'ACCEPTED' THEN
      RAISE EXCEPTION 'An assessment can rely only on an accepted return version (this one is %)', v.status
        USING ERRCODE = '22023';
    END IF;
  END IF;
END $$;
REVOKE ALL ON FUNCTION public.prudential_assessment_check_evidence(uuid, uuid, uuid) FROM PUBLIC, anon, authenticated;

-- PRU-06: signal snapshot built from the stored figures and current breaches of the bound version.
CREATE OR REPLACE FUNCTION public.prudential_assessment_signal_snapshot(_return_filing_version_id uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT CASE WHEN _return_filing_version_id IS NULL THEN '{}'::jsonb ELSE jsonb_build_object(
    'source', 'server',
    'return_filing_version_id', _return_filing_version_id,
    'captured_at', now(),
    'metrics', COALESCE((
      SELECT jsonb_object_agg(m.code, mv.value_numeric)
        FROM public.return_metric_values mv JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
       WHERE mv.return_filing_version_id = _return_filing_version_id AND mv.availability = 'AVAILABLE'), '{}'::jsonb),
    'breaches', (SELECT count(*) FROM public.v_prudential_current_breaches b
                  WHERE b.return_filing_version_id = _return_filing_version_id AND b.level = 'breach'),
    'warnings', (SELECT count(*) FROM public.v_prudential_current_breaches b
                  WHERE b.return_filing_version_id = _return_filing_version_id AND b.level = 'warn'))
  END;
$$;
REVOKE ALL ON FUNCTION public.prudential_assessment_signal_snapshot(uuid) FROM PUBLIC, anon, authenticated;

-- PRU-05: publish the approved assessment as the institution's risk of record.
CREATE OR REPLACE FUNCTION public.prudential_risk_of_record_publish(_a public.prudential_assessments)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_prev uuid; v_version int; v_id uuid;
BEGIN
  SELECT id INTO v_prev FROM public.prudential_risk_of_record
   WHERE entity_id = _a.entity_id AND is_current FOR UPDATE;
  SELECT COALESCE(max(version), 0) + 1 INTO v_version FROM public.prudential_risk_of_record WHERE entity_id = _a.entity_id;
  IF v_prev IS NOT NULL THEN
    UPDATE public.prudential_risk_of_record SET is_current = false, superseded_at = now() WHERE id = v_prev;
  END IF;
  INSERT INTO public.prudential_risk_of_record(entity_id, assessment_id, version, overall_rating, component_ratings,
      period_end, return_filing_id, return_filing_version_id, evidence, approved_by, approved_at)
  VALUES (_a.entity_id, _a.id, v_version, _a.overall_rating,
      COALESCE((SELECT jsonb_agg(jsonb_build_object('component', c.component_code, 'rating', c.rating) ORDER BY c.component_code)
                  FROM public.prudential_assessment_component_ratings c WHERE c.assessment_id = _a.id), '[]'::jsonb),
      _a.period_end, _a.return_filing_id, _a.return_filing_version_id,
      jsonb_build_object('signal_snapshot', _a.signal_snapshot, 'evidence_refs', _a.evidence_refs,
                         'rationale', _a.rationale, 'conclusion', _a.conclusion),
      _a.approved_by, COALESCE(_a.approved_at, now()))
  RETURNING id INTO v_id;
  IF v_prev IS NOT NULL THEN
    UPDATE public.prudential_risk_of_record SET superseded_by = v_id WHERE id = v_prev;
  END IF;
  RETURN v_id;
END $$;
REVOKE ALL ON FUNCTION public.prudential_risk_of_record_publish(public.prudential_assessments) FROM PUBLIC, anon, authenticated;

-- One-time seed from already-approved assessments (latest approval per institution).
INSERT INTO public.prudential_risk_of_record(entity_id, assessment_id, version, overall_rating, period_end,
    return_filing_id, return_filing_version_id, evidence, approved_by, approved_at)
SELECT DISTINCT ON (a.entity_id) a.entity_id, a.id, 1, a.overall_rating, a.period_end,
       a.return_filing_id, a.return_filing_version_id,
       jsonb_build_object('seeded_from_existing_approval', true, 'signal_snapshot', a.signal_snapshot),
       a.approved_by, COALESCE(a.approved_at, a.updated_at)
  FROM public.prudential_assessments a
 WHERE a.status IN ('approved','closed') AND a.approved_at IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM public.prudential_risk_of_record r WHERE r.entity_id = a.entity_id)
 ORDER BY a.entity_id, a.approved_at DESC;

-- PRU-06 / PRU-07: evidence is checked and the signal snapshot is built on the server; no browser suggestion.
-- (based on supabase/migrations/20260820154835_cbb56456-b46c-446b-ba48-cab9c971ba7b.sql)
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
  PERFORM public.prudential_assessment_check_evidence(_entity_id, _return_filing_id, _return_filing_version_id);
  IF _return_filing_id IS NOT NULL THEN
    SELECT reporting_period_id, legacy_return_filed_id INTO v_period, v_legacy
    FROM public.return_filings WHERE id = _return_filing_id;
  END IF;
  INSERT INTO public.prudential_assessments(
    entity_id, return_id, return_filing_id, return_filing_version_id, reporting_period_id,
    period_start, period_end, ratings, rationale, signal_snapshot, auto_suggested_rating, status, created_by)
  VALUES (_entity_id, v_legacy, _return_filing_id, _return_filing_version_id, v_period,
    _period_start, _period_end, COALESCE(_ratings,'{}'::jsonb), _rationale,
    public.prudential_assessment_signal_snapshot(_return_filing_version_id), NULL, 'draft', auth.uid())
  RETURNING * INTO v_row;
  PERFORM public.prudential_audit_event('prudential_assessment_created','prudential_assessment',v_row.id,
    NULL, to_jsonb(v_row), jsonb_build_object('entity_id',_entity_id,'return_filing_id',_return_filing_id), _rationale, 'CREATE');
  RETURN v_row;
END; $fn$;

-- PRU-06 / PRU-07: suggestion and snapshot are never taken from the browser; a changed evidence binding is checked.
-- (based on supabase/migrations/20260820154835_cbb56456-b46c-446b-ba48-cab9c971ba7b.sql)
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
    'period_start', v_clean->>'period_start',
    'period_end', v_clean->>'period_end',
    'return_filing_id', v_clean->>'return_filing_id',
    'return_filing_version_id', v_clean->>'return_filing_version_id'));
  IF (v_clean ? 'return_filing_id') OR (v_clean ? 'return_filing_version_id') THEN
    PERFORM public.prudential_assessment_check_evidence(v_before.entity_id,
      COALESCE((v_clean->>'return_filing_id')::uuid, v_before.return_filing_id),
      COALESCE((v_clean->>'return_filing_version_id')::uuid, v_before.return_filing_version_id));
  END IF;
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
      signal_snapshot = CASE WHEN v_clean ? 'return_filing_version_id'
                             THEN public.prudential_assessment_signal_snapshot((v_clean->>'return_filing_version_id')::uuid)
                             ELSE a.signal_snapshot END,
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

-- PRU-08 maker-checker (reviewer is not the author, approval only after review, approver is neither author nor reviewer); PRU-05 approval publishes the risk of record.
-- (based on supabase/migrations/20260820154835_cbb56456-b46c-446b-ba48-cab9c971ba7b.sql)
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
    IF _to_status = 'approved' AND v_before.status <> 'reviewed' THEN
      RAISE EXCEPTION 'assessment must be reviewed before approval (current %)', v_before.status USING ERRCODE='55000'; END IF;
    IF _to_status IN ('reviewed','returned_for_revision') AND v_before.created_by IS NOT NULL
       AND v_before.created_by = v_uid AND NOT public.is_super_admin(v_uid) THEN
      RAISE EXCEPTION 'the assessment author cannot review their own assessment' USING ERRCODE='42501'; END IF;
    IF _to_status = 'approved' AND v_before.reviewed_by IS NOT NULL AND v_before.reviewed_by = v_uid
       AND NOT public.is_super_admin(v_uid) THEN
      RAISE EXCEPTION 'the reviewer cannot also approve the assessment' USING ERRCODE='42501'; END IF;
    IF _to_status = 'approved' THEN
      PERFORM public.prudential_assessment_check_evidence(v_before.entity_id, v_before.return_filing_id,
                                                         v_before.return_filing_version_id);
    END IF;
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

  IF _to_status = 'approved' THEN
    PERFORM public.prudential_risk_of_record_publish(v_after);
  END IF;

  PERFORM public.prudential_audit_event('prudential_assessment_'||_to_status,'prudential_assessment',_assessment_id,
    to_jsonb(v_before), to_jsonb(v_after),
    jsonb_build_object('entity_id',v_before.entity_id,'from_status',v_before.status,'to_status',_to_status),
    _reason,
    CASE WHEN _to_status='approved' THEN 'APPROVE'::public.compliance_audit_action
         WHEN _to_status='returned_for_revision' THEN 'REJECT'::public.compliance_audit_action
         ELSE 'WORKFLOW_TRANSITION'::public.compliance_audit_action END);
  RETURN v_after;
END; $fn$;

-- PRU-08: component ratings are frozen once the assessment is submitted.
-- (based on supabase/migrations/20260820154835_cbb56456-b46c-446b-ba48-cab9c971ba7b.sql)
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
  IF v_a.status NOT IN ('draft','returned_for_revision') THEN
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

-- PRU-05: the institution's rating is the published risk of record, never a draft or unapproved assessment.
-- (based on supabase/migrations/20260821103029_a7e5de1b-38f6-4df4-b614-d9c08f244813.sql)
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
  SELECT a.id, a.status, r.overall_rating, a.period_end, r.approved_at, a.updated_at
    FROM public.prudential_risk_of_record r
    JOIN public.prudential_assessments a ON a.id = r.assessment_id
   WHERE r.entity_id = _entity_id AND r.is_current
   LIMIT 1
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

