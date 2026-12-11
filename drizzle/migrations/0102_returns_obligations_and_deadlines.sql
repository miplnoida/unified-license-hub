-- Fix 3 of 12 — Returns obligations and deadlines (RET-03, RET-04, RET-05, RET-06).
-- Additive only. No existing obligation, period or filing row is changed by this migration.

-- ---------------------------------------------------------------------------------------
-- 1. Storage
-- ---------------------------------------------------------------------------------------
ALTER TABLE public.return_overdue_events
  ADD COLUMN IF NOT EXISTS stage text,
  ADD COLUMN IF NOT EXISTS is_baseline boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS prudential_escalation_id uuid REFERENCES public.prudential_escalations(id) ON DELETE SET NULL;

ALTER TABLE public.return_overdue_events
  ADD CONSTRAINT return_overdue_events_stage_check
  CHECK (stage IS NULL OR stage IN ('LATE','FOLLOW_UP','ESCALATED'));

-- Legacy rows (one per period per day, stage NULL) keep their uniqueness; staged rows are unique per period and stage.
DROP INDEX IF EXISTS public.return_overdue_events_unique;
CREATE UNIQUE INDEX return_overdue_events_unique
  ON public.return_overdue_events (reporting_period_id, as_of_date) WHERE stage IS NULL;
CREATE UNIQUE INDEX return_overdue_events_stage_unique
  ON public.return_overdue_events (reporting_period_id, stage) WHERE stage IS NOT NULL;
CREATE INDEX return_overdue_events_escalation_idx
  ON public.return_overdue_events (prudential_escalation_id) WHERE prudential_escalation_id IS NOT NULL;

ALTER TABLE public.reporting_periods
  ADD COLUMN IF NOT EXISTS due_soon_notified_at timestamptz;

-- A prudential escalation may now be linked to a reporting period.
ALTER TABLE public.prudential_escalations DROP CONSTRAINT IF EXISTS prudential_escalations_related_type_check;
ALTER TABLE public.prudential_escalations
  ADD CONSTRAINT prudential_escalations_related_type_check
  CHECK (related_type = ANY (ARRAY['entity'::text, 'return'::text, 'assessment'::text, 'action'::text, 'reporting_period'::text]));
CREATE UNIQUE INDEX prudential_escalations_late_return_period_uq
  ON public.prudential_escalations (related_id)
  WHERE related_type = 'reporting_period' AND escalation_type = 'late_return';

