-- Behaviour test for migration 0096 (run inside a transaction that is rolled back; "today" = the run date).
-- Notification and audit writers are stubbed to record calls only.
CREATE TEMP TABLE _calls (kind text, key text);
DROP FUNCTION IF EXISTS public.notification_enqueue_event(text, text, uuid, jsonb, text, uuid, text);
DROP FUNCTION IF EXISTS public.returns_notify(text, uuid, jsonb, text);
DROP FUNCTION IF EXISTS public.create_audit_log(text, uuid, text, jsonb);
CREATE OR REPLACE FUNCTION public.notification_enqueue_event(_event_key text, _entity_type text DEFAULT NULL, _entity_id uuid DEFAULT NULL, _payload jsonb DEFAULT '{}'::jsonb, _idempotency_suffix text DEFAULT NULL, _correlation_id uuid DEFAULT NULL, _reminder_window text DEFAULT NULL)
RETURNS uuid LANGUAGE sql AS $$ INSERT INTO _calls VALUES ('enqueue:' || _event_key, _reminder_window) RETURNING NULL::uuid $$;
CREATE OR REPLACE FUNCTION public.returns_notify(_event_key text, _filing_id uuid, _payload jsonb DEFAULT '{}'::jsonb, _suffix text DEFAULT NULL)
RETURNS void LANGUAGE sql AS $$ INSERT INTO _calls VALUES ('notify:' || _event_key, _suffix) $$;
CREATE OR REPLACE FUNCTION public.create_audit_log(_entity_type text, _entity_id uuid, _action text, _metadata jsonb DEFAULT NULL)
RETURNS void LANGUAGE sql AS $$ INSERT INTO _calls VALUES ('audit:' || _action, _metadata::text) $$;
CREATE OR REPLACE FUNCTION public.sector_effective_id(_sector_id uuid) RETURNS uuid LANGUAGE sql AS $$ SELECT _sector_id $$;

DO $$
DECLARE ent uuid := gen_random_uuid(); sec uuid := gen_random_uuid(); def uuid := gen_random_uuid();
        lic uuid := gen_random_uuid(); obl record; n int; res jsonb; start_date date;
BEGIN
  INSERT INTO public.licensees(id, name, sector_id) VALUES (ent, 'Test Bank', sec);
  INSERT INTO public.return_definitions(id, code, name, frequency, filing_basis, due_days_after_period_end,
      requires_declaration, status, is_active, effective_from, review_sla_days)
  VALUES (def, 'T-QPR', 'Quarterly prudential return', 'QUARTERLY', 'SOLO', 30, true, 'ACTIVE', true, '2020-01-01', 10);
  INSERT INTO public.reporting_obligation_rules(return_definition_id, code, name, sector_id,
      requires_active_license, priority, effective_from, is_active)
  VALUES (def, 'T-RULE', 'Banks file quarterly', sec, true, 1, '2020-01-01', true);

  -- Licence issued mid-Q3 of last quarter: obligations must start at the licence date, not 2020.
  start_date := (date_trunc('quarter', CURRENT_DATE) - interval '3 months' + interval '45 days')::date;
  INSERT INTO public.licenses(id, holder_id, license_number, license_type, sector_id, status, issued_at, valid_from)
  VALUES (lic, ent, 'L-T-1', 'bank', sec, 'active', start_date, start_date);

  SELECT * INTO obl FROM public.entity_reporting_obligations WHERE entity_id = ent;
  IF obl.id IS NULL THEN RAISE EXCEPTION 'licence activation did not derive the obligation'; END IF;
  IF obl.effective_from <> start_date THEN
    RAISE EXCEPTION 'obligation starts % instead of the licence date %', obl.effective_from, start_date;
  END IF;
  SELECT count(*) INTO n FROM public.reporting_periods WHERE entity_reporting_obligation_id = obl.id;
  IF n <> 2 THEN RAISE EXCEPTION 'expected 2 periods (last quarter + current), got %', n; END IF;
  RAISE NOTICE 'obligation from %, % periods', obl.effective_from, n;

  -- Manual re-derive reports exact counts and a reason.
  res := public.returns_derive_entity_obligations_internal(ent, 'MANUAL');
  IF (res->>'created')::int <> 0 OR res->>'reason' <> 'All applicable obligations already exist' THEN
    RAISE EXCEPTION 'unexpected re-derive result %', res;
  END IF;

  -- Overdue stages: run as of due+1 (LATE), due+8 (FOLLOW_UP), due+31 (ESCALATED), then again (nothing).
  SELECT due_date INTO start_date FROM public.reporting_periods
   WHERE entity_reporting_obligation_id = obl.id ORDER BY period_start LIMIT 1;
  res := public.returns_overdue_sweep(start_date + 1);
  res := public.returns_overdue_sweep(start_date + 1);   -- same day again: no new event
  res := public.returns_overdue_sweep(start_date + 3);   -- still LATE: no new event
  res := public.returns_overdue_sweep(start_date + 8);
  res := public.returns_overdue_sweep(start_date + 31);
  res := public.returns_overdue_sweep(start_date + 40);  -- already escalated: nothing
  SELECT count(*) INTO n FROM public.return_overdue_events e
    JOIN public.reporting_periods p ON p.id = e.reporting_period_id WHERE p.entity_reporting_obligation_id = obl.id;
  IF n <> 3 THEN RAISE EXCEPTION 'expected 3 staged overdue events, got %', n; END IF;
  SELECT count(*) INTO n FROM public.prudential_escalations WHERE entity_id = ent AND escalation_type = 'late_return';
  IF n <> 1 THEN RAISE EXCEPTION 'expected exactly 1 escalation, got %', n; END IF;
  SELECT count(*) INTO n FROM _calls WHERE kind = 'enqueue:return.overdue';
  IF n <> 3 THEN RAISE EXCEPTION 'expected 3 overdue notices (one per stage), got %', n; END IF;

  -- Due-soon reminder: once per period.
  UPDATE public.reporting_periods SET due_date = CURRENT_DATE + 3
   WHERE entity_reporting_obligation_id = obl.id AND period_start = (SELECT max(period_start) FROM public.reporting_periods WHERE entity_reporting_obligation_id = obl.id);
  n := public.returns_due_soon_reminders(CURRENT_DATE, 7);
  IF n <> 1 THEN RAISE EXCEPTION 'expected 1 due-soon reminder, got %', n; END IF;
  IF NOT EXISTS (SELECT 1 FROM _calls WHERE kind = 'enqueue:compliance.return_due' AND key LIKE 'due_soon:%') THEN
    RAISE EXCEPTION 'due-soon reminder not keyed per period';
  END IF;

  -- Daily job runs end to end.
  res := public.returns_daily_maintenance(CURRENT_DATE);
  RAISE NOTICE 'maintenance: %', res;
  RAISE NOTICE 'ALL 0096 CHECKS PASSED';
END $$;
