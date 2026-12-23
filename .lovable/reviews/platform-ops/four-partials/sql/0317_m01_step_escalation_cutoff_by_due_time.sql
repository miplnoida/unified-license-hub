CREATE OR REPLACE FUNCTION public.sla_stage_claim_step_escalations()
RETURNS SETOF jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  r record;
  v_module text;
  v_users uuid[];
  v_role_name text;
BEGIN
  FOR r IN
    SELECT i.id, i.process_type, i.entity_type, i.entity_id, i.workflow_instance_id,
           i.stage_name, i.due_at, i.sla_hours,
           s.name AS step_name, s.escalation_after_hours AS after_hours,
           s.escalation_role::uuid AS role_id,
           w.regulator_id, w.entity_type AS workflow_entity_type
      FROM public.sla_stage_instances i
      JOIN public.approval_steps s ON s.id = i.step_id
      JOIN public.approval_workflows w ON w.id = s.workflow_id
     WHERE i.state = 'breached'
       AND i.due_at IS NOT NULL
       AND s.escalation_after_hours IS NOT NULL
       AND s.escalation_role ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       AND now() >= i.due_at + make_interval(hours => s.escalation_after_hours)
       -- no retroactive escalation: stages that fell due before this rule existed are left alone
       AND i.due_at >= timestamptz '2026-12-23 00:00:00+00'
       AND NOT EXISTS (SELECT 1 FROM public.sla_stage_events e
                        WHERE e.stage_instance_id = i.id
                          AND e.event_type = 'escalated'
                          AND e.metadata->>'kind' = 'step')
     FOR UPDATE OF i SKIP LOCKED
  LOOP
    v_module := CASE
      WHEN r.workflow_entity_type ILIKE '%registration%' THEN 'registration_management'
      WHEN r.workflow_entity_type ILIKE '%return%' THEN 'returns_management'
      WHEN r.workflow_entity_type ILIKE '%complaint%' THEN 'complaint_management'
      ELSE 'application_management' END;

    SELECT name INTO v_role_name FROM public.sec_roles WHERE id = r.role_id;

    SELECT COALESCE(array_agg(DISTINCT ur.user_id), '{}') INTO v_users
      FROM public.sec_user_roles ur
     WHERE ur.role_id = r.role_id
       AND COALESCE(ur.status, 'active') = 'active'
       AND (ur.effective_from IS NULL OR ur.effective_from <= now())
       AND (ur.effective_until IS NULL OR ur.effective_until >= now())
       AND (r.regulator_id IS NULL
            OR public.user_has_regulator_authority(ur.user_id, v_module, 'view', r.regulator_id));

    PERFORM public.sla_stage_log_event(r.id, 'escalated', NULL, NULL, 'step escalation',
      jsonb_build_object('kind', 'step', 'escalation_role_id', r.role_id, 'escalation_role', v_role_name,
                         'after_hours', r.after_hours, 'recipient_count', cardinality(v_users)));

    RETURN NEXT jsonb_build_object(
      'stage_instance_id', r.id,
      'process_type', r.process_type,
      'entity_type', r.entity_type,
      'entity_id', r.entity_id,
      'workflow_instance_id', r.workflow_instance_id,
      'step_name', COALESCE(r.step_name, r.stage_name, 'Current step'),
      'due_at', r.due_at,
      'after_hours', r.after_hours,
      'hours_overdue', round((extract(epoch FROM (now() - r.due_at)) / 3600.0)::numeric, 1),
      'escalation_role_name', COALESCE(v_role_name, 'escalation recipient'),
      'escalation_user_ids', to_jsonb(v_users));
  END LOOP;
END;
$$;

REVOKE ALL ON FUNCTION public.sla_stage_claim_step_escalations() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sla_stage_claim_step_escalations() TO service_role;