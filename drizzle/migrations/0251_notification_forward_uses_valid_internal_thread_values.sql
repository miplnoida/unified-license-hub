CREATE OR REPLACE FUNCTION public.notification_forward(_notification_id uuid, _to_user_id uuid, _note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_n public.notifications;
  v_thread_id uuid;
  v_reference text;
  v_from_name text;
  v_to_name text;
  v_note text := NULLIF(btrim(COALESCE(_note, '')), '');
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '42501';
  END IF;

  -- Forwarding creates a staff-only record, so both sides must be internal staff.
  IF NOT public.is_internal_staff(v_uid) THEN
    RAISE EXCEPTION 'forward_not_allowed' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_n
  FROM public.notifications
  WHERE id = _notification_id AND user_id = v_uid;

  IF v_n.id IS NULL THEN
    RAISE EXCEPTION 'notification_not_found' USING ERRCODE = '42501';
  END IF;

  SELECT full_name INTO v_from_name FROM public.profiles WHERE id = v_uid;
  SELECT COALESCE(NULLIF(btrim(full_name), ''), email) INTO v_to_name
  FROM public.profiles WHERE id = _to_user_id;

  IF v_to_name IS NULL THEN
    RAISE EXCEPTION 'recipient_not_found' USING ERRCODE = '22023';
  END IF;
  IF NOT public.is_internal_staff(_to_user_id) THEN
    RAISE EXCEPTION 'recipient_not_internal' USING ERRCODE = '22023';
  END IF;

  v_reference := 'INT-' || to_char(now(), 'YYYY') || '-' || lpad((floor(random() * 1000000))::text, 6, '0');

  -- Values must satisfy the correspondence_threads checks: an internal note is
  -- a portal thread, already assigned, marked staff-only by is_entity_facing.
  INSERT INTO public.correspondence_threads (
    reference, subject, summary, category, channel, direction, priority, status,
    sender_name, sender_email, thread_type, thread_state, source_type, source_id,
    source_reference, is_entity_facing, assigned_officer, assigned_officer_id,
    received_at, created_by
  ) VALUES (
    v_reference,
    'Forwarded: ' || v_n.title,
    COALESCE(v_n.preview, left(v_n.message, 160)),
    'General',
    'portal',
    'inbound',
    CASE WHEN v_n.severity::text IN ('critical', 'high') THEN 'high' ELSE 'normal' END,
    'assigned',
    COALESCE(v_from_name, 'Internal user'),
    NULL,
    'internal_discussion',
    'open',
    COALESCE(v_n.entity_type, 'notification'),
    NULL,
    COALESCE(v_n.source_reference, v_n.entity_id),
    false,
    v_to_name,
    _to_user_id,
    now(),
    v_uid
  )
  RETURNING id INTO v_thread_id;

  -- Posted (not a draft) so the colleague can read it; internal notes are
  -- readable by staff only.
  INSERT INTO public.correspondence_messages (
    thread_id, direction, channel, subject, body, is_internal_note,
    author_id, author_name, message_kind, is_draft, created_at
  ) VALUES (
    v_thread_id, 'internal', 'portal',
    'Forwarded: ' || v_n.title,
    COALESCE(v_note || E'\n\n', '')
      || v_n.message
      || E'\n\n--\nForwarded notification: ' || v_n.id::text
      || COALESCE(E'\nSource reference: ' || v_n.source_reference, '')
      || COALESCE(E'\nSource record: ' || v_n.entity_type || ' ' || v_n.entity_id, ''),
    true, v_uid, COALESCE(v_from_name, 'Internal user'), 'internal', false, now()
  );

  INSERT INTO public.notifications (
    user_id, title, message, type, channel, severity, category, module,
    action_required, entity_type, entity_id, source_reference, event_key, metadata
  ) VALUES (
    _to_user_id,
    'Notification forwarded to you',
    COALESCE(v_from_name, 'A colleague') || ' forwarded: ' || v_n.title,
    'info', 'in_app', 'medium', 'info', 'communications',
    false, 'correspondence_thread', v_thread_id::text, v_reference,
    'notification.forwarded',
    jsonb_build_object('forwarded_notification_id', v_n.id, 'from_user_id', v_uid)
  );

  PERFORM public.log_notification_audit(
    'NOTIFICATION_FORWARDED',
    ARRAY[_notification_id],
    jsonb_build_object('to_user_id', _to_user_id, 'thread_id', v_thread_id, 'reference', v_reference)
  );

  RETURN jsonb_build_object(
    'success', true,
    'thread_id', v_thread_id,
    'reference', v_reference,
    'route', '/correspondence/' || v_thread_id::text
  );
END;
$function$;