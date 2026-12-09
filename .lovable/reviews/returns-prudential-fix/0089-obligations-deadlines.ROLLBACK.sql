-- Rollback for drizzle migration 0089_returns_obligations_and_deadlines.
-- Restores the previous derive, period-generation and overdue routines, removes the licence trigger, the
-- daily job and the new helper routines. The stage/escalation columns on return_overdue_events are kept
-- (data written by the new sweep stays readable); only their unique index is removed.

-- previous definition from drizzle/migrations/0002_fix_derive_obligations_delete_where.sql
CREATE OR REPLACE FUNCTION public.returns_derive_entity_obligations(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_created int := 0; v_closed int := 0; r record; v_ent record;
        v_sectors uuid[]; v_has_licence boolean := false;
BEGIN
  PERFORM public.returns_require('manage_config');
  SELECT id, sector_id, sub_sector_id, category_id, license_id, lifecycle_stage_id, status
    INTO v_ent FROM public.licensees WHERE id = _entity_id;
  IF v_ent.id IS NULL THEN RAISE EXCEPTION 'Entity not found'; END IF;

  CREATE TEMP TABLE IF NOT EXISTS _rdeo_lic (license_id uuid, sector_id uuid, status text) ON COMMIT DROP;
  DELETE FROM _rdeo_lic WHERE true;
  INSERT INTO _rdeo_lic (license_id, sector_id, status)
  SELECT DISTINCT l.id, l.sector_id, lower(trim(COALESCE(l.status, '')))
    FROM public.licenses l
   WHERE l.holder_id = _entity_id
      OR l.id = v_ent.license_id
      OR EXISTS (
        SELECT 1 FROM public.entity_licenses el
         WHERE el.license_id = l.id AND el.entity_id = _entity_id
           AND (el.effective_to IS NULL OR el.effective_to > now()));

  SELECT EXISTS (
    SELECT 1 FROM _rdeo_lic
     WHERE status IN ('active','approved','issued','valid','in_good_standing')
  ) INTO v_has_licence;

  SELECT ARRAY(
    SELECT DISTINCT public.sector_effective_id(x.sid)
      FROM (
        SELECT v_ent.sector_id AS sid
        UNION
        SELECT sector_id FROM _rdeo_lic
         WHERE status IN ('active','approved','issued','valid','in_good_standing')
      ) x
     WHERE x.sid IS NOT NULL
  ) INTO v_sectors;

  FOR r IN
    SELECT DISTINCT ON (ru.return_definition_id) ru.*, d.frequency AS def_frequency,
           d.due_days_after_period_end AS def_due_days
      FROM public.reporting_obligation_rules ru
      JOIN public.return_definitions d ON d.id = ru.return_definition_id
     WHERE ru.is_active AND d.is_active AND d.status = 'ACTIVE'
       AND ru.effective_from <= CURRENT_DATE
       AND (ru.effective_to IS NULL OR ru.effective_to >= CURRENT_DATE)
       AND (ru.sector_id IS NULL OR ru.sector_id = ANY(v_sectors))
       AND (ru.sub_sector_id IS NULL OR ru.sub_sector_id = v_ent.sub_sector_id)
       AND (ru.category_id IS NULL OR ru.category_id = v_ent.category_id)
       AND (ru.lifecycle_stage_id IS NULL OR ru.lifecycle_stage_id = v_ent.lifecycle_stage_id)
       AND (NOT ru.requires_active_license OR v_has_licence)
     ORDER BY ru.return_definition_id, ru.priority ASC, ru.effective_from DESC
  LOOP
    IF EXISTS (SELECT 1 FROM public.entity_reporting_obligations o
                WHERE o.entity_id = _entity_id AND o.return_definition_id = r.return_definition_id
                  AND o.status = 'ACTIVE') THEN
      CONTINUE;
    END IF;
    INSERT INTO public.entity_reporting_obligations(
      entity_id, return_definition_id, source_rule_id, origin, frequency,
      due_days_after_period_end, effective_from, created_by)
    VALUES (_entity_id, r.return_definition_id, r.id, 'RULE',
      COALESCE(r.frequency_override, r.def_frequency),
      COALESCE(r.due_days_override, r.def_due_days),
      r.effective_from, auth.uid())
    ON CONFLICT DO NOTHING;
    v_created := v_created + 1;
  END LOOP;

  UPDATE public.entity_reporting_obligations o
     SET status = 'CLOSED', closed_reason = 'Applicability rule no longer matches', effective_to = CURRENT_DATE
   WHERE o.entity_id = _entity_id AND o.status = 'ACTIVE' AND o.origin = 'RULE'
     AND NOT EXISTS (SELECT 1 FROM public.return_filings f WHERE f.entity_reporting_obligation_id = o.id)
     AND (o.source_rule_id IS NULL OR NOT EXISTS (
        SELECT 1 FROM public.reporting_obligation_rules ru
         WHERE ru.id = o.source_rule_id AND ru.is_active
           AND (ru.effective_to IS NULL OR ru.effective_to >= CURRENT_DATE)));
  v_closed := 0;

  PERFORM public.create_audit_log('entity', _entity_id, 'DERIVE_REPORTING_OBLIGATIONS',
    jsonb_build_object('created', v_created));
  RETURN jsonb_build_object('created', v_created, 'closed', v_closed);
END $function$;

-- previous definition from supabase/migrations/20260820095548_c80e56e2-90d6-4cf1-b067-311399304c7e.sql
CREATE OR REPLACE FUNCTION public.returns_generate_periods(_obligation_id uuid, _through date DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE o record; v_start date; v_end date; v_step interval; v_label text; v_count int := 0;
        v_through date := COALESCE(_through, CURRENT_DATE);
BEGIN
  PERFORM public.returns_require('manage_config');
  SELECT * INTO o FROM public.entity_reporting_obligations WHERE id = _obligation_id;
  IF o.id IS NULL THEN RAISE EXCEPTION 'Obligation not found'; END IF;
  IF o.frequency IN ('EVENT_DRIVEN','AD_HOC') THEN
    RETURN jsonb_build_object('created', 0, 'reason', 'Event-driven obligations have no calendar periods');
  END IF;

  v_step := CASE o.frequency
    WHEN 'MONTHLY' THEN interval '1 month'
    WHEN 'QUARTERLY' THEN interval '3 months'
    WHEN 'SEMI_ANNUAL' THEN interval '6 months'
    ELSE interval '1 year' END;

  v_start := date_trunc(CASE o.frequency WHEN 'MONTHLY' THEN 'month'
                                         WHEN 'ANNUAL' THEN 'year' ELSE 'quarter' END,
                        o.effective_from)::date;
  IF o.frequency = 'SEMI_ANNUAL' THEN
    v_start := make_date(EXTRACT(YEAR FROM o.effective_from)::int,
                         CASE WHEN EXTRACT(MONTH FROM o.effective_from) <= 6 THEN 1 ELSE 7 END, 1);
  END IF;

  WHILE v_start <= v_through LOOP
    v_end := (v_start + v_step - interval '1 day')::date;
    v_label := CASE o.frequency
      WHEN 'MONTHLY' THEN to_char(v_start, 'YYYY-MM')
      WHEN 'QUARTERLY' THEN to_char(v_start, 'YYYY') || '-Q' || EXTRACT(QUARTER FROM v_start)::int
      WHEN 'SEMI_ANNUAL' THEN to_char(v_start, 'YYYY') || '-H' ||
        CASE WHEN EXTRACT(MONTH FROM v_start) <= 6 THEN 1 ELSE 2 END
      ELSE to_char(v_start, 'YYYY') END;

    INSERT INTO public.reporting_periods(
      entity_reporting_obligation_id, period_label, period_start, period_end, due_date, status, opened_at)
    VALUES (_obligation_id, v_label, v_start, v_end,
            v_end + o.due_days_after_period_end,
            CASE WHEN v_end <= CURRENT_DATE THEN 'OPEN' ELSE 'SCHEDULED' END,
            CASE WHEN v_end <= CURRENT_DATE THEN now() END)
    ON CONFLICT (entity_reporting_obligation_id, period_start, period_end) DO NOTHING;
    IF FOUND THEN v_count := v_count + 1; END IF;
    v_start := (v_start + v_step)::date;
  END LOOP;

  UPDATE public.entity_reporting_obligations SET next_due_date = (
    SELECT min(p.due_date) FROM public.reporting_periods p
      LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
     WHERE p.entity_reporting_obligation_id = _obligation_id
       AND p.status IN ('OPEN','SCHEDULED')
       AND (f.id IS NULL OR f.status NOT IN ('ACCEPTED','WITHDRAWN')))
   WHERE id = _obligation_id;

  RETURN jsonb_build_object('created', v_count);
END $$;

-- previous definition from supabase/migrations/20260830074316_f5d7ca41-566f-4866-90de-38fd4e0918b5.sql
CREATE OR REPLACE FUNCTION public.returns_overdue_sweep(_as_of date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_as_of date := COALESCE(_as_of, (now() AT TIME ZONE 'UTC')::date);
        v_inserted int := 0; r record;
BEGIN
  IF auth.uid() IS NOT NULL THEN
    PERFORM public.returns_require('workflow_action');
  ELSIF NOT public.is_trusted_service_request() THEN
    RAISE EXCEPTION 'Not authorised to run the overdue sweep' USING ERRCODE='42501';
  END IF;

  FOR r IN
    SELECT p.id AS period_id, p.due_date, p.entity_reporting_obligation_id AS obligation_id,
           o.entity_id, o.return_definition_id, f.id AS filing_id, f.status AS filing_status
      FROM public.reporting_periods p
      JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
      LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
     WHERE p.status IN ('OPEN','SCHEDULED')
       AND p.due_date IS NOT NULL
       AND p.due_date < v_as_of
       AND COALESCE(f.status,'NONE') NOT IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','WITHDRAWN')
       AND NOT EXISTS (SELECT 1 FROM public.return_filing_extensions x
                        WHERE x.reporting_period_id = p.id AND x.status = 'REQUESTED')
  LOOP
    INSERT INTO public.return_overdue_events(
      reporting_period_id, entity_reporting_obligation_id, entity_id, return_definition_id,
      return_filing_id, effective_due_date, as_of_date, days_late, filing_status)
    VALUES (r.period_id, r.obligation_id, r.entity_id, r.return_definition_id, r.filing_id,
            r.due_date, v_as_of, (v_as_of - r.due_date), COALESCE(r.filing_status,'NOT_STARTED'))
    ON CONFLICT (reporting_period_id, as_of_date) DO NOTHING;

    IF FOUND THEN
      v_inserted := v_inserted + 1;
      IF r.filing_id IS NOT NULL THEN
        PERFORM public.returns_notify('return.overdue', r.filing_id,
          jsonb_build_object('days_late', (v_as_of - r.due_date), 'as_of', v_as_of,
                             'effective_due_date', r.due_date),
          v_as_of::text);
      ELSE
        PERFORM public.notification_enqueue_event('return.overdue', 'reporting_period', r.period_id,
          jsonb_build_object('entity_id', r.entity_id, 'period_id', r.period_id,
                             'effective_due_date', r.due_date, 'days_late', (v_as_of - r.due_date),
                             'module','returns_management','route','/entity/returns'),
          v_as_of::text);
      END IF;
    END IF;
  END LOOP;

  PERFORM public.create_audit_log('return_overdue_sweep', gen_random_uuid(), 'RUN',
    jsonb_build_object('as_of', v_as_of, 'recorded', v_inserted));
  RETURN jsonb_build_object('as_of', v_as_of, 'recorded', v_inserted);
END $function$;

SELECT cron.unschedule(jobname) FROM cron.job WHERE jobname = 'returns-daily-maintenance';
DROP TRIGGER IF EXISTS trg_licenses_derive_reporting_obligations ON public.licenses;
DROP FUNCTION IF EXISTS public.tg_licenses_derive_reporting_obligations();
DROP FUNCTION IF EXISTS public.returns_daily_maintenance(date);
DROP FUNCTION IF EXISTS public.returns_due_soon_reminders(date, int);
DROP FUNCTION IF EXISTS public.returns_overdue_stage(int);
DROP FUNCTION IF EXISTS public.returns_generate_periods_internal(uuid, date);
DROP FUNCTION IF EXISTS public.returns_derive_entity_obligations_internal(uuid, text);
DROP INDEX IF EXISTS public.return_overdue_events_stage_unique;
REVOKE ALL ON FUNCTION public.returns_derive_entity_obligations(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_derive_entity_obligations(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.returns_generate_periods(uuid, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_generate_periods(uuid, date) TO authenticated;
REVOKE ALL ON FUNCTION public.returns_overdue_sweep(date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_overdue_sweep(date) TO authenticated, service_role;
