CREATE OR REPLACE FUNCTION public.supervisory_work_queue(_scope text DEFAULT 'MY_WORK'::text, _domain text DEFAULT NULL::text, _entity_id uuid DEFAULT NULL::uuid, _work_type text DEFAULT NULL::text, _limit integer DEFAULT 200)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid   uuid := auth.uid();
  _scope_u text := upper(COALESCE(_scope,'MY_WORK'));
  _teams uuid[];
  _items jsonb;
  _counts jsonb;
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'not_authorized: authentication required' USING ERRCODE = '42501';
  END IF;
  IF NOT public.is_internal_staff(_uid) THEN
    RAISE EXCEPTION 'not_authorized: supervisory work queue is restricted to internal staff'
      USING ERRCODE = '42501';
  END IF;

  SELECT COALESCE(array_agg(m.team_id), ARRAY[]::uuid[]) INTO _teams
  FROM public.regulatory_team_members m
  WHERE m.user_id = _uid
    AND COALESCE(m.status,'active') = 'active'
    AND (m.effective_to IS NULL OR m.effective_to > now());

  WITH base AS MATERIALIZED (
    SELECT w.* FROM public.supervisory_work_item w
    WHERE (_domain IS NULL OR w.domain_code = upper(_domain))
      AND (_entity_id IS NULL OR w.entity_id = _entity_id)
      AND (_work_type IS NULL OR w.work_type = upper(_work_type))
  ), scoped AS (
    SELECT b.* FROM base b
    WHERE CASE _scope_u
      WHEN 'MY_WORK'             THEN b.effective_owner_id = _uid
      WHEN 'MY_TEAM'             THEN b.effective_team_id = ANY(_teams)
      WHEN 'UNASSIGNED'          THEN b.is_unassigned
      WHEN 'DUE_SOON'            THEN b.is_due_soon
      WHEN 'OVERDUE'             THEN b.is_overdue
      WHEN 'HIGH_PRIORITY'       THEN b.priority IN ('CRITICAL','HIGH')
      WHEN 'AWAITING_MY_APPROVAL' THEN b.decision_point
                                       AND b.work_state = 'AWAITING_DECISION'
                                       AND (b.maker_id IS NULL OR b.maker_id <> _uid)
      WHEN 'ALL'                 THEN true
      ELSE b.effective_owner_id = _uid END
  ), ranked AS (
    SELECT s.* FROM scoped s
    ORDER BY s.is_overdue DESC,
             CASE s.priority WHEN 'CRITICAL' THEN 1 WHEN 'HIGH' THEN 2 WHEN 'MEDIUM' THEN 3
                             WHEN 'LOW' THEN 4 ELSE 5 END,
             s.due_date NULLS LAST, s.sort_order, s.work_key
    LIMIT GREATEST(COALESCE(_limit,200), 1)
  )
  SELECT
    (SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.is_overdue DESC,
            CASE t.priority WHEN 'CRITICAL' THEN 1 WHEN 'HIGH' THEN 2 WHEN 'MEDIUM' THEN 3
                            WHEN 'LOW' THEN 4 ELSE 5 END,
            t.due_date NULLS LAST, t.sort_order, t.work_key), '[]'::jsonb)
       FROM ranked t),
    (SELECT jsonb_build_object(
      'MY_WORK',              count(*) FILTER (WHERE effective_owner_id = _uid),
      'MY_TEAM',              count(*) FILTER (WHERE effective_team_id = ANY(_teams)),
      'UNASSIGNED',           count(*) FILTER (WHERE is_unassigned),
      'DUE_SOON',             count(*) FILTER (WHERE is_due_soon),
      'OVERDUE',              count(*) FILTER (WHERE is_overdue),
      'HIGH_PRIORITY',        count(*) FILTER (WHERE priority IN ('CRITICAL','HIGH')),
      'AWAITING_MY_APPROVAL', count(*) FILTER (WHERE decision_point
                                                 AND work_state = 'AWAITING_DECISION'
                                                 AND (maker_id IS NULL OR maker_id <> _uid)),
      'ALL',                  count(*)
    ) FROM base)
  INTO _items, _counts;

  RETURN jsonb_build_object(
    'scope', _scope_u,
    'generated_at', now(),
    'counts', _counts,
    'items', _items
  );
END $function$;