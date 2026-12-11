CREATE OR REPLACE FUNCTION public.notify_overdue_prudential_actions()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r record; n integer := 0;
BEGIN
  FOR r IN
    SELECT id, title, entity_id, due_date, assigned_to, severity
    FROM public.prudential_actions
    WHERE due_date IS NOT NULL AND due_date < current_date
      AND lower(coalesce(status, '')) NOT IN ('completed', 'closed', 'waived', 'cancelled')
  LOOP
    PERFORM public.notif_enqueue(
      'prudential_action_overdue', 'prudential_action', r.id, r.title, '/prudential/actions',
      jsonb_build_object('action_title', r.title, 'entity_id', r.entity_id,
                         'due_date', r.due_date, 'assigned_to', r.assigned_to,
                         'severity', r.severity,
                         'days_overdue', (current_date - r.due_date)),
      'overdue', to_char(current_date, 'YYYY-MM-DD')
    );
    n := n + 1;
  END LOOP;
  RETURN n;
END;
$function$

