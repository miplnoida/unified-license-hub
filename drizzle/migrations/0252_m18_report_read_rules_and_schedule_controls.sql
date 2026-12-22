-- 1. Read rules: the action key was 'report_management.view', which no role holds.
DROP POLICY IF EXISTS "Read report definitions" ON public.report_definitions;
CREATE POLICY "Read report definitions" ON public.report_definitions FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid()) OR public.has_permission(auth.uid(), 'report_management', 'view'));

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['report_sources','report_source_columns','report_source_filters','report_dashboard_layouts','report_dashboard_widgets'] LOOP
    EXECUTE format('DROP POLICY IF EXISTS rpt_cfg_read ON public.%I', t);
    EXECUTE format($p$CREATE POLICY rpt_cfg_read ON public.%I FOR SELECT TO authenticated
      USING (public.is_super_admin(auth.uid())
             OR (public.has_permission(auth.uid(), 'report_management', 'view')
                 AND NOT public.has_external_role(auth.uid())))$p$, t);
  END LOOP;
END $$;

-- 2. Schedules: owner or Super Administrator may read; writes only through the routines.
DROP POLICY IF EXISTS "Read schedules" ON public.report_schedules;
DROP POLICY IF EXISTS "Create schedules" ON public.report_schedules;
DROP POLICY IF EXISTS "Update schedules" ON public.report_schedules;
DROP POLICY IF EXISTS "Delete schedules" ON public.report_schedules;
CREATE POLICY "Read own schedules" ON public.report_schedules FOR SELECT TO authenticated
  USING (created_by = auth.uid() OR public.is_super_admin(auth.uid()));
REVOKE INSERT, UPDATE, DELETE ON public.report_schedules FROM authenticated, anon;

-- 3. Shared rules used by the save routine and the scheduled-report job.
CREATE OR REPLACE FUNCTION public.report_schedule_recipient_ok(_email text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles p
     WHERE lower(p.email) = lower(btrim(_email))
       AND p.status = 'active'
       AND NOT public.has_external_role(p.id)
       AND (public.is_super_admin(p.id) OR public.has_permission(p.id, 'report_management', 'view'))
  );
