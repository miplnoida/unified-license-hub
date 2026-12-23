DO $$
DECLARE c text;
BEGIN
  FOR c IN SELECT conname FROM pg_constraint
            WHERE conrelid = 'public.sla_stage_events'::regclass AND contype = 'c'
              AND pg_get_constraintdef(oid) ILIKE '%event_type%'
  LOOP
    EXECUTE format('ALTER TABLE public.sla_stage_events DROP CONSTRAINT %I', c);
  END LOOP;
END $$;

ALTER TABLE public.sla_stage_events
  ADD CONSTRAINT sla_stage_events_event_type_check
  CHECK (event_type = ANY (ARRAY['started','paused','resumed','warned','breached','escalated','completed']));

-- M16: the configured warning threshold was never acted on. This claims, once per stage,
-- every open stage that has passed its threshold and returns it for notification.
CREATE OR REPLACE FUNCTION public.sla_stage_claim_warnings()
RETURNS SETOF jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE r record;
BEGIN
  FOR r IN
    SELECT i.id, i.process_type, i.entity_type, i.entity_id, i.workflow_instance_id,
           i.stage_name, i.sla_hours, i.started_at, i.due_at,
           COALESCE(c.warning_threshold_pct, 75) AS pct
      FROM public.sla_stage_instances i
      LEFT JOIN public.sla_configurations c ON c.id = i.sla_config_id
     WHERE i.state = 'active'
       AND i.due_at IS NOT NULL AND i.started_at IS NOT NULL
       AND i.due_at > now() AND i.due_at > i.started_at
       AND now() >= i.started_at + (i.due_at - i.started_at) * (COALESCE(c.warning_threshold_pct, 75) / 100.0)
       AND NOT EXISTS (SELECT 1 FROM public.sla_stage_events e
                        WHERE e.stage_instance_id = i.id AND e.event_type = 'warned')
     FOR UPDATE OF i SKIP LOCKED
  LOOP
    PERFORM public.sla_stage_log_event(r.id, 'warned', 'active', 'active', 'sla_sweep',
      jsonb_build_object('due_at', r.due_at, 'threshold_pct', r.pct));
    RETURN NEXT jsonb_build_object(
      'stage_instance_id', r.id,
      'process_type', r.process_type,
      'entity_type', r.entity_type,
      'entity_id', r.entity_id,
      'workflow_instance_id', r.workflow_instance_id,
      'stage_name', r.stage_name,
      'sla_hours', r.sla_hours,
      'due_at', r.due_at,
      'elapsed_percent', LEAST(99, floor(100 * extract(epoch FROM (now() - r.started_at)) / extract(epoch FROM (r.due_at - r.started_at)))::int),
      'remaining_hours', round((extract(epoch FROM (r.due_at - now())) / 3600.0)::numeric, 1));
  END LOOP;
END;
$function$;

REVOKE ALL ON FUNCTION public.sla_stage_claim_warnings() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sla_stage_claim_warnings() TO service_role;