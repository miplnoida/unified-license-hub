-- PREPARED, NOT APPLIED. Package v13, item P10. Apply only after the owner's approval.
-- An attachment can only be tied to a message of the same correspondence thread. Live check: 0 existing attachments point at a message of another thread.
-- Rollback: re-create the routine without the thread check (reopens the finding).

CREATE OR REPLACE FUNCTION public.add_correspondence_attachment(_thread_id uuid, _file_name text, _storage_path text, _size_kb integer, _content_type text DEFAULT NULL::text, _message_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_user uuid := auth.uid(); v_actor text; v_version integer; v_id uuid;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'not_authenticated'; END IF;
  IF NOT public.correspondence_thread_visible(_thread_id, v_user) THEN RAISE EXCEPTION 'not_authorized'; END IF;
  IF _message_id IS NOT NULL AND NOT EXISTS (
       SELECT 1 FROM public.correspondence_messages m WHERE m.id = _message_id AND m.thread_id = _thread_id) THEN
    RAISE EXCEPTION 'message_not_in_thread' USING ERRCODE = '42501';
  END IF;
  v_actor := public.correspondence_actor_label(v_user);
  SELECT COALESCE(MAX(version), 0) + 1 INTO v_version
  FROM public.correspondence_attachments WHERE thread_id = _thread_id AND file_name = _file_name;

  INSERT INTO public.correspondence_attachments (thread_id, message_id, file_name, storage_path, size_kb, content_type, version, uploaded_by, uploaded_by_name)
  VALUES (_thread_id, _message_id, _file_name, _storage_path, COALESCE(_size_kb,0), _content_type, v_version, v_user, v_actor)
  RETURNING id INTO v_id;

  INSERT INTO public.correspondence_events (thread_id, actor_id, actor_name, actor_role, action, detail)
  VALUES (_thread_id, v_user, v_actor, CASE WHEN public.is_internal_staff(v_user) THEN 'Staff' ELSE 'Licensee' END,
          'Attachment uploaded', _file_name || ' (v' || v_version || ')');
  RETURN v_id;
END; $function$;
