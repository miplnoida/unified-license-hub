-- Rollback for migrations 0122 and 0123.
-- Safety: refuse while any canonical filing workflow instance exists, because
-- restoring the fixed commands would otherwise strand an in-flight level run.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM public.workflow_instances WHERE entity_type = 'return_filing') THEN
    RAISE EXCEPTION 'Rollback refused: canonical Return Workflow instances exist and must remain governed';
  END IF;
END $$;

CREATE OR REPLACE FUNCTION public.returns_submit_filing(_version_id uuid, _declaration_accepted boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v record; d record; v_check jsonb; v_version_number int;
BEGIN
  SELECT v2.id, v2.status, v2.return_filing_id, v2.version_number, f.entity_id, f.return_definition_id,
         f.id AS filing_id, f.entity_reporting_obligation_id AS obligation_id
    INTO v FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id FOR UPDATE;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;
  IF NOT public.returns_can_file_obligation(v.obligation_id) THEN
    RAISE EXCEPTION 'You are not authorised to submit returns for this entity' USING ERRCODE='42501';
  END IF;
  IF v.status NOT IN ('DRAFT','CORRECTION_REQUESTED') THEN
    RAISE EXCEPTION 'This filing version has already been submitted';
  END IF;

  SELECT * INTO d FROM public.return_definitions WHERE id = v.return_definition_id;
  IF d.requires_declaration AND NOT _declaration_accepted THEN
    RAISE EXCEPTION 'The declaration must be accepted before submission';
  END IF;

  PERFORM public.returns_extract_metrics(_version_id);
  PERFORM public.returns_calculate_metrics(_version_id);
  v_check := public.returns_validate_filing(_version_id);
  v_version_number := v.version_number;

  IF NOT (v_check->>'can_submit')::boolean THEN
    PERFORM public.returns_notify('return.validation_failed', v.filing_id,
      jsonb_build_object('version_id', _version_id, 'validation', v_check),
      'v' || v_version_number::text || ':failed:' || (v_check->>'errors'));
    RETURN jsonb_build_object('submitted', false, 'validation', v_check);
  END IF;

  UPDATE public.return_filing_versions
     SET status = 'SUBMITTED', is_immutable = true, submitted_at = now(), submitted_by = auth.uid(),
         declaration_accepted_at = CASE WHEN _declaration_accepted THEN now() END,
         declaration_accepted_by = CASE WHEN _declaration_accepted THEN auth.uid() END
   WHERE id = _version_id;

  UPDATE public.return_filings
     SET status = 'SUBMITTED', submitted_at = COALESCE(submitted_at, now()), updated_at = now()
   WHERE id = v.filing_id;

  UPDATE public.return_filing_requests SET status = 'RESOLVED', updated_at = now()
   WHERE return_filing_id = v.filing_id AND status IN ('OPEN','RESPONDED') AND request_kind = 'CORRECTION';

  PERFORM public.create_audit_log('return_filing', v.filing_id, 'SUBMIT',
    jsonb_build_object('version_id', _version_id, 'validation', v_check));

  -- Canonical lifecycle notifications (idempotent per version).
  PERFORM public.returns_notify('return.validation_passed', v.filing_id,
    jsonb_build_object('version_id', _version_id, 'validation', v_check),
    'v' || v_version_number::text);
  IF v_version_number > 1 THEN
    PERFORM public.returns_notify('return.resubmitted', v.filing_id,
      jsonb_build_object('version_id', _version_id), 'v' || v_version_number::text);
  END IF;
  PERFORM public.returns_notify('return.submitted', v.filing_id,
    jsonb_build_object('version_id', _version_id), 'v' || v_version_number::text);
  PERFORM public.returns_notify('return.submitted.confirmation', v.filing_id,
    jsonb_build_object('version_id', _version_id), 'v' || v_version_number::text);

  RETURN jsonb_build_object('submitted', true, 'validation', v_check);
END $function$

CREATE OR REPLACE FUNCTION public.returns_review_filing(_version_id uuid, _action text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v record; v_new_version uuid; v_superseded uuid[];
BEGIN
  IF _action NOT IN ('START_REVIEW','ACCEPT','REJECT','REQUEST_CORRECTION') THEN
    RAISE EXCEPTION 'Unsupported review action';
  END IF;
  IF _action IN ('ACCEPT','REJECT') THEN
    PERFORM public.returns_require('approve');
  ELSE
    PERFORM public.returns_require('review');
  END IF;
  IF _action IN ('REJECT','REQUEST_CORRECTION') AND COALESCE(length(trim(_reason)),0) < 10 THEN
    RAISE EXCEPTION 'Please record a reason of at least 10 characters';
  END IF;

  SELECT v2.id, v2.status, v2.return_filing_id, v2.version_number, v2.submitted_by, f.entity_id,
         f.assigned_reviewer_id
    INTO v FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id FOR UPDATE;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;
  -- RET-11: the reviewer must also cover this institution under the shared scope rule.
  PERFORM public.returns_staff_scope_require(
    CASE WHEN _action IN ('ACCEPT','REJECT') THEN 'approve' ELSE 'review' END,
    v.entity_id, v.assigned_reviewer_id);
  IF v.status NOT IN ('SUBMITTED','UNDER_REVIEW') THEN
    RAISE EXCEPTION 'Only a submitted filing version can be reviewed';
  END IF;

  -- Maker-checker: the person who filed a return can never decide it.
  IF _action IN ('ACCEPT','REJECT','REQUEST_CORRECTION')
     AND v.submitted_by IS NOT NULL AND v.submitted_by = auth.uid() THEN
    RAISE EXCEPTION 'The person who submitted this return cannot decide it' USING ERRCODE='42501';
  END IF;

  IF _action = 'START_REVIEW' THEN
    UPDATE public.return_filing_versions SET status = 'UNDER_REVIEW' WHERE id = _version_id;
    UPDATE public.return_filings SET status = 'UNDER_REVIEW', updated_at = now() WHERE id = v.return_filing_id;
  ELSIF _action = 'ACCEPT' THEN
    -- RET-12: one accepted version per filing; earlier accepted versions become superseded.
    WITH old AS (
      UPDATE public.return_filing_versions
         SET status = 'SUPERSEDED'
       WHERE return_filing_id = v.return_filing_id AND id <> _version_id AND status = 'ACCEPTED'
      RETURNING id)
    SELECT array_agg(id) INTO v_superseded FROM old;
    UPDATE public.return_filing_versions
       SET status = 'ACCEPTED', accepted_at = now(), accepted_by = auth.uid(), is_immutable = true
     WHERE id = _version_id;
    UPDATE public.return_filings
       SET status = 'ACCEPTED', accepted_at = now(), accepted_version_id = _version_id, updated_at = now()
     WHERE id = v.return_filing_id;
  ELSIF _action = 'REJECT' THEN
    UPDATE public.return_filing_versions
       SET status = 'REJECTED', rejected_at = now(), rejected_by = auth.uid(),
           rejection_reason = _reason, is_immutable = true
     WHERE id = _version_id;
    UPDATE public.return_filings
       SET status = 'REJECTED', rejected_at = now(), updated_at = now()
     WHERE id = v.return_filing_id;
  ELSE
    UPDATE public.return_filing_versions SET status = 'SUPERSEDED', is_immutable = true WHERE id = _version_id;
    INSERT INTO public.return_filing_versions(return_filing_id, version_number, status, supersedes_version_id)
    VALUES (v.return_filing_id, v.version_number + 1, 'DRAFT', _version_id)
    RETURNING id INTO v_new_version;

    INSERT INTO public.return_filing_form_requirements(
      return_filing_version_id, form_template_id, form_version_id, is_required, sequence, tab_name, completion_status)
    SELECT v_new_version, r.form_template_id, r.form_version_id, r.is_required, r.sequence, r.tab_name, 'PENDING'
      FROM public.return_filing_form_requirements r
     WHERE r.return_filing_version_id = _version_id;

    UPDATE public.return_filings
       SET status = 'CORRECTION_REQUESTED', current_version_number = v.version_number + 1, updated_at = now()
     WHERE id = v.return_filing_id;

    INSERT INTO public.return_filing_requests(
      return_filing_id, return_filing_version_id, request_kind, message, status, created_by)
    VALUES (v.return_filing_id, _version_id, 'CORRECTION', _reason, 'OPEN', auth.uid());
  END IF;

  PERFORM public.create_audit_log('return_filing', v.return_filing_id, 'RETURN_REVIEW_' || _action,
    jsonb_strip_nulls(jsonb_build_object('version_id', _version_id, 'reason', _reason,
      'superseded_version_ids', to_jsonb(v_superseded))));

  IF _action = 'ACCEPT' THEN
    PERFORM public.returns_notify('return.approved', v.return_filing_id,
      jsonb_build_object('version_id', _version_id), 'v' || v.version_number::text);
  ELSIF _action = 'REJECT' THEN
    PERFORM public.returns_notify('return.rejected', v.return_filing_id,
      jsonb_build_object('version_id', _version_id, 'reason', _reason), 'v' || v.version_number::text);
  ELSIF _action = 'REQUEST_CORRECTION' THEN
    PERFORM public.returns_notify('return.resubmission_requested', v.return_filing_id,
      jsonb_build_object('version_id', _version_id, 'new_version_id', v_new_version, 'reason', _reason),
      'v' || v.version_number::text);
  ELSE
    PERFORM public.returns_notify('return.workflow_action_taken', v.return_filing_id,
      jsonb_build_object('version_id', _version_id, 'action', _action), 'v' || v.version_number::text || ':review');
  END IF;

  RETURN jsonb_build_object('action', _action, 'new_version_id', v_new_version);
END $function$

CREATE OR REPLACE FUNCTION public.returns_filing_workflow_state(_filing_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE w record; v_blockers jsonb := '[]'::jsonb; v_actions jsonb := '[]'::jsonb;
        v_can_review boolean; v_can_approve boolean;
BEGIN
  SELECT * INTO w FROM public.v_return_filing_workflow_state WHERE filing_id = _filing_id;
  IF w.filing_id IS NULL THEN RAISE EXCEPTION 'Filing not found'; END IF;
  IF NOT public.returns_can_view_filing_scope(w.entity_id) THEN
    RAISE EXCEPTION 'Not authorised to view this filing' USING ERRCODE = '42501';
  END IF;

  v_can_review  := public.is_super_admin(auth.uid()) OR public.has_permission(auth.uid(),'returns_management','review');
  v_can_approve := public.is_super_admin(auth.uid()) OR public.has_permission(auth.uid(),'returns_management','approve');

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
    'next_action', w.next_action,
    'next_action_label', w.next_action_label,
    'next_action_href', w.next_action_href,
    'next_action_permission', w.next_action_permission,
    'completed', jsonb_build_object(
      'submitted_at', w.submitted_at, 'accepted_at', w.accepted_at, 'rejected_at', w.rejected_at,
      'required_forms_complete', (w.incomplete_required_forms = 0),
      'declaration_accepted_at', w.declaration_accepted_at)
  );
END $function$

DROP FUNCTION IF EXISTS public.returns_start_filing_workflow(uuid, uuid);
DROP FUNCTION IF EXISTS public.returns_workflow_step_context(uuid, uuid);
DROP FUNCTION IF EXISTS public.returns_resolve_filing_workflow(uuid);
DROP INDEX IF EXISTS public.uq_workflow_instances_active_return_filing;

REVOKE ALL ON FUNCTION public.returns_submit_filing(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_submit_filing(uuid, boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.returns_review_filing(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_review_filing(uuid, text, text) TO authenticated;
REVOKE ALL ON FUNCTION public.returns_filing_workflow_state(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_filing_workflow_state(uuid) TO authenticated;
