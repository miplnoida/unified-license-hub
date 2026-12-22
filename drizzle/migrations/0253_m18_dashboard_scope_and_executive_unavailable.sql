-- 1. Executive figures: a section the caller cannot read is now reported as unavailable
--    (the old text[] || 'literal' form failed with "malformed array literal" and broke the whole dashboard).
CREATE OR REPLACE FUNCTION public.executive_dashboard_snapshot(_sector_id uuid DEFAULT NULL::uuid, _window_days integer DEFAULT 30)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
DECLARE
  v_as_of        timestamptz := now();
  v_window       integer := GREATEST(COALESCE(_window_days, 30), 1);
  v_since        timestamptz;
  v_unavailable  text[] := ARRAY[]::text[];
  v_apps         jsonb := '{}'::jsonb;
  v_complaints   jsonb := '{}'::jsonb;
  v_returns      jsonb := '{}'::jsonb;
  v_kpis         jsonb;
  v_charts       jsonb;
  v_regulator    uuid;
  v_apps_total int := 0; v_open_apps int := 0;
  v_lic_total int := 0; v_lic_active int := 0;
  v_breach_open int := 0; v_breach_total int := 0;
  v_enf_open int := 0; v_penalty numeric := 0; v_penalty_paid numeric := 0;
  v_insp_upcoming int := 0;
  v_fp_active int := 0;
  v_risk_critical int := 0; v_risk_high int := 0;
  v_pru_actions int := 0; v_pru_esc int := 0;
  v_conduct_open int := 0;
  v_open_complaints int := 0;
  v_band_counts jsonb := '{}'::jsonb;
  v_app_stage jsonb := '{}'::jsonb;
  v_breach_by_risk jsonb := '{}'::jsonb;
