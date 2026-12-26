-- Scheduled jobs repair (owner instruction, 2026-12-26).
-- Thirteen scheduled jobs called their services with a credential the services no longer accept.
-- They now start through worker_kick (a single-use token), the same way the working jobs do.

-- 1. Notices that fell due while a job was not running. They are listed here for a decision
--    instead of being emailed in bulk or silently dropped.
CREATE TABLE IF NOT EXISTS public.scheduled_notice_holds (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_key text NOT NULL,
  event_key text NOT NULL,
  entity_type text NOT NULL,
  entity_id uuid NOT NULL,
  due_at timestamptz,
  description text NOT NULL,
  payload jsonb NOT NULL DEFAULT '{}'::jsonb,
  status text NOT NULL DEFAULT 'held' CHECK (status IN ('held','released','closed')),
  decision_reason text,
  decided_by uuid,
  decided_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (event_key, entity_id)
);
GRANT SELECT ON public.scheduled_notice_holds TO authenticated;
GRANT ALL ON public.scheduled_notice_holds TO service_role;
ALTER TABLE public.scheduled_notice_holds ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Super administrators read held notices" ON public.scheduled_notice_holds
  FOR SELECT TO authenticated USING (public.is_super_admin(auth.uid()));
CREATE INDEX IF NOT EXISTS scheduled_notice_holds_status_idx ON public.scheduled_notice_holds (status, job_key);

CREATE OR REPLACE FUNCTION public.scheduled_notice_hold_decide(_hold_id uuid, _decision text, _reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE h public.scheduled_notice_holds; v_event uuid; v_uid uuid := auth.uid();
BEGIN
  IF NOT (public.is_trusted_service_request() OR COALESCE(public.is_super_admin(v_uid), false)) THEN
    RAISE EXCEPTION 'not_authorized: only a Super Administrator may decide a held notice' USING ERRCODE = '42501';
  END IF;
  IF _decision IS NULL OR _decision NOT IN ('release','close') THEN
    RAISE EXCEPTION 'invalid_decision' USING ERRCODE = '22023';
  END IF;
  IF length(btrim(COALESCE(_reason,''))) < 10 THEN
    RAISE EXCEPTION 'reason_required: give a reason of at least 10 characters' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO h FROM public.scheduled_notice_holds WHERE id = _hold_id FOR UPDATE;
  IF h.id IS NULL THEN RAISE EXCEPTION 'held_notice_not_found' USING ERRCODE = 'PT404'; END IF;
  IF h.status <> 'held' THEN
    RETURN jsonb_build_object('ok', true, 'already_decided', true, 'status', h.status);
  END IF;
  IF _decision = 'release' THEN
    v_event := public.notification_enqueue_event(h.event_key, h.entity_type, h.entity_id, h.payload, 'held-notice:' || h.id::text);
  END IF;
  UPDATE public.scheduled_notice_holds
     SET status = CASE _decision WHEN 'release' THEN 'released' ELSE 'closed' END,
         decision_reason = btrim(_reason), decided_by = v_uid, decided_at = now()
   WHERE id = h.id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid, 'scheduled_notice_hold.' || _decision, h.entity_type, h.entity_id::text,
          jsonb_build_object('status','held'), jsonb_build_object('event_key', h.event_key, 'reason', btrim(_reason), 'event_id', v_event));
  RETURN jsonb_build_object('ok', true, 'status', CASE _decision WHEN 'release' THEN 'released' ELSE 'closed' END, 'event_id', v_event);
