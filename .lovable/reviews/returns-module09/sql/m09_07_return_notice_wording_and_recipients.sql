-- Module 09: return notices had blank gaps ("Return  for ...", "was due by  ") and
-- did not reach the institution's users or the reviewers of the current level,
-- because the notice wording and the recipient rules read names the returns
-- service did not supply. The event now carries those names. No template,
-- recipient rule or access rule is changed.
CREATE OR REPLACE FUNCTION public.returns_notify(_event_key text, _filing_id uuid, _payload jsonb DEFAULT '{}'::jsonb, _suffix text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE f record; v_payload jsonb;
BEGIN
  SELECT fi.id, fi.filing_reference, fi.entity_id, fi.status, fi.current_version_number,
         d.name AS definition_name, d.code AS definition_code,
         p.period_label, p.due_date,
         (SELECT l.name FROM public.licensees l WHERE l.id = fi.entity_id) AS entity_name
    INTO f
    FROM public.return_filings fi
    LEFT JOIN public.return_definitions d ON d.id = fi.return_definition_id
    LEFT JOIN public.reporting_periods p ON p.id = fi.reporting_period_id
   WHERE fi.id = _filing_id;
  IF f.id IS NULL THEN RETURN; END IF;

  v_payload := COALESCE(_payload,'{}'::jsonb) || jsonb_build_object(
    'filing_id', f.id,
    'filing_reference', f.filing_reference,
    'entity_id', f.entity_id,
    'entity_name', f.entity_name,
    'return_name', f.definition_name,
    'return_code', f.definition_code,
    'period_label', f.period_label,
    'due_date', f.due_date,
    'status', f.status,
    'version_number', f.current_version_number,
    'route', '/returns/filings/' || f.id::text,
    'module', 'returns_management');

  -- Names the notice wording and the recipient rules read. Without them the notice
  -- text had blank gaps and the institution's users and the current reviewers were
  -- never addressed. Values already supplied by the caller are kept.
  v_payload := jsonb_strip_nulls(jsonb_build_object(
    'licensee_id', f.entity_id,
    'return_unique_id', f.filing_reference,
    'unique_id', f.filing_reference,
    'return_period', f.period_label,
    'period', f.period_label,
    'return_year', '',
    'new_status', f.status,
    'reason', v_payload->>'message',
    'sector_id', public.entity_regulatory_scope(f.entity_id)->>'sector_id',
    'subsector_id', public.entity_regulatory_scope(f.entity_id)->>'sub_sector_id',
    'current_step_id', (SELECT wi.current_step_id FROM public.workflow_instances wi
                         WHERE wi.entity_type = 'return_filing' AND wi.entity_id = f.id
                         ORDER BY wi.created_at DESC LIMIT 1),
    'submitted_by', (SELECT ver.submitted_by FROM public.return_filing_versions ver
                      WHERE ver.return_filing_id = f.id AND ver.submitted_by IS NOT NULL
                      ORDER BY ver.version_number DESC LIMIT 1),
    'submitted_by_name', (SELECT pr.full_name FROM public.return_filing_versions ver
                           JOIN public.profiles pr ON pr.id = ver.submitted_by
                          WHERE ver.return_filing_id = f.id
                          ORDER BY ver.version_number DESC LIMIT 1)
  )) || v_payload;

  PERFORM public.notification_enqueue_event(
    _event_key, 'return_filing', f.id, v_payload, _suffix);
END $function$;

CREATE OR REPLACE FUNCTION public.returns_overdue_sweep(_as_of date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_tz text := public.returns_local_time_zone();
        v_today date := public.returns_local_today();
        v_as_of date;
        v_started date; v_first boolean := false; v_summary jsonb;
        v_recorded int := 0; v_baseline int := 0; v_notices int := 0; v_escalations int := 0;
        r record; s record; v_days int; v_is_base boolean; v_event uuid; v_esc uuid; v_reason text;
BEGIN
  IF auth.uid() IS NOT NULL THEN
    PERFORM public.returns_require('workflow_action');
  ELSIF NOT public.is_trusted_service_request() THEN
    RAISE EXCEPTION 'Not authorised to run the overdue sweep' USING ERRCODE='42501';
  END IF;

  -- Local date of the regulator; a caller can look back but never ahead of today.
  v_as_of := LEAST(COALESCE(_as_of, v_today), v_today);

  SELECT (js.value->>'started_on')::date INTO v_started
    FROM public.returns_job_state js WHERE js.key = 'overdue_staging';

  IF v_started IS NULL THEN
    v_first := true;
    v_started := v_as_of;
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
             'reporting_period_id', p.id, 'period_label', p.period_label,
             'entity_id', o.entity_id,
             'entity_name', (SELECT l.name FROM public.licensees l WHERE l.id = o.entity_id),
             'return_name', d.name, 'due_date', p.due_date, 'days_late', (v_as_of - p.due_date),
             'return_filing_id', f.id, 'filing_status', COALESCE(f.status, 'NOT_STARTED'))
             ORDER BY p.due_date), '[]'::jsonb)
      INTO v_summary
      FROM public.reporting_periods p
      JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
      LEFT JOIN public.return_definitions d ON d.id = o.return_definition_id
      LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
     WHERE p.status IN ('OPEN','SCHEDULED')
       AND p.due_date IS NOT NULL
       AND (v_as_of - p.due_date) >= 30
       AND COALESCE(f.status,'NONE') NOT IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','WITHDRAWN')
       AND f.accepted_version_id IS NULL;

    INSERT INTO public.returns_job_state(key, value)
    VALUES ('overdue_staging', jsonb_build_object(
              'started_on', v_started, 'recorded_at', now(),
              'late_30_plus_count', jsonb_array_length(v_summary),
              'late_30_plus_at_start', v_summary))
    ON CONFLICT (key) DO NOTHING;

    PERFORM public.create_audit_log('return_overdue_sweep', gen_random_uuid(), 'BASELINE',
      jsonb_build_object('started_on', v_started,
                         'late_30_plus_count', jsonb_array_length(v_summary),
                         'late_30_plus', v_summary,
                         'note', 'Returns already 30 or more days late when staged tracking started. Recorded as baseline: no notice and no escalation were created. For manual supervisory review.'));
  END IF;

  FOR r IN
    SELECT p.id AS period_id, p.due_date, p.period_label,
           (p.created_at AT TIME ZONE v_tz)::date AS created_on,
           p.entity_reporting_obligation_id AS obligation_id,
           o.entity_id, o.return_definition_id, f.id AS filing_id, f.status AS filing_status,
           d.name AS return_name
      FROM public.reporting_periods p
      JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
      LEFT JOIN public.return_definitions d ON d.id = o.return_definition_id
      LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
     WHERE p.status IN ('OPEN','SCHEDULED')
       AND p.due_date IS NOT NULL
       AND p.due_date < v_as_of
       AND COALESCE(f.status,'NONE') NOT IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','WITHDRAWN')
       AND f.accepted_version_id IS NULL
       -- A pending extension request pauses the stages. A granted one has already moved
       -- p.due_date; a refused or withdrawn one leaves the original date in force.
       AND NOT EXISTS (SELECT 1 FROM public.return_filing_extensions x
                        WHERE x.reporting_period_id = p.id AND x.status = 'REQUESTED')
  LOOP
    v_days := v_as_of - r.due_date;

    FOR s IN
      SELECT t.stage, t.day_n
        FROM (VALUES ('LATE', 1), ('FOLLOW_UP', 7), ('ESCALATED', 30)) AS t(stage, day_n)
       WHERE t.day_n <= v_days
       ORDER BY t.day_n
    LOOP
      CONTINUE WHEN EXISTS (SELECT 1 FROM public.return_overdue_events e
                             WHERE e.reporting_period_id = r.period_id AND e.stage = s.stage);

      -- Baseline: the stage date fell before the period existed or before staged tracking started.
      v_is_base := (r.due_date + s.day_n) < GREATEST(r.created_on, v_started);

      v_event := NULL;
      INSERT INTO public.return_overdue_events(
        reporting_period_id, entity_reporting_obligation_id, entity_id, return_definition_id,
        return_filing_id, effective_due_date, as_of_date, days_late, filing_status, stage, is_baseline)
      VALUES (r.period_id, r.obligation_id, r.entity_id, r.return_definition_id, r.filing_id,
              r.due_date, v_as_of, v_days, COALESCE(r.filing_status,'NOT_STARTED'), s.stage, v_is_base)
      ON CONFLICT DO NOTHING
      RETURNING id INTO v_event;
      CONTINUE WHEN v_event IS NULL;

      v_recorded := v_recorded + 1;
      IF v_is_base THEN
        v_baseline := v_baseline + 1;
        CONTINUE;
      END IF;

      -- One notice per stage per period.
      IF r.filing_id IS NOT NULL THEN
        PERFORM public.returns_notify('return.overdue', r.filing_id,
          jsonb_build_object('stage', s.stage, 'days_late', v_days, 'as_of', v_as_of,
                             'effective_due_date', r.due_date),
          s.stage);
      ELSE
        PERFORM public.notification_enqueue_event('return.overdue', 'reporting_period', r.period_id,
          jsonb_build_object('entity_id', r.entity_id, 'licensee_id', r.entity_id,
                             'entity_name', (SELECT l.name FROM public.licensees l WHERE l.id = r.entity_id),
                             'return_name', r.return_name, 'return_period', r.period_label,
                             'period', r.period_label, 'return_year', '', 'due_date', r.due_date,
                             'period_id', r.period_id, 'stage', s.stage,
                             'effective_due_date', r.due_date, 'days_late', v_days,
                             'module','returns_management','route','/entity/returns'),
          s.stage);
      END IF;
      v_notices := v_notices + 1;

      -- Day 30: one prudential escalation for the institution, linked to the reporting period.
      IF s.stage = 'ESCALATED'
         AND NOT EXISTS (SELECT 1 FROM public.prudential_escalations pe
                          WHERE pe.related_type = 'reporting_period' AND pe.related_id = r.period_id
                            AND pe.escalation_type = 'late_return') THEN
        v_reason := format('Return "%s" for period %s is %s days late (due %s) and has not been filed.',
                           COALESCE(r.return_name, 'return'), r.period_label, v_days,
                           to_char(r.due_date, 'DD Mon YYYY'));
        v_esc := NULL;
        INSERT INTO public.prudential_escalations(
          entity_id, escalation_type, reason, related_type, related_id, priority, evidence, status, created_by)
        VALUES (r.entity_id, 'late_return', v_reason, 'reporting_period', r.period_id, 'high',
                jsonb_strip_nulls(jsonb_build_object(
                  'source', 'returns_overdue_sweep', 'stage', 'ESCALATED',
                  'reporting_period_id', r.period_id, 'period_label', r.period_label,
                  'entity_reporting_obligation_id', r.obligation_id,
                  'return_definition_id', r.return_definition_id,
                  'return_filing_id', r.filing_id,
                  'due_date', r.due_date, 'days_late', v_days, 'as_of', v_as_of,
                  'overdue_event_id', v_event)),
                'open', NULL)
        RETURNING id INTO v_esc;

        UPDATE public.return_overdue_events SET prudential_escalation_id = v_esc WHERE id = v_event;
        PERFORM public.prudential_audit_event('prudential_escalation_raised', 'prudential_escalation', v_esc,
          NULL, NULL,
          jsonb_build_object('entity_id', r.entity_id, 'related_type', 'reporting_period',
                             'related_id', r.period_id, 'automatic', true),
          v_reason, 'CREATE');
        v_escalations := v_escalations + 1;
      END IF;
    END LOOP;
  END LOOP;

  PERFORM public.create_audit_log('return_overdue_sweep', gen_random_uuid(), 'RUN',
    jsonb_build_object('as_of', v_as_of, 'recorded', v_recorded, 'baseline', v_baseline,
                       'notices', v_notices, 'escalations', v_escalations, 'first_run', v_first));
  RETURN jsonb_build_object('as_of', v_as_of, 'recorded', v_recorded, 'baseline', v_baseline,
                            'notices', v_notices, 'escalations', v_escalations, 'first_run', v_first);
END $function$;
