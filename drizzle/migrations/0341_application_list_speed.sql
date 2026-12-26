-- The same rule as application_within_responsibility, answered once per reader for the list: 'regulator' for a whole regulator,
-- 'regulator:sector' for a sector responsibility. NULL when the reader must be checked application by application.
CREATE OR REPLACE FUNCTION public.application_read_keys(_user uuid) RETURNS text[]
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE fn uuid; regs uuid[];
BEGIN
 IF _user IS NULL OR NOT public.is_internal_staff(_user) OR public.has_external_role(_user)
  OR NOT (public.has_permission(_user,'application_management','view') OR public.has_permission(_user,'application_management','view_all_entities')) THEN RETURN NULL; END IF;
 regs:=public.application_read_regulators(_user);
 IF regs IS NOT NULL THEN RETURN regs::text[]; END IF;
 fn:=(SELECT id FROM public.regulatory_functions WHERE module_key='license_management' AND status='active');
 IF fn IS NULL OR EXISTS(SELECT 1 FROM public.staff_portfolios p JOIN public.staff_portfolio_scopes s ON s.portfolio_id=p.id WHERE p.user_id=_user AND p.status='active' AND s.ended_at IS NULL AND s.scope_kind<>'sector' AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=fn)) THEN RETURN NULL; END IF;
 RETURN COALESCE((SELECT array_agg(DISTINCT k) FROM (
  SELECT p.regulator_id::text k FROM public.staff_portfolios p WHERE p.user_id=_user AND p.status='active' AND p.coverage_mode='all' AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=fn) AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now())
  UNION SELECT p.regulator_id::text||':'||s.sector_id::text FROM public.staff_portfolios p JOIN public.staff_portfolio_scopes s ON s.portfolio_id=p.id AND s.scope_kind='sector' AND s.ended_at IS NULL
   WHERE p.user_id=_user AND p.status='active' AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=fn) AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now())
     AND COALESCE(s.effective_from,p.effective_from)<=now() AND (COALESCE(s.effective_to,p.effective_to) IS NULL OR COALESCE(s.effective_to,p.effective_to)>now())
 ) x WHERE k IS NOT NULL),'{}'::text[]);
END $f$;
REVOKE ALL ON FUNCTION public.application_read_keys(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.application_read_keys(uuid) TO authenticated,service_role;
DROP POLICY IF EXISTS applications_read ON public.applications;
CREATE POLICY applications_read ON public.applications FOR SELECT TO authenticated USING (
 (SELECT public.application_read_all((SELECT auth.uid())))
 OR regulator_id::text=ANY((SELECT public.application_read_keys((SELECT auth.uid())))::text[])
 OR (regulator_id::text||':'||lower(data->>'sector_id'))=ANY((SELECT public.application_read_keys((SELECT auth.uid())))::text[])
 OR ((regulator_id IS NULL OR applicant_id=(SELECT auth.uid()) OR COALESCE(data->>'sector_id','') !~ '^[0-9a-fA-F-]{36}$' OR (SELECT public.application_read_keys((SELECT auth.uid()))) IS NULL) AND public.can_read_application((SELECT auth.uid()),id)));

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
  , page AS (
    SELECT s.*, row_number() OVER (ORDER BY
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
     s.sla_due_at NULLS LAST, coalesce(s.submitted_at, s.created_at) DESC) AS rn
      FROM scoped s
     ORDER BY rn
     LIMIT greatest(1, least(coalesce(_limit, 25), 200)) OFFSET greatest(0, coalesce(_offset, 0)))
  -- Blockers are worked out only for the rows shown, not for every application in the queue.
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
    FROM page s
    CROSS JOIN counted
    CROSS JOIN LATERAL (SELECT public.application_blockers(s.id) AS blockers) b
    CROSS JOIN LATERAL (SELECT public.application_next_action(s.stage, 'internal') AS na) n(na)
   ORDER BY s.rn;
$function$;
