-- Returns obligations and deadlines (RET-03, RET-04, RET-05, RET-06), 2026-12-07.
-- No existing obligation, period or filing is changed; new behaviour applies to new derivations and to the
-- daily schedule from the next run.
-- Rollback: .lovable/reviews/returns-prudential-fix/0089-obligations-deadlines.ROLLBACK.sql
--
-- RET-05  Obligations were created only by a manual button and started at the rule's effective date, so
--         a new licensee got periods back-filled for years, all instantly overdue. They are now derived
--         automatically when a licence becomes active, starting from the licence's valid-from date.
-- RET-06  "Re-derive obligations" counted rows that were not inserted and always reported 0 closed, with no
--         reason when nothing was created. Counts are now exact and a reason is returned.
-- RET-03  The overdue sweep for current filings was never scheduled and there was no "due soon" reminder
--         for current periods. A daily job now opens due periods, generates new ones, sends the due-soon
--         reminder once per period and runs the overdue sweep.
-- RET-04  The overdue sweep sent a new notice every day and never escalated. It now records one event per
--         stage (LATE on day 1, FOLLOW_UP on day 7, ESCALATED on day 30); the ESCALATED stage opens one
--         supervisory escalation for the return.

-- ---------------------------------------------------------------------------------------------------
-- Obligation derivation (internal, no permission check) and the permission-checked screen command.
-- ---------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.returns_derive_entity_obligations_internal(_entity_id uuid, _trigger text DEFAULT 'MANUAL')
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_created int := 0; v_closed int := 0; v_n int; r record; v_ent record;
        v_sectors uuid[]; v_has_licence boolean := false; v_licence_start date; v_matched int := 0;
        v_start date; v_reason text;
