CREATE OR REPLACE FUNCTION public.set_correspondence_thread_state(_thread_id uuid, _state text, _justification text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_actor text;
  v_thread public.correspondence_threads%ROWTYPE;
BEGIN
  -- M16: being staff is not enough. Changing a thread's state needs the correspondence
  -- dispatch right (or the notification dispatch right the screen used before).
  IF v_user IS NULL OR NOT public.is_internal_staff(v_user)
     OR NOT (public.has_permission(v_user, 'correspondence_management', 'dispatch')
             OR public.has_permission(v_user, 'notification_management', 'dispatch')) THEN
    RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501';
  END IF;
  IF _state NOT IN ('open','pending_response','closed') THEN RAISE EXCEPTION 'invalid_state'; END IF;
  SELECT * INTO v_thread FROM public.correspondence_threads WHERE id = _thread_id;
  IF v_thread.id IS NULL THEN RAISE EXCEPTION 'thread_not_found'; END IF;
  -- M16: a closed thread is reopened only with the approve right, as correspondence_reopen_thread requires.
  IF v_thread.thread_state = 'closed' AND _state <> 'closed'
     AND NOT public.has_permission(v_user, 'correspondence_management', 'approve') THEN
    RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501';
  END IF;
  v_actor := public.correspondence_actor_label(v_user);

  IF _state = 'closed' THEN
    IF v_thread.thread_state = 'pending_response'
       AND v_thread.response_due_at IS NOT NULL
       AND v_thread.response_due_at > now()
       AND COALESCE(length(TRIM(_justification)), 0) < 10 THEN
      RAISE EXCEPTION 'closure_justification_required';
    END IF;
    UPDATE public.correspondence_threads
       SET thread_state = 'closed', status = 'closed', closed_at = now(),
           close_justification = _justification, pending_since = NULL
     WHERE id = _thread_id;
    INSERT INTO public.correspondence_events (thread_id, actor_id, actor_name, actor_role, action, detail, visible_to_licensee)
    VALUES (_thread_id, v_user, v_actor, 'Staff', 'THREAD_CLOSED', _justification, true);
  ELSIF _state = 'pending_response' THEN
    UPDATE public.correspondence_threads
       SET thread_state = 'pending_response', pending_since = now(),
           response_due_at = now() + (COALESCE(sla_days,5) || ' days')::interval
     WHERE id = _thread_id;
    INSERT INTO public.correspondence_events (thread_id, actor_id, actor_name, actor_role, action, detail, visible_to_licensee)
    VALUES (_thread_id, v_user, v_actor, 'Staff', 'THREAD_STATUS_CHANGED', 'Pending response · SLA started', true);
  ELSE
    UPDATE public.correspondence_threads
       SET thread_state = 'open', pending_since = NULL, response_due_at = NULL,
           closed_at = NULL,
           status = CASE WHEN status = 'closed' THEN 'in_review' ELSE status END
     WHERE id = _thread_id;
    INSERT INTO public.correspondence_events (thread_id, actor_id, actor_name, actor_role, action, detail, visible_to_licensee)
    VALUES (_thread_id, v_user, v_actor, 'Staff', 'THREAD_STATUS_CHANGED', 'Reopened', true);
  END IF;
END; $function$;