-- Durable state of the scheduled returns work (first staged run date and its baseline summary).
CREATE TABLE IF NOT EXISTS public.returns_job_state (
  key text PRIMARY KEY,
  value jsonb NOT NULL DEFAULT '{}'::jsonb,
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.returns_job_state TO authenticated;
GRANT ALL ON public.returns_job_state TO service_role;
ALTER TABLE public.returns_job_state ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS returns_job_state_read ON public.returns_job_state;
CREATE POLICY returns_job_state_read ON public.returns_job_state
  FOR SELECT TO authenticated
  USING (
    public.is_super_admin((SELECT auth.uid()))
    OR (public.sec_is_internal_user((SELECT auth.uid()))
        AND NOT public.has_external_role((SELECT auth.uid()))
        AND public.has_permission((SELECT auth.uid()), 'returns_management', 'view'))
  );

-- ---------------------------------------------------------------------------------------
-- 2. Settings (read from site_settings; defaults apply when no value is stored)
--    returns.due_soon_days   — whole number 1..90, default 7
--    returns.local_time_zone — IANA zone name, default America/Jamaica
-- ---------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.returns_due_soon_days()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE((
    SELECT CASE WHEN (s.value #>> '{}') ~ '^[0-9]{1,2}$'
                THEN CASE WHEN (s.value #>> '{}')::int BETWEEN 1 AND 90 THEN (s.value #>> '{}')::int END
           END
      FROM public.site_settings s
     WHERE s.key = 'returns.due_soon_days'
     LIMIT 1), 7);
$function$;

CREATE OR REPLACE FUNCTION public.returns_local_time_zone()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE((
    SELECT z.name
      FROM public.site_settings s
      JOIN pg_catalog.pg_timezone_names z ON z.name = (s.value #>> '{}')
     WHERE s.key = 'returns.local_time_zone'
     LIMIT 1), 'America/Jamaica');
$function$;

CREATE OR REPLACE FUNCTION public.returns_local_today()
 RETURNS date
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT (now() AT TIME ZONE public.returns_local_time_zone())::date;
$function$;

-- ---------------------------------------------------------------------------------------
-- 3. RET-05 / RET-06 — obligation derivation
-- ---------------------------------------------------------------------------------------
-- The institution's licences that currently count as active, with the effective sector and
-- the local valid-from date. Same link rules and status list as the previous derivation.
CREATE OR REPLACE FUNCTION public.returns_entity_active_licences(_entity_id uuid)
 RETURNS TABLE(license_id uuid, sector_id uuid, valid_from date)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT l.id,
         public.sector_effective_id(l.sector_id),
         (COALESCE(l.valid_from, l.issued_at, l.created_at) AT TIME ZONE public.returns_local_time_zone())::date
    FROM public.licenses l
   WHERE lower(trim(COALESCE(l.status, ''))) IN ('active','approved','issued','valid','in_good_standing')
     AND (l.holder_id = _entity_id
       OR l.id = (SELECT e.license_id FROM public.licensees e WHERE e.id = _entity_id)
       OR EXISTS (
         SELECT 1 FROM public.entity_licenses el
          WHERE el.license_id = l.id AND el.entity_id = _entity_id
            AND (el.effective_to IS NULL OR el.effective_to > now())));
$function$;

-- Internal derivation. _license_id NULL = manual re-derive for the whole institution;
-- otherwise only the rules that this licence makes applicable are derived, and nothing is closed.
CREATE OR REPLACE FUNCTION public.returns_derive_entity_obligations_internal(
  _entity_id uuid, _actor uuid, _license_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_created int := 0; v_closed int := 0; r record; v_ent record;
        v_sectors uuid[]; v_has_licence boolean := false;
        v_today date := public.returns_local_today();
        v_matched int := 0; v_existing int := 0;
        v_lic_from date; v_start date; v_new uuid; v_ids uuid[] := '{}'::uuid[];
        v_reason text;
BEGIN
  SELECT id, sector_id, sub_sector_id, category_id, license_id, lifecycle_stage_id, status
    INTO v_ent FROM public.licensees WHERE id = _entity_id;
  IF v_ent.id IS NULL THEN RAISE EXCEPTION 'Entity not found'; END IF;

  SELECT EXISTS (SELECT 1 FROM public.returns_entity_active_licences(_entity_id)) INTO v_has_licence;

  SELECT ARRAY(
    SELECT DISTINCT x.sid
      FROM (
        SELECT public.sector_effective_id(v_ent.sector_id) AS sid
        UNION
        SELECT a.sector_id FROM public.returns_entity_active_licences(_entity_id) a
      ) x
     WHERE x.sid IS NOT NULL
  ) INTO v_sectors;

  FOR r IN
    SELECT DISTINCT ON (ru.return_definition_id) ru.*, d.frequency AS def_frequency,
           d.due_days_after_period_end AS def_due_days
      FROM public.reporting_obligation_rules ru
      JOIN public.return_definitions d ON d.id = ru.return_definition_id
     WHERE ru.is_active AND d.is_active AND d.status = 'ACTIVE'
       AND ru.effective_from <= v_today
       AND (ru.effective_to IS NULL OR ru.effective_to >= v_today)
       AND (ru.sector_id IS NULL OR ru.sector_id = ANY(v_sectors))
       AND (ru.sub_sector_id IS NULL OR ru.sub_sector_id = v_ent.sub_sector_id)
       AND (ru.category_id IS NULL OR ru.category_id = v_ent.category_id)
       AND (ru.lifecycle_stage_id IS NULL OR ru.lifecycle_stage_id = v_ent.lifecycle_stage_id)
       AND (NOT ru.requires_active_license OR v_has_licence)
     ORDER BY ru.return_definition_id, ru.priority ASC, ru.effective_from DESC
  LOOP
    v_matched := v_matched + 1;

    -- The licence that makes this rule applicable: one in the rule's sector, or any active
    -- licence when the rule has no sector but requires an active licence.
    SELECT min(a.valid_from) INTO v_lic_from
      FROM public.returns_entity_active_licences(_entity_id) a
     WHERE (_license_id IS NULL OR a.license_id = _license_id)
       AND ((r.sector_id IS NOT NULL AND a.sector_id = r.sector_id)
         OR (r.sector_id IS NULL AND r.requires_active_license));

    IF _license_id IS NOT NULL AND v_lic_from IS NULL THEN
      CONTINUE;  -- this licence does not make the rule applicable
    END IF;

    IF EXISTS (SELECT 1 FROM public.entity_reporting_obligations o
                WHERE o.entity_id = _entity_id AND o.return_definition_id = r.return_definition_id
                  AND o.status = 'ACTIVE') THEN
      v_existing := v_existing + 1;
      CONTINUE;
    END IF;

    v_start := GREATEST(r.effective_from, COALESCE(v_lic_from, r.effective_from));
    v_new := NULL;
    INSERT INTO public.entity_reporting_obligations(
      entity_id, return_definition_id, source_rule_id, origin, frequency,
      due_days_after_period_end, effective_from, created_by)
    VALUES (_entity_id, r.return_definition_id, r.id, 'RULE',
      COALESCE(r.frequency_override, r.def_frequency),
      COALESCE(r.due_days_override, r.def_due_days),
      v_start, _actor)
    ON CONFLICT DO NOTHING
    RETURNING id INTO v_new;

    IF v_new IS NOT NULL THEN
      v_created := v_created + 1;
      v_ids := v_ids || v_new;
    ELSE
      v_existing := v_existing + 1;
    END IF;
  END LOOP;

  IF _license_id IS NULL THEN
    UPDATE public.entity_reporting_obligations o
       SET status = 'CLOSED', closed_reason = 'Applicability rule no longer matches', effective_to = v_today
     WHERE o.entity_id = _entity_id AND o.status = 'ACTIVE' AND o.origin = 'RULE'
       AND NOT EXISTS (SELECT 1 FROM public.return_filings f WHERE f.entity_reporting_obligation_id = o.id)
       AND (o.source_rule_id IS NULL OR NOT EXISTS (
          SELECT 1 FROM public.reporting_obligation_rules ru
           WHERE ru.id = o.source_rule_id AND ru.is_active
             AND (ru.effective_to IS NULL OR ru.effective_to >= v_today)));
    GET DIAGNOSTICS v_closed = ROW_COUNT;
  END IF;

  IF v_created = 0 AND v_closed = 0 THEN
    v_reason := CASE
      WHEN v_matched = 0 AND NOT v_has_licence
        THEN 'the institution has no active licence and no active rule applies without one'
      WHEN v_matched = 0
        THEN 'no active reporting rule matches this institution'
      WHEN v_existing > 0
        THEN 'every applicable obligation already exists'
      ELSE 'the licence does not make any further rule applicable'
    END;
  END IF;

  PERFORM public.create_audit_log('entity', _entity_id, 'DERIVE_REPORTING_OBLIGATIONS',
    jsonb_strip_nulls(jsonb_build_object('created', v_created, 'closed', v_closed, 'reason', v_reason,
      'license_id', _license_id, 'automatic', _license_id IS NOT NULL)));

  RETURN jsonb_build_object('created', v_created, 'closed', v_closed, 'reason', v_reason,
                            'obligation_ids', to_jsonb(v_ids));
END $function$;

CREATE OR REPLACE FUNCTION public.returns_derive_entity_obligations(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v jsonb;
BEGIN
  PERFORM public.returns_require('manage_config');
  v := public.returns_derive_entity_obligations_internal(_entity_id, auth.uid(), NULL);
  RETURN v - 'obligation_ids';
END $function$;

-- Period generation. _not_before (job only) skips periods that end before that date, so the
-- daily job never back-fills history for an existing obligation.
CREATE OR REPLACE FUNCTION public.returns_generate_periods_internal(
  _obligation_id uuid, _through date DEFAULT NULL::date, _not_before date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE o record; v_start date; v_end date; v_step interval; v_label text; v_count int := 0;
        v_today date := public.returns_local_today();
        v_through date := COALESCE(_through, public.returns_local_today());
BEGIN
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
    IF _not_before IS NULL OR v_end >= _not_before THEN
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
              CASE WHEN v_end <= v_today THEN 'OPEN' ELSE 'SCHEDULED' END,
              CASE WHEN v_end <= v_today THEN now() END)
      ON CONFLICT (entity_reporting_obligation_id, period_start, period_end) DO NOTHING;
      IF FOUND THEN v_count := v_count + 1; END IF;
    END IF;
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
END $function$;

CREATE OR REPLACE FUNCTION public.returns_generate_periods(_obligation_id uuid, _through date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.returns_require('manage_config');
  RETURN public.returns_generate_periods_internal(_obligation_id, _through, NULL);
END $function$;

-- Automatic derivation for one institution and the licence that just became active for it.
-- Never blocks the licence transaction: a failure is logged and the licence change proceeds.
CREATE OR REPLACE FUNCTION public.returns_auto_derive_for_license(_entity_id uuid, _license_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v jsonb; v_id uuid; v_err text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.licensees WHERE id = _entity_id) THEN RETURN; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.returns_entity_active_licences(_entity_id) a
                  WHERE a.license_id = _license_id) THEN
    RETURN;
  END IF;
  BEGIN
    v := public.returns_derive_entity_obligations_internal(_entity_id, auth.uid(), _license_id);
    FOR v_id IN SELECT x::uuid FROM jsonb_array_elements_text(COALESCE(v->'obligation_ids', '[]'::jsonb)) x LOOP
      PERFORM public.returns_generate_periods_internal(v_id, NULL, NULL);
    END LOOP;
  EXCEPTION WHEN OTHERS THEN
    v_err := SQLERRM;
    RAISE WARNING 'Automatic reporting-obligation derivation failed for entity % licence %: %',
      _entity_id, _license_id, v_err;
    BEGIN
      PERFORM public.create_audit_log('entity', _entity_id, 'DERIVE_REPORTING_OBLIGATIONS_FAILED',
        jsonb_build_object('license_id', _license_id, 'error', v_err, 'automatic', true));
    EXCEPTION WHEN OTHERS THEN
      NULL;
    END;
  END;
END $function$;

CREATE OR REPLACE FUNCTION public.tg_licenses_derive_reporting_obligations()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE e record;
BEGIN
  IF lower(trim(COALESCE(NEW.status, ''))) NOT IN ('active','approved','issued','valid','in_good_standing') THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'UPDATE'
     AND lower(trim(COALESCE(OLD.status, ''))) IN ('active','approved','issued','valid','in_good_standing') THEN
    RETURN NEW;
  END IF;
  FOR e IN
    SELECT l.id FROM public.licensees l WHERE l.id = NEW.holder_id OR l.license_id = NEW.id
    UNION
    SELECT el.entity_id FROM public.entity_licenses el
     WHERE el.license_id = NEW.id AND (el.effective_to IS NULL OR el.effective_to > now())
  LOOP
    PERFORM public.returns_auto_derive_for_license(e.id, NEW.id);
  END LOOP;
  RETURN NEW;
END $function$;

CREATE OR REPLACE FUNCTION public.tg_entity_licenses_derive_reporting_obligations()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.effective_to IS NULL OR NEW.effective_to > now() THEN
    PERFORM public.returns_auto_derive_for_license(NEW.entity_id, NEW.license_id);
  END IF;
  RETURN NEW;
END $function$;

DROP TRIGGER IF EXISTS trg_licenses_derive_reporting_obligations_ins ON public.licenses;
CREATE TRIGGER trg_licenses_derive_reporting_obligations_ins
  AFTER INSERT ON public.licenses
  FOR EACH ROW EXECUTE FUNCTION public.tg_licenses_derive_reporting_obligations();
DROP TRIGGER IF EXISTS trg_licenses_derive_reporting_obligations_upd ON public.licenses;
CREATE TRIGGER trg_licenses_derive_reporting_obligations_upd
  AFTER UPDATE OF status ON public.licenses
  FOR EACH ROW EXECUTE FUNCTION public.tg_licenses_derive_reporting_obligations();
DROP TRIGGER IF EXISTS trg_entity_licenses_derive_reporting_obligations ON public.entity_licenses;
CREATE TRIGGER trg_entity_licenses_derive_reporting_obligations
  AFTER INSERT ON public.entity_licenses
  FOR EACH ROW EXECUTE FUNCTION public.tg_entity_licenses_derive_reporting_obligations();

-- ---------------------------------------------------------------------------------------
-- 4. RET-04 — staged overdue sweep (same signature and caller check as before)
-- ---------------------------------------------------------------------------------------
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
       AND COALESCE(f.status,'NONE') NOT IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','WITHDRAWN');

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
          jsonb_build_object('entity_id', r.entity_id, 'period_id', r.period_id, 'stage', s.stage,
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

-- ---------------------------------------------------------------------------------------
-- 5. RET-03 — one daily job
-- ---------------------------------------------------------------------------------------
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
END $function$;

-- ---------------------------------------------------------------------------------------
-- 6. Execute rights: internal and job routines are never client-callable.
--    Existing grants on returns_derive_entity_obligations, returns_generate_periods and
--    returns_overdue_sweep are untouched (CREATE OR REPLACE keeps them).
-- ---------------------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.returns_due_soon_days() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.returns_local_time_zone() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.returns_local_today() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.returns_entity_active_licences(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.returns_derive_entity_obligations_internal(uuid, uuid, uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.returns_generate_periods_internal(uuid, date, date) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.returns_auto_derive_for_license(uuid, uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.tg_licenses_derive_reporting_obligations() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.tg_entity_licenses_derive_reporting_obligations() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.returns_daily_run() FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.returns_due_soon_days() TO service_role;
GRANT EXECUTE ON FUNCTION public.returns_local_time_zone() TO service_role;
GRANT EXECUTE ON FUNCTION public.returns_local_today() TO service_role;
GRANT EXECUTE ON FUNCTION public.returns_entity_active_licences(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.returns_derive_entity_obligations_internal(uuid, uuid, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.returns_generate_periods_internal(uuid, date, date) TO service_role;
GRANT EXECUTE ON FUNCTION public.returns_auto_derive_for_license(uuid, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.returns_daily_run() TO service_role;

-- ---------------------------------------------------------------------------------------
-- 7. One daily run (1 run per day). 01:34 UTC is the previous evening in Jamaica; all dates
--    inside the job are local, so the run hour does not change the result.
-- ---------------------------------------------------------------------------------------
DO $cron$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'returns-daily-run') THEN
      PERFORM cron.unschedule('returns-daily-run');
    END IF;
    PERFORM cron.schedule('returns-daily-run', '34 1 * * *', 'select public.returns_daily_run();');
  END IF;
END
$cron$;