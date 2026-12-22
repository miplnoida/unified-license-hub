# Forward to a colleague fix (2026-12-22)

Problem: Notification Centre > Forward failed with `correspondence_threads_channel_chk`. The routine saved channel/direction `internal`, status `open`, thread type `internal` and a hidden draft note of kind `note` — none accepted by correspondence records.

Fix: migration `drizzle/migrations/0251_notification_forward_uses_valid_internal_thread_values.sql` — portal / inbound / assigned / internal_discussion, staff-only (`is_entity_facing=false`), posted internal note, caller and recipient must be internal staff, route `/correspondence/<id>`.

Check: rolled-back dry run as the reporting Super Administrator on notification 2f025a49-70ef-4734-bad8-8e97f8bb0946 returned success, one thread, one readable internal note, one recipient notice. Nothing was kept.

Side effect to know: a posted internal note raises the existing `correspondence.internal_message_posted` notice (in-app and email) to the assigned colleague, sender excluded.

## Rollback (restores the original, failing routine)

```sql
CREATE OR REPLACE FUNCTION public.notification_forward(
  _notification_id uuid,
  _to_user_id uuid,
  _note text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_n public.notifications;
  v_thread_id uuid;
  v_reference text;
  v_from_name text;
  v_to_name text;
  v_to_email text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_n
  FROM public.notifications
  WHERE id = _notification_id AND user_id = v_uid;

  IF v_n.id IS NULL THEN
    RAISE EXCEPTION 'notification_not_found' USING ERRCODE = '42501';
  END IF;

  SELECT full_name INTO v_from_name FROM public.profiles WHERE id = v_uid;
  SELECT full_name, email INTO v_to_name, v_to_email FROM public.profiles WHERE id = _to_user_id;

  IF v_to_name IS NULL THEN
    RAISE EXCEPTION 'recipient_not_found' USING ERRCODE = '22023';
  END IF;

  v_reference := 'INT-' || to_char(now(), 'YYYY') || '-' || lpad((floor(random() * 1000000))::text, 6, '0');

  INSERT INTO public.correspondence_threads (
    reference, subject, summary, category, channel, direction, priority, status,
    sender_name, sender_email, thread_type, thread_state, source_type, source_id,
    source_reference, is_entity_facing, assigned_officer, assigned_officer_id,
    received_at, created_by
  ) VALUES (
    v_reference,
    'Forwarded: ' || v_n.title,
    COALESCE(v_n.preview, left(v_n.message, 160)),
    'internal',
    'internal',
    'internal',
    CASE WHEN v_n.severity::text IN ('critical', 'high') THEN 'high' ELSE 'normal' END,
    'open',
    COALESCE(v_from_name, 'Internal user'),
    NULL,
    'internal',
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

  INSERT INTO public.correspondence_messages (
    thread_id, direction, channel, subject, body, is_internal_note,
    author_id, author_name, message_kind, is_draft, created_at
  ) VALUES (
    v_thread_id, 'internal', 'internal',
    'Forwarded: ' || v_n.title,
    COALESCE(_note || E'\n\n', '')
      || v_n.message
      || E'\n\n--\nForwarded notification: ' || v_n.id::text
      || COALESCE(E'\nSource reference: ' || v_n.source_reference, '')
      || COALESCE(E'\nSource record: ' || v_n.entity_type || ' ' || v_n.entity_id, ''),
    true, v_uid, COALESCE(v_from_name, 'Internal user'), 'note', true, now()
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
    'route', '/correspondence/manager?thread=' || v_thread_id::text
  );
END;
$$;
```
