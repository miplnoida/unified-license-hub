CREATE OR REPLACE FUNCTION public.assign_correspondence(_thread_id uuid, _unit text, _officer text DEFAULT NULL::text, _officer_id uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_user uuid := auth.uid(); v_actor text; v_officer text := _officer;
BEGIN
  -- M16: being staff is not enough; assigning an owner needs a correspondence working right.
  IF v_user IS NULL OR NOT public.is_internal_staff(v_user)
     OR NOT (public.has_permission(v_user, 'correspondence_management', 'dispatch')
             OR public.has_permission(v_user, 'correspondence_management', 'edit')
             OR public.has_permission(v_user, 'notification_management', 'dispatch')) THEN
    RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.correspondence_threads WHERE id = _thread_id) THEN
    RAISE EXCEPTION 'thread_not_found';
  END IF;
  IF COALESCE(btrim(_unit), '') = '' THEN RAISE EXCEPTION 'unit_required'; END IF;
  -- M16: the owner is a real internal staff account, and the stored name is that account's name,
  -- so deadline notices always have somebody to reach.
  IF _officer_id IS NOT NULL THEN
    IF NOT public.is_internal_staff(_officer_id) THEN RAISE EXCEPTION 'officer_not_internal'; END IF;
    SELECT full_name INTO v_officer FROM public.profiles WHERE id = _officer_id;
    IF v_officer IS NULL THEN RAISE EXCEPTION 'officer_not_found'; END IF;
  END IF;
  v_actor := public.correspondence_actor_label(v_user);
  UPDATE public.correspondence_threads
  SET assigned_unit = _unit, assigned_officer = v_officer, assigned_officer_id = _officer_id,
      status = CASE WHEN status IN ('received','classified') THEN 'assigned' ELSE status END
  WHERE id = _thread_id;
  INSERT INTO public.correspondence_events (thread_id, actor_id, actor_name, actor_role, action, detail)
  VALUES (_thread_id, v_user, v_actor, 'Staff', 'Assigned', _unit || COALESCE(' -> ' || v_officer, ''));
END; $function$;

CREATE OR REPLACE FUNCTION public.correspondence_set_pending_response(_thread_id uuid, _due_at timestamp with time zone DEFAULT NULL::timestamp with time zone, _note text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_user uuid := auth.uid(); v_actor text; v_due timestamptz; v_t public.correspondence_threads%ROWTYPE;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '42501'; END IF;
  IF NOT public.is_internal_staff(v_user)
     OR NOT public.has_permission(v_user, 'correspondence_management', 'edit') THEN
    RAISE EXCEPTION 'not_authorized' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_t FROM public.correspondence_threads WHERE id = _thread_id;
  IF v_t.id IS NULL THEN RAISE EXCEPTION 'thread_not_found'; END IF;
  IF v_t.thread_state = 'closed' THEN RAISE EXCEPTION 'thread_closed' USING ERRCODE = '42501'; END IF;
  -- M16: a response deadline is always in the future.
  IF _due_at IS NOT NULL AND _due_at <= now() THEN
    RAISE EXCEPTION 'due_date_in_past' USING ERRCODE = '22023';
  END IF;

  v_due := COALESCE(_due_at, now() + (COALESCE(v_t.sla_hours, COALESCE(v_t.sla_days, 5) * 24) || ' hours')::interval);
  v_actor := public.correspondence_actor_label(v_user);

  UPDATE public.correspondence_threads
     SET thread_state = 'pending_response',
         pending_since = now(),
         response_due_at = v_due,
         sla_warned_at = NULL,
         sla_breached_at = NULL
   WHERE id = _thread_id;

  INSERT INTO public.correspondence_events (thread_id, actor_id, actor_name, actor_role, action, detail, visible_to_licensee)
  VALUES (_thread_id, v_user, v_actor, 'Staff', 'THREAD_STATUS_CHANGED',
          COALESCE(_note, 'Pending response · response due ' || to_char(v_due, 'DD Mon YYYY HH24:MI')), true);
END;
$function$;