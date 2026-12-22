CREATE OR REPLACE FUNCTION public.supervisory_assessment_transition(_assessment_id uuid, _to_status text, _rationale text DEFAULT NULL::text, _residual_rating text DEFAULT NULL::text, _next_review_date date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _a public.supervisory_assessment; _allowed boolean; _residual text;
BEGIN
  IF _to_status IN ('approved','reviewed','returned_for_revision','closed') THEN
    _uid := public.supervisory_spine_require(ARRAY['supervisory_spine.approve','supervisory_spine.review',
      'prudential_supervision.workflow_action','market_conduct.approve','aml_supervision.approve']);
  ELSE
    _uid := public.supervisory_spine_require(ARRAY['supervisory_spine.submit','aml_supervision.submit','supervisory_spine.edit',
      'supervisory_spine.create','prudential_supervision.record_camels_assessment',
      'market_conduct.run_conduct_analytics','aml_supervision.approve']);
  END IF;

  SELECT * INTO _a FROM public.supervisory_assessment WHERE id = _assessment_id;
  IF _a.id IS NULL THEN RAISE EXCEPTION 'not_found: assessment' USING ERRCODE = '22023'; END IF;
  -- AML-CLOSE-04: an AML/CFT rating is never supplied by the caller; approval runs only through
  -- supervisory_assessment_approve, which binds the submitted calculation run and any approved override.
  IF _a.domain_code = 'AML_CFT' THEN
    IF _residual_rating IS NOT NULL THEN
      RAISE EXCEPTION 'client_rating_refused: an AML/CFT residual rating is derived by the server from the calculation run and cannot be supplied'
        USING ERRCODE = '42501';
    END IF;
    IF _to_status = 'approved' THEN
      RAISE EXCEPTION 'governed_approval_required: AML/CFT assessments are approved only through the governed review approval, which uses the calculated result'
        USING ERRCODE = '42501';
    END IF;
  END IF;
  PERFORM public.supervisory_entity_scope_check(_uid, _a.entity_id);

  -- DEF-M11-10: AML/CFT submissions always go through the governed review submission,
  -- so every submission opens a review round whichever screen control is used.
  IF _a.domain_code = 'AML_CFT' AND _to_status = 'submitted' THEN
    RETURN public.supervisory_assessment_submit_for_review(_assessment_id, _rationale);
  END IF;

  IF _to_status NOT IN ('submitted','reviewed','returned_for_revision','approved','closed') THEN
    RAISE EXCEPTION 'unsupported_status: %', _to_status USING ERRCODE = '22023'; END IF;
  _allowed := CASE _a.status
    WHEN 'draft' THEN _to_status = 'submitted'
    WHEN 'returned_for_revision' THEN _to_status = 'submitted'
    WHEN 'submitted' THEN _to_status IN ('reviewed','returned_for_revision','approved')
    WHEN 'reviewed' THEN _to_status IN ('approved','returned_for_revision')
    WHEN 'approved' THEN _to_status = 'closed'
    ELSE false END;
  IF NOT _allowed THEN
    RAISE EXCEPTION 'transition_not_permitted: % -> %', _a.status, _to_status USING ERRCODE = '22023'; END IF;
  IF _to_status IN ('approved','returned_for_revision','closed')
     AND length(btrim(COALESCE(_rationale,''))) < 10 THEN
    RAISE EXCEPTION 'a decision rationale of at least 10 characters is required' USING ERRCODE = '22023'; END IF;
  IF _to_status = 'approved' AND NOT public.is_super_admin(_uid)
     AND (_a.created_by = _uid OR _a.submitted_by = _uid) THEN
    RAISE EXCEPTION 'not_authorized: the officer who prepared or submitted the assessment cannot approve it'
      USING ERRCODE = '42501'; END IF;

  _residual := COALESCE(_residual_rating, _a.residual_rating);

  UPDATE public.supervisory_assessment
     SET status = _to_status,
         residual_rating = _residual,
         next_review_date = COALESCE(_next_review_date, next_review_date),
         submitted_by = CASE WHEN _to_status='submitted' THEN _uid ELSE submitted_by END,
         submitted_at = CASE WHEN _to_status='submitted' THEN now() ELSE submitted_at END,
         reviewed_by = CASE WHEN _to_status IN ('reviewed','returned_for_revision') THEN _uid ELSE reviewed_by END,
         reviewed_at = CASE WHEN _to_status IN ('reviewed','returned_for_revision') THEN now() ELSE reviewed_at END,
         approved_by = CASE WHEN _to_status='approved' THEN _uid ELSE approved_by END,
         approved_at = CASE WHEN _to_status='approved' THEN now() ELSE approved_at END,
         assessment_date = CASE WHEN _to_status='approved' THEN COALESCE(assessment_date, current_date) ELSE assessment_date END,
         closed_at = CASE WHEN _to_status='closed' THEN now() ELSE closed_at END,
         updated_at = now()
   WHERE id = _assessment_id;

  IF _to_status = 'approved' THEN
    -- supersede the prior current assessment for this entity+domain
    UPDATE public.supervisory_assessment
       SET is_current = false,
           status = CASE WHEN status IN ('approved','closed') THEN 'superseded' ELSE status END,
           updated_at = now()
     WHERE entity_id = _a.entity_id AND domain_code = _a.domain_code
       AND id <> _assessment_id AND is_current;
    UPDATE public.supervisory_assessment SET is_current = true WHERE id = _assessment_id;

    -- I-03: the approved human transition is the ONLY writer of authoritative risk state
    PERFORM set_config('app.supervisory_risk_state_writer','assessment_transition', true);
    INSERT INTO public.entity_risk_state(entity_id, domain_code, residual_rating, inherent_rating,
      control_rating, driving_assessment_id, effective_from, last_review_date, next_review_date, updated_by)
    VALUES (_a.entity_id, _a.domain_code, _residual, _a.inherent_rating, _a.control_rating,
      _assessment_id, now(), current_date, COALESCE(_next_review_date, _a.next_review_date), _uid)
    ON CONFLICT (entity_id, domain_code) DO UPDATE
      SET residual_rating = EXCLUDED.residual_rating,
          inherent_rating = EXCLUDED.inherent_rating,
          control_rating = EXCLUDED.control_rating,
          driving_assessment_id = EXCLUDED.driving_assessment_id,
          effective_from = EXCLUDED.effective_from,
          last_review_date = EXCLUDED.last_review_date,
          next_review_date = EXCLUDED.next_review_date,
          updated_by = EXCLUDED.updated_by,
          updated_at = now();
    PERFORM set_config('app.supervisory_risk_state_writer','', true);
  END IF;

  INSERT INTO public.supervisory_assessment_event(assessment_id, event_type, from_status, to_status, rationale, actor_id)
  VALUES (_assessment_id, CASE WHEN _to_status='approved' THEN 'APPROVAL' ELSE 'STATUS_CHANGE' END,
          _a.status, _to_status, btrim(COALESCE(_rationale,'')), _uid);

  PERFORM public.log_compliance_audit(
    CASE WHEN _to_status='approved' THEN 'APPROVE'
         WHEN _to_status='returned_for_revision' THEN 'REJECT'
         ELSE 'WORKFLOW_TRANSITION' END,
    'supervisory_assessment', _assessment_id,
    jsonb_build_object('status',_a.status), jsonb_build_object('status',_to_status),
    'Supervisory assessment ' || _a.reference || ': ' || _a.status || ' -> ' || _to_status);

  RETURN jsonb_build_object('id',_assessment_id,'reference',_a.reference,
    'from_status',_a.status,'to_status',_to_status);
END $function$;
