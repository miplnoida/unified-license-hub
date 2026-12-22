-- Module 09: an officer outside the institution's regulator scope could raise an
-- information request, and was offered review buttons the server then refused.
-- Raising a request now needs the same scope as every other review step, and the
-- filing screen offers an action only when the review command will accept it.
CREATE OR REPLACE FUNCTION public.returns_raise_rfi(_version_id uuid, _message text, _form_template_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v record; v_id uuid;
BEGIN
  PERFORM public.returns_require('review');
  IF COALESCE(length(trim(_message)),0) < 10 THEN
    RAISE EXCEPTION 'Please record a request of at least 10 characters';
  END IF;
  SELECT v2.id, v2.return_filing_id, v2.status, v2.version_number, f.entity_id, f.assigned_reviewer_id
    INTO v FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;
  -- Same regulator scope as every other review step.
  PERFORM public.returns_staff_scope_require('review', v.entity_id, v.assigned_reviewer_id);
  IF v.status NOT IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED') THEN
    RAISE EXCEPTION 'Information can only be requested on a submitted return';
  END IF;

  INSERT INTO public.return_filing_requests(
    return_filing_id, return_filing_version_id, request_kind, form_template_id,
    message, status, created_by)
  VALUES (v.return_filing_id, _version_id, 'RFI', _form_template_id, trim(_message), 'OPEN', auth.uid())
  RETURNING id INTO v_id;

  PERFORM public.create_audit_log('return_filing', v.return_filing_id, 'RETURN_RFI_RAISED',
    jsonb_build_object('request_id', v_id, 'version_id', _version_id));
  PERFORM public.returns_notify('return.rfi_raised', v.return_filing_id,
    jsonb_build_object('request_id', v_id, 'version_id', _version_id, 'message', trim(_message)),
    v_id::text);
  RETURN v_id;
END $function$;

CREATE OR REPLACE FUNCTION public.returns_filing_workflow_state(_filing_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  w record;
  v_blockers jsonb := '[]'::jsonb;
  v_actions jsonb := '[]'::jsonb;
  v_can_review boolean;
  v_can_approve boolean;
  v_instance public.workflow_instances;
  v_ctx jsonb;
  v_workflow jsonb;
  v_steps jsonb;
  v_requires_comments boolean;
  v_next_action text;
  v_next_label text;
  v_next_permission text;
BEGIN
  SELECT * INTO w FROM public.v_return_filing_workflow_state WHERE filing_id = _filing_id;
  IF w.filing_id IS NULL THEN RAISE EXCEPTION 'Filing not found'; END IF;
  IF NOT public.returns_can_view_filing_scope(w.entity_id) THEN
    RAISE EXCEPTION 'Not authorised to view this filing' USING ERRCODE = '42501';
  END IF;

  -- Offer only what the review command will accept: permission and regulator scope.
  v_can_review := public.regulatory_scope_allows(auth.uid(), 'returns_management', 'review',
                    NULL::uuid, NULL::uuid, NULL::uuid, w.entity_id,
                    (SELECT f.assigned_reviewer_id FROM public.return_filings f WHERE f.id = _filing_id));
  v_can_approve := public.regulatory_scope_allows(auth.uid(), 'returns_management', 'approve',
                    NULL::uuid, NULL::uuid, NULL::uuid, w.entity_id,
                    (SELECT f.assigned_reviewer_id FROM public.return_filings f WHERE f.id = _filing_id));
  v_next_action := w.next_action;
  v_next_label := w.next_action_label;
  v_next_permission := w.next_action_permission;

  SELECT * INTO v_instance FROM public.workflow_instances
   WHERE entity_type = 'return_filing' AND entity_id = _filing_id
   ORDER BY created_at DESC LIMIT 1;
  IF v_instance.id IS NOT NULL THEN
    v_ctx := public.returns_workflow_step_context(v_instance.id, auth.uid());
    IF v_ctx->>'current_step' IS NOT NULL THEN
      SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'key', COALESCE(s.value->>'local_id', s.value->>'id'),
        'name', s.value->>'name',
        'step_order', COALESCE((s.value->>'step_order')::int, 0),
        'state', CASE
          WHEN v_instance.status = 'completed' THEN 'COMPLETED'
          WHEN COALESCE((s.value->>'step_order')::int, 0) < (v_ctx->>'current_step_order')::int THEN 'COMPLETED'
          WHEN COALESCE((s.value->>'step_order')::int, 0) = (v_ctx->>'current_step_order')::int
               AND v_instance.status = 'rejected' THEN 'REJECTED'
          WHEN COALESCE((s.value->>'step_order')::int, 0) = (v_ctx->>'current_step_order')::int
               AND v_instance.status = 'paused' THEN 'PAUSED'
          WHEN COALESCE((s.value->>'step_order')::int, 0) = (v_ctx->>'current_step_order')::int THEN 'CURRENT'
          ELSE 'PENDING' END
      ) ORDER BY COALESCE((s.value->>'step_order')::int, 0)), '[]'::jsonb)
        INTO v_steps FROM jsonb_array_elements(v_instance.version_snapshot->'steps') s;

      v_workflow := jsonb_build_object(
        'instance_id', v_instance.id,
        'workflow_id', v_instance.workflow_id,
        'workflow_name', (SELECT wf.name FROM public.approval_workflows wf WHERE wf.id = v_instance.workflow_id),
        'workflow_version_id', v_instance.workflow_version_id,
        'version_number', (SELECT ver.version_number FROM public.approval_workflow_versions ver WHERE ver.id = v_instance.workflow_version_id),
        'instance_status', v_instance.status,
        'current_step_key', v_instance.current_step_key,
        'current_step_name', v_ctx->'current_step'->>'name',
        'current_step_order', v_ctx->>'current_step_order',
        'step_count', v_ctx->>'step_count',
        'steps', COALESCE(v_steps, '[]'::jsonb));

      IF v_instance.status = 'active' AND w.status IN ('SUBMITTED','UNDER_REVIEW') THEN
        v_next_action := 'WORKFLOW_APPROVAL';
        v_next_label := (v_ctx->'current_step'->>'name') || ' — awaiting an authorised approver';
        v_next_permission := CASE WHEN COALESCE((v_ctx->>'is_last')::boolean, false)
                                  THEN 'returns_management.approve' ELSE 'returns_management.review' END;
      END IF;
    END IF;
  END IF;

  IF w.blocking_validation_count > 0 THEN
    v_blockers := v_blockers || jsonb_build_object('code','BLOCKING_VALIDATION',
      'label', w.blocking_validation_count || ' blocking validation finding(s)',
      'detail','The filing cannot be accepted until these findings are cleared or the entity resubmits.',
      'severity','critical');
  END IF;
  IF w.open_request_count > 0 THEN
    v_blockers := v_blockers || jsonb_build_object('code','OPEN_REQUEST',
      'label', w.open_request_count || ' open information request(s)',
      'detail','Awaiting a response from the regulated entity.','severity','warning');
  END IF;
  IF w.status IN ('DRAFT','CORRECTION_REQUESTED') AND w.incomplete_required_forms > 0 THEN
    v_blockers := v_blockers || jsonb_build_object('code','INCOMPLETE_FORMS',
      'label', w.incomplete_required_forms || ' required form(s) incomplete',
      'detail','The entity must complete every required form before submission.','severity','warning');
  END IF;
  IF w.status IN ('DRAFT','CORRECTION_REQUESTED') AND w.requires_declaration
     AND w.declaration_accepted_at IS NULL THEN
    v_blockers := v_blockers || jsonb_build_object('code','DECLARATION_OUTSTANDING',
      'label','Filer declaration not accepted',
      'detail','This return requires the filer declaration before submission.','severity','warning');
  END IF;

  IF v_instance.id IS NOT NULL AND v_ctx->>'current_step' IS NOT NULL
     AND v_instance.status = 'active' AND w.status IN ('SUBMITTED','UNDER_REVIEW') THEN
    IF (v_can_review OR v_can_approve) THEN
      v_actions := v_actions || jsonb_build_object('code','VALIDATE','label','Re-run validation','variant','outline');
    END IF;

    IF COALESCE((v_ctx->>'can_act')::boolean, false) THEN
      IF (v_ctx->'allowed_actions' ? 'approve')
         AND ((COALESCE((v_ctx->>'is_last')::boolean, false) AND v_can_approve)
              OR (NOT COALESCE((v_ctx->>'is_last')::boolean, false) AND (v_can_review OR v_can_approve)))
         AND w.blocking_validation_count = 0 AND w.open_request_count = 0 THEN
        SELECT COALESCE(bool_or(COALESCE((a.value->>'require_comments')::boolean, false)), false)
          INTO v_requires_comments
          FROM jsonb_array_elements(COALESCE(v_ctx->'current_step'->'actions', '[]'::jsonb)) a
         WHERE a.value->>'action_type' = 'approve';
        v_actions := v_actions || jsonb_build_object(
          'code','APPROVE_STEP',
          'label', CASE WHEN COALESCE((v_ctx->>'is_last')::boolean, false)
                        THEN 'Approve ' || (v_ctx->'current_step'->>'name') || ' & accept filing'
                        ELSE 'Approve ' || (v_ctx->'current_step'->>'name') END,
          'variant','primary', 'requires_reason', COALESCE(v_requires_comments, false));
      END IF;
      IF (v_ctx->'allowed_actions' ? 'reject') AND v_can_approve THEN
        v_actions := v_actions || jsonb_build_object('code','REJECT','label','Reject filing','variant','destructive','requires_reason',true);
      END IF;
      IF (v_ctx->'allowed_actions' ? 'request_resubmission') AND v_can_review THEN
        v_actions := v_actions || jsonb_build_object('code','REQUEST_CORRECTION','label','Request correction','variant','outline','requires_reason',true);
      END IF;
      IF (v_ctx->'allowed_actions' ? 'send_back') AND v_ctx->'previous_step' IS NOT NULL AND v_can_review THEN
        SELECT COALESCE(bool_or(COALESCE((a.value->>'require_comments')::boolean, false)), false)
          INTO v_requires_comments
          FROM jsonb_array_elements(COALESCE(v_ctx->'current_step'->'actions', '[]'::jsonb)) a
         WHERE a.value->>'action_type' = 'send_back';
        v_actions := v_actions || jsonb_build_object('code','SEND_BACK',
          'label','Send back to ' || (v_ctx->'previous_step'->>'name'), 'variant','outline',
          'requires_reason', COALESCE(v_requires_comments, false));
      END IF;
      IF (v_ctx->'allowed_actions' ? 'escalate') AND v_ctx->'next_step' IS NOT NULL
         AND (v_can_review OR v_can_approve) AND w.blocking_validation_count = 0 AND w.open_request_count = 0 THEN
        v_actions := v_actions || jsonb_build_object('code','ESCALATE',
          'label','Escalate to ' || (v_ctx->'next_step'->>'name'), 'variant','outline');
      END IF;
    END IF;
  ELSE
    IF w.status = 'SUBMITTED' AND v_can_review THEN
      v_actions := v_actions || jsonb_build_object('code','START_REVIEW','label','Start regulatory review','variant','primary');
    END IF;
    IF w.status IN ('SUBMITTED','UNDER_REVIEW') AND (v_can_review OR v_can_approve) THEN
      v_actions := v_actions || jsonb_build_object('code','VALIDATE','label','Re-run validation','variant','outline');
    END IF;
    IF w.status IN ('SUBMITTED','UNDER_REVIEW') AND v_can_review THEN
      v_actions := v_actions || jsonb_build_object('code','REQUEST_CORRECTION','label','Request correction','variant','outline','requires_reason',true);
    END IF;
    IF w.status IN ('SUBMITTED','UNDER_REVIEW') AND v_can_approve THEN
      IF w.blocking_validation_count = 0 THEN
        v_actions := v_actions || jsonb_build_object('code','ACCEPT','label','Accept filing','variant','primary');
      END IF;
      v_actions := v_actions || jsonb_build_object('code','REJECT','label','Reject filing','variant','destructive','requires_reason',true);
    END IF;
  END IF;

  IF v_can_review THEN
    v_actions := v_actions || jsonb_build_object('code','ASSIGN','label','Assign owner','variant','outline');
  END IF;

  RETURN jsonb_build_object(
    'filing_id', w.filing_id,
    'stage', w.stage, 'stage_label', w.stage_label,
    'status', w.status, 'status_label', w.status_label,
    'waiting_on', w.waiting_on,
    'owner_user_id', w.owner_user_id, 'owner_name', w.owner_name, 'team', w.team,
    'priority', w.priority, 'priority_reason', w.priority_reason,
    'sla_due_at', w.sla_due_at, 'sla_state', w.sla_state,
    'due_date', w.due_date, 'is_overdue', w.is_overdue, 'days_late', w.days_late,
    'last_activity_at', w.last_activity_at,
    'current_version_id', w.current_version_id,
    'current_version_number', w.current_version_number,
    'accepted_version_id', w.accepted_version_id,
    'blocker_count', w.blocker_count,
    'blockers', v_blockers,
    'available_actions', v_actions,
    'next_action', v_next_action,
    'next_action_label', v_next_label,
    'next_action_href', w.next_action_href,
    'next_action_permission', v_next_permission,
    'workflow', v_workflow,
    'completed', jsonb_build_object(
      'submitted_at', w.submitted_at, 'accepted_at', w.accepted_at, 'rejected_at', w.rejected_at,
      'required_forms_complete', (w.incomplete_required_forms = 0),
      'declaration_accepted_at', w.declaration_accepted_at)
  );
END $function$;
