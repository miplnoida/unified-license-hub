-- Information requests: enforce regulator scope and refuse closed complaints.
CREATE OR REPLACE FUNCTION public.complaint_rfi_raise(p_complaint_id uuid, p_summary text, p_due_at timestamp with time zone, p_items jsonb, p_as_draft boolean DEFAULT NULL::boolean, p_approver_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_licensee uuid;
  v_rfi uuid;
  v_item jsonb;
  v_ord integer := 0;
  v_required boolean;
  v_state text;
  v_status text;
BEGIN
  IF NOT (public.is_super_admin(auth.uid()) OR public.has_complaint_perm(auth.uid(), 'edit')) THEN
    RAISE EXCEPTION 'not_authorised_to_raise_complaint_rfi';
  END IF;

  -- Same regulator scope as every other complaint command; closed complaints take no new requests.
  PERFORM public.mc02_complaint_guard(p_complaint_id, 'edit');
  IF EXISTS (SELECT 1 FROM public.complaints WHERE id = p_complaint_id AND status IN ('closed','resolved')) THEN
    RAISE EXCEPTION 'complaint_closed: an information request cannot be raised on a closed complaint' USING ERRCODE='22023';
  END IF;

  SELECT licensee_id INTO v_licensee FROM public.complaints WHERE id = p_complaint_id;
  IF v_licensee IS NULL THEN
    RAISE EXCEPTION 'complaint_has_no_linked_entity';
  END IF;

  IF p_items IS NULL OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'at_least_one_question_required';
  END IF;

  SELECT approval_required INTO v_required FROM public.complaint_rfi_settings LIMIT 1;
  v_required := COALESCE(v_required, true);

  IF COALESCE(p_as_draft, v_required) THEN
    v_state := 'draft';
    v_status := 'draft';
  ELSE
    IF v_required THEN
      RAISE EXCEPTION 'approval_required_for_complaint_rfi';
    END IF;
    v_state := 'dispatched';
    v_status := 'open';
  END IF;

  INSERT INTO public.complaint_rfis (
    complaint_id, licensee_id, raised_by, due_at, summary, status,
    approval_state, approver_id, dispatched_at
  )
  VALUES (
    p_complaint_id, v_licensee, auth.uid(), p_due_at,
    NULLIF(btrim(coalesce(p_summary,'')), ''), v_status,
    v_state, p_approver_id,
    CASE WHEN v_state = 'dispatched' THEN now() ELSE NULL END
  )
  RETURNING id INTO v_rfi;

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
    v_ord := v_ord + 1;
    IF btrim(coalesce(v_item->>'prompt','')) = '' THEN
      RAISE EXCEPTION 'question_prompt_required';
    END IF;
    INSERT INTO public.complaint_rfi_items (rfi_id, ordinal, prompt, question_type, required)
    VALUES (
      v_rfi,
      v_ord,
      btrim(v_item->>'prompt'),
      coalesce(NULLIF(v_item->>'question_type',''), 'text'),
      coalesce((v_item->>'required')::boolean, true)
    );
  END LOOP;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (auth.uid(),
          CASE WHEN v_state = 'draft' THEN 'complaint.rfi_drafted' ELSE 'complaint.rfi_raised' END,
          'complaint', p_complaint_id,
          jsonb_build_object('rfi_id', v_rfi, 'questions', v_ord, 'due_at', p_due_at,
                             'approval_state', v_state, 'approver_id', p_approver_id),
          jsonb_build_object('licensee_id', v_licensee));

  IF v_state = 'dispatched' THEN
    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
    VALUES (auth.uid(), 'complaint.rfi_dispatched', 'complaint', p_complaint_id,
            jsonb_build_object('rfi_id', v_rfi, 'questions', v_ord, 'due_at', p_due_at,
                               'approval_gate', 'disabled'),
            jsonb_build_object('licensee_id', v_licensee));
  END IF;

  RETURN v_rfi;
END;
$function$

;