END $function$;
REVOKE ALL ON FUNCTION public.scheduled_notice_hold_decide(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.scheduled_notice_hold_decide(uuid, text, text) TO authenticated, service_role;

-- 2. Information-request reminders: only an unanswered request on an undecided application is
--    chased; the overdue reminder repeats weekly, not daily.

CREATE OR REPLACE FUNCTION public.notify_application_rfi_deadlines()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r record; n integer := 0; v_ref text;
BEGIN
  FOR r IN
    SELECT q.id, q.application_id, q.due_at, q.summary
    FROM public.application_rfis q
    JOIN public.applications a ON a.id = q.application_id
    WHERE q.due_at IS NOT NULL
      AND lower(coalesce(q.status, '')) = 'open'
      AND lower(coalesce(a.status, '')) NOT IN ('approved', 'rejected', 'withdrawn', 'cancelled')
      AND (q.due_at >= now() OR q.overdue_notified_at IS NULL OR q.overdue_notified_at <= now() - interval '6 days 12 hours')
  LOOP
    SELECT application_number INTO v_ref FROM public.applications WHERE id = r.application_id;
    IF r.due_at < now() THEN
      PERFORM public.notif_enqueue(
        'application.rfi_overdue', 'application', r.application_id, v_ref,
        '/applications/' || r.application_id,
        jsonb_build_object('application_number', coalesce(v_ref, ''), 'rfi_id', r.id,
                           'due_at', r.due_at, 'summary', coalesce(r.summary, '')),
        'overdue:' || r.id::text, to_char(current_date, 'YYYY-MM-DD')
      );
      UPDATE public.application_rfis SET overdue_notified_at = now() WHERE id = r.id;
      n := n + 1;
    ELSIF r.due_at <= now() + interval '2 days' THEN
      PERFORM public.notif_enqueue(
        'application.rfi_near_due', 'application', r.application_id, v_ref,
        '/applications/' || r.application_id,
        jsonb_build_object('application_number', coalesce(v_ref, ''), 'rfi_id', r.id,
                           'due_at', r.due_at, 'summary', coalesce(r.summary, '')),
        'near_due:' || r.id::text, to_char(current_date, 'YYYY-MM-DD')
      );
      UPDATE public.application_rfis SET near_due_notified_at = now() WHERE id = r.id;
      n := n + 1;
    END IF;
  END LOOP;
  RETURN n;
END;
$function$
;


-- 3. Complaint escalation: one case per complaint and rule, whatever its present status; the
--    vulnerability rule wrote columns that do not exist.

CREATE OR REPLACE FUNCTION public.evaluate_complaint_escalations(_complaint_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  c RECORD;
  r RECORD;
  age_days integer;
  volume_count integer;
  should_fire boolean;
  reason text;
  fired integer := 0;
  v_case_id uuid;
BEGIN
  SELECT id, subject, licensee_id, severity, created_at, resolved_at, closed_at, status
    INTO c FROM public.complaints WHERE id = _complaint_id;
  IF NOT FOUND THEN RETURN 0; END IF;

  IF c.resolved_at IS NOT NULL OR c.closed_at IS NOT NULL
     OR c.status IN ('resolved','closed','withdrawn','dismissed') THEN
    RETURN 0;
  END IF;

  age_days := GREATEST(0, EXTRACT(day FROM (now() - c.created_at))::int);

  FOR r IN SELECT * FROM public.complaint_escalation_rules WHERE enabled = true
  LOOP
    should_fire := false;
    reason := NULL;

    IF r.criterion = 'age' THEN
      IF age_days >= COALESCE((r.thresholds->>'maxAgeDays')::int, 999999) THEN
        should_fire := true;
        reason := format('Open for %s days (threshold %s)', age_days, r.thresholds->>'maxAgeDays');
      END IF;

    ELSIF r.criterion = 'harm' OR r.criterion = 'risk_rating' THEN
      IF c.severity IS NOT NULL AND
         (SELECT CASE c.severity WHEN 'critical' THEN 4 WHEN 'high' THEN 3 WHEN 'medium' THEN 2 ELSE 1 END)
         >=
         (SELECT CASE COALESCE(r.thresholds->>'minSeverity', r.thresholds->>'minRisk','high')
                 WHEN 'critical' THEN 4 WHEN 'high' THEN 3 WHEN 'medium' THEN 2 ELSE 1 END)
      THEN
        should_fire := true;
        reason := format('Severity %s meets threshold %s', c.severity,
                         COALESCE(r.thresholds->>'minSeverity', r.thresholds->>'minRisk'));
      END IF;

    ELSIF r.criterion = 'volume' THEN
      IF c.licensee_id IS NOT NULL THEN
        SELECT count(*) INTO volume_count FROM public.complaints
         WHERE licensee_id = c.licensee_id
           AND created_at >= now() - (COALESCE((r.thresholds->>'windowDays')::int, 30) || ' days')::interval;
        IF volume_count >= COALESCE((r.thresholds->>'minCount')::int, 999999) THEN
          should_fire := true;
          reason := format('%s complaints on same licensee in %s days', volume_count, r.thresholds->>'windowDays');
        END IF;
      END IF;
    END IF;

    IF NOT should_fire THEN CONTINUE; END IF;

    IF EXISTS (
      SELECT 1 FROM public.complaint_escalation_cases
       WHERE complaint_id = _complaint_id
         AND rule_key = r.key
    ) THEN
      CONTINUE;
    END IF;

    INSERT INTO public.complaint_escalation_cases
      (complaint_id, rule_id, rule_key, rule_label, target_tier, severity, trigger_reason, status)
    VALUES
      (_complaint_id, r.id, r.key, r.label, r.target_tier,
       COALESCE(c.severity,'medium'), reason, 'pending')
    ON CONFLICT DO NOTHING
    RETURNING id INTO v_case_id;
    CONTINUE WHEN v_case_id IS NULL;

    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
    VALUES (NULL, 'auto_escalate', 'complaint_escalation_cases', v_case_id::text,
            jsonb_build_object('status', 'pending'),
            jsonb_build_object('complaint_id', _complaint_id, 'rule_key', r.key,
                               'target_tier', r.target_tier, 'reason', reason));

    fired := fired + 1;
  END LOOP;

  RETURN fired;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.evaluate_complaint_vulnerability_escalations(_complaint_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_c public.complaints%ROWTYPE;
  v_rule public.complaint_escalation_rules%ROWTYPE;
  v_opened integer := 0;
  v_thresholds jsonb;
  v_required_state text;
  v_required_cats text[];
BEGIN
  SELECT * INTO v_c FROM public.complaints WHERE id = _complaint_id;
  IF NOT FOUND OR v_c.status IN ('closed','withdrawn','rejected') THEN
    RETURN 0;
  END IF;

  FOR v_rule IN
    SELECT * FROM public.complaint_escalation_rules
     WHERE criterion = 'vulnerability'
       AND coalesce(enabled, true)
  LOOP
    v_thresholds := coalesce(v_rule.thresholds, '{}'::jsonb);
    v_required_state := NULLIF(v_thresholds->>'review_state','');
    v_required_cats := CASE
      WHEN jsonb_typeof(v_thresholds->'categories') = 'array'
      THEN ARRAY(SELECT jsonb_array_elements_text(v_thresholds->'categories'))
      ELSE NULL
    END;

    IF v_c.vulnerability_indicator
       AND (v_required_state IS NULL OR v_c.vulnerability_review_state::text = v_required_state)
       AND (v_required_cats IS NULL OR v_c.vulnerability_category = ANY(v_required_cats))
    THEN
      IF NOT EXISTS (
        SELECT 1 FROM public.complaint_escalation_cases ec
         WHERE ec.complaint_id = _complaint_id
           AND ec.rule_key = v_rule.key
      ) THEN
        INSERT INTO public.complaint_escalation_cases (
          complaint_id, rule_id, rule_key, rule_label, severity, target_tier, trigger_reason, status
        ) VALUES (
          _complaint_id, v_rule.id, v_rule.key, v_rule.label, coalesce(v_c.severity, 'medium'),
          coalesce(v_rule.target_tier, 'head_of_unit'), 'Vulnerable customer needs review', 'pending'
        ) ON CONFLICT DO NOTHING;
        v_opened := v_opened + 1;

        INSERT INTO public.audit_logs (entity_type, entity_id, action, new_value, metadata, user_id)
        VALUES ('complaint', _complaint_id::text, 'escalation.vulnerability.opened',
                jsonb_build_object('status', 'pending'),
                jsonb_build_object('rule_key', v_rule.key), NULL);
      END IF;
    END IF;
  END LOOP;

  RETURN v_opened;
END;
$function$
;

REVOKE EXECUTE ON FUNCTION public.evaluate_complaint_vulnerability_escalations(uuid) FROM PUBLIC, anon, authenticated;


CREATE OR REPLACE FUNCTION public.evaluate_all_complaint_escalations()
 RETURNS TABLE(scanned integer, escalated integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_c record;
  v_scanned integer := 0;
  v_escalated integer := 0;
  v_failed integer := 0;
  v_error text;
BEGIN
  FOR v_c IN
    SELECT id FROM public.complaints WHERE status NOT IN ('closed','withdrawn','rejected')
  LOOP
    v_scanned := v_scanned + 1;
    BEGIN
      v_escalated := v_escalated + coalesce(public.evaluate_complaint_escalations_v2(v_c.id), 0);
    EXCEPTION WHEN OTHERS THEN
      -- One failing record never stops the others, and never passes unnoticed.
      v_failed := v_failed + 1; v_error := SQLERRM;
    END;
  END LOOP;
  IF v_failed > 0 THEN
    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value)
    VALUES (NULL, 'complaint_escalation_sweep.failed_records', 'background_worker', 'complaint-escalation-sweep',
            jsonb_build_object('failed', v_failed, 'scanned', v_scanned, 'last_error', v_error));
  END IF;
  RETURN QUERY SELECT v_scanned, v_escalated;
END;
$function$;

-- Escalations opened for old complaints are listed for a decision instead of emailed.

CREATE OR REPLACE FUNCTION public.trg_escalation_notifications()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_payload jsonb;
BEGIN
  v_payload := jsonb_build_object(
    'escalation_ref', NEW.escalation_ref,
    'escalation_type', NEW.escalation_type,
    'severity', NEW.severity,
    'current_tier', NEW.current_tier,
    'source_module', NEW.source_module,
    'source_reference', COALESCE(NEW.source_reference, NEW.source_entity_id::text),
    'source_entity_type', NEW.source_entity_type,
    'source_entity_id', NEW.source_entity_id,
    'assigned_user_id', NEW.assigned_user_id,
    'acknowledgement_deadline', NEW.acknowledgement_deadline,
    'resolution_deadline', NEW.resolution_deadline,
    'resolution_narrative', NEW.resolution_narrative
  );

  IF TG_OP = 'INSERT' AND current_setting('app.escalation_notice_hold', true) = 'on' THEN
    INSERT INTO public.scheduled_notice_holds(job_key, event_key, entity_type, entity_id, due_at, description, payload)
    VALUES ('complaint-escalation-sweep', 'escalation.created', 'escalation', NEW.id, now(),
            'Escalation of complaint ' || COALESCE(NEW.source_reference, NEW.source_entity_id::text), v_payload)
    ON CONFLICT DO NOTHING;
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    PERFORM public.notification_enqueue_event('escalation.created', 'escalation', NEW.id, v_payload,
      'tier' || COALESCE(NEW.current_tier, 0)::text, NEW.correlation_id);
    IF NEW.assigned_user_id IS NOT NULL THEN
      PERFORM public.notification_enqueue_event('escalation.ownership_assigned', 'escalation', NEW.id, v_payload,
        NEW.assigned_user_id::text, NEW.correlation_id);
    END IF;
    RETURN NEW;
  END IF;

  IF COALESCE(NEW.current_tier, 0) > COALESCE(OLD.current_tier, 0) THEN
    PERFORM public.notification_enqueue_event('escalation.tier_advanced', 'escalation', NEW.id, v_payload,
      'tier' || COALESCE(NEW.current_tier, 0)::text, NEW.correlation_id);
  END IF;

  IF NEW.assigned_user_id IS NOT NULL AND NEW.assigned_user_id IS DISTINCT FROM OLD.assigned_user_id THEN
    PERFORM public.notification_enqueue_event('escalation.ownership_assigned', 'escalation', NEW.id, v_payload,
      NEW.assigned_user_id::text, NEW.correlation_id);
  END IF;

  IF NEW.status::text IN ('resolved','closed') AND OLD.status IS DISTINCT FROM NEW.status THEN
    PERFORM public.notification_enqueue_event('escalation.resolved', 'escalation', NEW.id, v_payload,
      NEW.status::text, NEW.correlation_id);
  END IF;

  RETURN NEW;
END;
$function$
;


-- 4. Pattern rules may also run on schedule. A repeated run keeps one open pattern up to date
--    instead of opening a new one every day.

CREATE OR REPLACE FUNCTION public.conduct_pattern_require(_actions text[])
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _a text;
BEGIN
  IF _uid IS NULL AND public.is_trusted_service_request() THEN RETURN NULL; END IF;
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;
  IF public.is_super_admin(_uid) THEN RETURN _uid; END IF;
  FOREACH _a IN ARRAY _actions LOOP
    IF public.has_permission(_uid, 'market_conduct', _a) THEN RETURN _uid; END IF;
  END LOOP;
  RAISE EXCEPTION 'not_authorized: market_conduct.%', _actions[1] USING ERRCODE = '42501';
END; $function$
;

CREATE OR REPLACE FUNCTION public.conduct_pattern_detect(_rule_id uuid, _as_of timestamp with time zone DEFAULT now(), _dry_run boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid; _rule public.conduct_monitoring_rules; _snapshot jsonb;
  _ptype text; _metric text; _op text; _thr numeric; _days integer;
  _w_end timestamptz; _w_start timestamptz; _p_start timestamptz;
  _min_volume numeric; _run_id uuid;
  _cand record; _cluster_id uuid; _created integer := 0; _updated integer := 0;
  _matched integer := 0; _ref text; _dedupe text; _existing uuid; _unit text;
BEGIN
  _uid := public.conduct_pattern_require(ARRAY['run_conduct_analytics','manage_monitoring_rules']);

  SELECT * INTO _rule FROM public.conduct_monitoring_rules WHERE id = _rule_id;
  IF _rule.id IS NULL THEN
    RAISE EXCEPTION 'Pattern rule not found' USING ERRCODE = 'P0002';
  END IF;
  _ptype := coalesce(_rule.pattern_type, _rule.definition->>'pattern_type');
  IF _ptype IS NULL THEN
    RAISE EXCEPTION 'Rule % is not a pattern rule', _rule.code USING ERRCODE = '22023';
  END IF;
  IF NOT _rule.active THEN
    RAISE EXCEPTION 'Pattern rule % is inactive', _rule.code USING ERRCODE = '22023';
  END IF;

  _metric := coalesce(_rule.metric, _ptype);
  _op     := coalesce(_rule.comparison_operator, '>=');
  _thr    := coalesce(_rule.threshold_value, 3);
  _days   := coalesce(_rule.lookback_days, 90);
  _min_volume := coalesce((_rule.definition->>'min_volume')::numeric, 3);
  _unit   := CASE WHEN _ptype IN ('rising_signal_frequency','severity_concentration') THEN 'percent' ELSE 'count' END;

  -- day-truncated window keeps reruns on the same day fully idempotent
  _w_end   := date_trunc('day', _as_of) + interval '1 day';
  _w_start := _w_end - make_interval(days => _days);
  _p_start := _w_start - make_interval(days => _days);

  SELECT to_jsonb(r) INTO _snapshot FROM public.conduct_monitoring_rules r WHERE r.id = _rule_id;

  INSERT INTO public.conduct_monitoring_rule_runs(rule_id, started_at, executed_by, status, summary)
  VALUES (_rule_id, now(), _uid, 'running',
          jsonb_build_object('pattern_type', _ptype, 'window_start', _w_start,
                             'window_end', _w_end, 'dry_run', _dry_run))
  RETURNING id INTO _run_id;

  CREATE TEMP TABLE _mc06_cand (
    licensee_id uuid, sector_id uuid, product_id uuid, channel_id uuid,
    complaint_type_id uuid, regulator_id uuid, outcome_key text,
    metric_value numeric, member_type text, member_ids uuid[],
    distinct_entities integer, systemic_count integer,
    high_count integer, total_count integer, label text, detail jsonb
  ) ON COMMIT DROP;

  IF _ptype IN ('entity_signal_recurrence','entity_product_signal_recurrence',
                'entity_channel_signal_recurrence','systemic_potential_recurrence',
                'severity_concentration','sector_product_cross_entity') THEN
    INSERT INTO _mc06_cand
    SELECT
      CASE WHEN _ptype = 'sector_product_cross_entity' THEN NULL ELSE s.licensee_id END,
      (array_agg(s.sector_id) FILTER (WHERE s.sector_id IS NOT NULL))[1],
      CASE WHEN _ptype IN ('entity_product_signal_recurrence','sector_product_cross_entity') THEN s.product_id ELSE NULL END,
      CASE WHEN _ptype = 'entity_channel_signal_recurrence' THEN s.channel_id ELSE NULL END,
      NULL::uuid,
      (array_agg(s.regulator_id) FILTER (WHERE s.regulator_id IS NOT NULL))[1],
      NULL::text,
      CASE
        WHEN _ptype = 'severity_concentration'
          THEN round(100.0 * count(*) FILTER (WHERE s.severity IN ('high','critical')) / greatest(count(*), 1), 2)
        WHEN _ptype = 'systemic_potential_recurrence'
          THEN count(*) FILTER (WHERE s.systemic_potential IN ('high','confirmed','likely'))
        WHEN _ptype = 'sector_product_cross_entity'
          THEN count(DISTINCT s.licensee_id)
        ELSE count(*)
      END,
      'signal',
      array_agg(s.id ORDER BY s.created_at),
      count(DISTINCT s.licensee_id),
      count(*) FILTER (WHERE s.systemic_potential IN ('high','confirmed','likely')),
      count(*) FILTER (WHERE s.severity IN ('high','critical')),
      count(*),
      NULL::text,
      jsonb_build_object(
        'signal_count', count(*),
        'high_severity_count', count(*) FILTER (WHERE s.severity IN ('high','critical')),
        'systemic_count', count(*) FILTER (WHERE s.systemic_potential IN ('high','confirmed','likely')),
        'distinct_entities', count(DISTINCT s.licensee_id),
        'min_volume', _min_volume)
    FROM public.conduct_signals s
    WHERE s.created_at >= _w_start AND s.created_at < _w_end
      AND coalesce(s.status, 'new') <> 'withdrawn'
    GROUP BY
      CASE WHEN _ptype = 'sector_product_cross_entity' THEN NULL ELSE s.licensee_id END,
      CASE WHEN _ptype = 'sector_product_cross_entity' THEN s.sector_id ELSE NULL END,
      CASE WHEN _ptype IN ('entity_product_signal_recurrence','sector_product_cross_entity') THEN s.product_id ELSE NULL END,
      CASE WHEN _ptype = 'entity_channel_signal_recurrence' THEN s.channel_id ELSE NULL END
    HAVING (_ptype = 'sector_product_cross_entity' OR bool_and(s.licensee_id IS NOT NULL))
       AND (_ptype <> 'severity_concentration' OR count(*) >= _min_volume);

  ELSIF _ptype = 'rising_signal_frequency' THEN
    INSERT INTO _mc06_cand
    SELECT
      cur.licensee_id, cur.sector_id, NULL, NULL, NULL, cur.regulator_id, NULL,
      CASE WHEN coalesce(prev.cnt, 0) = 0 THEN 100.0 * cur.cnt
           ELSE round(100.0 * (cur.cnt - prev.cnt) / prev.cnt, 2) END,
      'signal', cur.ids, 1, cur.systemic_count, cur.high_count, cur.cnt::integer, NULL,
      jsonb_build_object('current_count', cur.cnt, 'previous_count', coalesce(prev.cnt, 0),
                         'previous_window_start', _p_start, 'previous_window_end', _w_start,
                         'min_volume', _min_volume)
    FROM (
      SELECT s.licensee_id, (array_agg(s.sector_id) FILTER (WHERE s.sector_id IS NOT NULL))[1] AS sector_id, (array_agg(s.regulator_id) FILTER (WHERE s.regulator_id IS NOT NULL))[1] AS regulator_id,
             count(*) AS cnt, array_agg(s.id ORDER BY s.created_at) AS ids,
             count(*) FILTER (WHERE s.severity IN ('high','critical'))::integer AS high_count,
             count(*) FILTER (WHERE s.systemic_potential IN ('high','confirmed','likely'))::integer AS systemic_count
        FROM public.conduct_signals s
       WHERE s.created_at >= _w_start AND s.created_at < _w_end AND s.licensee_id IS NOT NULL
       GROUP BY s.licensee_id
    ) cur
    LEFT JOIN (
      SELECT s.licensee_id, count(*) AS cnt
        FROM public.conduct_signals s
       WHERE s.created_at >= _p_start AND s.created_at < _w_start AND s.licensee_id IS NOT NULL
       GROUP BY s.licensee_id
    ) prev ON prev.licensee_id = cur.licensee_id
    WHERE cur.cnt >= _min_volume;

  ELSIF _ptype = 'complaint_issue_recurrence' THEN
    INSERT INTO _mc06_cand
    SELECT c.licensee_id, (array_agg(l.sector_id) FILTER (WHERE l.sector_id IS NOT NULL))[1], (array_agg(c.product_id) FILTER (WHERE c.product_id IS NOT NULL))[1], (array_agg(c.channel_id) FILTER (WHERE c.channel_id IS NOT NULL))[1],
           c.complaint_type_id, (array_agg(c.regulator_id) FILTER (WHERE c.regulator_id IS NOT NULL))[1], NULL,
           count(*), 'complaint', array_agg(c.id ORDER BY c.created_at),
           1, 0, count(*) FILTER (WHERE c.severity IN ('high','critical'))::integer, count(*)::integer,
           max(ct.name),
           jsonb_build_object('complaint_count', count(*), 'issue', max(ct.name))
      FROM public.complaints c
      LEFT JOIN public.licensees l ON l.id = c.licensee_id
      LEFT JOIN public.complaint_types ct ON ct.id = c.complaint_type_id
     WHERE c.created_at >= _w_start AND c.created_at < _w_end
       AND c.licensee_id IS NOT NULL AND c.complaint_type_id IS NOT NULL
     GROUP BY c.licensee_id, c.complaint_type_id;

  ELSIF _ptype = 'complaint_outcome_recurrence' THEN
    INSERT INTO _mc06_cand
    SELECT c.licensee_id, (array_agg(l.sector_id) FILTER (WHERE l.sector_id IS NOT NULL))[1], NULL, NULL, NULL, (array_agg(c.regulator_id) FILTER (WHERE c.regulator_id IS NOT NULL))[1],
           o.overall_outcome,
           count(*), 'complaint_outcome', array_agg(o.id ORDER BY o.created_at),
           1, 0, 0, count(*)::integer, o.overall_outcome,
           jsonb_build_object('outcome_count', count(*), 'outcome', o.overall_outcome)
      FROM public.complaint_outcomes o
      JOIN public.complaints c ON c.id = o.complaint_id
      LEFT JOIN public.licensees l ON l.id = c.licensee_id
     WHERE o.created_at >= _w_start AND o.created_at < _w_end
       AND coalesce(o.is_current, true)
       AND c.licensee_id IS NOT NULL AND o.overall_outcome IS NOT NULL
     GROUP BY c.licensee_id, o.overall_outcome;
  END IF;

  FOR _cand IN SELECT * FROM _mc06_cand LOOP
    IF NOT public.conduct_pattern_matches(_cand.metric_value, _op, _thr) THEN
      CONTINUE;
    END IF;
    _matched := _matched + 1;

    _dedupe := _rule.code || '|' || _ptype || '|v' || _rule.current_version || '|'
      || coalesce(_cand.licensee_id::text, '-') || '|' || coalesce(_cand.sector_id::text, '-') || '|'
      || coalesce(_cand.product_id::text, '-') || '|' || coalesce(_cand.channel_id::text, '-') || '|'
      || coalesce(_cand.complaint_type_id::text, '-') || '|' || coalesce(_cand.outcome_key, '-') || '|'
      || to_char(_w_start, 'YYYYMMDD') || '-' || to_char(_w_end, 'YYYYMMDD');

    IF _dry_run THEN CONTINUE; END IF;

    SELECT id INTO _existing FROM public.conduct_clusters WHERE dedupe_key = _dedupe;
    IF _existing IS NULL AND _uid IS NULL THEN
      SELECT k.id INTO _existing FROM public.conduct_clusters k
       WHERE k.rule_id = _rule_id AND k.pattern_type = _ptype
         AND k.status IN ('open','under_review','confirmed')
         AND k.licensee_id IS NOT DISTINCT FROM _cand.licensee_id
         AND k.sector_id IS NOT DISTINCT FROM _cand.sector_id
         AND k.product_id IS NOT DISTINCT FROM _cand.product_id
         AND k.channel_id IS NOT DISTINCT FROM _cand.channel_id
         AND k.complaint_type_id IS NOT DISTINCT FROM _cand.complaint_type_id
         AND (k.group_key->>'outcome') IS NOT DISTINCT FROM _cand.outcome_key
       ORDER BY k.window_end DESC LIMIT 1;
    END IF;

    IF _existing IS NULL THEN
      _ref := public.conduct_cluster_next_reference();
      INSERT INTO public.conduct_clusters(
        reference, dedupe_key, rule_id, rule_code, rule_version, rule_snapshot,
        pattern_type, title, regulator_id, licensee_id, sector_id, product_id, channel_id,
        complaint_type_id, group_key, metric, metric_value, metric_unit,
        threshold_value, comparison_operator, window_start, window_end, window_days,
        member_count, severity, severity_mix, systemic_member_count, distinct_entity_count,
        match_explanation, status, created_by)
      VALUES (
        _ref, _dedupe, _rule_id, _rule.code, _rule.current_version, _snapshot,
        _ptype,
        coalesce(_rule.name, _ptype) || coalesce(' — ' || _cand.label, ''),
        _cand.regulator_id, _cand.licensee_id, _cand.sector_id, _cand.product_id, _cand.channel_id,
        _cand.complaint_type_id,
        jsonb_strip_nulls(jsonb_build_object(
          'licensee_id', _cand.licensee_id, 'sector_id', _cand.sector_id,
          'product_id', _cand.product_id, 'channel_id', _cand.channel_id,
          'complaint_type_id', _cand.complaint_type_id, 'outcome', _cand.outcome_key)),
        _metric, _cand.metric_value, _unit, _thr, _op, _w_start, _w_end, _days,
        coalesce(array_length(_cand.member_ids, 1), 0),
        CASE WHEN _cand.systemic_count > 0 OR _cand.high_count >= 3 THEN 'high'
             WHEN _cand.high_count > 0 THEN 'medium' ELSE 'low' END,
        jsonb_build_object('high_or_critical', _cand.high_count, 'total', _cand.total_count),
        _cand.systemic_count, _cand.distinct_entities,
        format('Rule %s (v%s) measured %s = %s over %s day(s) from %s to %s; threshold %s %s was met by %s contributing record(s).',
               _rule.code, _rule.current_version, _metric, _cand.metric_value, _days,
               to_char(_w_start, 'YYYY-MM-DD'), to_char(_w_end, 'YYYY-MM-DD'), _op, _thr,
               coalesce(array_length(_cand.member_ids, 1), 0)),
        'open', _uid)
      RETURNING id INTO _cluster_id;
      _created := _created + 1;
      PERFORM public.conduct_cluster_log(_cluster_id, 'DETECTED', NULL, 'open',
        'Pattern detected by rule ' || _rule.code,
        jsonb_build_object('run_id', _run_id, 'metric_value', _cand.metric_value,
                           'threshold', _thr, 'detail', _cand.detail), _uid);
    ELSE
      _cluster_id := _existing;
      UPDATE public.conduct_clusters SET
        metric_value = _cand.metric_value,
        member_count = coalesce(array_length(_cand.member_ids, 1), 0),
        severity_mix = jsonb_build_object('high_or_critical', _cand.high_count, 'total', _cand.total_count),
        systemic_member_count = _cand.systemic_count,
        distinct_entity_count = _cand.distinct_entities,
        rule_snapshot = _snapshot,
        last_evaluated_at = now(),
        evaluation_count = evaluation_count + 1
      WHERE id = _cluster_id;
      _updated := _updated + 1;
      PERFORM public.conduct_cluster_log(_cluster_id, 'RE_EVALUATED', NULL, NULL,
        'Pattern re-evaluated by rule ' || _rule.code,
        jsonb_build_object('run_id', _run_id, 'metric_value', _cand.metric_value), _uid);
    END IF;

    -- contributing records (idempotent)
    IF _cand.member_type = 'signal' THEN
      INSERT INTO public.conduct_cluster_members(
        cluster_id, member_type, member_table, member_id, member_reference,
        member_title, member_severity, occurred_at, detail)
      SELECT _cluster_id, 'signal', 'conduct_signals', s.id, s.reference, s.title,
             s.severity, s.created_at,
             jsonb_build_object('systemic_potential', s.systemic_potential, 'source_type', s.source_type)
        FROM public.conduct_signals s WHERE s.id = ANY (_cand.member_ids)
      ON CONFLICT (cluster_id, member_type, member_id)
        DO UPDATE SET last_seen_at = now();
    ELSIF _cand.member_type = 'complaint' THEN
      INSERT INTO public.conduct_cluster_members(
        cluster_id, member_type, member_table, member_id, member_reference,
        member_title, member_severity, occurred_at, detail)
      SELECT _cluster_id, 'complaint', 'complaints', c.id, c.complaint_number, c.subject,
             c.severity, c.created_at, jsonb_build_object('status', c.status)
        FROM public.complaints c WHERE c.id = ANY (_cand.member_ids)
      ON CONFLICT (cluster_id, member_type, member_id)
        DO UPDATE SET last_seen_at = now();
    ELSIF _cand.member_type = 'complaint_outcome' THEN
      INSERT INTO public.conduct_cluster_members(
        cluster_id, member_type, member_table, member_id, member_reference,
        member_title, member_severity, occurred_at, detail)
      SELECT _cluster_id, 'complaint_outcome', 'complaint_outcomes', o.id, c.complaint_number,
             o.overall_outcome, o.harm_level, o.created_at,
             jsonb_build_object('complaint_id', o.complaint_id, 'status', o.status)
        FROM public.complaint_outcomes o
        JOIN public.complaints c ON c.id = o.complaint_id
       WHERE o.id = ANY (_cand.member_ids)
      ON CONFLICT (cluster_id, member_type, member_id)
        DO UPDATE SET last_seen_at = now();
    END IF;

    -- metric evidence for this evaluation (idempotent on identical inputs)
    INSERT INTO public.conduct_cluster_metrics(
      cluster_id, run_id, rule_id, rule_version, metric, metric_value, threshold_value,
      comparison_operator, window_start, window_end, matched, member_count, detail)
    VALUES (_cluster_id, _run_id, _rule_id, _rule.current_version, _metric, _cand.metric_value,
            _thr, _op, _w_start, _w_end, true,
            coalesce(array_length(_cand.member_ids, 1), 0), _cand.detail)
    ON CONFLICT (cluster_id, rule_version, metric, window_start, window_end, metric_value)
      DO NOTHING;

    -- monitoring result trail on the existing infrastructure
    INSERT INTO public.conduct_monitoring_results(
      rule_id, entity_id, product_id, evaluated_at, matched, metrics, notes)
    VALUES (_rule_id, _cand.licensee_id, _cand.product_id, now(), true,
            jsonb_build_object('pattern_type', _ptype, 'metric', _metric,
                               'metric_value', _cand.metric_value, 'threshold', _thr,
                               'cluster_id', _cluster_id, 'run_id', _run_id),
            'MC-06 deterministic pattern evaluation');
  END LOOP;

  UPDATE public.conduct_monitoring_rule_runs SET
    completed_at = now(), status = 'completed', matched_count = _matched, alerts_created = 0,
    summary = jsonb_build_object('pattern_type', _ptype, 'window_start', _w_start,
                                 'window_end', _w_end, 'dry_run', _dry_run,
                                 'clusters_created', _created, 'clusters_updated', _updated,
                                 'candidates', (SELECT count(*) FROM _mc06_cand),
                                 'rule_version', _rule.current_version)
  WHERE id = _run_id;

  DROP TABLE IF EXISTS _mc06_cand;

  RETURN jsonb_build_object('run_id', _run_id, 'rule_code', _rule.code,
    'pattern_type', _ptype, 'rule_version', _rule.current_version,
    'window_start', _w_start, 'window_end', _w_end,
    'matched', _matched, 'clusters_created', _created, 'clusters_updated', _updated,
    'dry_run', _dry_run);
END; $function$
;


-- 5. New complaints already reach staff through conduct_complaint_created; the second, recipient-less
--    queue entry could never be delivered.

CREATE OR REPLACE FUNCTION public.create_complaint(_payload jsonb)
 RETURNS jsonb
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT public.create_complaint(
    COALESCE(
      NULLIF(_payload->>'variant',''),
      CASE WHEN COALESCE(_payload->>'intake_source','') IN ('internal','staff_intake')
           THEN 'internal' ELSE 'licensee' END
    ),
    _payload
  );
$function$
;
CREATE OR REPLACE FUNCTION public.create_complaint(_variant text, _payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_variant text := lower(coalesce(_variant,'internal'));
  v_is_internal boolean;
  v_regulator uuid := NULLIF(_payload->>'regulator_id','')::uuid;
  v_licensee uuid := NULLIF(_payload->>'licensee_id','')::uuid;
  v_subject text := btrim(coalesce(_payload->>'subject',''));
  v_desc    text := btrim(coalesce(_payload->>'description',''));
  v_email   text := NULLIF(_payload->>'email','');
  v_type_id uuid := NULLIF(_payload->>'complaint_type_id','')::uuid;
  v_crc_id uuid := NULLIF(_payload->>'conduct_risk_category_id','')::uuid;
  v_product_id uuid := NULLIF(_payload->>'product_id','')::uuid;
  v_channel_id uuid := NULLIF(_payload->>'channel_id','')::uuid;
  v_customer_type text := NULLIF(_payload->>'customer_type','');
  v_sev text;
  v_prio text;
  v_intake text := NULLIF(_payload->>'intake_source','');
  v_anon boolean := coalesce((_payload->>'anonymous')::boolean, false);
  v_vuln boolean := coalesce((_payload->>'vulnerability_indicator')::boolean, false);
  v_vuln_notes text := NULLIF(_payload->>'vulnerability_notes','');
  v_vuln_cat text := NULLIF(_payload->>'vulnerability_category','');
  v_workflow_id uuid;
  v_workflow_version uuid;
  v_first_step uuid;
  v_first_step_key text;
  v_id uuid;
  v_wi_id uuid;
  v_errors jsonb := '[]'::jsonb;
  v_row jsonb;
  v_decision jsonb;
  v_structured jsonb := '{}'::jsonb;
BEGIN
  IF v_variant NOT IN ('public','licensee','internal','staff') THEN
    RAISE EXCEPTION 'Invalid variant: %', v_variant USING ERRCODE='22023';
  END IF;

  IF v_variant IN ('licensee','internal','staff') AND v_uid IS NULL THEN
    RAISE EXCEPTION 'Unauthorized' USING ERRCODE='42501';
  END IF;

  v_decision := public.complaint_intake_decide(v_variant, v_regulator, _payload);
  v_sev    := v_decision->>'severity';
  v_prio   := v_decision->>'priority';
  v_errors := COALESCE(v_decision->'errors', '[]'::jsonb);
  IF NOT v_vuln THEN
    v_vuln_notes := NULL; v_vuln_cat := NULL;
  END IF;

  IF v_customer_type IS NOT NULL
     AND lower(v_customer_type) NOT IN ('retail','sme','corporate','vulnerable','other') THEN
    v_customer_type := NULL;
  ELSIF v_customer_type IS NOT NULL THEN
    v_customer_type := lower(v_customer_type);
  END IF;

  IF v_crc_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.conduct_risk_categories WHERE id = v_crc_id) THEN
    v_crc_id := NULL;
  END IF;
  IF v_product_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.conduct_products WHERE id = v_product_id) THEN
    v_product_id := NULL;
  END IF;
  IF v_channel_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.conduct_channels WHERE id = v_channel_id) THEN
    v_channel_id := NULL;
  END IF;
  -- A respondent that is not on the register must never be forced onto a licence id.
  IF v_licensee IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.licensees WHERE id = v_licensee) THEN
    v_licensee := NULL;
  END IF;

  IF jsonb_array_length(v_errors) > 0 THEN
    RAISE EXCEPTION 'validation_failed'
      USING ERRCODE = '22023', DETAIL = v_errors::text, HINT = 'complaint_validation';
  END IF;

  v_is_internal := (v_variant IN ('internal','staff'));
  IF v_intake IS NULL THEN
    v_intake := v_decision->>'intake_source';
  END IF;

  INSERT INTO public.complaints (
    complainant_id, subject, description, email, severity, priority, status,
    intake_source, internal_created_by, complaint_type_id, licensee_id, regulator_id,
    conduct_risk_category_id, product_id, channel_id, customer_type,
    vulnerability_indicator, vulnerability_notes, vulnerability_category
  ) VALUES (
    CASE WHEN v_variant IN ('public') AND v_anon THEN NULL
         WHEN v_is_internal THEN NULL
         ELSE v_uid END,
    v_subject, v_desc,
    COALESCE(v_email, CASE WHEN v_uid IS NOT NULL THEN (SELECT email FROM auth.users WHERE id=v_uid) END),
    v_sev, v_prio, 'submitted',
    v_intake,
    CASE WHEN v_is_internal THEN v_uid END,
    v_type_id, v_licensee, v_regulator,
    v_crc_id, v_product_id, v_channel_id, v_customer_type,
    v_vuln, v_vuln_notes, v_vuln_cat
  ) RETURNING id INTO v_id;

  -- Canonical structured records (parties, respondents, contact, support,
  -- details, jurisdiction scaffold, tracking credential) — same transaction.
  IF _payload ?| ARRAY['parties','respondents','contact_preference','support_declaration','intake_details']
     OR v_variant = 'public' THEN
    v_structured := public.complaint_intake_persist_structured(v_id, v_variant, _payload);
  END IF;

  -- Routing: a complaint about an identified institution is received by that institution's regulator.
  PERFORM public.complaint_route_to_institution_regulator(v_id);

  SELECT id INTO v_workflow_id FROM public.approval_workflows
    WHERE lower(name) LIKE '%complaint%' ORDER BY created_at LIMIT 1;

  IF v_workflow_id IS NOT NULL THEN
    SELECT id INTO v_workflow_version FROM public.approval_workflow_versions
      WHERE workflow_id = v_workflow_id AND status='published'
      ORDER BY version_number DESC LIMIT 1;

    SELECT id, step_key INTO v_first_step, v_first_step_key FROM public.approval_steps
      WHERE workflow_id = v_workflow_id
      ORDER BY step_order ASC NULLS LAST LIMIT 1;

    IF v_workflow_version IS NOT NULL THEN
      INSERT INTO public.workflow_instances (
        workflow_id, workflow_version_id, entity_type, entity_id,
        current_step_id, current_step_key, status
      ) VALUES (
        v_workflow_id, v_workflow_version, 'complaint', v_id,
        v_first_step, v_first_step_key, 'active'
      )
      ON CONFLICT (entity_id, entity_type) WHERE status = ANY (ARRAY['active','paused']) DO NOTHING
      RETURNING id INTO v_wi_id;
    END IF;
  END IF;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid, 'complaint.created', 'complaint', v_id,
    jsonb_build_object('variant', v_variant, 'intake_source', v_intake,
                       'workflow_instance_id', v_wi_id,
                       'respondent_match_states', (
                         SELECT jsonb_agg(DISTINCT r.match_state)
                           FROM public.complaint_respondents r WHERE r.complaint_id = v_id)));

  SELECT to_jsonb(c.*) INTO v_row FROM public.complaints c WHERE c.id = v_id;
  RETURN jsonb_build_object(
    'id', v_id,
    'complaint_number', v_row->>'complaint_number',
    'workflow_instance_id', v_wi_id,
    'tracking_access_code', v_structured->>'tracking_access_code',
    'complaint', v_row
  );
