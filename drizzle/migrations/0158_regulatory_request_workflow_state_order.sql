CREATE OR REPLACE FUNCTION public.regulatory_request_transition(_request_id uuid, _action text, _notes text DEFAULT NULL::text, _assignee uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_req record; v_evt text;
BEGIN
  SELECT * INTO v_req FROM public.regulatory_requests WHERE id = _request_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Regulatory request not found'; END IF;

  IF _action = 'submit' THEN
    PERFORM public.wb_require('regulatory_requests','create', v_req.entity_id, 'start_regulatory_request');
    IF v_req.status <> 'DRAFT' THEN RAISE EXCEPTION 'Only draft requests can be submitted'; END IF;
    UPDATE public.regulatory_requests SET status='SUBMITTED', submitted_by=auth.uid(), submitted_at=now(),
      updated_at=now() WHERE id=_request_id;
    v_evt := 'regulatory_request.submitted';
  ELSIF _action = 'assign' THEN
    PERFORM public.wb_require('regulatory_requests','assign');
    IF v_req.status NOT IN ('SUBMITTED','UNDER_REVIEW') THEN
      RAISE EXCEPTION 'Only submitted requests can be assigned (status %)', v_req.status;
    END IF;
    UPDATE public.regulatory_requests SET assigned_to=_assignee, assigned_by=auth.uid(), assigned_at=now(),
      status = CASE WHEN status='SUBMITTED' THEN 'UNDER_REVIEW' ELSE status END, updated_at=now()
     WHERE id=_request_id;
    v_evt := NULL;
  ELSIF _action = 'review' THEN
    PERFORM public.wb_require('regulatory_requests','review');
    IF v_req.status NOT IN ('SUBMITTED','UNDER_REVIEW') THEN
      RAISE EXCEPTION 'Only submitted requests can be reviewed (status %)', v_req.status;
    END IF;
    UPDATE public.regulatory_requests SET status='UNDER_REVIEW', updated_at=now() WHERE id=_request_id;
    v_evt := NULL;
  ELSIF _action = 'approve' THEN
    PERFORM public.wb_require('regulatory_requests','approve');
    IF v_req.status <> 'UNDER_REVIEW' THEN
      RAISE EXCEPTION 'Only requests under review can be approved (status %)', v_req.status;
    END IF;
    UPDATE public.regulatory_requests SET status='APPROVED', decided_by=auth.uid(), decided_at=now(),
      decision_rationale=_notes, updated_at=now() WHERE id=_request_id;
    v_evt := 'regulatory_request.approved';
  ELSIF _action = 'reject' THEN
    PERFORM public.wb_require('regulatory_requests','reject');
    IF v_req.status NOT IN ('SUBMITTED','UNDER_REVIEW') THEN
      RAISE EXCEPTION 'Only submitted requests can be rejected (status %)', v_req.status;
    END IF;
    UPDATE public.regulatory_requests SET status='REJECTED', decided_by=auth.uid(), decided_at=now(),
      decision_rationale=_notes, updated_at=now() WHERE id=_request_id;
    v_evt := 'regulatory_request.rejected';
  ELSIF _action = 'close' THEN
    PERFORM public.wb_require('regulatory_requests','close');
    IF v_req.status <> 'APPROVED' THEN
      RAISE EXCEPTION 'Only approved requests can be closed (status %)', v_req.status;
    END IF;
    UPDATE public.regulatory_requests SET status='CLOSED', closed_by=auth.uid(), closed_at=now(),
      updated_at=now() WHERE id=_request_id;
    v_evt := 'regulatory_request.closed';
  ELSE
    RAISE EXCEPTION 'Unknown action %', _action;
  END IF;

  IF v_evt IS NOT NULL THEN
    PERFORM public.create_audit_log(auth.uid(), v_evt, 'regulatory_request', _request_id::text, NULL,
      jsonb_build_object('entity_id',v_req.entity_id,'notes',_notes), NULL);
  END IF;
  RETURN jsonb_build_object('success',true,'request_id',_request_id,'action',_action);
END $function$;