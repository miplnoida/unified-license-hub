CREATE OR REPLACE FUNCTION public.supervisory_plan_lifecycle(_plan_id uuid, _to_status text, _rationale text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _row public.supervisory_plan; _allowed boolean;
BEGIN
  IF _to_status = 'APPROVED' THEN
    _uid := public.supervisory_spine_require(ARRAY['supervisory_spine.approve',
      'prudential_supervision.workflow_action','market_conduct.approve','aml_supervision.approve']);
  ELSE
    _uid := public.supervisory_spine_require(ARRAY['supervisory_spine.submit','aml_supervision.submit','supervisory_spine.edit',
      'supervisory_spine.create','prudential_supervision.record_camels_assessment',
      'market_conduct.run_conduct_analytics','aml_supervision.approve']);
  END IF;

  SELECT * INTO _row FROM public.supervisory_plan WHERE id = _plan_id;
  IF _row.id IS NULL THEN RAISE EXCEPTION 'not_found: plan' USING ERRCODE = '22023'; END IF;
  IF length(btrim(COALESCE(_rationale,''))) < 10 THEN
    RAISE EXCEPTION 'a rationale of at least 10 characters is required' USING ERRCODE = '22023'; END IF;
  IF _to_status NOT IN ('SUBMITTED','APPROVED','ACTIVE','COMPLETED','CANCELLED','DRAFT') THEN
    RAISE EXCEPTION 'unsupported_status: %', _to_status USING ERRCODE = '22023'; END IF;
  _allowed := CASE _row.status
    WHEN 'DRAFT' THEN _to_status IN ('SUBMITTED','CANCELLED')
    WHEN 'SUBMITTED' THEN _to_status IN ('APPROVED','DRAFT','CANCELLED')
    WHEN 'APPROVED' THEN _to_status IN ('ACTIVE','CANCELLED')
    WHEN 'ACTIVE' THEN _to_status IN ('COMPLETED','CANCELLED')
    ELSE false END;
  IF NOT _allowed THEN
    RAISE EXCEPTION 'transition_not_permitted: % -> %', _row.status, _to_status USING ERRCODE = '22023'; END IF;
  IF _to_status IN ('SUBMITTED','APPROVED','ACTIVE')
     AND COALESCE(btrim(COALESCE(_row.objective,'')),'') = '' THEN
    RAISE EXCEPTION 'objective_required: the supervisory objective must be recorded' USING ERRCODE = '22023'; END IF;
  IF _to_status = 'APPROVED' AND NOT public.is_super_admin(_uid)
     AND (_row.submitted_by = _uid OR _row.created_by = _uid) THEN
    RAISE EXCEPTION 'not_authorized: the officer who prepared or submitted the plan cannot approve it'
      USING ERRCODE = '42501'; END IF;

  UPDATE public.supervisory_plan
     SET status = _to_status,
         submitted_by = CASE WHEN _to_status='SUBMITTED' THEN _uid ELSE submitted_by END,
         submitted_at = CASE WHEN _to_status='SUBMITTED' THEN now() ELSE submitted_at END,
         approved_by = CASE WHEN _to_status='APPROVED' THEN _uid ELSE approved_by END,
         approved_at = CASE WHEN _to_status='APPROVED' THEN now() ELSE approved_at END,
         approval_rationale = CASE WHEN _to_status='APPROVED' THEN btrim(_rationale) ELSE approval_rationale END,
         activated_at = CASE WHEN _to_status='ACTIVE' THEN now() ELSE activated_at END,
         completed_at = CASE WHEN _to_status IN ('COMPLETED','CANCELLED') THEN now() ELSE completed_at END,
         outcome_summary = CASE WHEN _to_status IN ('COMPLETED','CANCELLED') THEN btrim(_rationale) ELSE outcome_summary END,
         updated_at = now()
   WHERE id = _plan_id;

  INSERT INTO public.supervisory_plan_event(plan_id, event_type, from_status, to_status, rationale, actor_id)
  VALUES (_plan_id, CASE WHEN _to_status='APPROVED' THEN 'APPROVAL' ELSE 'STATUS_CHANGE' END,
    _row.status, _to_status, btrim(_rationale), _uid);

  IF _row.attention_id IS NOT NULL AND _to_status = 'ACTIVE' THEN
    UPDATE public.supervisory_attention
       SET status = CASE WHEN status IN ('OPEN','PRIORITISED','PLANNED') THEN 'IN_PROGRESS' ELSE status END,
           updated_at = now()
     WHERE id = _row.attention_id;
  END IF;

  PERFORM public.log_compliance_audit(
    CASE WHEN _to_status='APPROVED' THEN 'APPROVE' ELSE 'WORKFLOW_TRANSITION' END,
    'supervisory_plan', _plan_id, jsonb_build_object('status',_row.status),
    jsonb_build_object('status',_to_status),
    'Supervisory plan ' || _row.reference || ': ' || _row.status || ' -> ' || _to_status);

  RETURN jsonb_build_object('id',_plan_id,'reference',_row.reference,
    'from_status',_row.status,'to_status',_to_status);
END $function$

