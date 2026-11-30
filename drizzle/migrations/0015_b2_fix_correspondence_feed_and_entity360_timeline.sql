CREATE OR REPLACE FUNCTION public.correspondence_thread_feed(_filters jsonb DEFAULT '{}'::jsonb, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_staff boolean;
  v_licensee uuid;
  v_q text := NULLIF(TRIM(COALESCE(_filters->>'query', '')), '');
  v_status text := NULLIF(_filters->>'status', 'all');
  v_module text := NULLIF(_filters->>'module', 'all');
  v_direction text := NULLIF(_filters->>'direction', 'all');
  v_type text := NULLIF(_filters->>'thread_type', 'all');
  v_assignee uuid := NULLIF(_filters->>'assigned_officer_id', '')::uuid;
  v_team text := NULLIF(_filters->>'assigned_team', 'all');
  v_unread boolean := COALESCE((_filters->>'unread_only')::boolean, false);
  v_source_type text := NULLIF(_filters->>'source_type', '');
  v_source_id uuid := NULLIF(_filters->>'source_id', '')::uuid;
  v_lim integer := LEAST(GREATEST(COALESCE(_limit, 50), 1), 200);
  v_off integer := GREATEST(COALESCE(_offset, 0), 0);
  v_total integer;
  v_rows jsonb;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '42501'; END IF;
  v_staff := public.is_internal_staff(v_user);
  v_licensee := public.user_licensee_id(v_user);

  IF NOT v_staff AND v_licensee IS NULL THEN
    RETURN jsonb_build_object('rows', '[]'::jsonb, 'total', 0);
  END IF;

  CREATE TEMP TABLE IF NOT EXISTS _corr_feed_tmp (id uuid) ON COMMIT DROP;

  WITH base AS (
    SELECT t.*
      FROM public.correspondence_threads t
     WHERE (
             v_staff
             OR (t.is_entity_facing = true
                 AND ((t.licensee_id IS NOT NULL AND t.licensee_id = v_licensee)
                      OR t.created_by = v_user))
           )
       AND (v_staff = false OR public.correspondence_case_readable(t.source_type, t.source_id, v_user))
       AND (v_status IS NULL OR t.thread_state = v_status)
       AND (v_module IS NULL OR t.module = v_module)
       AND (v_type IS NULL OR t.thread_type = v_type)
       AND (v_team IS NULL OR t.assigned_team = v_team OR t.assigned_unit = v_team)
       AND (v_assignee IS NULL OR t.assigned_officer_id = v_assignee)
       AND (v_source_type IS NULL OR t.source_type = v_source_type)
       AND (v_source_id IS NULL OR t.source_id = v_source_id)
       AND (
             v_direction IS NULL
             OR (v_direction = 'internal' AND t.is_entity_facing = false)
             OR (v_direction <> 'internal' AND t.is_entity_facing = true
                 AND COALESCE(t.last_message_kind,
                              CASE WHEN t.direction = 'inbound' THEN 'external_inbound' ELSE 'external_outbound' END)
                     = CASE WHEN v_direction = 'inbound' THEN 'external_inbound' ELSE 'external_outbound' END)
           )
       AND (
             v_q IS NULL
             OR t.subject ILIKE '%' || v_q || '%'
             OR t.reference ILIKE '%' || v_q || '%'
             OR COALESCE(t.source_reference, '') ILIKE '%' || v_q || '%'
             OR COALESCE(t.sender_name, '') ILIKE '%' || v_q || '%'
             OR COALESCE(t.sender_org, '') ILIKE '%' || v_q || '%'
             OR EXISTS (SELECT 1 FROM public.licensees l
                         WHERE l.id = t.licensee_id AND l.name ILIKE '%' || v_q || '%')
             OR EXISTS (SELECT 1 FROM public.correspondence_thread_participants p
                         WHERE p.thread_id = t.id AND p.display_name ILIKE '%' || v_q || '%')
           )
  ), scored AS (
    SELECT b.*, public.correspondence_thread_unread_count(b.id, v_user) AS unread_count
      FROM base b
  ), filtered AS (
    SELECT * FROM scored WHERE v_unread = false OR unread_count > 0
  )
  SELECT COUNT(*)::int,
         COALESCE(jsonb_agg(row_to_json(page)::jsonb ORDER BY page.sort_at DESC), '[]'::jsonb)
    INTO v_total, v_rows
    FROM (
      SELECT f.id, f.reference, f.subject, f.summary, f.module, f.category, f.channel,
             f.thread_type, f.thread_state, f.priority, f.is_entity_facing,
             f.source_type, f.source_id, f.source_reference,
             f.licensee_id, f.assigned_unit, f.assigned_team, f.assigned_officer,
             f.assigned_officer_id, f.sender_name, f.sender_org,
             f.last_message_at, f.last_message_preview, f.last_message_kind,
             f.received_at, f.pending_since, f.response_due_at,
             f.sla_warned_at, f.sla_breached_at, f.closed_at, f.unread_count,
             COALESCE(f.last_message_at, f.received_at) AS sort_at,
             CASE WHEN f.is_entity_facing = false THEN 'internal'
                  WHEN COALESCE(f.last_message_kind, '') = 'external_inbound' THEN 'inbound'
                  WHEN COALESCE(f.last_message_kind, '') = 'external_outbound' THEN 'outbound'
                  ELSE f.direction END AS effective_direction,
             (SELECT l.name FROM public.licensees l WHERE l.id = f.licensee_id) AS entity_name,
             (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                        'id', p.id, 'name', p.display_name, 'role', COALESCE(p.party_role, p.party_type),
                        'is_internal', p.is_internal, 'last_read_at', p.last_read_at)
                      ORDER BY p.created_at), '[]'::jsonb)
                FROM public.correspondence_thread_participants p
               WHERE p.thread_id = f.id
                 AND (v_staff OR p.is_internal = false)) AS parties
        FROM filtered f
       ORDER BY COALESCE(f.last_message_at, f.received_at) DESC
       LIMIT v_lim OFFSET v_off
    ) page;

  RETURN jsonb_build_object(
    'rows', v_rows,
    'total', (SELECT COUNT(*)::int FROM public.correspondence_threads t
               WHERE (v_staff OR (t.is_entity_facing = true
                     AND ((t.licensee_id IS NOT NULL AND t.licensee_id = v_licensee) OR t.created_by = v_user)))),
    'page_count', v_total,
    'can_filter_assignee', v_staff
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.entity360_timeline(_entity_id uuid, _domains text[] DEFAULT NULL::text[], _from timestamp with time zone DEFAULT NULL::timestamp with time zone, _to timestamp with time zone DEFAULT NULL::timestamp with time zone, _limit integer DEFAULT 100, _offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  u uuid := auth.uid();
  lim int := LEAST(GREATEST(COALESCE(_limit,100),1), 500);
  off int := GREATEST(COALESCE(_offset,0),0);
  total int;
  events jsonb;
BEGIN
  IF u IS NULL OR NOT public.is_internal_staff(u) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF NOT public.e360_section_allowed(u, 'timeline') THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  CREATE TEMP TABLE IF NOT EXISTS _e360_tl (
    occurred_at timestamptz, domain text, event_type text,
    title text, detail text, source_table text, source_id uuid
  ) ON COMMIT DROP;
  DELETE FROM _e360_tl WHERE true;

  IF public.e360_section_allowed(u,'licences') THEN
    INSERT INTO _e360_tl
    SELECT el.effective_from, 'licensing', 'licence_linked',
      COALESCE(li.license_number, 'Licence'), li.license_type, 'entity_licenses', el.id
    FROM public.entity_licenses el LEFT JOIN public.licenses li ON li.id = el.license_id
    WHERE el.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'ownership') THEN
    INSERT INTO _e360_tl
    SELECT oi.effective_from, 'ownership', 'ownership_recorded',
      COALESCE(p.display_name,'Owner'),
      concat_ws(' ', oi.economic_interest_percentage::text, '% economic interest'),
      'ownership_interests', oi.id
    FROM public.ownership_interests oi LEFT JOIN public.parties p ON p.id = oi.owner_party_id
    WHERE oi.owned_entity_id = _entity_id;

    INSERT INTO _e360_tl
    SELECT a.effective_from, 'governance', 'appointment_recorded',
      COALESCE(p.display_name,'Officer'), rt.label, 'entity_appointments', a.id
    FROM public.entity_appointments a
    LEFT JOIN public.parties p ON p.id = a.person_party_id
    LEFT JOIN public.role_types rt ON rt.id = a.role_type_id
    WHERE a.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'returns') THEN
    INSERT INTO _e360_tl
    SELECT COALESCE(rf.submitted_at, rf.created_at), 'returns', 'filing_' || rf.status,
      rf.filing_reference, pr.period_label, 'return_filings', rf.id
    FROM public.return_filings rf
    LEFT JOIN public.reporting_periods pr ON pr.id = rf.reporting_period_id
    WHERE rf.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'risk') THEN
    INSERT INTO _e360_tl
    SELECT COALESCE(r.assessment_date::timestamptz, r.created_at), 'risk', 'risk_rating_set',
      r.overall_rating, r.notes, 'risk_ratings', r.id
    FROM public.risk_ratings r WHERE r.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'examinations') THEN
    INSERT INTO _e360_tl
    SELECT e.created_at, 'examination', 'examination_' || COALESCE(e.stage,'opened'),
      e.reference, e.title, 'examinations', e.id
    FROM public.examinations e WHERE e.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'enforcement') THEN
    INSERT INTO _e360_tl
    SELECT COALESCE(ea.date_opened::timestamptz, ea.created_at), 'enforcement', 'enforcement_' || ea.status,
      ea.case_number, ea.enforcement_type, 'enforcement_actions', ea.id
    FROM public.enforcement_actions ea WHERE ea.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'market_conduct') THEN
    INSERT INTO _e360_tl
    SELECT c.created_at, 'conduct', 'complaint_' || c.status, c.complaint_number, c.subject,
      'complaints', c.id
    FROM public.complaints c WHERE c.licensee_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'aml') THEN
    INSERT INTO _e360_tl
    SELECT a.assessment_date::timestamptz, 'aml', 'aml_assessment_' || a.status,
      a.reference, a.residual_rating, 'aml_assessments', a.id
    FROM public.aml_assessments a WHERE a.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'resilience') THEN
    INSERT INTO _e360_tl
    SELECT ri.occurred_at, 'resilience', 'incident_' || ri.status, ri.reference, ri.summary,
      'resilience_incidents', ri.id
    FROM public.resilience_incidents ri WHERE ri.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'regulatory_requests') THEN
    INSERT INTO _e360_tl
    SELECT rr.created_at, 'requests', 'request_' || rr.status, rr.request_number, rr.summary,
      'regulatory_requests', rr.id
    FROM public.regulatory_requests rr WHERE rr.entity_id = _entity_id;

    INSERT INTO _e360_tl
    SELECT cs.created_at, 'change', 'change_set_' || cs.status, cs.change_set_number, cs.summary,
      'entity_change_sets', cs.id
    FROM public.entity_change_sets cs WHERE cs.entity_id = _entity_id;
  END IF;

  IF public.e360_section_allowed(u,'correspondence') THEN
    INSERT INTO _e360_tl
    SELECT COALESCE(t.received_at, t.created_at), 'correspondence', 'thread_' || t.status,
      t.reference, t.subject, 'correspondence_threads', t.id
    FROM public.correspondence_threads t WHERE t.licensee_id = _entity_id;
  END IF;

  SELECT count(*) INTO total FROM _e360_tl
  WHERE occurred_at IS NOT NULL
    AND (_domains IS NULL OR domain = ANY(_domains))
    AND (_from IS NULL OR occurred_at >= _from)
    AND (_to IS NULL OR occurred_at <= _to);

  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.occurred_at DESC), '[]'::jsonb) INTO events
  FROM (
    SELECT * FROM _e360_tl
    WHERE occurred_at IS NOT NULL
      AND (_domains IS NULL OR domain = ANY(_domains))
      AND (_from IS NULL OR occurred_at >= _from)
      AND (_to IS NULL OR occurred_at <= _to)
    ORDER BY occurred_at DESC
    LIMIT lim OFFSET off
  ) t;

  RETURN jsonb_build_object('total', total, 'limit', lim, 'offset', off, 'events', events);
END;
$function$;