$$;
REVOKE ALL ON FUNCTION public.report_schedule_recipient_ok(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.report_schedule_recipient_ok(text) TO service_role;

CREATE OR REPLACE FUNCTION public.report_schedule_owner_can_run(_owner uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _owner AND p.status = 'active')
     AND NOT public.has_external_role(_owner)
     AND (public.is_super_admin(_owner)
          OR (public.has_permission(_owner, 'report_management', 'view')
              AND public.has_permission(_owner, 'report_management', 'create')
              AND public.has_permission(_owner, 'report_management', 'export')));
$$;
REVOKE ALL ON FUNCTION public.report_schedule_owner_can_run(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.report_schedule_owner_can_run(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.report_schedule_next_run(_frequency text, _from timestamptz DEFAULT now())
RETURNS timestamptz LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $$
  SELECT date_trunc('day', _from) + interval '7 hours' + CASE _frequency
    WHEN 'daily' THEN interval '1 day'
    WHEN 'weekly' THEN interval '7 days'
    WHEN 'monthly' THEN interval '1 month'
    WHEN 'quarterly' THEN interval '3 months' END;
$$;

CREATE OR REPLACE FUNCTION public.report_schedule_save(_id uuid, _payload jsonb)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $function$
DECLARE
  _uid uuid := auth.uid();
  _out uuid;
  _freq text := NULLIF(btrim(COALESCE(_payload->>'schedule_type','')), '');
  _fmt text := NULLIF(btrim(COALESCE(_payload->>'export_format','')), '');
  _source text := NULLIF(btrim(COALESCE(_payload->>'source','')), '');
  _name text := NULLIF(btrim(COALESCE(_payload->>'report_name','')), '');
  _report_id uuid;
  _recipients jsonb;
  _r text;
  _clean text[] := '{}';
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '28000';
  END IF;
  IF public.has_external_role(_uid) OR NOT (public.is_super_admin(_uid)
          OR public.has_permission(_uid, 'report_management', 'create')) THEN
    RAISE EXCEPTION 'REPORT_SCHEDULE_FORBIDDEN: Not authorized to manage report schedules' USING ERRCODE = '42501';
  END IF;

  IF _freq IS NOT NULL AND _freq NOT IN ('daily','weekly','monthly','quarterly') THEN
    RAISE EXCEPTION 'REPORT_SCHEDULE_FREQUENCY: Frequency must be daily, weekly, monthly or quarterly' USING ERRCODE = '22023';
  END IF;
  IF _fmt IS NOT NULL AND _fmt NOT IN ('csv','xlsx','json','pdf') THEN
    RAISE EXCEPTION 'REPORT_SCHEDULE_FORMAT: File format must be CSV, Excel, JSON or PDF' USING ERRCODE = '22023';
  END IF;

  IF _payload ? 'recipients' THEN
    _recipients := _payload->'recipients';
    IF jsonb_typeof(_recipients) <> 'array' OR jsonb_array_length(_recipients) = 0 THEN
      RAISE EXCEPTION 'REPORT_SCHEDULE_RECIPIENTS: Add at least one recipient' USING ERRCODE = '22023';
    END IF;
    IF jsonb_array_length(_recipients) > 20 THEN
      RAISE EXCEPTION 'REPORT_SCHEDULE_RECIPIENTS: A schedule can have at most 20 recipients' USING ERRCODE = '22023';
    END IF;
    FOR _r IN SELECT lower(btrim(x)) FROM jsonb_array_elements_text(_recipients) x LOOP
      IF _r !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' THEN
        RAISE EXCEPTION 'REPORT_SCHEDULE_RECIPIENT_INVALID: % is not a valid email address', _r USING ERRCODE = '22023';
      END IF;
      IF NOT public.report_schedule_recipient_ok(_r) THEN
        RAISE EXCEPTION 'REPORT_SCHEDULE_RECIPIENT_NOT_STAFF: % is not an active staff account with report access', _r USING ERRCODE = '42501';
      END IF;
      IF NOT (_r = ANY(_clean)) THEN _clean := _clean || _r; END IF;
    END LOOP;
    _recipients := to_jsonb(_clean);
  END IF;

  IF _id IS NULL THEN
    IF _freq IS NULL THEN
      RAISE EXCEPTION 'REPORT_SCHEDULE_FREQUENCY: Choose how often the report should run' USING ERRCODE = '22023';
    END IF;
    IF _recipients IS NULL THEN
      RAISE EXCEPTION 'REPORT_SCHEDULE_RECIPIENTS: Add at least one recipient' USING ERRCODE = '22023';
    END IF;
    IF _name IS NULL OR length(_name) > 200 THEN
      RAISE EXCEPTION 'REPORT_SCHEDULE_REPORT: Choose the report to schedule' USING ERRCODE = '22023';
    END IF;
    IF _source IS NULL OR NOT (
         EXISTS (SELECT 1 FROM public.report_sources s WHERE s.source_key = _source)
         OR _source = ANY (ARRAY['applications','licenses','payments','return_filings','compliance_returns','complaints',
              'profiles','users','audit_logs','report_logs','return_threshold_breaches','entity_appointments','examinations',
              'examination_findings','enforcement_actions','prudential_assessments','ownership_interests','statutory_bulletin'])) THEN
      RAISE EXCEPTION 'REPORT_SCHEDULE_REPORT: Choose the report to schedule' USING ERRCODE = '22023';
    END IF;
    _report_id := NULLIF(_payload->>'report_id','')::uuid;
    IF _report_id IS NOT NULL AND NOT EXISTS (
         SELECT 1 FROM public.reports r WHERE r.id = _report_id
            AND (r.created_by = _uid OR public.is_super_admin(_uid))) THEN
      RAISE EXCEPTION 'REPORT_SCHEDULE_REPORT: That saved report is not yours to schedule' USING ERRCODE = '42501';
    END IF;

    INSERT INTO public.report_schedules (
      report_id, report_slug, report_name, source, filters_json, selected_columns,
      group_by, sort_by, sort_dir, schedule_type, recipients, export_format,
      is_active, created_by, next_run_at
    ) VALUES (
      _report_id,
      NULLIF(_payload->>'report_slug',''),
      _name,
      _source,
      COALESCE(_payload->'filters_json', '{}'::jsonb),
      COALESCE(ARRAY(SELECT jsonb_array_elements_text(COALESCE(_payload->'selected_columns','[]'::jsonb))), '{}'::text[]),
      NULLIF(_payload->>'group_by',''),
      NULLIF(_payload->>'sort_by',''),
      CASE WHEN _payload->>'sort_dir' IN ('asc','desc') THEN _payload->>'sort_dir' END,
      _freq,
      _recipients,
      COALESCE(_fmt, 'csv'),
      COALESCE((_payload->>'is_active')::boolean, true),
      _uid,
      public.report_schedule_next_run(_freq)
    )
    RETURNING id INTO _out;

    INSERT INTO public.report_logs (schedule_id, action, report_name, executed_by, metadata)
    VALUES (_out, 'schedule_created', _name, _uid,
            jsonb_build_object('frequency', _freq, 'recipients', _recipients, 'format', COALESCE(_fmt,'csv')));
    RETURN _out;
  END IF;

  UPDATE public.report_schedules s SET
    is_active     = COALESCE((_payload->>'is_active')::boolean, s.is_active),
    schedule_type = COALESCE(_freq, s.schedule_type),
    next_run_at   = CASE WHEN _freq IS NOT NULL AND _freq <> s.schedule_type
                         THEN public.report_schedule_next_run(_freq) ELSE s.next_run_at END,
    recipients    = COALESCE(_recipients, s.recipients),
    export_format = COALESCE(_fmt, s.export_format),
    updated_at    = now()
  WHERE s.id = _id
    AND (s.created_by = _uid OR public.is_super_admin(_uid))
  RETURNING s.id INTO _out;

  IF _out IS NULL THEN
    RAISE EXCEPTION 'REPORT_SCHEDULE_NOT_FOUND: Schedule not found or not owned by the caller' USING ERRCODE = '42501';
  END IF;

  INSERT INTO public.report_logs (schedule_id, action, executed_by, metadata)
  VALUES (_out, 'schedule_updated', _uid, _payload - 'filters_json' - 'selected_columns');
  RETURN _out;
END;
$function$;
REVOKE ALL ON FUNCTION public.report_schedule_save(uuid, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.report_schedule_save(uuid, jsonb) TO authenticated, service_role;