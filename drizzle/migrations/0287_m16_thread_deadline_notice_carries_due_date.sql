CREATE OR REPLACE FUNCTION public.correspondence_sla_sweep()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_warned integer := 0;
  v_breached integer := 0;
  r record;
BEGIN
  FOR r IN
    SELECT t.* FROM public.correspondence_threads t
     WHERE t.thread_state = 'pending_response'
       AND t.response_due_at IS NOT NULL
       AND t.sla_warned_at IS NULL
       AND t.sla_breached_at IS NULL
       AND now() >= t.response_due_at - GREATEST(
             (COALESCE(t.sla_hours, COALESCE(t.sla_days, 5) * 24) * 0.25 || ' hours')::interval,
             interval '4 hours')
       AND now() < t.response_due_at
  LOOP
    UPDATE public.correspondence_threads SET sla_warned_at = now() WHERE id = r.id;
    INSERT INTO public.correspondence_events (thread_id, actor_id, actor_name, actor_role, action, detail, visible_to_licensee)
    VALUES (r.id, NULL, 'SLA Monitor', 'System', 'THREAD_STATUS_CHANGED',
            'Response deadline approaching (' || to_char(r.response_due_at, 'DD Mon YYYY HH24:MI') || ')', false);
    PERFORM public.notification_enqueue_event(
      'correspondence.sla_near_breach', 'correspondence_thread', r.id,
      jsonb_build_object(
        'thread_id', r.id,
        'reference', r.reference,
        'subject', r.subject,
        'assigned_officer_id', r.assigned_officer_id,
        'licensee_id', r.licensee_id,
        'response_due_at', r.response_due_at,
        -- M16: the notice wording reads {{due_at}}; without it the date was left blank.
        'due_at', to_char(r.response_due_at AT TIME ZONE 'UTC', 'DD Mon YYYY HH24:MI') || ' UTC',
        'cta_url', '/correspondence/' || r.id::text
      ),
      'warn');
    v_warned := v_warned + 1;
  END LOOP;

  FOR r IN
    SELECT t.* FROM public.correspondence_threads t
     WHERE t.thread_state = 'pending_response'
       AND t.response_due_at IS NOT NULL
       AND t.sla_breached_at IS NULL
       AND now() >= t.response_due_at
  LOOP
    UPDATE public.correspondence_threads SET sla_breached_at = now() WHERE id = r.id;
    INSERT INTO public.correspondence_events (thread_id, actor_id, actor_name, actor_role, action, detail, visible_to_licensee)
    VALUES (r.id, NULL, 'SLA Monitor', 'System', 'THREAD_STATUS_CHANGED',
            'Response deadline breached (' || to_char(r.response_due_at, 'DD Mon YYYY HH24:MI') || ')', true);
    PERFORM public.notification_enqueue_event(
      'correspondence.sla_breached', 'correspondence_thread', r.id,
      jsonb_build_object(
        'thread_id', r.id,
        'reference', r.reference,
        'subject', r.subject,
        'assigned_officer_id', r.assigned_officer_id,
        'licensee_id', r.licensee_id,
        'response_due_at', r.response_due_at,
        'due_at', to_char(r.response_due_at AT TIME ZONE 'UTC', 'DD Mon YYYY HH24:MI') || ' UTC',
        'cta_url', '/correspondence/' || r.id::text
      ),
      'breach');
    v_breached := v_breached + 1;
  END LOOP;

  RETURN jsonb_build_object('warned', v_warned, 'breached', v_breached, 'ran_at', now());
END;
$function$;