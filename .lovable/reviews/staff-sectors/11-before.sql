CREATE OR REPLACE FUNCTION public.application_work_queue(_stages text[] DEFAULT NULL::text[], _statuses text[] DEFAULT NULL::text[], _sla_states text[] DEFAULT NULL::text[], _waiting_on text DEFAULT NULL::text, _categories text[] DEFAULT NULL::text[], _license_type text DEFAULT NULL::text, _entity_id uuid DEFAULT NULL::uuid, _regulator_id uuid DEFAULT NULL::uuid, _sector_id uuid DEFAULT NULL::uuid, _assigned_to uuid DEFAULT NULL::uuid, _unassigned boolean DEFAULT false, _priorities text[] DEFAULT NULL::text[], _submitted_from timestamp with time zone DEFAULT NULL::timestamp with time zone, _submitted_to timestamp with time zone DEFAULT NULL::timestamp with time zone, _search text DEFAULT NULL::text, _include_closed boolean DEFAULT false, _include_drafts boolean DEFAULT false, _sort text DEFAULT 'priority'::text, _limit integer DEFAULT 25, _offset integer DEFAULT 0)
 RETURNS TABLE(application_id uuid, application_number text, applicant_id uuid, applicant_name text, entity_id uuid, entity_name text, application_category text, license_type text, stage text, stage_label text, status text, status_label text, owner_user_id uuid, owner_name text, team text, priority text, priority_reason text, priority_source text, sla_due_at timestamp with time zone, sla_state text, waiting_on text, blocker_count integer, blockers jsonb, next_action_code text, next_action_label text, next_action_permission text, next_action_href text, submitted_at timestamp with time zone, last_activity_at timestamp with time zone, current_workflow_step text, canonical_href text, total_count bigint)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  WITH scoped AS (
    SELECT v.* FROM public.v_application_case_state v
     WHERE (_include_closed OR NOT v.is_terminal)
       AND (_include_drafts OR v.status <> 'draft')
       AND (_stages IS NULL OR v.stage = ANY(_stages))
       AND (_statuses IS NULL OR v.status = ANY(_statuses))
       AND (_sla_states IS NULL OR v.sla_state = ANY(_sla_states))
       AND (_waiting_on IS NULL OR v.waiting_on = _waiting_on)
       AND (_categories IS NULL OR v.application_category = ANY(_categories))
       AND (_license_type IS NULL OR v.license_type ILIKE '%' || _license_type || '%')
       AND (_entity_id IS NULL OR v.entity_id = _entity_id)
       AND (_regulator_id IS NULL OR v.regulator_id = _regulator_id)
       AND (_sector_id IS NULL OR EXISTS (
             SELECT 1 FROM public.applications a WHERE a.id = v.id
              AND (a.data->>'sector_id' = _sector_id::text
                OR a.data->>'resolved_sector_id' = _sector_id::text)))
       AND (_assigned_to IS NULL OR v.owner_user_id = _assigned_to)
       AND (NOT _unassigned OR v.owner_user_id IS NULL)
       AND (_priorities IS NULL OR v.priority = ANY(_priorities))
       AND (_submitted_from IS NULL OR v.submitted_at >= _submitted_from)
       AND (_submitted_to IS NULL OR v.submitted_at <= _submitted_to)
       AND (_search IS NULL OR btrim(_search) = '' OR
            v.application_number ILIKE '%' || btrim(_search) || '%' OR
            coalesce(v.applicant_name, '') ILIKE '%' || btrim(_search) || '%' OR
            coalesce(v.entity_name, '') ILIKE '%' || btrim(_search) || '%' OR
            coalesce(v.license_type, '') ILIKE '%' || btrim(_search) || '%')
  ), counted AS (SELECT count(*) AS n FROM scoped)
  SELECT s.id, s.application_number, s.applicant_id,
         CASE WHEN s.applicant_org IS NOT NULL AND s.applicant_org <> s.applicant_name
              THEN s.applicant_name || ' (' || s.applicant_org || ')' ELSE s.applicant_name END,
         s.entity_id, s.entity_name, s.application_category, s.license_type,
         s.stage, s.stage_label, s.status, s.status_label,
         s.owner_user_id, s.owner_name, s.team,
         s.priority, s.priority_reason, s.priority_source,
         s.sla_due_at, s.sla_state, s.waiting_on,
         jsonb_array_length(b.blockers)::int, b.blockers,
         na->>'code', na->>'label', na->>'permission', s.canonical_href,
         s.submitted_at, s.last_activity_at, s.current_step_name, s.canonical_href, counted.n
    FROM scoped s
    CROSS JOIN counted
    CROSS JOIN LATERAL (SELECT public.application_blockers(s.id) AS blockers) b
    CROSS JOIN LATERAL (SELECT public.application_next_action(s.stage, 'internal') AS na) n(na)
   ORDER BY
     CASE WHEN _sort = 'priority' THEN
       CASE s.priority WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 WHEN 'low' THEN 3 ELSE 4 END
       ELSE NULL END NULLS LAST,
     CASE WHEN _sort = 'sla' THEN
       CASE s.sla_state WHEN 'breached' THEN 0 WHEN 'due_soon' THEN 1 WHEN 'on_track' THEN 2 ELSE 3 END
       ELSE NULL END NULLS LAST,
     CASE WHEN _sort = 'submitted_asc' THEN coalesce(s.submitted_at, s.created_at) ELSE NULL END ASC NULLS LAST,
     CASE WHEN _sort = 'submitted_desc' THEN coalesce(s.submitted_at, s.created_at) ELSE NULL END DESC NULLS LAST,
     CASE WHEN _sort = 'applicant' THEN s.applicant_name ELSE NULL END ASC NULLS LAST,
     CASE WHEN _sort = 'app_number' THEN s.application_number ELSE NULL END ASC NULLS LAST,
     s.sla_due_at NULLS LAST, coalesce(s.submitted_at, s.created_at) DESC
   LIMIT greatest(1, least(coalesce(_limit, 25), 200)) OFFSET greatest(0, coalesce(_offset, 0));
$function$;

DROP POLICY IF EXISTS applications_read ON public.applications; CREATE POLICY applications_read ON public.applications FOR SELECT TO authenticated USING ((( SELECT application_read_all(( SELECT auth.uid() AS uid)) AS application_read_all) OR (regulator_id = ANY (( SELECT application_read_regulators(( SELECT auth.uid() AS uid)) AS application_read_regulators)::uuid[])) OR (((regulator_id IS NULL) OR (applicant_id = ( SELECT auth.uid() AS uid)) OR (( SELECT application_read_regulators(( SELECT auth.uid() AS uid)) AS application_read_regulators) IS NULL)) AND can_read_application(( SELECT auth.uid() AS uid), id))));
