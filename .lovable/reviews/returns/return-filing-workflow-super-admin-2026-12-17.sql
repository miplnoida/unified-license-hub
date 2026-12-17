-- Align the pinned Return Workflow override with the existing workflow engine:
-- a held original role with system_role=super_admin is also an override.

CREATE OR REPLACE FUNCTION public.returns_workflow_step_context(_instance_id uuid, _user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE
  i public.workflow_instances;
  v_steps jsonb;
  v_current jsonb;
  v_next jsonb;
  v_previous jsonb;
  v_order integer;
  v_total integer;
  v_index integer;
  v_actor_system_roles text[];
  v_actor_dynamic_role_ids uuid[];
  v_cfg_role_ids uuid[];
  v_cfg_user_ids uuid[];
  v_primary_role_id uuid;
  v_role_match boolean := false;
  v_allow_equiv boolean := false;
BEGIN
  SELECT * INTO i FROM public.workflow_instances WHERE id = _instance_id;
  IF i.id IS NULL THEN
    RETURN jsonb_build_object('can_act', false, 'reason', 'INSTANCE_NOT_FOUND');
  END IF;

  v_steps := CASE WHEN jsonb_typeof(i.version_snapshot->'steps') = 'array'
                  THEN i.version_snapshot->'steps' ELSE '[]'::jsonb END;
  SELECT s.value INTO v_current
    FROM jsonb_array_elements(v_steps) s
   WHERE COALESCE(s.value->>'local_id', s.value->>'id') = i.current_step_key
   ORDER BY COALESCE((s.value->>'step_order')::int, 0)
   LIMIT 1;

  IF v_current IS NULL THEN
    RETURN jsonb_build_object('can_act', false, 'reason', 'CURRENT_STEP_NOT_IN_PINNED_VERSION',
      'instance_id', i.id, 'instance_status', i.status, 'steps', v_steps);
  END IF;

  v_order := COALESCE((v_current->>'step_order')::int, 0);
  SELECT count(*) INTO v_total FROM jsonb_array_elements(v_steps);
  SELECT count(*) INTO v_index FROM jsonb_array_elements(v_steps) s
   WHERE COALESCE((s.value->>'step_order')::int, 0) < v_order;
  SELECT s.value INTO v_next FROM jsonb_array_elements(v_steps) s
   WHERE COALESCE((s.value->>'step_order')::int, 0) > v_order
   ORDER BY COALESCE((s.value->>'step_order')::int, 0) ASC LIMIT 1;
  SELECT s.value INTO v_previous FROM jsonb_array_elements(v_steps) s
   WHERE COALESCE((s.value->>'step_order')::int, 0) < v_order
   ORDER BY COALESCE((s.value->>'step_order')::int, 0) DESC LIMIT 1;

  SELECT array_agg(DISTINCT r) INTO v_actor_system_roles FROM (
    SELECT ur.role::text AS r FROM public.user_roles ur WHERE ur.user_id = _user_id
    UNION
    SELECT ro.system_role AS r FROM public.user_dynamic_roles udr
      JOIN public.roles ro ON ro.id = udr.role_id
     WHERE udr.user_id = _user_id AND ro.system_role IS NOT NULL
  ) roles;
  v_actor_system_roles := COALESCE(v_actor_system_roles, ARRAY[]::text[]);
  SELECT COALESCE(array_agg(DISTINCT udr.role_id), ARRAY[]::uuid[]) INTO v_actor_dynamic_role_ids
    FROM public.user_dynamic_roles udr WHERE udr.user_id = _user_id;

  v_allow_equiv := COALESCE((v_current->'approver_config'->>'allow_system_role_equivalence')::boolean, false);
  IF COALESCE(v_current->>'approver_type', 'role_based_user') = 'specific_users' THEN
    SELECT ARRAY(SELECT value::uuid FROM jsonb_array_elements_text(
      COALESCE(v_current->'approver_config'->'user_ids', '[]'::jsonb))) INTO v_cfg_user_ids;
    v_role_match := _user_id = ANY(COALESCE(v_cfg_user_ids, ARRAY[]::uuid[]));
  ELSE
    SELECT ARRAY(SELECT value::uuid FROM jsonb_array_elements_text(
      COALESCE(v_current->'approver_config'->'role_ids', '[]'::jsonb))) INTO v_cfg_role_ids;
    v_primary_role_id := NULLIF(v_current->>'approver_role_id', '')::uuid;

    IF v_primary_role_id IS NOT NULL AND v_primary_role_id = ANY(v_actor_dynamic_role_ids) THEN
      v_role_match := true;
    ELSIF array_length(v_cfg_role_ids, 1) > 0 AND EXISTS (
      SELECT 1 FROM unnest(v_cfg_role_ids) rid WHERE rid = ANY(v_actor_dynamic_role_ids)
    ) THEN
      v_role_match := true;
    ELSIF v_primary_role_id IS NULL
      AND NULLIF(v_current->>'approver_role', '') = ANY(v_actor_system_roles) THEN
      v_role_match := true;
    ELSIF v_allow_equiv AND EXISTS (
      SELECT 1 FROM public.roles ro
       WHERE (ro.id = v_primary_role_id OR ro.id = ANY(COALESCE(v_cfg_role_ids, ARRAY[]::uuid[])))
         AND ro.system_role IS NOT NULL AND ro.system_role = ANY(v_actor_system_roles)
    ) THEN
      v_role_match := true;
    END IF;
  END IF;

  IF NOT v_role_match AND 'super_admin' = ANY(v_actor_system_roles) THEN
    v_role_match := true;
  END IF;

  RETURN jsonb_build_object(
    'can_act', v_role_match,
    'instance_id', i.id,
    'instance_status', i.status,
    'workflow_id', i.workflow_id,
    'workflow_version_id', i.workflow_version_id,
    'current_step_key', i.current_step_key,
    'current_step', v_current,
    'current_step_order', v_order,
    'step_count', v_total,
    'step_index', v_index,
    'is_first', v_index = 0,
    'is_last', v_total > 0 AND v_index = v_total - 1,
    'next_step', v_next,
    'previous_step', v_previous,
    'allowed_actions', COALESCE(v_current->'allowed_actions', '[]'::jsonb)
  );
END $$;

REVOKE ALL ON FUNCTION public.returns_workflow_step_context(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_workflow_step_context(uuid, uuid) TO service_role;
