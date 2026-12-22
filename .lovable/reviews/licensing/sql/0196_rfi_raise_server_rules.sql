-- Module 04 (T04-03-B): server refuses an information request with a past due date, on an application the
-- officer cannot read, or on one that is not under review. Screen rules already said so; the server did not.

CREATE OR REPLACE FUNCTION public.application_rfi_raise(_payload jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _uid uuid := auth.uid(); _rfi_id uuid; _app_id uuid; _item jsonb; _ord int := 0;
        _step_action_id uuid; _pause boolean; _summary text; _after jsonb;
        _due_at timestamptz; _item_due_at timestamptz;
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501';
  END IF;
  IF NOT (public.has_permission(_uid,'application_management','workflow_action')
          OR public.has_permission(_uid,'application_management','edit')
          OR public.is_super_admin(_uid)) THEN
    RAISE EXCEPTION 'Application workflow permission required' USING ERRCODE='42501';
  END IF;

  _app_id := nullif(_payload->>'application_id','')::uuid;
  IF _app_id IS NULL THEN
    RAISE EXCEPTION 'application_id is required' USING ERRCODE='22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.applications WHERE id=_app_id) THEN
    RAISE EXCEPTION 'Application not found' USING ERRCODE='P0002';
  END IF;
  -- The officer must be able to read the application, and it must be under review.
  IF NOT public.can_read_application(_uid, _app_id) THEN
    RAISE EXCEPTION 'Application not found' USING ERRCODE='P0002';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.applications a
     WHERE a.id = _app_id
       AND (lower(coalesce(a.status,'')) IN ('approved','rejected','withdrawn','cancelled','closed','draft')
            OR a.submitted_at IS NULL)
  ) THEN
    RAISE EXCEPTION 'RFI_NOT_ALLOWED: Information can be requested only on an application that has been submitted and is still under review.'
      USING ERRCODE='22023';
  END IF;
  IF coalesce(jsonb_array_length(_payload->'items'),0) = 0 THEN
    RAISE EXCEPTION 'At least one information request item is required' USING ERRCODE='22023';
  END IF;

  _summary := nullif(btrim(coalesce(_payload->>'summary','')),' ');
  _step_action_id := nullif(_payload->>'approval_step_action_id','')::uuid;
  _pause := coalesce((_payload->>'pause_sla')::boolean, false);
  _due_at := nullif(_payload->>'due_at','')::timestamptz;
  -- Owner rule: the overall due date is today or later (the screen sends the calendar date at 00:00 UTC).
  IF _due_at IS NOT NULL AND (_due_at AT TIME ZONE 'UTC')::date < public.business_today() THEN
    RAISE EXCEPTION 'RFI_DUE_DATE_PAST: Overall due date cannot be in the past. Select today or a future date.'
      USING ERRCODE='22023';
  END IF;

  INSERT INTO public.application_rfis (
    application_id, raised_by, due_at, summary, approval_step_action_id, status,
    sufficiency_evaluation_id, pauses_sla
  ) VALUES (
    _app_id, _uid,
    _due_at,
    _summary,
    _step_action_id,
    'open',
    nullif(_payload->>'sufficiency_evaluation_id','')::uuid,
    coalesce((_payload->>'pauses_sla')::boolean, nullif(_payload->>'sufficiency_evaluation_id','') IS NOT NULL)
  ) RETURNING id INTO _rfi_id;

  FOR _item IN SELECT * FROM jsonb_array_elements(_payload->'items') LOOP
    IF coalesce(length(btrim(_item->>'prompt')),0) = 0 THEN
      RAISE EXCEPTION 'Every information request item needs a prompt' USING ERRCODE='22023';
    END IF;
    _item_due_at := nullif(_item->>'item_due_at','')::timestamptz;
    IF _item_due_at IS NOT NULL AND (_item_due_at AT TIME ZONE 'UTC')::date < public.business_today() THEN
      RAISE EXCEPTION 'RFI_DUE_DATE_PAST: Item due date cannot be in the past. Select today or a future date.'
        USING ERRCODE='22023';
    END IF;
    IF _due_at IS NOT NULL AND _item_due_at > _due_at THEN
      RAISE EXCEPTION 'Item due date cannot be later than the overall due date.' USING ERRCODE='22023';
    END IF;
    INSERT INTO public.application_rfi_items (
      rfi_id, ordinal, prompt, question_type, required, item_due_at, response_status
    ) VALUES (
      _rfi_id, _ord, btrim(_item->>'prompt'),
      coalesce(nullif(_item->>'question_type',''),'text'),
      coalesce((_item->>'required')::boolean, true),
      _item_due_at,
      'pending'
    );
    _ord := _ord + 1;
  END LOOP;

  IF _pause AND _step_action_id IS NOT NULL THEN
    UPDATE public.approval_step_actions SET
      paused_at = now(),
      paused_reason = 'RFI raised: ' || coalesce(_summary,'awaiting applicant response'),
      resumed_at = NULL
    WHERE id = _step_action_id;
  END IF;

  SELECT to_jsonb(r) INTO _after FROM public.application_rfis r WHERE r.id=_rfi_id;
  PERFORM public.log_compliance_audit('CREATE'::compliance_audit_action,
    'application_rfi', _rfi_id::text, NULL, _after, _summary);
  RETURN _after;
END; $$;
