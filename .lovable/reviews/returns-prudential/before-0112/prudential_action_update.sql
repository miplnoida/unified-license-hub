CREATE OR REPLACE FUNCTION public.prudential_action_update(_action_id uuid, _patch jsonb DEFAULT '{}'::jsonb, _reason text DEFAULT NULL::text)
 RETURNS prudential_actions
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before public.prudential_actions; v_after public.prudential_actions;
        v_to text; v_uid uuid := auth.uid(); v_check jsonb;
BEGIN
  SELECT * INTO v_before FROM public.prudential_actions WHERE id = _action_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'supervisory action % not found', _action_id USING ERRCODE='P0002'; END IF;
  v_to := NULLIF(_patch->>'status','');

  IF v_to IS NULL THEN
    PERFORM public.prudential_enforce('edit', v_before.entity_id);
  ELSIF v_to IN ('completed','waived','cancelled') THEN
    IF v_uid IS NULL THEN
      RAISE EXCEPTION 'authentication required for prudential_supervision.manage_remediation' USING ERRCODE = '42501';
    END IF;
    -- PRU-11: the single closure rule.
    v_check := public.prudential_action_close_check(_action_id, v_to, v_uid, false);
    IF v_check ? 'error' THEN
      RAISE EXCEPTION '%', v_check->>'error'
        USING ERRCODE = CASE v_check->>'code'
                          WHEN 'CLOSED' THEN '55000'
                          WHEN 'EVIDENCE_NOT_ACCEPTED' THEN '22023'
                          ELSE '42501' END;
    END IF;
  ELSE
    PERFORM public.prudential_enforce('workflow_action', v_before.entity_id);
  END IF;

  IF v_before.status IN ('completed','waived','cancelled') THEN
    RAISE EXCEPTION 'supervisory action % is already closed (%)', _action_id, v_before.status USING ERRCODE='55000';
  END IF;
  IF v_to IS NOT NULL AND v_to NOT IN ('open','in_progress','awaiting_evidence','awaiting_review','completed','overdue','breached','waived','cancelled') THEN
    RAISE EXCEPTION 'unsupported supervisory action status %', v_to USING ERRCODE = '22023';
  END IF;
  IF v_to IN ('completed','waived','cancelled') THEN
    PERFORM public.prudential_require_rationale(_reason, 10, 'closure rationale');
  END IF;

  UPDATE public.prudential_actions a
  SET status = COALESCE(v_to, a.status),
      title = COALESCE(_patch->>'title', a.title),
      description = COALESCE(_patch->>'description', a.description),
      severity = COALESCE(_patch->>'severity', a.severity),
      due_date = COALESCE((_patch->>'due_date')::date, a.due_date),
      assigned_to = COALESCE((_patch->>'assigned_to')::uuid, a.assigned_to),
      entity_contact = COALESCE(_patch->>'entity_contact', a.entity_contact),
      response_due_at = COALESCE((_patch->>'response_due_at')::timestamptz, a.response_due_at),
      progress_percent = COALESCE((_patch->>'progress_percent')::int, a.progress_percent),
      review_status = COALESCE(_patch->>'review_status', a.review_status),
      review_notes = COALESCE(_patch->>'review_notes', a.review_notes),
      reviewed_by = CASE WHEN _patch ? 'review_status' THEN v_uid ELSE a.reviewed_by END,
      reviewed_at = CASE WHEN _patch ? 'review_status' THEN now() ELSE a.reviewed_at END,
      completion_notes = CASE WHEN v_to='completed' THEN _reason ELSE a.completion_notes END,
      waiver_reason = CASE WHEN v_to='waived' THEN _reason ELSE a.waiver_reason END,
      cancellation_reason = CASE WHEN v_to='cancelled' THEN _reason ELSE a.cancellation_reason END,
      closed_at = CASE WHEN v_to IN ('completed','waived','cancelled') THEN now() ELSE a.closed_at END,
      closed_by = CASE WHEN v_to IN ('completed','waived','cancelled') THEN v_uid ELSE a.closed_by END,
      updated_at = now()
  WHERE a.id = _action_id
  RETURNING * INTO v_after;

  PERFORM public.prudential_audit_event(
    COALESCE('prudential_action_'||v_to,'prudential_action_updated'),'prudential_action',_action_id,
    to_jsonb(v_before), to_jsonb(v_after),
    jsonb_build_object('entity_id',v_before.entity_id,'from_status',v_before.status,'to_status',v_after.status),
    _reason, 'UPDATE');
  RETURN v_after;
END; $function$

