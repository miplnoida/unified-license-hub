CREATE OR REPLACE FUNCTION public.prudential_assessment_transition(_assessment_id uuid, _to_status text, _reason text DEFAULT NULL::text)
 RETURNS prudential_assessments
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_before public.prudential_assessments; v_after public.prudential_assessments; v_uid uuid := auth.uid();
  v_bind jsonb; v_version uuid; v_snapshot jsonb; v_f public.return_filings; v_is_author boolean;
BEGIN
  SELECT * INTO v_before FROM public.prudential_assessments WHERE id = _assessment_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'assessment % not found', _assessment_id USING ERRCODE='P0002'; END IF;
  IF _to_status NOT IN ('submitted','reviewed','returned_for_revision','approved','closed') THEN
    RAISE EXCEPTION 'unsupported assessment transition target %', _to_status USING ERRCODE='22023';
  END IF;

  v_version := v_before.return_filing_version_id;
  v_snapshot := v_before.signal_snapshot;

  IF _to_status = 'submitted' THEN
    PERFORM public.prudential_enforce('record_camels_assessment', v_before.entity_id);
    IF v_before.status NOT IN ('draft','returned_for_revision') THEN
      RAISE EXCEPTION 'cannot submit assessment in status %', v_before.status USING ERRCODE='55000'; END IF;
    -- Completeness is decided here, not only on the screen: every configured component rated and a rationale recorded.
    IF cardinality(coalesce(public.prudential_assessment_finalisation_gaps(_assessment_id), ARRAY[]::text[])) > 0 THEN
      RAISE EXCEPTION 'ASSESSMENT_INCOMPLETE: record a rating for every component before submitting (missing: %)',
        array_to_string(public.prudential_assessment_finalisation_gaps(_assessment_id), ', ') USING ERRCODE='55000'; END IF;
    IF coalesce(btrim(v_before.rationale), '') = '' THEN
      RAISE EXCEPTION 'ASSESSMENT_INCOMPLETE: record the assessment rationale before submitting' USING ERRCODE='55000'; END IF;
    -- The evidence snapshot is built by the server and frozen here.
    IF v_before.return_filing_id IS NOT NULL THEN
      v_bind := public.prudential_assessment_filing_bind_check(v_before.entity_id, v_before.return_filing_id);
      v_version := (v_bind->>'version_id')::uuid;
      v_snapshot := public.prudential_assessment_signal_snapshot_build(v_before.return_filing_id, v_version);
    ELSE
      v_snapshot := jsonb_build_object('built_by','server','built_at',now(),
                                       'metrics','[]'::jsonb,'breaches','[]'::jsonb,'stress_events','[]'::jsonb);
    END IF;
  ELSE
    PERFORM public.prudential_enforce('workflow_action', v_before.entity_id);
    v_is_author := public.prudential_assessment_is_author(_assessment_id, v_uid);

    IF _to_status = 'reviewed' AND v_before.status <> 'submitted' THEN
      RAISE EXCEPTION 'assessment must be submitted before review (current %)', v_before.status USING ERRCODE='55000'; END IF;
    IF _to_status = 'returned_for_revision' AND v_before.status NOT IN ('submitted','reviewed') THEN
      RAISE EXCEPTION 'only a submitted or reviewed assessment can be returned (current %)', v_before.status USING ERRCODE='55000'; END IF;
    IF _to_status = 'approved' AND v_before.status <> 'reviewed' THEN
      RAISE EXCEPTION 'APPROVAL_REQUIRES_REVIEW: the assessment must be reviewed before approval (current %)', v_before.status USING ERRCODE='55000'; END IF;
    IF _to_status = 'closed' AND v_before.status <> 'approved' THEN
      RAISE EXCEPTION 'only approved assessments can be closed (current %)', v_before.status USING ERRCODE='55000'; END IF;

    IF _to_status IN ('reviewed','returned_for_revision') AND v_is_author THEN
      RAISE EXCEPTION 'REVIEWER_IS_AUTHOR: a person who prepared this assessment cannot review or return it' USING ERRCODE='42501'; END IF;

    IF _to_status = 'approved' THEN
      IF v_is_author THEN
        RAISE EXCEPTION 'APPROVER_IS_AUTHOR: a person who prepared this assessment cannot approve it' USING ERRCODE='42501'; END IF;
      IF v_before.reviewed_by IS NULL OR v_before.reviewed_by = v_uid THEN
        RAISE EXCEPTION 'APPROVER_IS_REVIEWER: approval must come from someone other than the reviewer' USING ERRCODE='42501'; END IF;
      IF v_before.return_filing_id IS NULL THEN
        IF NOT v_before.no_filing_relied_on OR length(btrim(COALESCE(v_before.no_filing_reason,''))) < 10 THEN
          RAISE EXCEPTION 'FILING_REQUIRED: link an accepted filing of the institution, or return the assessment so the author can record why no filing was relied on' USING ERRCODE='55000'; END IF;
      ELSE
        SELECT * INTO v_f FROM public.return_filings WHERE id = v_before.return_filing_id;
        IF v_f.entity_id IS DISTINCT FROM v_before.entity_id THEN
          RAISE EXCEPTION 'FILING_NOT_OWNED: the linked filing belongs to another institution' USING ERRCODE='42501'; END IF;
        IF v_f.accepted_version_id IS NULL OR v_f.accepted_version_id IS DISTINCT FROM v_before.return_filing_version_id THEN
          RAISE EXCEPTION 'FILING_VERSION_NOT_ACCEPTED: the linked filing version is not the accepted version; return the assessment so the link can be refreshed' USING ERRCODE='55000'; END IF;
      END IF;
    END IF;
  END IF;

  IF _to_status IN ('returned_for_revision','approved','closed') THEN
    PERFORM public.prudential_require_rationale(_reason, 10, 'decision rationale');
  END IF;

  UPDATE public.prudential_assessments a
  SET status = _to_status,
      submitted_at = CASE WHEN _to_status='submitted' THEN now() ELSE a.submitted_at END,
      return_filing_version_id = v_version,
      signal_snapshot = v_snapshot,
      reviewed_at = CASE WHEN v_before.status='submitted' AND _to_status IN ('reviewed','returned_for_revision') THEN now() ELSE a.reviewed_at END,
      reviewed_by = CASE WHEN v_before.status='submitted' AND _to_status IN ('reviewed','returned_for_revision') THEN v_uid ELSE a.reviewed_by END,
      approved_at = CASE WHEN _to_status='approved' THEN now() ELSE a.approved_at END,
      approved_by = CASE WHEN _to_status='approved' THEN v_uid ELSE a.approved_by END,
      closed_at = CASE WHEN _to_status='closed' THEN now() ELSE a.closed_at END,
      review_notes = COALESCE(_reason, a.review_notes),
      updated_at = now()
  WHERE a.id = _assessment_id
  RETURNING * INTO v_after;

  IF _to_status = 'approved' THEN
    PERFORM public.prudential_risk_of_record_publish(_assessment_id);
  END IF;

  PERFORM public.prudential_audit_event('prudential_assessment_'||_to_status,'prudential_assessment',_assessment_id,
    to_jsonb(v_before), to_jsonb(v_after),
    jsonb_build_object('entity_id',v_before.entity_id,'from_status',v_before.status,'to_status',_to_status),
    _reason,
    CASE WHEN _to_status='approved' THEN 'APPROVE'::public.compliance_audit_action
         WHEN _to_status='returned_for_revision' THEN 'REJECT'::public.compliance_audit_action
         ELSE 'WORKFLOW_TRANSITION'::public.compliance_audit_action END);
  RETURN v_after;
END; $function$;
