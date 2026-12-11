CREATE OR REPLACE FUNCTION public.returns_daily_run()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_today date := public.returns_local_today();
        v_days int := public.returns_due_soon_days();
        v_opened int := 0; v_generated int := 0; v_reminded int := 0;
        o record; p record; v_step interval; v_last date; v_res jsonb; v_q uuid; v_key text; v_sweep jsonb;
BEGIN
  IF auth.uid() IS NOT NULL OR NOT public.is_trusted_service_request() THEN
    RAISE EXCEPTION 'Not authorised to run the returns daily job' USING ERRCODE='42501';
  END IF;

  -- 1. Open periods that have ended.
  UPDATE public.reporting_periods rp
     SET status = 'OPEN', opened_at = COALESCE(rp.opened_at, now())
   WHERE rp.status = 'SCHEDULED' AND rp.period_end <= v_today
     AND EXISTS (SELECT 1 FROM public.entity_reporting_obligations eo
                  WHERE eo.id = rp.entity_reporting_obligation_id AND eo.status = 'ACTIVE');
  GET DIAGNOSTICS v_opened = ROW_COUNT;

  -- 2. Generate the current and next period for active calendar obligations (forward only).
  FOR o IN
    SELECT eo.id, eo.frequency, eo.effective_from
      FROM public.entity_reporting_obligations eo
     WHERE eo.status = 'ACTIVE'
       AND eo.frequency NOT IN ('EVENT_DRIVEN','AD_HOC')
       AND eo.effective_from <= v_today
       AND (eo.effective_to IS NULL OR eo.effective_to >= v_today)
  LOOP
    v_step := CASE o.frequency
      WHEN 'MONTHLY' THEN interval '1 month'
      WHEN 'QUARTERLY' THEN interval '3 months'
      WHEN 'SEMI_ANNUAL' THEN interval '6 months'
      ELSE interval '1 year' END;
    SELECT max(rp.period_start) INTO v_last
      FROM public.reporting_periods rp WHERE rp.entity_reporting_obligation_id = o.id;
    v_res := public.returns_generate_periods_internal(
      o.id, (v_today + v_step)::date, COALESCE(v_last, GREATEST(o.effective_from, v_today)));
    v_generated := v_generated + COALESCE((v_res->>'created')::int, 0);
  END LOOP;

  -- 3. One "due soon" reminder per period (existing Return Due Reminder event and templates).
  FOR p IN
    SELECT rp.id, rp.period_label, rp.due_date, eo.entity_id, d.name AS return_name, d.code AS return_code,
           (SELECT l.name FROM public.licensees l WHERE l.id = eo.entity_id) AS entity_name
      FROM public.reporting_periods rp
      JOIN public.entity_reporting_obligations eo ON eo.id = rp.entity_reporting_obligation_id
      LEFT JOIN public.return_definitions d ON d.id = eo.return_definition_id
     WHERE rp.status IN ('OPEN','SCHEDULED')
       AND rp.due_soon_notified_at IS NULL
       AND rp.due_date IS NOT NULL
       AND rp.due_date >= v_today
       AND rp.due_date <= v_today + v_days
       AND eo.status = 'ACTIVE'
       AND NOT EXISTS (SELECT 1 FROM public.return_filings f
                        WHERE f.reporting_period_id = rp.id
                          AND f.status IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','WITHDRAWN'))
  LOOP
    v_q := public.notification_enqueue_event('compliance.return_due', 'reporting_period', p.id,
      jsonb_build_object('entity_id', p.entity_id, 'licensee_id', p.entity_id, 'entity_name', p.entity_name,
                         'period_id', p.id, 'period_label', p.period_label,
                         'return_name', COALESCE(p.return_name, 'Return'), 'return_code', p.return_code,
                         'due_date', p.due_date, 'days_before_due', (p.due_date - v_today),
                         'module', 'returns_management', 'route', '/entity/returns',
                         'cta_url', '/entity/returns', 'cta_label', 'Open returns'),
      'due_soon');
    v_key := concat_ws('#', 'compliance.return_due', 'reporting_period', p.id::text, 'due_soon', '-');
    IF v_q IS NOT NULL
       OR EXISTS (SELECT 1 FROM public.notification_event_queue q WHERE q.idempotency_key = v_key) THEN
      UPDATE public.reporting_periods SET due_soon_notified_at = now() WHERE id = p.id;
      v_reminded := v_reminded + 1;
    END IF;
  END LOOP;

  -- 4. Staged overdue sweep.
  v_sweep := public.returns_overdue_sweep(NULL);

  PERFORM public.create_audit_log('returns_daily_run', gen_random_uuid(), 'RUN',
    jsonb_build_object('local_date', v_today, 'periods_opened', v_opened, 'periods_generated', v_generated,
                       'due_soon_reminders', v_reminded, 'due_soon_days', v_days, 'overdue_sweep', v_sweep));
  RETURN jsonb_build_object('local_date', v_today, 'periods_opened', v_opened,
                            'periods_generated', v_generated, 'due_soon_reminders', v_reminded,
                            'overdue_sweep', v_sweep);
END $function$
;
