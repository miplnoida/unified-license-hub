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
$function$