BEGIN
  PERFORM public.enforce_permission('admin_dashboard', 'view');
  v_since := v_as_of - make_interval(days => v_window);

  BEGIN
    SELECT regulator_id INTO v_regulator FROM public.profiles WHERE id = auth.uid();
  EXCEPTION WHEN others THEN v_regulator := NULL;
  END;

  BEGIN
    v_apps := COALESCE(public.application_work_queue_counts(NULL, _sector_id), '{}'::jsonb);
    v_open_apps := COALESCE((v_apps->>'total_open')::int, 0);
    v_apps_total := v_open_apps + COALESCE((v_apps->>'closed')::int, 0);
    v_app_stage := COALESCE(v_apps->'by_stage', '{}'::jsonb);
  EXCEPTION WHEN others THEN
    v_unavailable := array_append(v_unavailable, 'applications'::text);
  END;

  BEGIN
    v_complaints := COALESCE(public.complaints_dashboard_counts('{}'::jsonb), '{}'::jsonb);
    v_open_complaints := COALESCE((v_complaints->>'open')::int, 0);
  EXCEPTION WHEN others THEN
    v_unavailable := array_append(v_unavailable, 'complaints'::text);
  END;

  BEGIN
    v_returns := COALESCE(public.returns_supervisory_summary(_sector_id), '{}'::jsonb);
  EXCEPTION WHEN others THEN
    v_unavailable := array_append(v_unavailable, 'returns'::text);
  END;

  BEGIN
    SELECT count(*), count(*) FILTER (WHERE acknowledged_at IS NULL)
      INTO v_breach_total, v_breach_open
      FROM public.v_prudential_current_breaches;
    SELECT COALESCE(jsonb_object_agg(rl, n), '{}'::jsonb) INTO v_breach_by_risk
      FROM (
        SELECT COALESCE(risk_level, 'unclassified') AS rl, count(*) AS n
          FROM public.v_prudential_current_breaches GROUP BY 1
      ) s;
  EXCEPTION WHEN others THEN
    v_unavailable := array_append(v_unavailable, 'breaches'::text);
  END;

  BEGIN
    SELECT count(*), count(*) FILTER (WHERE status = 'active')
      INTO v_lic_total, v_lic_active FROM public.licenses;
  EXCEPTION WHEN others THEN v_unavailable := array_append(v_unavailable, 'licences'::text);
  END;

  BEGIN
    SELECT count(*) FILTER (WHERE status IN ('open','investigating','notice_issued','decision_pending')),
           COALESCE(sum(penalty_amount), 0), COALESCE(sum(penalty_paid_amount), 0)
      INTO v_enf_open, v_penalty, v_penalty_paid FROM public.enforcement_actions;
  EXCEPTION WHEN others THEN v_unavailable := array_append(v_unavailable, 'enforcement'::text);
  END;

  BEGIN
    SELECT count(*) INTO v_insp_upcoming FROM public.inspections
     WHERE status = 'scheduled' AND scheduled_date >= current_date;
  EXCEPTION WHEN others THEN v_unavailable := array_append(v_unavailable, 'inspections'::text);
  END;

  BEGIN
    SELECT count(*) INTO v_fp_active FROM public.fp_individuals WHERE status = 'active';
  EXCEPTION WHEN others THEN v_unavailable := array_append(v_unavailable, 'fit_and_proper'::text);
  END;

  BEGIN
    SELECT count(*) FILTER (WHERE band = 'critical'), count(*) FILTER (WHERE band = 'high')
      INTO v_risk_critical, v_risk_high
      FROM public.entity_risk_scores WHERE is_current;
    SELECT COALESCE(jsonb_object_agg(band, n), '{}'::jsonb) INTO v_band_counts
      FROM (
        SELECT COALESCE(band, 'unrated') AS band, count(*) AS n
          FROM public.entity_risk_scores WHERE is_current GROUP BY 1
      ) s;
  EXCEPTION WHEN others THEN v_unavailable := array_append(v_unavailable, 'risk_ratings'::text);
  END;

  BEGIN
    SELECT count(*) INTO v_pru_actions FROM public.prudential_actions
     WHERE COALESCE(status, 'open') NOT IN ('closed','completed','cancelled','withdrawn','resolved','satisfied');
  EXCEPTION WHEN others THEN v_unavailable := array_append(v_unavailable, 'prudential_actions'::text);
  END;
  BEGIN
    SELECT count(*) INTO v_pru_esc FROM public.prudential_escalations
     WHERE COALESCE(status, 'open') NOT IN ('closed','resolved','cancelled','withdrawn');
  EXCEPTION WHEN others THEN v_unavailable := array_append(v_unavailable, 'prudential_escalations'::text);
  END;

  BEGIN
    SELECT count(*) INTO v_conduct_open FROM public.conduct_alerts WHERE status = 'open';
  EXCEPTION WHEN others THEN v_unavailable := array_append(v_unavailable, 'conduct'::text);
  END;

  v_kpis := jsonb_build_object(
    'open_applications', v_open_apps,
    'total_applications', v_apps_total,
    'active_licences', v_lic_active,
    'issued_licences', v_lic_total,
    'open_breaches', v_breach_open,
    'current_breaches', v_breach_total,
    'open_enforcement', v_enf_open,
    'penalty_total', v_penalty,
    'penalty_collected', v_penalty_paid,
    'penalty_outstanding', v_penalty - v_penalty_paid,
    'upcoming_inspections', v_insp_upcoming,
    'open_complaints', v_open_complaints,
    'fp_active', v_fp_active,
    'critical_risk_entities', v_risk_critical,
    'high_risk_entities', v_risk_high,
    'open_prudential_actions', v_pru_actions,
    'open_prudential_escalations', v_pru_esc,
    'open_conduct_alerts', v_conduct_open,
    'return_filings', COALESCE((v_returns->>'total')::int, 0),
    'returns_pending_review', COALESCE((v_returns->>'pending_review')::int, 0),
    'returns_overdue', COALESCE((v_returns->>'overdue')::int, 0)
  );

  v_charts := jsonb_build_object(
    'risk_bands', v_band_counts,
    'application_pipeline', v_app_stage,
    'breaches_by_risk_level', v_breach_by_risk,
    'application_sla', jsonb_build_object(
      'breached', COALESCE((v_apps->>'breached')::int, 0),
      'due_soon', COALESCE((v_apps->>'due_soon')::int, 0),
      'unassigned', COALESCE((v_apps->>'unassigned')::int, 0)
    ),
    'returns', jsonb_build_object(
      'pending_review', COALESCE((v_returns->>'pending_review')::int, 0),
      'overdue', COALESCE((v_returns->>'overdue')::int, 0),
      'accepted', COALESCE((v_returns->>'accepted')::int, 0),
      'sla_breached', COALESCE((v_returns->>'sla_breached')::int, 0)
    )
  );

  RETURN jsonb_build_object(
    'snapshot_version', 'exec-snapshot/1',
    'as_of', v_as_of,
    'generated_for', auth.uid(),
    'regulator_id', v_regulator,
    'scope', jsonb_build_object(
      'sector_id', _sector_id,
      'portfolio', CASE WHEN _sector_id IS NULL THEN 'all permitted' ELSE 'single sector' END
    ),
    'filters', jsonb_build_object('sector_id', _sector_id, 'window_days', v_window),
    'window', jsonb_build_object('days', v_window, 'since', v_since, 'until', v_as_of),
    'kpis', v_kpis,
    'charts', v_charts,
    'unavailable_sources', to_jsonb(v_unavailable),
    'sources', jsonb_build_object(
      'open_applications', 'public.application_work_queue_counts',
      'open_complaints', 'public.complaints_dashboard_counts',
      'breaches', 'public.v_prudential_current_breaches',
      'returns', 'public.returns_supervisory_summary',
      'risk_ratings', 'public.entity_risk_scores (is_current)',
      'licences', 'public.licenses',
      'enforcement', 'public.enforcement_actions',
      'inspections', 'public.inspections',
      'fit_and_proper', 'public.fp_individuals',
      'prudential', 'public.prudential_actions / public.prudential_escalations',
      'conduct', 'public.conduct_alerts'
    ),
    'fingerprint', md5(v_kpis::text || v_charts::text || COALESCE(_sector_id::text, 'all') || v_window::text)
  );