BEGIN
  SELECT id, sector_id, sub_sector_id, category_id, license_id, lifecycle_stage_id, status, created_at
    INTO v_ent FROM public.licensees WHERE id = _entity_id;
  IF v_ent.id IS NULL THEN RAISE EXCEPTION 'Entity not found'; END IF;

  CREATE TEMP TABLE IF NOT EXISTS _rdeo_lic (license_id uuid, sector_id uuid, status text, valid_from date) ON COMMIT DROP;
  DELETE FROM _rdeo_lic WHERE true;
  INSERT INTO _rdeo_lic (license_id, sector_id, status, valid_from)
  SELECT DISTINCT l.id, l.sector_id, lower(trim(COALESCE(l.status, ''))), COALESCE(l.valid_from, l.issued_at)::date
    FROM public.licenses l
   WHERE l.holder_id = _entity_id
      OR l.id = v_ent.license_id
      OR EXISTS (
        SELECT 1 FROM public.entity_licenses el
         WHERE el.license_id = l.id AND el.entity_id = _entity_id
           AND (el.effective_to IS NULL OR el.effective_to > now()));

  SELECT EXISTS (SELECT 1 FROM _rdeo_lic WHERE status IN ('active','approved','issued','valid','in_good_standing')),
         (SELECT min(valid_from) FROM _rdeo_lic WHERE status IN ('active','approved','issued','valid','in_good_standing'))
    INTO v_has_licence, v_licence_start;

  SELECT ARRAY(
    SELECT DISTINCT public.sector_effective_id(x.sid)
      FROM (
        SELECT v_ent.sector_id AS sid
        UNION
        SELECT sector_id FROM _rdeo_lic WHERE status IN ('active','approved','issued','valid','in_good_standing')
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
    v_matched := v_matched + 1;
    IF EXISTS (SELECT 1 FROM public.entity_reporting_obligations o
                WHERE o.entity_id = _entity_id AND o.return_definition_id = r.return_definition_id
                  AND o.status = 'ACTIVE') THEN
      CONTINUE;
    END IF;
    -- Reporting starts when the institution became subject to the rule: its licence start (or, for rules
    -- that need no licence, its registration), never earlier than the rule itself.
    v_start := GREATEST(r.effective_from,
                        COALESCE(CASE WHEN r.requires_active_license OR v_licence_start IS NOT NULL THEN v_licence_start END,
                                 v_ent.created_at::date,
                                 r.effective_from));
    INSERT INTO public.entity_reporting_obligations(
      entity_id, return_definition_id, source_rule_id, origin, frequency,
      due_days_after_period_end, effective_from, created_by)
    VALUES (_entity_id, r.return_definition_id, r.id, 'RULE',
      COALESCE(r.frequency_override, r.def_frequency),
      COALESCE(r.due_days_override, r.def_due_days),
      v_start, auth.uid())
    ON CONFLICT DO NOTHING;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    v_created := v_created + v_n;
  END LOOP;

  UPDATE public.entity_reporting_obligations o
     SET status = 'CLOSED', closed_reason = 'Applicability rule no longer matches', effective_to = CURRENT_DATE
   WHERE o.entity_id = _entity_id AND o.status = 'ACTIVE' AND o.origin = 'RULE'
     AND NOT EXISTS (SELECT 1 FROM public.return_filings f WHERE f.entity_reporting_obligation_id = o.id)
     AND (o.source_rule_id IS NULL OR NOT EXISTS (
        SELECT 1 FROM public.reporting_obligation_rules ru
         WHERE ru.id = o.source_rule_id AND ru.is_active
           AND (ru.effective_to IS NULL OR ru.effective_to >= CURRENT_DATE)));
  GET DIAGNOSTICS v_closed = ROW_COUNT;

  v_reason := CASE
    WHEN v_created > 0 THEN NULL
    WHEN v_matched = 0 AND NOT v_has_licence THEN
      'No active reporting rule applies: the institution has no active licence and no rule applies without one'
    WHEN v_matched = 0 THEN
      'No active reporting rule matches this institution''s sector, sub-sector, category and lifecycle stage'
    ELSE 'All applicable obligations already exist' END;

  PERFORM public.create_audit_log('entity', _entity_id, 'DERIVE_REPORTING_OBLIGATIONS',
    jsonb_build_object('created', v_created, 'closed', v_closed, 'matched_rules', v_matched,
                       'trigger', _trigger, 'reason', v_reason));
  RETURN jsonb_build_object('created', v_created, 'closed', v_closed, 'matched_rules', v_matched, 'reason', v_reason);
END $function$;
REVOKE ALL ON FUNCTION public.returns_derive_entity_obligations_internal(uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_derive_entity_obligations_internal(uuid, text) TO service_role;

CREATE OR REPLACE FUNCTION public.returns_derive_entity_obligations(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.returns_require('manage_config');
  RETURN public.returns_derive_entity_obligations_internal(_entity_id, 'MANUAL');
END $function$;
REVOKE ALL ON FUNCTION public.returns_derive_entity_obligations(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_derive_entity_obligations(uuid) TO authenticated;

-- ---------------------------------------------------------------------------------------------------
-- Period generation (internal) and the permission-checked screen command.
-- ---------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.returns_generate_periods_internal(_obligation_id uuid, _through date DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE o record; v_start date; v_end date; v_step interval; v_label text; v_count int := 0;
        v_through date := COALESCE(_through, CURRENT_DATE);
BEGIN
  SELECT * INTO o FROM public.entity_reporting_obligations WHERE id = _obligation_id;
  IF o.id IS NULL THEN RAISE EXCEPTION 'Obligation not found'; END IF;
  IF o.status <> 'ACTIVE' THEN
    RETURN jsonb_build_object('created', 0, 'reason', 'The obligation is not active');
  END IF;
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

  WHILE v_start <= v_through AND (o.effective_to IS NULL OR v_start <= o.effective_to) LOOP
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

  RETURN jsonb_build_object('created', v_count,
    'reason', CASE WHEN v_count = 0 THEN 'All periods up to this date already exist' END);
END $$;
REVOKE ALL ON FUNCTION public.returns_generate_periods_internal(uuid, date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_generate_periods_internal(uuid, date) TO service_role;

CREATE OR REPLACE FUNCTION public.returns_generate_periods(_obligation_id uuid, _through date DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM public.returns_require('manage_config');
  RETURN public.returns_generate_periods_internal(_obligation_id, _through);
END $$;
REVOKE ALL ON FUNCTION public.returns_generate_periods(uuid, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_generate_periods(uuid, date) TO authenticated;

-- ---------------------------------------------------------------------------------------------------
-- RET-05: derive obligations and periods when a licence becomes active. A failure never blocks the
-- licence; it is written to the audit log so it is visible and can be re-run from the workbench.
-- ---------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.tg_licenses_derive_reporting_obligations()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_active text[] := ARRAY['active','approved','issued','valid','in_good_standing']; o record;
BEGIN
  IF NEW.holder_id IS NULL OR NOT (lower(trim(COALESCE(NEW.status, ''))) = ANY (v_active)) THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'UPDATE' AND lower(trim(COALESCE(OLD.status, ''))) = ANY (v_active) THEN
    RETURN NEW;
  END IF;
  BEGIN
    PERFORM public.returns_derive_entity_obligations_internal(NEW.holder_id, 'LICENCE_ACTIVATED');
    FOR o IN SELECT id FROM public.entity_reporting_obligations
              WHERE entity_id = NEW.holder_id AND status = 'ACTIVE' LOOP
      PERFORM public.returns_generate_periods_internal(o.id, CURRENT_DATE);
    END LOOP;
  EXCEPTION WHEN others THEN
    PERFORM public.create_audit_log('entity', NEW.holder_id, 'DERIVE_REPORTING_OBLIGATIONS_FAILED',
      jsonb_build_object('license_id', NEW.id, 'error', SQLERRM));
  END;
  RETURN NEW;
END $fn$;
REVOKE ALL ON FUNCTION public.tg_licenses_derive_reporting_obligations() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_licenses_derive_reporting_obligations ON public.licenses;
CREATE TRIGGER trg_licenses_derive_reporting_obligations
  AFTER INSERT OR UPDATE OF status ON public.licenses
  FOR EACH ROW EXECUTE FUNCTION public.tg_licenses_derive_reporting_obligations();

-- ---------------------------------------------------------------------------------------------------
-- RET-04: overdue sweep records one event per stage and escalates once.
-- ---------------------------------------------------------------------------------------------------
ALTER TABLE public.return_overdue_events ADD COLUMN IF NOT EXISTS stage text;
ALTER TABLE public.return_overdue_events ADD COLUMN IF NOT EXISTS escalation_id uuid;
CREATE UNIQUE INDEX IF NOT EXISTS return_overdue_events_stage_unique
  ON public.return_overdue_events (reporting_period_id, stage) WHERE stage IS NOT NULL;

CREATE OR REPLACE FUNCTION public.returns_overdue_stage(_days_late int)
RETURNS text LANGUAGE sql IMMUTABLE SET search_path = public AS $$
  SELECT CASE WHEN _days_late >= 30 THEN 'ESCALATED'
              WHEN _days_late >= 7 THEN 'FOLLOW_UP'
              WHEN _days_late >= 1 THEN 'LATE' END;
$$;

CREATE OR REPLACE FUNCTION public.returns_overdue_sweep(_as_of date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_as_of date := COALESCE(_as_of, (now() AT TIME ZONE 'UTC')::date);
        v_inserted int := 0; v_escalated int := 0; r record; v_stage text; v_event uuid; v_esc uuid;
BEGIN
  IF auth.uid() IS NOT NULL THEN
    PERFORM public.returns_require('workflow_action');
  ELSIF NOT public.is_trusted_service_request() THEN
    RAISE EXCEPTION 'Not authorised to run the overdue sweep' USING ERRCODE='42501';
  END IF;

  FOR r IN
    SELECT p.id AS period_id, p.due_date, p.period_label, p.entity_reporting_obligation_id AS obligation_id,
           o.entity_id, o.return_definition_id, f.id AS filing_id, f.status AS filing_status,
           d.name AS definition_name
      FROM public.reporting_periods p
      JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
      JOIN public.return_definitions d ON d.id = o.return_definition_id
      LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
     WHERE p.status IN ('OPEN','SCHEDULED')
       AND o.status = 'ACTIVE'
       AND p.due_date IS NOT NULL
       AND p.due_date < v_as_of
       AND COALESCE(f.status,'NONE') NOT IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','WITHDRAWN')
       AND f.accepted_version_id IS NULL   -- an accepted return being amended is not late
       AND NOT EXISTS (SELECT 1 FROM public.return_filing_extensions x
                        WHERE x.reporting_period_id = p.id AND x.status = 'REQUESTED')
  LOOP
    v_stage := public.returns_overdue_stage(v_as_of - r.due_date);
    CONTINUE WHEN v_stage IS NULL;
    -- One event per stage; a later run on the same stage does nothing.
    CONTINUE WHEN EXISTS (SELECT 1 FROM public.return_overdue_events e
                           WHERE e.reporting_period_id = r.period_id AND e.stage = v_stage);

    INSERT INTO public.return_overdue_events(
      reporting_period_id, entity_reporting_obligation_id, entity_id, return_definition_id,
      return_filing_id, effective_due_date, as_of_date, days_late, filing_status, stage)
    VALUES (r.period_id, r.obligation_id, r.entity_id, r.return_definition_id, r.filing_id,
            r.due_date, v_as_of, (v_as_of - r.due_date), COALESCE(r.filing_status,'NOT_STARTED'), v_stage)
    ON CONFLICT DO NOTHING
    RETURNING id INTO v_event;
    CONTINUE WHEN v_event IS NULL;
    v_inserted := v_inserted + 1;

    IF r.filing_id IS NOT NULL THEN
      PERFORM public.returns_notify('return.overdue', r.filing_id,
        jsonb_build_object('days_late', (v_as_of - r.due_date), 'as_of', v_as_of,
                           'effective_due_date', r.due_date, 'stage', v_stage),
        'overdue:' || v_stage);
    ELSE
      PERFORM public.notification_enqueue_event('return.overdue', 'reporting_period', r.period_id,
        jsonb_build_object('entity_id', r.entity_id, 'licensee_id', r.entity_id, 'period_id', r.period_id,
                           'period_label', r.period_label, 'return_name', r.definition_name,
                           'effective_due_date', r.due_date, 'days_late', (v_as_of - r.due_date),
                           'stage', v_stage, 'module','returns_management','route','/entity/returns'),
        NULL, NULL, 'overdue:' || v_stage);
    END IF;

    IF v_stage = 'ESCALATED' THEN
      INSERT INTO public.prudential_escalations(entity_id, related_type, related_id, escalation_type,
          reason, evidence, status, priority)
      VALUES (r.entity_id, 'return', r.filing_id, 'late_return',
              r.definition_name || ' for ' || r.period_label || ' is ' || (v_as_of - r.due_date)
                || ' days overdue',
              jsonb_build_object('reporting_period_id', r.period_id, 'return_filing_id', r.filing_id,
                                 'effective_due_date', r.due_date, 'days_late', (v_as_of - r.due_date),
                                 'overdue_event_id', v_event),
              'open', 'high')
      RETURNING id INTO v_esc;
      UPDATE public.return_overdue_events SET escalation_id = v_esc WHERE id = v_event;
      v_escalated := v_escalated + 1;
    END IF;
  END LOOP;

  PERFORM public.create_audit_log('return_overdue_sweep', gen_random_uuid(), 'RUN',
    jsonb_build_object('as_of', v_as_of, 'recorded', v_inserted, 'escalated', v_escalated));
  RETURN jsonb_build_object('as_of', v_as_of, 'recorded', v_inserted, 'escalated', v_escalated);
END $function$;
REVOKE ALL ON FUNCTION public.returns_overdue_sweep(date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_overdue_sweep(date) TO authenticated, service_role;

-- ---------------------------------------------------------------------------------------------------
-- RET-03: one "due soon" reminder per period for current-model filings.
-- ---------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.returns_due_soon_reminders(_as_of date DEFAULT NULL, _window_days int DEFAULT 7)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_as_of date := COALESCE(_as_of, (now() AT TIME ZONE 'UTC')::date); r record; n int := 0;
BEGIN
  IF NOT public.is_trusted_service_request() THEN
    RAISE EXCEPTION 'Not authorised to send return reminders' USING ERRCODE = '42501';
  END IF;
  FOR r IN
    SELECT p.id AS period_id, p.period_label, p.due_date, o.entity_id, d.name AS definition_name, f.id AS filing_id
      FROM public.reporting_periods p
      JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
      JOIN public.return_definitions d ON d.id = o.return_definition_id
      LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
     WHERE o.status = 'ACTIVE'
       AND p.status IN ('OPEN','SCHEDULED')
       AND p.due_date BETWEEN v_as_of AND v_as_of + GREATEST(_window_days, 1)
       AND COALESCE(f.status,'NONE') NOT IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','WITHDRAWN')
       AND f.accepted_version_id IS NULL
  LOOP
    -- The dedupe key is per period, so each period is reminded once.
    PERFORM public.notification_enqueue_event('compliance.return_due', 'reporting_period', r.period_id,
      jsonb_build_object('entity_id', r.entity_id, 'licensee_id', r.entity_id, 'period_id', r.period_id,
                         'return_filing_id', r.filing_id, 'return_period', r.period_label,
                         'return_name', r.definition_name, 'due_date', r.due_date,
                         'days_remaining', (r.due_date - v_as_of),
                         'cta_url', '/entity/returns', 'cta_label', 'Open returns'),
      NULL, NULL, 'due_soon:' || r.period_id::text);
    n := n + 1;
  END LOOP;
  RETURN n;
END $$;
REVOKE ALL ON FUNCTION public.returns_due_soon_reminders(date, int) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_due_soon_reminders(date, int) TO service_role;

-- ---------------------------------------------------------------------------------------------------
-- Daily maintenance job.
-- ---------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.returns_daily_maintenance(_as_of date DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_as_of date := COALESCE(_as_of, (now() AT TIME ZONE 'UTC')::date);
        v_opened int := 0; v_generated int := 0; v_reminded int := 0; v_overdue jsonb; o record; v_res jsonb;
        v_failed int := 0;
BEGIN
  IF NOT public.is_trusted_service_request() THEN
    RAISE EXCEPTION 'Not authorised to run returns maintenance' USING ERRCODE = '42501';
  END IF;

  UPDATE public.reporting_periods SET status = 'OPEN', opened_at = COALESCE(opened_at, now())
   WHERE status = 'SCHEDULED' AND period_end <= v_as_of;
  GET DIAGNOSTICS v_opened = ROW_COUNT;

  FOR o IN SELECT id FROM public.entity_reporting_obligations WHERE status = 'ACTIVE' LOOP
    BEGIN
      v_res := public.returns_generate_periods_internal(o.id, v_as_of);
      v_generated := v_generated + COALESCE((v_res->>'created')::int, 0);
    EXCEPTION WHEN others THEN
      v_failed := v_failed + 1;
      PERFORM public.create_audit_log('entity_reporting_obligation', o.id, 'GENERATE_PERIODS_FAILED',
        jsonb_build_object('error', SQLERRM));
    END;
  END LOOP;

  v_reminded := public.returns_due_soon_reminders(v_as_of, 7);
  v_overdue := public.returns_overdue_sweep(v_as_of);

  PERFORM public.create_audit_log('returns_daily_maintenance', gen_random_uuid(), 'RUN',
    jsonb_build_object('as_of', v_as_of, 'periods_opened', v_opened, 'periods_generated', v_generated,
                       'generation_failures', v_failed, 'due_soon_reminders', v_reminded, 'overdue', v_overdue));
  RETURN jsonb_build_object('as_of', v_as_of, 'periods_opened', v_opened, 'periods_generated', v_generated,
                            'generation_failures', v_failed, 'due_soon_reminders', v_reminded, 'overdue', v_overdue);
END $$;
REVOKE ALL ON FUNCTION public.returns_daily_maintenance(date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_daily_maintenance(date) TO service_role;

SELECT cron.unschedule(jobname) FROM cron.job WHERE jobname = 'returns-daily-maintenance';
SELECT cron.schedule('returns-daily-maintenance', '20 0 * * *', $cron$SELECT public.returns_daily_maintenance()$cron$);