END;
$function$
;


-- 6. Risk score inputs, counted once for every institution from the registers in use today.
--    AML/CFT findings and assessments are left out.
CREATE OR REPLACE FUNCTION public.risk_score_signal_counts(_entity_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(entity_id uuid, prudential_breaches integer, open_complaints integer, overdue_returns integer,
               open_enforcement integer, inspection_findings integer, fp_alerts integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH ent AS (SELECT l.id FROM public.licensees l WHERE _entity_id IS NULL OR l.id = _entity_id),
  br AS (SELECT b.entity_id e, count(*) n FROM public.v_prudential_current_breaches b
          WHERE b.level = 'breach' AND b.acknowledged_at IS NULL GROUP BY 1),
  co AS (SELECT c.licensee_id e, count(*) n FROM public.complaints c
          WHERE c.status NOT IN ('closed','resolved','withdrawn','rejected','dismissed') GROUP BY 1),
  re AS (SELECT o.entity_id e, count(*) n FROM public.reporting_periods p
           JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
           LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
          WHERE o.status = 'ACTIVE' AND p.status IN ('OPEN','SCHEDULED') AND p.due_date < public.returns_local_today()
            AND COALESCE(f.status,'NONE') NOT IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','WITHDRAWN')
            AND f.accepted_version_id IS NULL GROUP BY 1),
  en AS (SELECT a.entity_id e, count(*) n FROM public.enforcement_actions a
           LEFT JOIN public.supervisory_finding sf ON sf.id = a.supervisory_finding_id
          WHERE a.stage NOT IN ('CLOSED','WITHDRAWN') AND a.closed_at IS NULL
            AND a.supervisory_assessment_id IS NULL AND COALESCE(sf.domain_code,'') NOT LIKE 'AML%' GROUP BY 1),
  fi AS (SELECT x.e, count(*) n FROM (
           SELECT s.entity_id e FROM public.supervisory_finding s
            WHERE s.severity IN ('HIGH','CRITICAL') AND s.domain_code NOT LIKE 'AML%'
              AND s.status NOT IN ('DRAFT','REVIEW','CLOSED','WITHDRAWN','SUPERSEDED')
           UNION ALL
           SELECT xm.entity_id FROM public.examination_findings ef JOIN public.examinations xm ON xm.id = ef.examination_id
            WHERE ef.supervisory_finding_id IS NULL AND lower(ef.severity::text) IN ('high','critical')
              AND ef.closed_at IS NULL AND COALESCE(to_jsonb(xm)->>'domain_code','') NOT LIKE 'AML%'
           UNION ALL
           SELECT i.entity_id FROM public.inspection_findings nf JOIN public.inspections i ON i.id = nf.inspection_id
            WHERE lower(nf.severity::text) IN ('high','critical') AND nf.status::text <> 'closed') x GROUP BY 1),
  fp AS (SELECT r.licensee_id e, count(DISTINCT m.id) n FROM public.fp_individual_roles r
           JOIN public.fp_monitoring_events m ON m.individual_id = r.individual_id
          WHERE r.is_current AND m.acknowledged_at IS NULL GROUP BY 1)
  SELECT ent.id, COALESCE(br.n,0)::int, COALESCE(co.n,0)::int, COALESCE(re.n,0)::int,
         COALESCE(en.n,0)::int, COALESCE(fi.n,0)::int, COALESCE(fp.n,0)::int
    FROM ent LEFT JOIN br ON br.e = ent.id LEFT JOIN co ON co.e = ent.id LEFT JOIN re ON re.e = ent.id
             LEFT JOIN en ON en.e = ent.id LEFT JOIN fi ON fi.e = ent.id LEFT JOIN fp ON fp.e = ent.id
$function$;
REVOKE ALL ON FUNCTION public.risk_score_signal_counts(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.risk_score_signal_counts(uuid) TO service_role;

-- 7. What fell due while the jobs were stopped, kept for a decision.
INSERT INTO public.scheduled_notice_holds(job_key, event_key, entity_type, entity_id, due_at, description, payload)
SELECT 'complaint-rfi-reminder-sweep', 'complaint.rfi_due_reminder', 'complaint_rfi', r.id, r.due_at,
       'Institution has not answered the information request on complaint ' || COALESCE(c.complaint_number, c.id::text),
       jsonb_build_object('rfi_id', r.id, 'complaint_id', r.complaint_id, 'complaint_number', c.complaint_number,
         'licensee_id', r.licensee_id, 'raised_by', r.raised_by, 'investigator_id', c.investigator_id, 'due_at', r.due_at,
         'cta_url', '/complaints/' || r.complaint_id, 'cta_label', 'Open complaint RFI')
  FROM public.complaint_rfis r JOIN public.complaints c ON c.id = r.complaint_id
 WHERE r.status = 'open' AND r.approval_state = 'dispatched' AND r.due_at < now()
ON CONFLICT DO NOTHING;
INSERT INTO public.scheduled_notice_holds(job_key, event_key, entity_type, entity_id, due_at, description, payload)
SELECT 'conduct-monitoring-review-reminder-sweep', 'conduct_investigation.monitoring_review_due', 'conduct_monitoring_review', r.id, r.due_date,
       'Post-closure monitoring review not completed for investigation ' || COALESCE(i.code, m.investigation_id::text, ''),
       jsonb_build_object('review_id', r.id, 'monitoring_id', r.monitoring_id, 'investigation_id', m.investigation_id,
         'investigation_code', i.code, 'licensee_id', m.licensee_id, 'owner_id', m.owner_id, 'due_date', r.due_date,
         'cta_url', '/conduct/investigations/' || m.investigation_id, 'cta_label', 'Open post-closure monitoring review')
  FROM public.conduct_monitoring_reviews r
  JOIN public.conduct_post_closure_monitoring m ON m.id = r.monitoring_id
  LEFT JOIN public.conduct_investigations i ON i.id = m.investigation_id
 WHERE r.status = 'scheduled' AND r.due_date < current_date
ON CONFLICT DO NOTHING;
DO $do$
BEGIN
  PERFORM set_config('app.escalation_notice_hold', 'on', true);
  PERFORM public.evaluate_all_complaint_escalations();
  PERFORM set_config('app.escalation_notice_hold', 'off', true);
END $do$;

CREATE OR REPLACE FUNCTION public.notification_outbox_wake_worker()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF EXISTS (SELECT 1 FROM added WHERE status = 'pending') THEN
    PERFORM public.worker_kick('process-notification-outbox');
  END IF;
  RETURN NULL;
END $function$;
REVOKE ALL ON FUNCTION public.notification_outbox_wake_worker() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS trg_notification_outbox_wake_worker ON public.notification_outbox;
CREATE TRIGGER trg_notification_outbox_wake_worker AFTER INSERT ON public.notification_outbox
  REFERENCING NEW TABLE AS added FOR EACH STATEMENT EXECUTE FUNCTION public.notification_outbox_wake_worker();

-- 8. Schedules. Three jobs repeat work another job already does, so they stop instead of sending twice:
--    overdue returns (returns-daily-run), information-request deadlines (notify-application-rfi-deadlines)
--    and the second Fit & Proper check (fp-monitoring-sweep-6h).
DO $do$
DECLARE j record;
BEGIN
  FOR j IN SELECT jobname FROM cron.job WHERE jobname IN (
    'license-expiry-reminders-daily','notification-failure-sweep-hourly','overdue-returns-sweep-daily','rfi-near-due-sweep-hourly',
    'fp-monitoring-sweep-daily','risk-score-recompute-daily','evaluate-conduct-monitoring-15min','process-notification-outbox',
    'complaint-escalation-sweep','complaint-storage-cleanup','evaluate-engine-rules-daily')
  LOOP PERFORM cron.unschedule(j.jobname); END LOOP;
  PERFORM cron.schedule('license-expiry-reminders-daily', '32 2 * * *', $$select public.worker_kick('license-expiry-reminders');$$);
  PERFORM cron.schedule('notification-failure-sweep-hourly', '52 * * * *', $$select public.worker_kick('notification-failure-sweep');$$);
  PERFORM cron.schedule('risk-score-recompute-daily', '4 3 * * *', $$select public.worker_kick('risk-score-recompute');$$);
  -- Rules run daily, weekly or monthly; an hourly start only runs the rules that are due.
  PERFORM cron.schedule('evaluate-conduct-monitoring-hourly', '41 * * * *', $$select public.worker_kick('evaluate-conduct-monitoring');$$);
  -- A new queue entry starts the worker at once (trigger below); this hourly start only retries failures.
  PERFORM cron.schedule('process-notification-outbox-hourly', '13 * * * *', $$select public.worker_kick('process-notification-outbox');$$);
  -- The rules are measured in days; high-severity complaints are announced immediately elsewhere.
  PERFORM cron.schedule('complaint-escalation-sweep-hourly', '28 * * * *', $$select public.worker_kick('complaint-escalation-sweep');$$);
  PERFORM cron.schedule('complaint-storage-cleanup', '9 2 * * *', $$select public.worker_kick('complaint-storage-cleanup');$$);
  PERFORM cron.schedule('evaluate-engine-rules-daily', '21 1 * * *', $$select public.worker_kick('evaluate-engine-rules');$$);
END $do$;