END;
$function$

;

-- 2. Prudential dashboard figures: counted under the caller's own entity scope, for prudential viewers only.
CREATE OR REPLACE FUNCTION public.prudential_dashboard_metrics()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
BEGIN
  IF _uid IS NULL OR public.has_external_role(_uid) OR NOT (public.is_super_admin(_uid)
       OR public.has_permission(_uid, 'prudential_supervision', 'view')
       OR public.has_permission(_uid, 'prudential_supervision', 'view_all_entities')) THEN
    RAISE EXCEPTION 'permission denied: prudential_supervision.view' USING ERRCODE = '42501';
  END IF;
  RETURN (
    WITH scope AS MATERIALIZED (
      SELECT l.id FROM public.licensees l WHERE public.can_read_prudential_entity(_uid, l.id)
    )
    SELECT jsonb_build_object(
      'total_entities', (SELECT count(*) FROM scope),
      'open_actions', (SELECT count(*) FROM public.prudential_actions a WHERE a.status IN ('open','in_progress') AND a.entity_id IN (SELECT id FROM scope)),
      'overdue_actions', (SELECT count(*) FROM public.prudential_actions a WHERE a.status = 'overdue' AND a.entity_id IN (SELECT id FROM scope)),
      'recent_breaches', (SELECT count(*) FROM public.return_threshold_breaches b WHERE b.detected_at > now() - interval '30 days' AND b.entity_id IN (SELECT id FROM scope)),
      'stress_events_30d', (SELECT count(*) FROM public.prudential_stress_events e WHERE e.triggered_at > now() - interval '30 days' AND e.entity_id IN (SELECT id FROM scope)),
      'open_escalations', (SELECT count(*) FROM public.prudential_escalations e WHERE e.status IN ('open','under_review') AND e.entity_id IN (SELECT id FROM scope)),
      'assessments_draft', (SELECT count(*) FROM public.prudential_assessments p WHERE p.status = 'draft' AND p.entity_id IN (SELECT id FROM scope)),
      'assessments_approved_30d', (SELECT count(*) FROM public.prudential_assessments p WHERE p.status = 'approved' AND p.approved_at > now() - interval '30 days' AND p.entity_id IN (SELECT id FROM scope))
    )
  );
END;
$function$;
REVOKE ALL ON FUNCTION public.prudential_dashboard_metrics() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_dashboard_metrics() TO authenticated, service_role;

-- 3. Threshold breaches: holding the report right no longer opens every institution's breaches.
DROP POLICY IF EXISTS return_threshold_breaches_read ON public.return_threshold_breaches;
CREATE POLICY return_threshold_breaches_read ON public.return_threshold_breaches FOR SELECT TO authenticated
  USING (public.can_read_return_filed(auth.uid(), return_id));
