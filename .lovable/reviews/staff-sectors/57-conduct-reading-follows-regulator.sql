-- Conduct reading routines run with owner rights, so the row rules on the tables below them did not apply:
-- a conduct officer could list and open another regulator's cases. Each source is now limited to the reader's own regulators,
-- with the same rule the tables already carry.
CREATE FUNCTION public.conduct_sees_all() RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$ SELECT public.is_trusted_service_request() OR COALESCE(public.is_super_admin(auth.uid()),false) $$;
CREATE FUNCTION public.conduct_visible_entity_ids() RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$ SELECT CASE WHEN public.is_internal_staff(auth.uid()) THEN COALESCE(public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']),'{}'::uuid[]) ELSE '{}'::uuid[] END $$;
CREATE FUNCTION public.conduct_visible_regulators() RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$ SELECT CASE WHEN public.is_internal_staff(auth.uid()) THEN COALESCE(public.module_staff_regulators(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']),'{}'::uuid[]) ELSE '{}'::uuid[] END $$;
REVOKE ALL ON FUNCTION public.conduct_sees_all(), public.conduct_visible_entity_ids(), public.conduct_visible_regulators() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.conduct_sees_all(), public.conduct_visible_entity_ids(), public.conduct_visible_regulators() TO service_role;

CREATE OR REPLACE FUNCTION public.conduct_360_snapshot(_entity_id uuid, _window_start date DEFAULT NULL::date, _window_end date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid;
  _ws timestamptz;
  _we timestamptz;
  _pws timestamptz;
  _pwe timestamptz;
  _days integer;
  _lic record;
  _out jsonb;
BEGIN
  _uid := public.conduct_pattern_require(ARRAY['view','run_conduct_analytics','manage_complaints']);

  _we := COALESCE(_window_end, current_date)::timestamptz + interval '1 day' - interval '1 microsecond';
  _ws := COALESCE(_window_start, (COALESCE(_window_end, current_date) - interval '12 months')::date)::timestamptz;
  IF _ws >= _we THEN
    RAISE EXCEPTION 'invalid_window: start must precede end' USING ERRCODE = '22023';
  END IF;
  _days := GREATEST(1, (EXTRACT(EPOCH FROM (_we - _ws)) / 86400)::integer);
  _pwe := _ws - interval '1 microsecond';
  _pws := _ws - (_days || ' days')::interval;

  SELECT l.id, l.name, l.status, l.sector_id, l.sub_sector_id, l.lead_regulator_id,
         l.systemic_importance, l.assigned_supervisor_id, l.regulator_officer_id,
         s.name AS sector_name, ss.name AS sub_sector_name, r.name AS regulator_name
    INTO _lic
    FROM public.licensees l
    LEFT JOIN public.sectors s ON s.id = l.sector_id
    LEFT JOIN public.sub_sectors ss ON ss.id = l.sub_sector_id
    LEFT JOIN public.regulators r ON r.id = l.lead_regulator_id
   WHERE l.id = _entity_id;

  IF _lic.id IS NULL THEN
    RAISE EXCEPTION 'not_found: entity' USING ERRCODE = 'P0002';
  END IF;

  IF NOT (public.is_super_admin(_uid)
          OR public.regulatory_scope_allows(_uid, 'market_conduct', 'view',
               _lic.lead_regulator_id, _lic.sector_id, NULL, _lic.id, _uid)) THEN
    RAISE EXCEPTION 'not_authorized: entity out of regulatory scope' USING ERRCODE = '42501';
  END IF;

  WITH cw AS (
    SELECT c.*, ct.name AS type_name, co.overall_outcome, co.harm_level,
           p.name AS product_name, ch.name AS channel_name, rc.name AS risk_category_name
      FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c
      LEFT JOIN public.complaint_types ct ON ct.id = c.complaint_type_id
      LEFT JOIN public.conduct_products p ON p.id = c.product_id
      LEFT JOIN public.conduct_channels ch ON ch.id = c.channel_id
      LEFT JOIN public.conduct_risk_categories rc ON rc.id = c.conduct_risk_category_id
      LEFT JOIN public.complaint_outcomes co
             ON co.complaint_id = c.id AND co.is_current IS TRUE
     WHERE c.licensee_id = _entity_id
       AND c.created_at >= _ws AND c.created_at <= _we
  ),
  call_ AS (
    SELECT c.* FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c WHERE c.licensee_id = _entity_id
  ),
  cprev AS (
    SELECT c.* FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c
     WHERE c.licensee_id = _entity_id AND c.created_at >= _pws AND c.created_at <= _pwe
  ),
  red AS (
    SELECT r.*, rt.label AS redress_type_name, c.complaint_number
      FROM public.complaint_redress r
      JOIN (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c ON c.id = r.complaint_id
      LEFT JOIN public.complaint_redress_types rt ON rt.id = r.redress_type_id
     WHERE c.licensee_id = _entity_id AND r.created_at >= _ws AND r.created_at <= _we
  ),
  sig AS (
    SELECT s.*, rc.name AS risk_category_name
      FROM (SELECT * FROM public.conduct_signals WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) s
      LEFT JOIN public.conduct_risk_categories rc ON rc.id = s.conduct_risk_category_id
     WHERE s.licensee_id = _entity_id AND s.created_at >= _ws AND s.created_at <= _we
  ),
  pat AS (
    SELECT k.* FROM (SELECT * FROM public.conduct_clusters WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) k
     WHERE k.licensee_id = _entity_id
       AND k.first_detected_at >= _ws AND k.first_detected_at <= _we
  ),
  alr AS (
    SELECT a.*, c.complaint_number, k.reference AS pattern_reference
      FROM (SELECT * FROM public.conduct_alerts WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a
      LEFT JOIN (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c ON c.id = a.complaint_id
      LEFT JOIN (SELECT * FROM public.conduct_clusters WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) k ON k.raised_alert_id = a.id
     WHERE a.licensee_id = _entity_id AND a.created_at >= _ws AND a.created_at <= _we
  )
  SELECT jsonb_build_object(
    'generated_at', now(),
    'window', jsonb_build_object(
      'start', _ws, 'end', _we, 'days', _days,
      'comparison_start', _pws, 'comparison_end', _pwe
    ),
    'entity', jsonb_build_object(
      'name', _lic.name,
      'licence_status', _lic.status,
      'sector', _lic.sector_name,
      'sub_sector', _lic.sub_sector_name,
      'regulator', _lic.regulator_name,
      'systemic_importance', _lic.systemic_importance,
      'supervisor', (SELECT pr.full_name FROM public.profiles pr WHERE pr.id = _lic.assigned_supervisor_id),
      'portfolio_officer', (SELECT pr.full_name FROM public.profiles pr WHERE pr.id = _lic.regulator_officer_id),
      'licences', COALESCE((
        SELECT jsonb_agg(jsonb_build_object(
                 'reference', li.license_number, 'type', li.license_type,
                 'status', li.status, 'valid_from', li.valid_from, 'valid_until', li.valid_until)
                 ORDER BY li.issued_at DESC NULLS LAST)
          FROM public.licenses li WHERE li.holder_id = _entity_id), '[]'::jsonb),
      'source', 'Entity registry'
    ),
    'posture', jsonb_build_object(
      'measures', jsonb_build_object(
        'complaints_received_in_window', (SELECT count(*) FROM cw),
        'complaints_open_now', (SELECT count(*) FROM call_ c WHERE lower(c.status) NOT IN ('closed','withdrawn','rejected','resolved')),
        'complaints_closed_in_window', (SELECT count(*) FROM call_ c WHERE c.closed_at >= _ws AND c.closed_at <= _we),
        'complaints_upheld_in_window', (SELECT count(*) FROM cw WHERE upper(COALESCE(cw.overall_outcome,'')) LIKE '%UPHELD%' AND upper(COALESCE(cw.overall_outcome,'')) NOT LIKE 'NOT_%'),
        'complaints_overdue_now', (SELECT count(*) FROM call_ c WHERE c.sla_due_at IS NOT NULL AND c.sla_due_at < now() AND lower(c.status) NOT IN ('closed','withdrawn','rejected','resolved')),
        'signals_raised_in_window', (SELECT count(*) FROM sig),
        'signals_open_now', (SELECT count(*) FROM (SELECT * FROM public.conduct_signals WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) s WHERE s.licensee_id = _entity_id AND lower(s.status) NOT IN ('closed','dismissed')),
        'patterns_detected_in_window', (SELECT count(*) FROM pat),
        'patterns_confirmed_now', (SELECT count(*) FROM (SELECT * FROM public.conduct_clusters WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) k WHERE k.licensee_id = _entity_id AND lower(k.status) = 'confirmed'),
        'alerts_raised_in_window', (SELECT count(*) FROM alr),
        'alerts_open_now', (SELECT count(*) FROM (SELECT * FROM public.conduct_alerts WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a WHERE a.licensee_id = _entity_id AND lower(a.status) NOT IN ('closed','dismissed')),
        'redress_ordered_amount', (SELECT COALESCE(sum(r.amount),0) FROM red r WHERE r.is_required IS TRUE),
        'redress_paid_amount', (SELECT COALESCE(sum(r.amount),0) FROM red r WHERE lower(r.status) IN ('completed','verified','paid'))
      ),
      'source', 'Complaints, signals, patterns and alerts registers'
    ),
    'complaints', jsonb_build_object(
      'measures', jsonb_build_object(
        'total', (SELECT count(*) FROM cw),
        'by_status', COALESCE((SELECT jsonb_object_agg(x.status, x.n) FROM (SELECT COALESCE(status,'unspecified') status, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb),
        'by_severity', COALESCE((SELECT jsonb_object_agg(x.severity, x.n) FROM (SELECT COALESCE(severity,'unspecified') severity, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb),
        'by_category', COALESCE((SELECT jsonb_object_agg(x.cat, x.n) FROM (SELECT COALESCE(type_name,'Uncategorised') cat, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb),
        'by_month', COALESCE((SELECT jsonb_agg(jsonb_build_object('month', m, 'count', n) ORDER BY m)
                                FROM (SELECT to_char(date_trunc('month', created_at), 'YYYY-MM') m, count(*) n FROM cw GROUP BY 1) y), '[]'::jsonb),
        'by_outcome', COALESCE((SELECT jsonb_object_agg(x.oc, x.n) FROM (SELECT COALESCE(overall_outcome,'Outcome not recorded') oc, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb)
      ),
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
                  'reference', cw.complaint_number,
                  'subject', cw.subject,
                  'category', cw.type_name,
                  'severity', cw.severity,
                  'status', cw.status,
                  'conduct_risk_level', cw.conduct_risk_level,
                  'systemic_potential', cw.systemic_potential,
                  'received_at', cw.created_at,
                  'sla_due_at', cw.sla_due_at,
                  'sla_state', CASE WHEN cw.sla_due_at IS NULL THEN 'not_tracked'
                                    WHEN cw.closed_at IS NOT NULL AND cw.closed_at <= cw.sla_due_at THEN 'met'
                                    WHEN cw.closed_at IS NOT NULL THEN 'breached'
                                    WHEN cw.sla_due_at < now() THEN 'overdue' ELSE 'on_track' END,
                  'closed_at', cw.closed_at,
                  'outcome', cw.overall_outcome,
                  'consumer_harm_level', cw.harm_level,
                  'product', cw.product_name,
                  'channel', cw.channel_name,
                  'href', '/complaints/' || cw.id::text)
                  ORDER BY cw.created_at DESC) FROM cw), '[]'::jsonb),
      'source', 'Complaints register and outcome records'
    ),
    'redress', jsonb_build_object(
      'measures', jsonb_build_object(
        'items_required', (SELECT count(*) FROM red WHERE is_required IS TRUE),
        'items_completed', (SELECT count(*) FROM red WHERE lower(status) IN ('completed','verified','paid')),
        'items_outstanding', (SELECT count(*) FROM red WHERE lower(COALESCE(status,'')) NOT IN ('completed','verified','paid','cancelled')),
        'items_overdue', (SELECT count(*) FROM red WHERE due_date IS NOT NULL AND due_date < current_date AND lower(COALESCE(status,'')) NOT IN ('completed','verified','paid','cancelled')),
        'amount_ordered', (SELECT COALESCE(sum(amount),0) FROM red WHERE is_required IS TRUE),
        'amount_paid', (SELECT COALESCE(sum(amount),0) FROM red WHERE lower(status) IN ('completed','verified','paid')),
        'amount_outstanding', (SELECT COALESCE(sum(amount),0) FROM red WHERE lower(COALESCE(status,'')) NOT IN ('completed','verified','paid','cancelled'))
      ),
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
                  'complaint_reference', red.complaint_number,
                  'redress_type', red.redress_type_name,
                  'affected_party', red.affected_party_label,
                  'amount', red.amount,
                  'currency', red.currency,
                  'action_required', red.action_required,
                  'due_date', red.due_date,
                  'status', red.status,
                  'completed_at', red.completed_at,
                  'verified_at', red.verified_at,
                  'href', '/complaints/' || red.complaint_id::text)
                  ORDER BY red.created_at DESC) FROM red), '[]'::jsonb),
      'source', 'Complaint redress records'
    ),
    'signals', jsonb_build_object(
      'measures', jsonb_build_object(
        'total', (SELECT count(*) FROM sig),
        'by_status', COALESCE((SELECT jsonb_object_agg(x.status, x.n) FROM (SELECT COALESCE(status,'unspecified') status, count(*) n FROM sig GROUP BY 1) x), '{}'::jsonb),
        'by_severity', COALESCE((SELECT jsonb_object_agg(x.severity, x.n) FROM (SELECT COALESCE(severity,'unspecified') severity, count(*) n FROM sig GROUP BY 1) x), '{}'::jsonb),
        'systemic_potential_high', (SELECT count(*) FROM sig WHERE lower(COALESCE(systemic_potential,'')) IN ('high','confirmed'))
      ),
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
                  'reference', sig.reference,
                  'title', sig.title,
                  'source', sig.source_type,
                  'category', COALESCE(sig.signal_category, sig.risk_category_name),
                  'severity', sig.severity,
                  'risk_score', sig.risk_score,
                  'systemic_potential', sig.systemic_potential,
                  'status', sig.status,
                  'raised_at', sig.created_at,
                  'href', '/conduct/signals/' || sig.id::text)
                  ORDER BY sig.created_at DESC) FROM sig), '[]'::jsonb),
      'source', 'Conduct signals register'
    ),
    'patterns', jsonb_build_object(
      'measures', jsonb_build_object(
        'total', (SELECT count(*) FROM pat),
        'confirmed', (SELECT count(*) FROM pat WHERE lower(status) = 'confirmed'),
        'under_review', (SELECT count(*) FROM pat WHERE lower(status) = 'open'),
        'dismissed', (SELECT count(*) FROM pat WHERE lower(status) = 'dismissed')
      ),
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
                  'reference', pat.reference,
                  'title', pat.title,
                  'pattern_type', pat.pattern_type,
                  'rule', pat.rule_code,
                  'rule_version', pat.rule_version,
                  'measure', pat.metric,
                  'measured_value', pat.metric_value,
                  'measure_unit', pat.metric_unit,
                  'threshold_value', pat.threshold_value,
                  'comparison', pat.comparison_operator,
                  'window_start', pat.window_start,
                  'window_end', pat.window_end,
                  'window_days', pat.window_days,
                  'contributing_record_count', pat.member_count,
                  'severity', pat.severity,
                  'status', pat.status,
                  'why_it_matched', pat.match_explanation,
                  'first_detected_at', pat.first_detected_at,
                  'last_evaluated_at', pat.last_evaluated_at,
                  'raised_signal', (SELECT s2.reference FROM (SELECT * FROM public.conduct_signals WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) s2 WHERE s2.id = pat.raised_signal_id),
                  'contributing_records', COALESCE((
                     SELECT jsonb_agg(jsonb_build_object(
                              'type', m.member_type, 'reference', m.member_reference,
                              'title', m.member_title, 'severity', m.member_severity,
                              'occurred_at', m.occurred_at) ORDER BY m.occurred_at DESC)
                       FROM public.conduct_cluster_members m WHERE m.cluster_id = pat.id), '[]'::jsonb),
                  'href', '/conduct/patterns/' || pat.id::text)
                  ORDER BY pat.first_detected_at DESC) FROM pat), '[]'::jsonb),
      'source', 'Deterministic pattern detection (rule outcomes)'
    ),
    'alerts', jsonb_build_object(
      'measures', jsonb_build_object(
        'total', (SELECT count(*) FROM alr),
        'open', (SELECT count(*) FROM alr WHERE lower(status) NOT IN ('closed','dismissed')),
        'by_kind', COALESCE((SELECT jsonb_object_agg(x.kind, x.n) FROM (SELECT COALESCE(kind,'unspecified') kind, count(*) n FROM alr GROUP BY 1) x), '{}'::jsonb),
        'by_severity', COALESCE((SELECT jsonb_object_agg(x.severity, x.n) FROM (SELECT COALESCE(severity,'unspecified') severity, count(*) n FROM alr GROUP BY 1) x), '{}'::jsonb)
      ),
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
                  'title', alr.title,
                  'kind', alr.kind,
                  'severity', alr.severity,
                  'status', alr.status,
                  'origin', COALESCE(alr.source, alr.generated_by),
                  'raised_at', alr.created_at,
                  'closed_at', alr.closed_at,
                  'linked_complaint', alr.complaint_number,
                  'linked_pattern', alr.pattern_reference,
                  'explanation', alr.explanation,
                  'href', '/conduct/alerts/' || alr.id::text)
                  ORDER BY alr.created_at DESC) FROM alr), '[]'::jsonb),
      'source', 'Conduct alerts register'
    ),
    'product_channel', jsonb_build_object(
      'measures', jsonb_build_object(
        'complaints_by_product', COALESCE((SELECT jsonb_object_agg(x.k, x.n) FROM (SELECT COALESCE(product_name,'Not recorded') k, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb),
        'complaints_by_channel', COALESCE((SELECT jsonb_object_agg(x.k, x.n) FROM (SELECT COALESCE(channel_name,'Not recorded') k, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb),
        'signals_by_product', COALESCE((SELECT jsonb_object_agg(x.k, x.n) FROM (
            SELECT COALESCE(p.name,'Not recorded') k, count(*) n FROM sig
            LEFT JOIN public.conduct_products p ON p.id = sig.product_id GROUP BY 1) x), '{}'::jsonb),
        'sector_comparison', jsonb_build_object(
          'sector', _lic.sector_name,
          'entity_complaints_in_window', (SELECT count(*) FROM cw),
          'sector_entities_with_complaints', (SELECT count(DISTINCT c.licensee_id) FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c
             JOIN public.licensees l2 ON l2.id = c.licensee_id
            WHERE l2.sector_id = _lic.sector_id AND c.created_at >= _ws AND c.created_at <= _we),
          'sector_complaints_in_window', (SELECT count(*) FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c
             JOIN public.licensees l2 ON l2.id = c.licensee_id
            WHERE l2.sector_id = _lic.sector_id AND c.created_at >= _ws AND c.created_at <= _we),
          'sector_average_complaints_per_entity', (SELECT round(
              (count(*)::numeric / GREATEST(1, count(DISTINCT c.licensee_id))), 2) FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c
             JOIN public.licensees l2 ON l2.id = c.licensee_id
            WHERE l2.sector_id = _lic.sector_id AND c.created_at >= _ws AND c.created_at <= _we)
        )
      ),
      'source', 'Product, channel and sector reference data'
    ),
    'risk_indicators', jsonb_build_object(
      'measures', jsonb_build_object(
        'complaints_by_risk_category', COALESCE((SELECT jsonb_object_agg(x.k, x.n) FROM (SELECT COALESCE(risk_category_name,'Not classified') k, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb),
        'complaints_by_conduct_risk_level', COALESCE((SELECT jsonb_object_agg(x.k, x.n) FROM (SELECT COALESCE(conduct_risk_level,'Not rated') k, count(*) n FROM cw GROUP BY 1) x), '{}'::jsonb),
        'signals_by_risk_category', COALESCE((SELECT jsonb_object_agg(x.k, x.n) FROM (SELECT COALESCE(risk_category_name,'Not classified') k, count(*) n FROM sig GROUP BY 1) x), '{}'::jsonb),
        'findings_recorded', (SELECT count(*) FROM (SELECT * FROM public.conduct_findings WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) f WHERE f.entity_id = _entity_id AND f.created_at >= _ws AND f.created_at <= _we)
      ),
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
                  'reference', f.finding_reference,
                  'title', f.title,
                  'category', f.category,
                  'severity', f.severity,
                  'risk_rating', f.risk_rating,
                  'status', f.status,
                  'opened_at', f.opened_at,
                  'closed_at', f.closed_at,
                  'last_reviewed_by', (SELECT pr.full_name FROM public.profiles pr WHERE pr.id = f.owner_id))
                  ORDER BY f.created_at DESC)
                FROM (SELECT * FROM public.conduct_findings WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) f
               WHERE f.entity_id = _entity_id AND f.created_at >= _ws AND f.created_at <= _we), '[]'::jsonb),
      'source', 'Conduct risk classifications and recorded findings'
    ),
    'trends', jsonb_build_object(
      'measures', jsonb_build_object(
        'complaints_received', jsonb_build_object(
          'current', (SELECT count(*) FROM cw),
          'previous', (SELECT count(*) FROM cprev),
          'change', (SELECT count(*) FROM cw) - (SELECT count(*) FROM cprev)),
        'complaints_closed', jsonb_build_object(
          'current', (SELECT count(*) FROM call_ c WHERE c.closed_at >= _ws AND c.closed_at <= _we),
          'previous', (SELECT count(*) FROM call_ c WHERE c.closed_at >= _pws AND c.closed_at <= _pwe),
          'change', (SELECT count(*) FROM call_ c WHERE c.closed_at >= _ws AND c.closed_at <= _we)
                    - (SELECT count(*) FROM call_ c WHERE c.closed_at >= _pws AND c.closed_at <= _pwe)),
        'signals_raised', jsonb_build_object(
          'current', (SELECT count(*) FROM sig),
          'previous', (SELECT count(*) FROM (SELECT * FROM public.conduct_signals WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) s WHERE s.licensee_id = _entity_id AND s.created_at >= _pws AND s.created_at <= _pwe),
          'change', (SELECT count(*) FROM sig)
                    - (SELECT count(*) FROM (SELECT * FROM public.conduct_signals WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) s WHERE s.licensee_id = _entity_id AND s.created_at >= _pws AND s.created_at <= _pwe)),
        'patterns_detected', jsonb_build_object(
          'current', (SELECT count(*) FROM pat),
          'previous', (SELECT count(*) FROM (SELECT * FROM public.conduct_clusters WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) k WHERE k.licensee_id = _entity_id AND k.first_detected_at >= _pws AND k.first_detected_at <= _pwe),
          'change', (SELECT count(*) FROM pat)
                    - (SELECT count(*) FROM (SELECT * FROM public.conduct_clusters WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) k WHERE k.licensee_id = _entity_id AND k.first_detected_at >= _pws AND k.first_detected_at <= _pwe)),
        'alerts_raised', jsonb_build_object(
          'current', (SELECT count(*) FROM alr),
          'previous', (SELECT count(*) FROM (SELECT * FROM public.conduct_alerts WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a WHERE a.licensee_id = _entity_id AND a.created_at >= _pws AND a.created_at <= _pwe),
          'change', (SELECT count(*) FROM alr)
                    - (SELECT count(*) FROM (SELECT * FROM public.conduct_alerts WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a WHERE a.licensee_id = _entity_id AND a.created_at >= _pws AND a.created_at <= _pwe))
      ),
      'source', 'Window versus preceding equal-length window'
    ),
    'open_items', jsonb_build_object(
      'measures', jsonb_build_object(
        'open_complaints', (SELECT count(*) FROM call_ c WHERE lower(c.status) NOT IN ('closed','withdrawn','rejected','resolved')),
        'open_investigations', (SELECT count(*) FROM (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) i WHERE i.licensee_id = _entity_id AND lower(i.status) NOT IN ('closed','discontinued')),
        'open_information_requests', (SELECT count(*) FROM public.complaint_rfis q WHERE q.licensee_id = _entity_id AND lower(q.status) NOT IN ('closed','cancelled','completed')),
        'open_reconsiderations', (SELECT count(*) FROM public.complaint_reconsiderations rr JOIN (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c ON c.id = rr.complaint_id
                                   WHERE c.licensee_id = _entity_id AND lower(rr.status) NOT IN ('decided','closed','withdrawn')),
        'open_supervisory_actions', (SELECT count(*) FROM (SELECT * FROM public.conduct_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a WHERE a.entity_id = _entity_id AND lower(a.status) NOT IN ('completed','cancelled','closed')),
        'overdue_supervisory_actions', (SELECT count(*) FROM (SELECT * FROM public.conduct_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a WHERE a.entity_id = _entity_id AND a.due_date < current_date AND lower(a.status) NOT IN ('completed','cancelled','closed'))
      ),
      'items', (
        COALESCE((SELECT jsonb_agg(jsonb_build_object('type','Investigation','reference',i.code,'title',i.allegation,
                    'status',i.status,'severity',i.severity,'due_date',i.due_date,
                    'href','/conduct/investigations/' || i.id::text) ORDER BY i.created_at DESC)
             FROM (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) i
            WHERE i.licensee_id = _entity_id AND lower(i.status) NOT IN ('closed','discontinued')), '[]'::jsonb)
        || COALESCE((SELECT jsonb_agg(jsonb_build_object('type','Information request','reference',c.complaint_number,
                    'title',q.summary,'status',q.status,'due_date',q.due_at,
                    'href','/complaints/' || q.complaint_id::text) ORDER BY q.raised_at DESC)
             FROM public.complaint_rfis q JOIN (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c ON c.id = q.complaint_id
            WHERE q.licensee_id = _entity_id AND lower(q.status) NOT IN ('closed','cancelled','completed')), '[]'::jsonb)
        || COALESCE((SELECT jsonb_agg(jsonb_build_object('type','Reconsideration','reference',rr.reference,
                    'title',rr.grounds,'status',rr.status,'due_date',NULL,
                    'href','/complaints/' || rr.complaint_id::text) ORDER BY rr.created_at DESC)
             FROM public.complaint_reconsiderations rr JOIN (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c ON c.id = rr.complaint_id
            WHERE c.licensee_id = _entity_id AND lower(rr.status) NOT IN ('decided','closed','withdrawn')), '[]'::jsonb)
        || COALESCE((SELECT jsonb_agg(jsonb_build_object('type','Supervisory action','reference',a.action_type,
                    'title',a.title,'status',a.status,'due_date',a.due_date,
                    'href','/conduct/actions/' || a.id::text) ORDER BY a.created_at DESC)
             FROM (SELECT * FROM public.conduct_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a
            WHERE a.entity_id = _entity_id AND lower(a.status) NOT IN ('completed','cancelled','closed')), '[]'::jsonb)
      ),
      'source', 'Investigations, information requests, reconsiderations and supervisory actions'
    ),
    'recent_activity', jsonb_build_object(
      'items', COALESCE((
        SELECT jsonb_agg(jsonb_build_object('occurred_at', t.occurred_at, 'activity', t.activity,
                 'reference', t.reference, 'detail', t.detail, 'source', t.src, 'href', t.href)
                 ORDER BY t.occurred_at DESC)
          FROM (
            SELECT cw.created_at AS occurred_at, 'Complaint received' AS activity, cw.complaint_number AS reference,
                   cw.subject AS detail, 'Complaints' AS src, '/complaints/' || cw.id::text AS href FROM cw
            UNION ALL
            SELECT cw.closed_at, 'Complaint closed', cw.complaint_number, COALESCE(cw.overall_outcome, cw.closure_reason),
                   'Complaints', '/complaints/' || cw.id::text FROM cw WHERE cw.closed_at IS NOT NULL
            UNION ALL
            SELECT sig.created_at, 'Conduct signal raised', sig.reference, sig.title, 'Signals',
                   '/conduct/signals/' || sig.id::text FROM sig
            UNION ALL
            SELECT pat.first_detected_at, 'Pattern detected', pat.reference, pat.match_explanation, 'Patterns',
                   '/conduct/patterns/' || pat.id::text FROM pat
            UNION ALL
            SELECT alr.created_at, 'Alert raised', COALESCE(alr.pattern_reference, alr.complaint_number), alr.title,
                   'Alerts', '/conduct/alerts/' || alr.id::text FROM alr
            UNION ALL
            SELECT an.created_at, 'Supervisory note recorded', an.label, an.note, 'Supervisory record', NULL
              FROM (SELECT * FROM public.conduct_supervision_annotations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) an
             WHERE an.licensee_id = _entity_id AND an.created_at >= _ws AND an.created_at <= _we
          ) t
          WHERE t.occurred_at IS NOT NULL
        ), '[]'::jsonb),
      'source', 'Material conduct events recorded in the window'
    ),
    'provenance', jsonb_build_object(
      'read_model', 'conduct_360_snapshot',
      'content_class', 'fact',
      'deterministic', true,
      'ai_content', false,
      'calculated_at', now(),
      'calculated_for', _lic.name,
      'sections', jsonb_build_array('entity','posture','complaints','redress','signals','patterns','alerts',
                                    'product_channel','risk_indicators','trends','open_items','recent_activity')
    )
  ) INTO _out;

  RETURN _out;
END;
$function$;

CREATE OR REPLACE FUNCTION public.conduct_action_available_actions(_action_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _s record; _uid uuid := auth.uid(); _out jsonb := '[]'::jsonb; _reviewer boolean;
BEGIN
  IF _uid IS NULL THEN RETURN _out; END IF;
  SELECT * INTO _s FROM (SELECT * FROM public.v_conduct_action_state WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) v_conduct_action_state WHERE id = _action_id;
  IF _s IS NULL OR _s.is_terminal THEN RETURN _out; END IF;
  IF NOT public.has_permission(_uid, 'market_conduct', 'edit') THEN RETURN _out; END IF;
  _reviewer := public.has_permission(_uid, 'market_conduct', 'approve')
            OR public.has_permission(_uid, 'market_conduct', 'edit');

  IF _s.assigned_to IS NULL THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','ASSIGN','label','Assign owner','variant','default','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','assigned_to','label','Responsible officer','type','user','required',true),
        jsonb_build_object('name','assigned_team','label','Team','type','text','required',false))));
  END IF;

  IF _s.status = 'open' AND _s.assigned_to IS NOT NULL THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','START','label','Start remediation','variant','default','enabled',true,'blocked_reason',NULL,
      'inputs','[]'::jsonb));
  END IF;

  IF _s.status IN ('open','in_progress','returned') THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','SUBMIT_EVIDENCE','label','Submit remediation evidence','variant','default','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','evidence_summary','label','What has been done','type','textarea','required',true,'min_length',20))));
  END IF;

  IF _s.status = 'under_review' AND _reviewer THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','COMPLETE','label','Accept as satisfied / complete','variant','default','enabled',
      (_s.evidence_status <> 'outstanding'),
      'blocked_reason', CASE WHEN _s.evidence_status = 'outstanding' THEN 'Remediation evidence must be submitted first' ELSE NULL END,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','outcome','label','Outcome','type','text','required',true),
        jsonb_build_object('name','completion_notes','label','Review notes','type','textarea','required',true,'min_length',10))));

    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','RETURN','label','Return for more information','variant','outline','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','reason','label','What is still required','type','textarea','required',true,'min_length',10))));

    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','ESCALATE','label','Unsatisfactory — escalate','variant','outline','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','reason','label','Escalation rationale','type','textarea','required',true,'min_length',20))));
  END IF;

  IF _s.status IN ('open','in_progress','returned','escalated') AND _s.is_overdue THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','ESCALATE','label','Escalate overdue remediation','variant','outline','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','reason','label','Escalation rationale','type','textarea','required',true,'min_length',20))));
  END IF;

  IF public.has_permission(_uid, 'market_conduct', 'approve') THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','WAIVE','label','Waive requirement','variant','outline','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','reason','label','Waiver rationale','type','textarea','required',true,'min_length',20))));
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','CANCEL','label','Cancel requirement','variant','outline','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','reason','label','Cancellation rationale','type','textarea','required',true,'min_length',20))));
  END IF;

  RETURN _out;
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_action_case(_action_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _s record;
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  SELECT * INTO _s FROM (SELECT * FROM public.v_conduct_action_state WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) v_conduct_action_state WHERE id = _action_id;
  IF _s IS NULL THEN RAISE EXCEPTION 'Remediation requirement not found' USING ERRCODE = 'P0002'; END IF;
  RETURN to_jsonb(_s) || jsonb_build_object(
    'entity_href', CASE WHEN _s.entity_id IS NOT NULL THEN '/entities/' || _s.entity_id ELSE NULL END,
    'source_href', CASE
      WHEN _s.source_type = 'complaint' THEN '/complaints/' || _s.source_id
      WHEN _s.source_type = 'conduct_investigation' THEN '/conduct/investigations/' || _s.source_id
      WHEN _s.source_type = 'conduct_finding' THEN '/conduct/findings/' || _s.source_id
      WHEN _s.source_type = 'thematic_review' THEN '/supervision/thematic-reviews/' || _s.source_id
      WHEN _s.source_type = 'enforcement' THEN '/enforcement/' || _s.source_id
      ELSE NULL END,
    'available_actions', public.conduct_action_available_actions(_action_id),
    'evidence', (SELECT coalesce(jsonb_agg(jsonb_build_object(
        'id', e.id, 'title', e.title, 'evidence_type', e.evidence_type,
        'restricted', e.restricted, 'uploaded_at', e.uploaded_at) ORDER BY e.uploaded_at DESC), '[]'::jsonb)
      FROM public.conduct_evidence e WHERE e.action_id = _action_id));
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_action_register(_statuses text[] DEFAULT NULL::text[], _source_types text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _assigned_to uuid DEFAULT NULL::uuid, _unassigned boolean DEFAULT false, _overdue_only boolean DEFAULT false, _search text DEFAULT NULL::text, _include_closed boolean DEFAULT false, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, action_reference text, title text, description text, action_type text, source_type text, source_id uuid, source_reference text, source_href text, finding_id uuid, finding_reference text, entity_id uuid, entity_name text, status text, stage_label text, is_terminal boolean, assigned_to uuid, assigned_to_name text, assigned_team text, due_date date, sla_due_at timestamp with time zone, sla_state text, is_overdue boolean, evidence_status text, evidence_count bigint, waiting_on text, next_action_label text, last_activity_at timestamp with time zone, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  RETURN QUERY
  WITH scoped AS (
    SELECT s.* FROM (SELECT * FROM public.v_conduct_action_state WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) s
     WHERE (_include_closed OR NOT s.is_terminal)
       AND (_statuses IS NULL OR s.status = ANY(_statuses))
       AND (_source_types IS NULL OR s.source_type = ANY(_source_types))
       AND (_entity_id IS NULL OR s.entity_id = _entity_id)
       AND (_assigned_to IS NULL OR s.assigned_to = _assigned_to)
       AND (NOT coalesce(_unassigned, false) OR s.assigned_to IS NULL)
       AND (NOT coalesce(_overdue_only, false) OR s.is_overdue)
       AND (_search IS NULL OR btrim(_search) = '' OR
            s.action_reference ILIKE '%' || btrim(_search) || '%' OR
            coalesce(s.title, '') ILIKE '%' || btrim(_search) || '%' OR
            coalesce(s.description, '') ILIKE '%' || btrim(_search) || '%' OR
            coalesce(s.entity_name, '') ILIKE '%' || btrim(_search) || '%')
  ), counted AS (SELECT count(*) AS n FROM scoped)
  SELECT s.id, s.action_reference, s.title, s.description, s.action_type,
         s.source_type, s.source_id,
         coalesce(s.finding_reference, s.investigation_code, s.complaint_number, NULL),
         CASE
           WHEN s.source_type = 'complaint' THEN '/complaints/' || s.source_id
           WHEN s.source_type = 'conduct_investigation' THEN '/conduct/investigations/' || s.source_id
           WHEN s.source_type = 'conduct_finding' THEN '/conduct/findings/' || s.source_id
           WHEN s.source_type = 'thematic_review' THEN '/supervision/thematic-reviews/' || s.source_id
           WHEN s.source_type = 'enforcement' THEN '/enforcement/' || s.source_id
           ELSE NULL END,
         s.finding_id, s.finding_reference,
         s.entity_id, s.entity_name, s.status, s.stage_label, s.is_terminal,
         s.assigned_to, s.assigned_to_name, s.assigned_team,
         s.due_date, s.sla_due_at, s.sla_state, s.is_overdue,
         s.evidence_status, s.evidence_count, s.waiting_on, s.next_action_label,
         s.last_activity_at, '/conduct/actions/' || s.id, counted.n
    FROM scoped s CROSS JOIN counted
   ORDER BY CASE s.sla_state WHEN 'breached' THEN 0 WHEN 'due_soon' THEN 1 WHEN 'on_track' THEN 2 ELSE 3 END,
            s.due_date NULLS LAST, s.created_at DESC
   LIMIT greatest(1, least(coalesce(_limit, 50), 200)) OFFSET greatest(0, coalesce(_offset, 0));
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_action_register_counts(_entity_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _res jsonb;
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  SELECT jsonb_build_object(
    'total_open', count(*) FILTER (WHERE NOT s.is_terminal),
    'overdue', count(*) FILTER (WHERE s.is_overdue),
    'under_review', count(*) FILTER (WHERE s.status = 'under_review'),
    'unassigned', count(*) FILTER (WHERE NOT s.is_terminal AND s.assigned_to IS NULL),
    'evidence_outstanding', count(*) FILTER (WHERE NOT s.is_terminal AND s.evidence_status = 'outstanding'),
    'escalated', count(*) FILTER (WHERE s.status = 'escalated'),
    'completed', count(*) FILTER (WHERE s.status = 'completed'),
    'waived', count(*) FILTER (WHERE s.status = 'waived'),
    'cancelled', count(*) FILTER (WHERE s.status = 'cancelled'),
    'by_status', coalesce(jsonb_object_agg(s.status, s.n) FILTER (WHERE false), '{}'::jsonb))
    INTO _res
  FROM (SELECT v.*, 1 AS n FROM (SELECT * FROM public.v_conduct_action_state WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) v
         WHERE (_entity_id IS NULL OR v.entity_id = _entity_id)) s;

  SELECT coalesce(_res, '{}'::jsonb) || jsonb_build_object(
    'by_status', coalesce((SELECT jsonb_object_agg(x.status, x.n) FROM (
      SELECT v.status, count(*) AS n FROM (SELECT * FROM public.v_conduct_action_state WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) v
       WHERE (_entity_id IS NULL OR v.entity_id = _entity_id)
       GROUP BY v.status) x), '{}'::jsonb)) INTO _res;
  RETURN coalesce(_res, '{}'::jsonb);
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_alert_register(_statuses text[] DEFAULT NULL::text[], _severities text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _search text DEFAULT NULL::text, _include_closed boolean DEFAULT false, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, reference text, kind text, source text, entity_id uuid, entity_name text, product_name text, channel_name text, risk_category_name text, rule_id uuid, rule_version integer, threshold_value numeric, severity text, status text, disposition text, disposition_reason text, explanation text, observation_start timestamp with time zone, observation_end timestamp with time zone, generated_at timestamp with time zone, acknowledged_by uuid, acknowledged_by_name text, acknowledged_at timestamp with time zone, complaint_id uuid, complaint_href text, investigation_id uuid, investigation_href text, title text, last_activity_at timestamp with time zone, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  RETURN QUERY
  WITH scoped AS (
    SELECT a.*, l.name AS entity_name, pr.name AS product_name, ch.name AS channel_name,
           rc.name AS risk_category_name, p.full_name AS acknowledged_by_name
      FROM (SELECT * FROM public.conduct_alerts WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a
      LEFT JOIN public.licensees l ON l.id = a.licensee_id
      LEFT JOIN public.conduct_products pr ON pr.id = a.product_id
      LEFT JOIN public.conduct_channels ch ON ch.id = a.channel_id
      LEFT JOIN public.conduct_risk_categories rc ON rc.id = a.conduct_risk_category_id
      LEFT JOIN public.profiles p ON p.id = a.acknowledged_by
     WHERE (_include_closed OR a.status NOT IN ('closed', 'dismissed'))
       AND (_statuses IS NULL OR a.status = ANY(_statuses))
       AND (_severities IS NULL OR a.severity = ANY(_severities))
       AND (_entity_id IS NULL OR a.licensee_id = _entity_id)
       AND (_search IS NULL OR btrim(_search) = '' OR
            coalesce(a.title, '') ILIKE '%' || btrim(_search) || '%' OR
            coalesce(l.name, '') ILIKE '%' || btrim(_search) || '%')
  ), counted AS (SELECT count(*) AS n FROM scoped)
  SELECT s.id, 'AL-' || upper(left(s.id::text, 8)), s.kind, coalesce(s.source, s.generated_by),
         s.licensee_id, s.entity_name, s.product_name, s.channel_name, s.risk_category_name,
         s.triage_rule_id, s.rule_version, s.threshold_value,
         s.severity, s.status, s.disposition, s.disposition_reason,
         s.explanation,
         coalesce(s.observation_start, s.window_start), coalesce(s.observation_end, s.window_end),
         s.created_at, s.acknowledged_by, s.acknowledged_by_name, s.acknowledged_at,
         s.complaint_id, CASE WHEN s.complaint_id IS NOT NULL THEN '/complaints/' || s.complaint_id ELSE NULL END,
         s.investigation_id, CASE WHEN s.investigation_id IS NOT NULL THEN '/conduct/investigations/' || s.investigation_id ELSE NULL END,
         s.title, greatest(s.updated_at, s.created_at),
         '/conduct/alerts?alert=' || s.id, counted.n
    FROM scoped s CROSS JOIN counted
   ORDER BY CASE s.severity WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END,
            s.created_at DESC
   LIMIT greatest(1, least(coalesce(_limit, 50), 200)) OFFSET greatest(0, coalesce(_offset, 0));
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_alert_register_counts(_entity_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _res jsonb;
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  SELECT jsonb_build_object(
    'open', count(*) FILTER (WHERE a.status = 'open'),
    'acknowledged', count(*) FILTER (WHERE a.status = 'acknowledged'),
    'high_severity_open', count(*) FILTER (WHERE a.status NOT IN ('closed','dismissed') AND a.severity IN ('high','critical')),
    'promoted', count(*) FILTER (WHERE a.investigation_id IS NOT NULL),
    'closed', count(*) FILTER (WHERE a.status IN ('closed','dismissed'))) INTO _res
  FROM (SELECT * FROM public.conduct_alerts WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a
  WHERE (_entity_id IS NULL OR a.licensee_id = _entity_id);
  RETURN coalesce(_res, '{}'::jsonb);
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_closure_readiness(_investigation_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'unfinalised_interviews', (
      SELECT count(*) FROM public.conduct_interviews i
      WHERE i.investigation_id = _investigation_id
        AND coalesce(i.status,'') NOT IN ('recorded','cancelled')),
    'evidence_count', (
      SELECT count(*) FROM public.conduct_evidence e
      WHERE e.investigation_id = _investigation_id),
    'open_actions', (
      SELECT count(*) FROM (SELECT * FROM public.conduct_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a
      WHERE a.source_module = 'investigation' AND a.source_id = _investigation_id
        AND a.status IN ('open','in_progress')),
    'has_enforcement_link', (
      SELECT EXISTS (SELECT 1 FROM public.conduct_investigation_closures c
                     WHERE c.investigation_id = _investigation_id
                       AND c.status IN ('draft','pending_approval')
                       AND c.enforcement_action_id IS NOT NULL))
  )
$function$;

CREATE OR REPLACE FUNCTION public.conduct_cluster_detail(_cluster_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _row public.conduct_clusters;
BEGIN
  _uid := public.conduct_pattern_require(ARRAY['view','run_conduct_analytics','manage_complaints']);
  SELECT * INTO _row FROM (SELECT * FROM public.conduct_clusters WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_clusters WHERE id = _cluster_id;
  IF _row.id IS NULL THEN
    RAISE EXCEPTION 'Pattern not found' USING ERRCODE = 'P0002';
  END IF;
  IF NOT public.is_super_admin(_uid) THEN
    IF NOT public.regulatory_scope_allows(_uid, 'market_conduct', 'view',
           _row.regulator_id, _row.sector_id, NULL, _row.licensee_id, _uid) THEN
      RAISE EXCEPTION 'not_authorized: pattern out of regulatory scope' USING ERRCODE = '42501';
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'cluster', to_jsonb(_row) || jsonb_build_object(
      'entity_name', (SELECT l.name FROM public.licensees l WHERE l.id = _row.licensee_id),
      'product_name', (SELECT p.name FROM public.conduct_products p WHERE p.id = _row.product_id),
      'channel_name', (SELECT ch.name FROM public.conduct_channels ch WHERE ch.id = _row.channel_id),
      'reviewer_name', (SELECT pr.full_name FROM public.profiles pr WHERE pr.id = _row.reviewer_id)),
    'rule', (SELECT to_jsonb(r) FROM public.conduct_monitoring_rules r WHERE r.id = _row.rule_id),
    'rule_version_snapshot', _row.rule_snapshot,
    'members', coalesce((SELECT jsonb_agg(to_jsonb(m) ORDER BY m.occurred_at)
                           FROM public.conduct_cluster_members m WHERE m.cluster_id = _cluster_id), '[]'::jsonb),
    'metrics', coalesce((SELECT jsonb_agg(to_jsonb(x) ORDER BY x.evaluated_at DESC)
                           FROM public.conduct_cluster_metrics x WHERE x.cluster_id = _cluster_id), '[]'::jsonb),
    'history', coalesce((SELECT jsonb_agg(to_jsonb(h) ORDER BY h.created_at DESC)
                           FROM public.conduct_cluster_history h WHERE h.cluster_id = _cluster_id), '[]'::jsonb),
    'evidence', coalesce((SELECT jsonb_agg(jsonb_build_object('id', e.id, 'title', e.title,
                                    'evidence_type', e.evidence_type, 'uploaded_at', e.uploaded_at))
                            FROM public.conduct_evidence e WHERE e.cluster_id = _cluster_id), '[]'::jsonb),
    'raised', jsonb_build_object(
      'signal', (SELECT jsonb_build_object('id', s.id, 'reference', s.reference, 'status', s.status)
                   FROM (SELECT * FROM public.conduct_signals WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) s WHERE s.id = _row.raised_signal_id),
      'alert', (SELECT jsonb_build_object('id', a.id, 'title', a.title, 'status', a.status)
                  FROM (SELECT * FROM public.conduct_alerts WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a WHERE a.id = _row.raised_alert_id)));
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_cluster_register(_statuses text[] DEFAULT NULL::text[], _pattern_types text[] DEFAULT NULL::text[], _severities text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _rule_id uuid DEFAULT NULL::uuid, _search text DEFAULT NULL::text, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, reference text, title text, pattern_type text, rule_id uuid, rule_code text, rule_version integer, metric text, metric_value numeric, metric_unit text, threshold_value numeric, comparison_operator text, window_start timestamp with time zone, window_end timestamp with time zone, window_days integer, member_count integer, severity text, systemic_member_count integer, distinct_entity_count integer, entity_id uuid, entity_name text, sector_id uuid, product_name text, channel_name text, status text, reviewer_id uuid, reviewer_name text, reviewed_at timestamp with time zone, raised_signal_id uuid, raised_alert_id uuid, match_explanation text, first_detected_at timestamp with time zone, last_evaluated_at timestamp with time zone, evaluation_count integer, evidence_count bigint, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid;
BEGIN
  _uid := public.conduct_pattern_require(ARRAY['view','run_conduct_analytics','manage_complaints']);
  RETURN QUERY
  WITH base AS (
    SELECT c.* FROM (SELECT * FROM public.conduct_clusters WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c
     WHERE (_statuses IS NULL OR c.status = ANY (_statuses))
       AND (_pattern_types IS NULL OR c.pattern_type = ANY (_pattern_types))
       AND (_severities IS NULL OR c.severity = ANY (_severities))
       AND (_entity_id IS NULL OR c.licensee_id = _entity_id)
       AND (_rule_id IS NULL OR c.rule_id = _rule_id)
       AND (_search IS NULL OR c.reference ILIKE '%' || _search || '%'
            OR c.title ILIKE '%' || _search || '%')
       AND (public.is_super_admin(_uid)
            OR public.regulatory_scope_allows(_uid, 'market_conduct', 'view',
                 c.regulator_id, c.sector_id, NULL, c.licensee_id, _uid))
  ), counted AS (SELECT count(*) AS n FROM base)
  SELECT b.id, b.reference, b.title, b.pattern_type, b.rule_id, b.rule_code, b.rule_version,
         b.metric, b.metric_value, b.metric_unit, b.threshold_value, b.comparison_operator,
         b.window_start, b.window_end, b.window_days, b.member_count, b.severity,
         b.systemic_member_count, b.distinct_entity_count, b.licensee_id, l.name,
         b.sector_id, p.name, ch.name, b.status, b.reviewer_id, pr.full_name, b.reviewed_at,
         b.raised_signal_id, b.raised_alert_id, b.match_explanation,
         b.first_detected_at, b.last_evaluated_at, b.evaluation_count,
         (SELECT count(*) FROM public.conduct_evidence e WHERE e.cluster_id = b.id),
         '/conduct/patterns/' || b.id::text,
         (SELECT n FROM counted)
    FROM base b
    LEFT JOIN public.licensees l ON l.id = b.licensee_id
    LEFT JOIN public.conduct_products p ON p.id = b.product_id
    LEFT JOIN public.conduct_channels ch ON ch.id = b.channel_id
    LEFT JOIN public.profiles pr ON pr.id = b.reviewer_id
   ORDER BY b.last_evaluated_at DESC, b.reference DESC
   LIMIT coalesce(_limit, 50) OFFSET coalesce(_offset, 0);
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_finding_available_actions(_finding_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _f record; _uid uuid := auth.uid(); _out jsonb := '[]'::jsonb;
BEGIN
  IF _uid IS NULL THEN RETURN _out; END IF;
  SELECT * INTO _f FROM (SELECT * FROM public.conduct_findings WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_findings WHERE id = _finding_id;
  IF _f IS NULL THEN RETURN _out; END IF;
  IF NOT public.has_permission(_uid, 'market_conduct', 'edit') THEN RETURN _out; END IF;
  IF _f.status = 'closed' THEN RETURN _out; END IF;

  IF _f.status IN ('draft','under_analysis','response_received') THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','UPDATE_ANALYSIS','label','Update analysis','variant','outline','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','description','label','Finding analysis','type','textarea','required',true,'min_length',20),
        jsonb_build_object('name','legal_basis','label','Legal / regulatory basis','type','textarea','required',false),
        jsonb_build_object('name','severity','label','Severity','type','select','required',false,'options',jsonb_build_array('low','medium','high','critical')))));
  END IF;

  IF _f.status IN ('draft','under_analysis') THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','REQUEST_ENTITY_RESPONSE','label','Request entity response','variant','default','enabled',
      (coalesce(btrim(_f.description),'') <> ''),
      'blocked_reason', CASE WHEN coalesce(btrim(_f.description),'') = '' THEN 'Record the finding analysis first' ELSE NULL END,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','note','label','What the entity must address','type','textarea','required',true,'min_length',10))));
  END IF;

  IF _f.status = 'awaiting_entity_response' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','RECORD_RESPONSE','label','Record entity response','variant','default','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','entity_response','label','Entity response','type','textarea','required',true,'min_length',10))));
  END IF;

  IF _f.status IN ('under_analysis','response_received','draft') THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','CONFIRM_FINDING','label','Confirm finding','variant','default','enabled',
      (coalesce(btrim(_f.description),'') <> ''),
      'blocked_reason', CASE WHEN coalesce(btrim(_f.description),'') = '' THEN 'Record the finding analysis first' ELSE NULL END,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','note','label','Confirmation rationale','type','textarea','required',true,'min_length',10),
        jsonb_build_object('name','risk_rating','label','Risk rating','type','select','required',false,
          'options', jsonb_build_array('low','moderate','elevated','high','severe')))));

    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','DISMISS_FINDING','label','Dismiss / false positive','variant','outline','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','reason','label','Why this finding is not sustained','type','textarea','required',true,'min_length',10))));
  END IF;

  IF _f.status = 'confirmed' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','REQUIRE_REMEDIATION','label','Require remediation','variant','default','enabled',true,'blocked_reason',NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','requirement','label','Required remediation','type','textarea','required',true,'min_length',20),
        jsonb_build_object('name','due_date','label','Remediation due date','type','date','required',true))));

    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','REFER_TO_ENFORCEMENT','label','Refer to enforcement','variant','outline','enabled',
      (_f.investigation_id IS NOT NULL OR _f.complaint_id IS NOT NULL),
      'blocked_reason', CASE WHEN _f.investigation_id IS NULL AND _f.complaint_id IS NULL
        THEN 'Enforcement referral requires a canonical complaint or investigation source' ELSE NULL END,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','note','label','Referral rationale','type','textarea','required',true,'min_length',20))));
  END IF;

  IF _f.status IN ('confirmed','remediation_required','dismissed') THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code','CLOSE_FINDING','label','Close finding','variant','outline','enabled',
      NOT EXISTS (SELECT 1 FROM (SELECT * FROM public.conduct_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a
                   WHERE a.finding_id = _f.id AND a.status NOT IN ('completed','waived','cancelled')),
      'blocked_reason', CASE WHEN EXISTS (SELECT 1 FROM (SELECT * FROM public.conduct_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a
                   WHERE a.finding_id = _f.id AND a.status NOT IN ('completed','waived','cancelled'))
        THEN 'Outstanding remediation must be completed, waived or cancelled first' ELSE NULL END,
      'inputs', jsonb_build_array(
        jsonb_build_object('name','note','label','Closure rationale','type','textarea','required',true,'min_length',10))));
  END IF;

  RETURN _out;
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_finding_case(_finding_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _f record; _res jsonb;
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  SELECT f.*, l.name AS entity_name, p.full_name AS owner_name,
         i.code AS investigation_code, c.complaint_number
    INTO _f
    FROM (SELECT * FROM public.conduct_findings WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) f
    LEFT JOIN public.licensees l ON l.id = f.entity_id
    LEFT JOIN public.profiles p ON p.id = f.owner_id
    LEFT JOIN (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) i ON i.id = f.investigation_id
    LEFT JOIN (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c ON c.id = f.complaint_id
   WHERE f.id = _finding_id;
  IF _f IS NULL THEN RAISE EXCEPTION 'Finding not found' USING ERRCODE = 'P0002'; END IF;

  _res := to_jsonb(_f) || jsonb_build_object(
    'source_href', CASE
      WHEN _f.source_type = 'conduct_investigation' THEN '/conduct/investigations/' || _f.source_id
      WHEN _f.source_type = 'complaint' THEN '/complaints/' || _f.source_id
      WHEN _f.source_type = 'conduct_alert' THEN '/conduct/alerts?alert=' || _f.source_id
      ELSE NULL END,
    'entity_href', CASE WHEN _f.entity_id IS NOT NULL THEN '/entities/' || _f.entity_id ELSE NULL END,
    'available_actions', public.conduct_finding_available_actions(_finding_id),
    'evidence', (SELECT coalesce(jsonb_agg(jsonb_build_object(
        'id', e.id, 'title', e.title, 'evidence_type', e.evidence_type,
        'restricted', e.restricted, 'uploaded_at', e.uploaded_at) ORDER BY e.uploaded_at DESC), '[]'::jsonb)
      FROM public.conduct_evidence e WHERE e.finding_id = _finding_id),
    'remediation', (SELECT coalesce(jsonb_agg(jsonb_build_object(
        'id', a.id, 'title', a.title, 'status', a.status, 'due_date', a.due_date,
        'href', '/conduct/actions?action=' || a.id) ORDER BY a.created_at DESC), '[]'::jsonb)
      FROM (SELECT * FROM public.conduct_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a WHERE a.finding_id = _finding_id)
  );
  RETURN _res;
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_finding_register(_statuses text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _source_type text DEFAULT NULL::text, _investigation_id uuid DEFAULT NULL::uuid, _complaint_id uuid DEFAULT NULL::uuid, _search text DEFAULT NULL::text, _include_closed boolean DEFAULT false, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, finding_reference text, title text, source_type text, source_id uuid, source_href text, investigation_id uuid, complaint_id uuid, entity_id uuid, entity_name text, category text, severity text, risk_rating text, status text, owner_id uuid, owner_name text, owner_team text, remediation_required boolean, open_remediation bigint, evidence_count bigint, enforcement_referred_at timestamp with time zone, opened_at timestamp with time zone, closed_at timestamp with time zone, last_activity_at timestamp with time zone, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  RETURN QUERY
  WITH scoped AS (
    SELECT f.*, l.name AS entity_name, p.full_name AS owner_name
      FROM (SELECT * FROM public.conduct_findings WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) f
      LEFT JOIN public.licensees l ON l.id = f.entity_id
      LEFT JOIN public.profiles p ON p.id = f.owner_id
     WHERE (_include_closed OR f.status <> 'closed')
       AND (_statuses IS NULL OR f.status = ANY(_statuses))
       AND (_entity_id IS NULL OR f.entity_id = _entity_id)
       AND (_source_type IS NULL OR f.source_type = _source_type)
       AND (_investigation_id IS NULL OR f.investigation_id = _investigation_id)
       AND (_complaint_id IS NULL OR f.complaint_id = _complaint_id)
       AND (_search IS NULL OR btrim(_search) = '' OR
            f.finding_reference ILIKE '%' || btrim(_search) || '%' OR
            f.title ILIKE '%' || btrim(_search) || '%' OR
            coalesce(l.name, '') ILIKE '%' || btrim(_search) || '%')
  ), counted AS (SELECT count(*) AS n FROM scoped)
  SELECT s.id, s.finding_reference, s.title, s.source_type, s.source_id,
         CASE
           WHEN s.source_type = 'conduct_investigation' THEN '/conduct/investigations/' || s.source_id
           WHEN s.source_type = 'complaint' THEN '/complaints/' || s.source_id
           WHEN s.source_type = 'conduct_alert' THEN '/conduct/alerts?alert=' || s.source_id
           ELSE NULL END,
         s.investigation_id, s.complaint_id, s.entity_id, s.entity_name, s.category,
         s.severity, s.risk_rating, s.status, s.owner_id, s.owner_name, s.owner_team,
         s.remediation_required,
         (SELECT count(*) FROM (SELECT * FROM public.conduct_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a
           WHERE a.finding_id = s.id AND a.status NOT IN ('completed','waived','cancelled')),
         (SELECT count(*) FROM public.conduct_evidence e WHERE e.finding_id = s.id),
         s.enforcement_referred_at, s.opened_at, s.closed_at,
         greatest(s.updated_at, s.created_at),
         '/conduct/findings/' || s.id,
         counted.n
    FROM scoped s CROSS JOIN counted
   ORDER BY CASE s.severity WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END,
            s.opened_at DESC
   LIMIT greatest(1, least(coalesce(_limit, 50), 200)) OFFSET greatest(0, coalesce(_offset, 0));
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_finding_register_counts(_entity_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _res jsonb;
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  SELECT jsonb_build_object(
    'total_open', count(*) FILTER (WHERE f.status <> 'closed'),
    'awaiting_response', count(*) FILTER (WHERE f.status = 'awaiting_entity_response'),
    'confirmed', count(*) FILTER (WHERE f.status = 'confirmed'),
    'remediation_required', count(*) FILTER (WHERE f.status = 'remediation_required'),
    'high_severity', count(*) FILTER (WHERE f.status <> 'closed' AND f.severity IN ('high','critical')),
    'enforcement_referred', count(*) FILTER (WHERE f.enforcement_referred_at IS NOT NULL),
    'closed', count(*) FILTER (WHERE f.status = 'closed'),
    'by_status', coalesce((SELECT jsonb_object_agg(x.status, x.n) FROM (
        SELECT g.status, count(*) AS n FROM (SELECT * FROM public.conduct_findings WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) g
         WHERE (_entity_id IS NULL OR g.entity_id = _entity_id) GROUP BY g.status) x), '{}'::jsonb))
    INTO _res
  FROM (SELECT * FROM public.conduct_findings WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) f
  WHERE (_entity_id IS NULL OR f.entity_id = _entity_id);
  RETURN coalesce(_res, '{}'::jsonb);
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_intel_aggregate(_period_start date, _period_end date, _regulator_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_from timestamptz := _period_start::timestamptz;
  v_to   timestamptz := (_period_end + 1)::timestamptz;
  v_result jsonb;
BEGIN
  IF NOT public.can_view_conduct_intelligence() THEN
    RAISE EXCEPTION 'Not authorised' USING ERRCODE='42501';
  END IF;

  WITH cmp AS (
    SELECT * FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) complaints
    WHERE created_at >= v_from AND created_at < v_to
      AND (_regulator_id IS NULL OR regulator_id = _regulator_id)
  ), alerts AS (
    SELECT * FROM (SELECT * FROM public.conduct_alerts WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_alerts
    WHERE created_at >= v_from AND created_at < v_to
      AND (_regulator_id IS NULL OR regulator_id = _regulator_id)
  ), thm AS (
    SELECT * FROM (SELECT * FROM public.thematic_reviews WHERE ((SELECT public.conduct_sees_all()) OR public.thematic_review_in_scope(auth.uid(),id))) thematic_reviews
    WHERE (closed_at >= v_from AND closed_at < v_to)
      AND (_regulator_id IS NULL OR regulator_id = _regulator_id)
  ), enf AS (
    SELECT * FROM (SELECT * FROM public.enforcement_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) enforcement_actions
    WHERE date_opened >= _period_start AND date_opened <= _period_end
  )
  SELECT jsonb_build_object(
    'period', jsonb_build_object('start', _period_start, 'end', _period_end),
    'generated_at', now(),
    'complaint_volume', jsonb_build_object(
      'total', (SELECT count(*) FROM cmp),
      'resolved', (SELECT count(*) FROM cmp WHERE resolved_at IS NOT NULL),
      'open', (SELECT count(*) FROM cmp WHERE resolved_at IS NULL),
      'sla_breached', (SELECT count(*) FROM cmp WHERE sla_due_at IS NOT NULL
                        AND COALESCE(resolved_at, now()) > sla_due_at),
      'vulnerable', (SELECT count(*) FROM cmp WHERE vulnerability_indicator),
      'repeat', (SELECT count(*) FROM cmp WHERE COALESCE(repeat_complaint_count,0) > 0),
      'by_severity', COALESCE((SELECT jsonb_object_agg(k, n) FROM (
          SELECT COALESCE(severity,'unspecified') AS k, count(*) AS n FROM cmp GROUP BY 1) s), '{}'::jsonb),
      'by_month', COALESCE((SELECT jsonb_agg(jsonb_build_object('bucket', b, 'count', n) ORDER BY b) FROM (
          SELECT to_char(date_trunc('month', created_at),'YYYY-MM') AS b, count(*) AS n
          FROM cmp GROUP BY 1) m), '[]'::jsonb)
    ),
    'top_issues', jsonb_build_object(
      'by_category', COALESCE((SELECT jsonb_agg(x ORDER BY (x->>'count')::int DESC) FROM (
          SELECT jsonb_build_object('label', COALESCE(rc.name,'Uncategorised'), 'count', count(*)) AS x
          FROM cmp LEFT JOIN public.conduct_risk_categories rc ON rc.id = cmp.conduct_risk_category_id
          GROUP BY rc.name ORDER BY count(*) DESC LIMIT 10) a), '[]'::jsonb),
      'by_product', COALESCE((SELECT jsonb_agg(x ORDER BY (x->>'count')::int DESC) FROM (
          SELECT jsonb_build_object('label', COALESCE(p.name,'Unspecified'), 'count', count(*)) AS x
          FROM cmp LEFT JOIN public.conduct_products p ON p.id = cmp.product_id
          GROUP BY p.name ORDER BY count(*) DESC LIMIT 10) a), '[]'::jsonb),
      'by_channel', COALESCE((SELECT jsonb_agg(x ORDER BY (x->>'count')::int DESC) FROM (
          SELECT jsonb_build_object('label', COALESCE(ch.name,'Unspecified'), 'count', count(*)) AS x
          FROM cmp LEFT JOIN public.conduct_channels ch ON ch.id = cmp.channel_id
          GROUP BY ch.name ORDER BY count(*) DESC LIMIT 10) a), '[]'::jsonb),
      'by_entity', COALESCE((SELECT jsonb_agg(x ORDER BY (x->>'count')::int DESC) FROM (
          SELECT jsonb_build_object('label', COALESCE(l.name,'Unattributed'), 'count', count(*)) AS x
          FROM cmp LEFT JOIN public.licensees l ON l.id = cmp.licensee_id
          GROUP BY l.name ORDER BY count(*) DESC LIMIT 10) a), '[]'::jsonb)
    ),
    'pattern_alerts', jsonb_build_object(
      'total', (SELECT count(*) FROM alerts),
      'open', (SELECT count(*) FROM alerts WHERE status NOT IN ('closed','dismissed')),
      'closed', (SELECT count(*) FROM alerts WHERE status IN ('closed','dismissed')),
      'by_severity', COALESCE((SELECT jsonb_object_agg(k, n) FROM (
          SELECT COALESCE(severity,'unspecified') AS k, count(*) AS n FROM alerts GROUP BY 1) s), '{}'::jsonb),
      'by_kind', COALESCE((SELECT jsonb_agg(x ORDER BY (x->>'count')::int DESC) FROM (
          SELECT jsonb_build_object('label', COALESCE(kind,'unspecified'), 'count', count(*)) AS x
          FROM alerts GROUP BY kind ORDER BY count(*) DESC LIMIT 10) a), '[]'::jsonb)
    ),
    'thematic_reviews', jsonb_build_object(
      'closed', (SELECT count(*) FROM thm),
      'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
            'code', t.code, 'title', t.title, 'closed_at', t.closed_at,
            'findings', (SELECT count(*) FROM public.thematic_review_findings f WHERE f.review_id = t.id),
            'summary', left(COALESCE(t.closure_summary,''), 500))
          ORDER BY t.closed_at DESC) FROM thm t), '[]'::jsonb)
    ),
    'enforcement', jsonb_build_object(
      'total', (SELECT count(*) FROM enf),
      'penalty_total', COALESCE((SELECT sum(COALESCE(penalty_amount,0)) FROM enf), 0),
      'by_type', COALESCE((SELECT jsonb_agg(x ORDER BY (x->>'count')::int DESC) FROM (
          SELECT jsonb_build_object('label', COALESCE(enforcement_type,'unspecified'), 'count', count(*)) AS x
          FROM enf GROUP BY enforcement_type ORDER BY count(*) DESC LIMIT 10) a), '[]'::jsonb),
      'by_status', COALESCE((SELECT jsonb_object_agg(k, n) FROM (
          SELECT COALESCE(status,'unspecified') AS k, count(*) AS n FROM enf GROUP BY 1) s), '{}'::jsonb)
    )
  ) INTO v_result;

  RETURN v_result;
END $function$;

CREATE OR REPLACE FUNCTION public.conduct_investigation_available_actions(_investigation_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _s record;
  _can boolean;
  _blockers jsonb;
  _out jsonb := '[]'::jsonb;
BEGIN
  IF _uid IS NULL THEN RETURN _out; END IF;
  SELECT * INTO _s FROM (SELECT * FROM public.v_conduct_investigation_state WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) v_conduct_investigation_state WHERE id = _investigation_id;
  IF _s IS NULL THEN RETURN _out; END IF;
  _can := public.conduct_investigation_can_progress(_uid, _investigation_id);
  IF NOT _can OR _s.is_terminal THEN RETURN _out; END IF;
  _blockers := public.conduct_investigation_blockers(_investigation_id);

  IF _s.assigned_to IS NULL THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'ASSIGN_OWNER', 'label', 'Assign investigating officer',
      'variant', 'default', 'enabled', true, 'blocked_reason', NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'assigned_investigator', 'label', 'Investigating officer', 'type', 'user', 'required', true))));
  END IF;

  IF _s.stage = 'INTAKE' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'RECORD_PLAN', 'label', 'Record scope, legal basis and plan',
      'variant', 'outline', 'enabled', true, 'blocked_reason', NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'scope', 'label', 'Investigation scope', 'type', 'textarea', 'required', true, 'min_length', 20),
        jsonb_build_object('name', 'legal_basis', 'label', 'Legal basis', 'type', 'textarea', 'required', true, 'min_length', 10),
        jsonb_build_object('name', 'investigation_plan', 'label', 'Investigation plan', 'type', 'textarea', 'required', false),
        jsonb_build_object('name', 'due_date', 'label', 'Target completion date', 'type', 'date', 'required', true))));

    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'BEGIN_EVIDENCE', 'label', 'Begin evidence gathering',
      'variant', 'default',
      'enabled', (_blockers = '[]'::jsonb),
      'blocked_reason', CASE WHEN _blockers = '[]'::jsonb THEN NULL
        ELSE 'Owner, scope, legal basis and target date must be recorded first' END,
      'inputs', '[]'::jsonb));
  END IF;

  IF _s.stage = 'EVIDENCE' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'BEGIN_ANALYSIS', 'label', 'Move to analysis',
      'variant', 'default',
      'enabled', (_s.evidence_count > 0),
      'blocked_reason', CASE WHEN _s.evidence_count > 0 THEN NULL
        ELSE 'Record at least one item of evidence before analysis' END,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'note', 'label', 'Analysis entry note', 'type', 'textarea', 'required', false))));
  END IF;

  IF _s.stage = 'ANALYSIS' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'PROPOSE_OUTCOME', 'label', 'Record proposed outcome',
      'variant', 'default', 'enabled', true, 'blocked_reason', NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'outcome', 'label', 'Proposed outcome', 'type', 'textarea', 'required', true, 'min_length', 20))));
  END IF;

  IF _s.stage = 'PROPOSED_OUTCOME' THEN
    _out := _out || jsonb_build_array(jsonb_build_object(
      'action_code', 'RETURN_TO_ANALYSIS', 'label', 'Return to analysis',
      'variant', 'outline', 'enabled', true, 'blocked_reason', NULL,
      'inputs', jsonb_build_array(
        jsonb_build_object('name', 'note', 'label', 'Reason for further analysis', 'type', 'textarea', 'required', true, 'min_length', 10))));
  END IF;

  RETURN _out;
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_overview()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _res jsonb;
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  SELECT jsonb_build_object(
    'work', jsonb_build_object(
      'open_total', count(*) FILTER (WHERE NOT i.is_terminal),
      'breached', count(*) FILTER (WHERE NOT i.is_terminal AND i.sla_state = 'breached'),
      'due_soon', count(*) FILTER (WHERE NOT i.is_terminal AND i.sla_state = 'due_soon'),
      'unassigned', count(*) FILTER (WHERE NOT i.is_terminal AND i.assigned_to IS NULL),
      'complaints_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'COMPLAINT'),
      'alerts_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'ALERT'),
      'investigations_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'INVESTIGATION'),
      'findings_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'FINDING'),
      'remediation_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'ACTION')))
    INTO _res
  FROM (SELECT * FROM public.v_conduct_work_items WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) i;

  _res := _res || jsonb_build_object(
    'remediation', (SELECT jsonb_build_object(
        'overdue', count(*) FILTER (WHERE r.is_overdue),
        'under_review', count(*) FILTER (WHERE r.status = 'under_review'),
        'escalated', count(*) FILTER (WHERE r.status = 'escalated'),
        'evidence_outstanding', count(*) FILTER (WHERE NOT r.is_terminal AND r.evidence_status = 'outstanding'))
      FROM (SELECT * FROM public.v_conduct_action_state WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) r),
    'findings', (SELECT jsonb_build_object(
        'confirmed', count(*) FILTER (WHERE f.status = 'confirmed'),
        'under_analysis', count(*) FILTER (WHERE f.status = 'under_analysis'),
        'dismissed', count(*) FILTER (WHERE f.status = 'dismissed'),
        'remediation_required', count(*) FILTER (WHERE f.status = 'remediation_required'))
      FROM (SELECT * FROM public.conduct_findings WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) f),
    'top_entities', (SELECT coalesce(jsonb_agg(t), '[]'::jsonb) FROM (
        SELECT i.entity_id, i.entity_name,
               count(*) AS open_items,
               count(*) FILTER (WHERE i.sla_state = 'breached') AS breached_items,
               '/entities/' || i.entity_id AS entity_href
          FROM (SELECT * FROM public.v_conduct_work_items WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) i
         WHERE NOT i.is_terminal AND i.entity_id IS NOT NULL
         GROUP BY i.entity_id, i.entity_name
         ORDER BY count(*) FILTER (WHERE i.sla_state = 'breached') DESC, count(*) DESC
         LIMIT 10) t));
  RETURN coalesce(_res, '{}'::jsonb);
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_related_cases(_case_type text, _case_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_entity uuid;
BEGIN
  IF v_user IS NULL OR NOT public.is_internal_staff(v_user) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF _case_type NOT IN ('complaint', 'conduct_investigation') THEN
    RAISE EXCEPTION 'unsupported_case_type' USING ERRCODE = '22023';
  END IF;

  IF _case_type = 'complaint' THEN
    SELECT licensee_id INTO v_entity FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) complaints WHERE id = _case_id;
  ELSE
    SELECT licensee_id INTO v_entity FROM (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_investigations WHERE id = _case_id;
  END IF;

  RETURN jsonb_build_object(
    'case_type', _case_type,
    'case_id', _case_id,
    'entity', CASE WHEN v_entity IS NOT NULL THEN jsonb_build_object(
        'id', v_entity,
        'name', (SELECT l.name FROM public.licensees l WHERE l.id = v_entity),
        'href', '/entities/' || v_entity) END,
    'enforcement', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', e.id, 'case_number', e.case_number,
               'status', e.status, 'source_kind', COALESCE(e.source_kind, e.source_type),
               'href', '/enforcement/' || e.id) ORDER BY e.created_at DESC), '[]'::jsonb)
        FROM (SELECT * FROM public.enforcement_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) e
       WHERE (_case_type = 'complaint'
              AND ((e.source_type = 'complaint' AND e.source_id = _case_id)
                   OR (e.source_kind = 'COMPLAINT' AND e.source_reference_id = _case_id)
                   OR e.id IN (SELECT c.enforcement_action_id FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c WHERE c.id = _case_id)))
          OR (_case_type = 'conduct_investigation'
              AND ((e.source_type = 'conduct_investigation' AND e.source_id = _case_id)
                   OR (e.source_kind = 'CONDUCT_INVESTIGATION' AND e.source_reference_id = _case_id)
                   OR e.source_investigation_id = _case_id))),
    'investigations', CASE WHEN _case_type = 'complaint' THEN (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', i.id, 'code', i.code, 'status', i.status,
               'href', '/conduct/investigations/' || i.id) ORDER BY i.created_at DESC), '[]'::jsonb)
        FROM (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) i
       WHERE i.source_type = 'complaint' AND i.source_id = _case_id) ELSE '[]'::jsonb END,
    'complaints', CASE WHEN _case_type = 'conduct_investigation' THEN (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', c.id, 'reference', c.complaint_number,
               'status', c.status, 'href', '/complaints/' || c.id) ORDER BY c.created_at DESC), '[]'::jsonb)
        FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c
       WHERE c.id IN (SELECT i.source_id FROM (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) i
                       WHERE i.id = _case_id AND i.source_type = 'complaint')) ELSE '[]'::jsonb END,
    'alerts', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', a.id, 'title', a.title, 'status', a.status,
               'severity', a.severity, 'href', '/conduct/alerts') ORDER BY a.created_at DESC), '[]'::jsonb)
        FROM (SELECT * FROM public.conduct_alerts WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a
       WHERE (_case_type = 'complaint' AND a.complaint_id = _case_id)
          OR (_case_type = 'conduct_investigation' AND a.investigation_id = _case_id)),
    'findings', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', f.id, 'reference', f.finding_reference,
               'title', f.title, 'status', f.status, 'risk_rating', f.risk_rating,
               'href', '/conduct/findings/' || f.id) ORDER BY f.created_at DESC), '[]'::jsonb)
        FROM (SELECT * FROM public.conduct_findings WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) f
       WHERE (_case_type = 'complaint' AND f.complaint_id = _case_id)
          OR (_case_type = 'conduct_investigation' AND f.investigation_id = _case_id)),
    'remediation_actions', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', ac.id, 'title', ac.title, 'status', ac.status,
               'due_date', ac.due_date, 'href', '/conduct/actions/' || ac.id) ORDER BY ac.created_at DESC), '[]'::jsonb)
        FROM (SELECT * FROM public.conduct_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) ac
       WHERE (ac.source_module = _case_type AND ac.source_id = _case_id)
          OR ac.finding_id IN (
               SELECT f.id FROM (SELECT * FROM public.conduct_findings WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) f
                WHERE (_case_type = 'complaint' AND f.complaint_id = _case_id)
                   OR (_case_type = 'conduct_investigation' AND f.investigation_id = _case_id))),
    'correspondence', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', t.id, 'reference', t.reference,
               'subject', t.subject, 'thread_state', t.thread_state,
               'last_activity_at', COALESCE(t.last_message_at, t.received_at),
               'href', '/correspondence/' || t.id) ORDER BY COALESCE(t.last_message_at, t.received_at) DESC), '[]'::jsonb)
        FROM public.correspondence_threads t
       WHERE t.source_type = _case_type AND t.source_id = _case_id)
  );
END $function$;

CREATE OR REPLACE FUNCTION public.conduct_signal_case(_signal_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _s public.conduct_signals;
BEGIN
  PERFORM public.conduct_signal_require(ARRAY['view']);
  SELECT * INTO _s FROM (SELECT * FROM public.conduct_signals WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_signals WHERE id = _signal_id;
  IF _s.id IS NULL THEN RAISE EXCEPTION 'signal_not_found' USING ERRCODE = 'P0002'; END IF;

  RETURN jsonb_build_object(
    'signal', to_jsonb(_s)
      || jsonb_build_object(
           'entity_name', (SELECT l.name FROM public.licensees l WHERE l.id = _s.licensee_id),
           'owner_name', (SELECT p.full_name FROM public.profiles p WHERE p.id = _s.owner_id),
           'risk_category_name', (SELECT rc.name FROM public.conduct_risk_categories rc WHERE rc.id = _s.conduct_risk_category_id)),
    'sources', coalesce((SELECT jsonb_agg(to_jsonb(sr) ORDER BY sr.created_at)
                           FROM public.conduct_signal_sources sr WHERE sr.signal_id = _signal_id), '[]'::jsonb),
    'alerts', coalesce((SELECT jsonb_agg(jsonb_build_object(
                            'link_id', al.id, 'link_type', al.link_type, 'rationale', al.rationale,
                            'alert_id', a.id, 'alert_title', a.title, 'alert_status', a.status,
                            'alert_severity', a.severity, 'alert_created_at', a.created_at)
                            ORDER BY al.created_at)
                          FROM public.conduct_signal_alert_links al
                          JOIN (SELECT * FROM public.conduct_alerts WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a ON a.id = al.alert_id
                         WHERE al.signal_id = _signal_id), '[]'::jsonb),
    'evidence', coalesce((SELECT jsonb_agg(jsonb_build_object(
                            'id', e.id, 'title', e.title, 'evidence_type', e.evidence_type,
                            'restricted', e.restricted, 'uploaded_at', e.uploaded_at)
                            ORDER BY e.uploaded_at)
                          FROM public.conduct_evidence e WHERE e.signal_id = _signal_id), '[]'::jsonb),
    'history', coalesce((SELECT jsonb_agg(to_jsonb(h) ORDER BY h.created_at DESC)
                          FROM public.conduct_signal_history h WHERE h.signal_id = _signal_id), '[]'::jsonb));
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_signal_register(_statuses text[] DEFAULT NULL::text[], _severities text[] DEFAULT NULL::text[], _source_types text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _owner_id uuid DEFAULT NULL::uuid, _search text DEFAULT NULL::text, _include_disposed boolean DEFAULT false, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, reference text, title text, summary text, source_type text, signal_category text, severity text, risk_score numeric, systemic_potential text, status text, entity_id uuid, entity_name text, sector_id uuid, product_name text, channel_name text, risk_category_name text, owner_id uuid, owner_name text, rationale text, disposition text, disposition_reason text, created_at timestamp with time zone, validated_at timestamp with time zone, dismissed_at timestamp with time zone, escalated_at timestamp with time zone, escalated_alert_id uuid, alert_links bigint, source_links bigint, evidence_count bigint, last_activity_at timestamp with time zone, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.conduct_signal_require(ARRAY['view']);
  RETURN QUERY
  WITH scoped AS (
    SELECT s.*, l.name AS entity_name, pr.name AS product_name, ch.name AS channel_name,
           rc.name AS risk_category_name, p.full_name AS owner_name
      FROM (SELECT * FROM public.conduct_signals WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) s
      LEFT JOIN public.licensees l ON l.id = s.licensee_id
      LEFT JOIN public.conduct_products pr ON pr.id = s.product_id
      LEFT JOIN public.conduct_channels ch ON ch.id = s.channel_id
      LEFT JOIN public.conduct_risk_categories rc ON rc.id = s.conduct_risk_category_id
      LEFT JOIN public.profiles p ON p.id = s.owner_id
     WHERE (_include_disposed OR s.status NOT IN ('dismissed','closed'))
       AND (_statuses IS NULL OR s.status = ANY(_statuses))
       AND (_severities IS NULL OR s.severity = ANY(_severities))
       AND (_source_types IS NULL OR s.source_type = ANY(_source_types))
       AND (_entity_id IS NULL OR s.licensee_id = _entity_id)
       AND (_owner_id IS NULL OR s.owner_id = _owner_id)
       AND (_search IS NULL OR btrim(_search) = '' OR
            s.reference ILIKE '%' || btrim(_search) || '%' OR
            coalesce(s.title,'') ILIKE '%' || btrim(_search) || '%' OR
            coalesce(l.name,'') ILIKE '%' || btrim(_search) || '%')
  ), counted AS (SELECT count(*) AS n FROM scoped)
  SELECT s.id, s.reference, s.title, s.summary, s.source_type, s.signal_category,
         s.severity, s.risk_score, s.systemic_potential, s.status,
         s.licensee_id, s.entity_name, s.sector_id, s.product_name, s.channel_name,
         s.risk_category_name, s.owner_id, s.owner_name, s.rationale,
         s.disposition, s.disposition_reason,
         s.created_at, s.validated_at, s.dismissed_at, s.escalated_at, s.escalated_alert_id,
         (SELECT count(*) FROM public.conduct_signal_alert_links al WHERE al.signal_id = s.id),
         (SELECT count(*) FROM public.conduct_signal_sources sr WHERE sr.signal_id = s.id),
         (SELECT count(*) FROM public.conduct_evidence e WHERE e.signal_id = s.id),
         greatest(s.updated_at, s.created_at),
         '/conduct/signals/' || s.id,
         counted.n
    FROM scoped s, counted
   ORDER BY CASE s.severity WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END,
            s.created_at DESC
   LIMIT greatest(coalesce(_limit, 50), 1) OFFSET greatest(coalesce(_offset, 0), 0);
END; $function$;

CREATE OR REPLACE FUNCTION public.conduct_supervision_learning(_limit integer DEFAULT 25)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE res jsonb;
BEGIN
  IF NOT public.can_view_conduct_intelligence() THEN
    RAISE EXCEPTION 'Not authorised to view conduct supervision data';
  END IF;

  SELECT COALESCE(jsonb_agg(x ORDER BY occurred_at DESC), '[]'::jsonb) INTO res
  FROM (
    SELECT jsonb_build_object('source','thematic_review','id',t.id,'ref',t.code,'title',t.title,
             'learning', public.jsonb_to_learning_text(t.regulatory_learning),'occurred_at',COALESCE(t.closed_at, t.updated_at),
             'href','/supervision/thematic-reviews/'||t.id) AS x,
           COALESCE(t.closed_at, t.updated_at) AS occurred_at
    FROM (SELECT * FROM public.thematic_reviews WHERE ((SELECT public.conduct_sees_all()) OR public.thematic_review_in_scope(auth.uid(),id))) t
    WHERE public.jsonb_to_learning_text(t.regulatory_learning) IS NOT NULL

    UNION ALL

    SELECT jsonb_build_object('source','investigation','id',cc.investigation_id,'ref',i.code,
             'title',COALESCE(i.allegation,'Investigation closure'),'learning',cc.regulatory_learning,
             'occurred_at',COALESCE(cc.approved_at, cc.updated_at),
             'href','/conduct/investigations/'||cc.investigation_id) AS x,
           COALESCE(cc.approved_at, cc.updated_at) AS occurred_at
    FROM public.conduct_investigation_closures cc
    JOIN (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) i ON i.id = cc.investigation_id
    WHERE cc.regulatory_learning IS NOT NULL AND length(trim(cc.regulatory_learning)) > 0
      AND cc.status = 'approved'
  ) s
  LIMIT _limit;

  RETURN res;
END;
$function$;

CREATE OR REPLACE FUNCTION public.conduct_supervision_timeline(_entity_id uuid, _from date DEFAULT ((CURRENT_DATE - '2 years'::interval))::date, _to date DEFAULT CURRENT_DATE)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE res jsonb;
BEGIN
  IF NOT public.can_view_conduct_intelligence() THEN
    RAISE EXCEPTION 'Not authorised to view conduct supervision data';
  END IF;

  SELECT COALESCE(jsonb_agg(x ORDER BY x->>'occurred_at'), '[]'::jsonb) INTO res
  FROM (
    SELECT jsonb_build_object('kind','complaint','id',c.id,'ref',c.complaint_number,'label',c.subject,
      'severity',c.severity,'status',c.status,'occurred_at',c.created_at,'ended_at',COALESCE(c.closed_at,c.resolved_at),
      'href','/complaints/'||c.id) x
    FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c
    WHERE c.licensee_id = _entity_id AND c.created_at::date BETWEEN _from AND _to
    UNION ALL
    SELECT jsonb_build_object('kind','investigation','id',i.id,'ref',i.code,'label',i.allegation,
      'severity',i.severity,'status',i.status,'occurred_at',i.created_at,'ended_at',i.closed_at,
      'href','/conduct/investigations/'||i.id)
    FROM (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) i
    WHERE i.licensee_id = _entity_id AND i.created_at::date BETWEEN _from AND _to
    UNION ALL
    SELECT jsonb_build_object('kind','enforcement','id',e.id,'ref',e.case_number,'label',COALESCE(e.enforcement_type,'Enforcement action'),
      'severity',NULL,'status',e.status,'occurred_at',e.date_opened,'ended_at',COALESCE(e.resolution_date::timestamptz,e.closed_at),
      'href','/enforcement/'||e.id)
    FROM (SELECT * FROM public.enforcement_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) e
    WHERE e.entity_id = _entity_id AND e.date_opened::date BETWEEN _from AND _to
    UNION ALL
    SELECT jsonb_build_object('kind','monitoring','id',r.id,'ref',COALESCE(mr.name,'Monitoring rule'),'label',
      COALESCE(mr.name,'Monitoring rule') || ' triggered','severity',NULL,'status',
      CASE WHEN r.matched THEN 'triggered' ELSE 'clear' END,'occurred_at',r.evaluated_at,'ended_at',NULL,
      'href','/conduct/entities/'||_entity_id)
    FROM (SELECT * FROM public.conduct_monitoring_results WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) r
    LEFT JOIN public.conduct_monitoring_rules mr ON mr.id = r.rule_id
    WHERE r.entity_id = _entity_id AND r.matched AND r.evaluated_at::date BETWEEN _from AND _to
    UNION ALL
    SELECT jsonb_build_object('kind','annotation','id',a.id,'ref','Note','label',a.label,'severity',NULL,
      'status',NULL,'occurred_at',a.event_date::timestamptz,'ended_at',NULL,'note',a.note,'href',NULL)
    FROM (SELECT * FROM public.conduct_supervision_annotations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a
    WHERE a.licensee_id = _entity_id AND a.event_date BETWEEN _from AND _to
  ) s;

  RETURN res;
END;
$function$;

CREATE OR REPLACE FUNCTION public.conduct_supervision_unresolved_risks(_entity_id uuid DEFAULT NULL::uuid, _sector_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE ents uuid[]; res jsonb;
BEGIN
  IF NOT public.can_view_conduct_intelligence() THEN
    RAISE EXCEPTION 'Not authorised to view conduct supervision data';
  END IF;

  SELECT COALESCE(array_agg(l.id), ARRAY[]::uuid[]) INTO ents
  FROM public.licensees l
  WHERE (_entity_id IS NULL OR l.id = _entity_id)
    AND (_sector_id IS NULL OR l.sector_id = _sector_id);

  SELECT COALESCE(jsonb_agg(x ORDER BY x->>'severity', x->>'entity'), '[]'::jsonb) INTO res
  FROM (
    -- repeated monitoring triggers without an escalation / open action
    SELECT jsonb_build_object(
      'reason_code','repeat_monitoring_no_escalation',
      'reason','Monitoring rules triggered ' || COUNT(*) || ' times in 180 days with no open supervisory action',
      'severity','high','entity', l.name, 'entity_id', l.id,
      'target_href','/conduct/entities/'||l.id, 'occurred_at', MAX(r.evaluated_at)
    ) x
    FROM (SELECT * FROM public.conduct_monitoring_results WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) r
    JOIN public.licensees l ON l.id = r.entity_id
    WHERE r.entity_id = ANY(ents) AND r.matched
      AND r.evaluated_at >= now() - INTERVAL '180 days'
      AND NOT EXISTS (
        SELECT 1 FROM (SELECT * FROM public.conduct_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a
        WHERE a.entity_id = l.id AND a.closed_at IS NULL
          AND a.created_at >= now() - INTERVAL '180 days'
      )
    GROUP BY l.id, l.name
    HAVING COUNT(*) >= 2

    UNION ALL
    -- enforcement compliance overdue
    SELECT jsonb_build_object(
      'reason_code','enforcement_compliance_overdue',
      'reason','Enforcement action ' || COALESCE(e.case_number,'') || ' opened ' ||
               (CURRENT_DATE - e.date_opened::date) || ' days ago without recorded compliance',
      'severity','critical','entity', l.name, 'entity_id', l.id,
      'target_href','/enforcement/'||e.id, 'occurred_at', e.date_opened
    )
    FROM (SELECT * FROM public.enforcement_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) e
    JOIN public.licensees l ON l.id = e.entity_id
    WHERE e.entity_id = ANY(ents)
      AND e.resolution_date IS NULL AND e.closed_at IS NULL
      AND COALESCE(e.status,'') NOT IN ('closed','resolved','complied','completed','withdrawn')
      AND e.date_opened::date < CURRENT_DATE - 90

    UNION ALL
    -- open investigation past due date
    SELECT jsonb_build_object(
      'reason_code','investigation_overdue',
      'reason','Investigation ' || COALESCE(i.code,'') || ' is open and past its due date',
      'severity','high','entity', l.name, 'entity_id', l.id,
      'target_href','/conduct/investigations/'||i.id, 'occurred_at', i.created_at
    )
    FROM (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) i
    JOIN public.licensees l ON l.id = i.licensee_id
    WHERE i.licensee_id = ANY(ents)
      AND i.closed_at IS NULL AND i.due_date IS NOT NULL AND i.due_date < CURRENT_DATE

    UNION ALL
    -- risk band deteriorated with no supervisory action since
    SELECT jsonb_build_object(
      'reason_code','risk_band_rise_no_action',
      'reason','Conduct risk band is ' || COALESCE(s.band,'unknown') || ' with no supervisory action recorded since scoring',
      'severity','medium','entity', l.name, 'entity_id', l.id,
      'target_href','/conduct/entities/'||l.id, 'occurred_at', s.computed_at
    )
    FROM (SELECT * FROM public.entity_risk_scores WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) s
    JOIN public.licensees l ON l.id = s.entity_id
    WHERE s.entity_id = ANY(ents) AND s.is_current
      AND LOWER(COALESCE(s.band,'')) IN ('high','critical','severe')
      AND NOT EXISTS (
        SELECT 1 FROM (SELECT * FROM public.conduct_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a
        WHERE a.entity_id = l.id AND a.created_at >= s.computed_at
      )
  ) q;

  RETURN res;
END;
$function$;

CREATE OR REPLACE FUNCTION public.conduct_supervision_loop_cases(_stage text, _entity_id uuid DEFAULT NULL::uuid, _from date DEFAULT ((CURRENT_DATE - '1 year'::interval))::date, _to date DEFAULT CURRENT_DATE, _sector_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  ents uuid[];
  out_rows jsonb;
BEGIN
  IF NOT public.can_view_conduct_intelligence() THEN
    RAISE EXCEPTION 'Not authorised to view conduct supervision data';
  END IF;

  SELECT COALESCE(array_agg(l.id), ARRAY[]::uuid[]) INTO ents
  FROM public.licensees l
  WHERE (_entity_id IS NULL OR l.id = _entity_id)
    AND (_sector_id IS NULL OR l.sector_id = _sector_id);

  IF _stage IN ('complaints_received','classified','closed') THEN
    SELECT COALESCE(jsonb_agg(x ORDER BY x->>'occurred_at' DESC), '[]'::jsonb) INTO out_rows
    FROM (
      SELECT jsonb_build_object(
        'id', c.id, 'ref', c.complaint_number, 'title', c.subject,
        'status', c.status, 'severity', c.severity,
        'entity', l.name, 'occurred_at', c.created_at, 'kind', 'complaint',
        'href', '/complaints/' || c.id
      ) x
      FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) c
      LEFT JOIN public.licensees l ON l.id = c.licensee_id
      WHERE c.licensee_id = ANY(ents)
        AND c.created_at::date BETWEEN _from AND _to
        AND (
          _stage = 'complaints_received'
          OR (_stage = 'classified' AND (c.conduct_risk_category_id IS NOT NULL OR c.complaint_type_id IS NOT NULL))
          OR (_stage = 'closed' AND (c.closed_at IS NOT NULL OR c.resolved_at IS NOT NULL OR c.status IN ('closed','resolved')))
        )
      LIMIT 300
    ) s;
  ELSIF _stage = 'investigated' THEN
    SELECT COALESCE(jsonb_agg(x ORDER BY x->>'occurred_at' DESC), '[]'::jsonb) INTO out_rows
    FROM (
      SELECT jsonb_build_object(
        'id', i.id, 'ref', i.code, 'title', i.allegation,
        'status', i.status, 'severity', i.severity,
        'entity', l.name, 'occurred_at', i.created_at, 'kind', 'investigation',
        'href', '/conduct/investigations/' || i.id
      ) x
      FROM (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) i
      LEFT JOIN public.licensees l ON l.id = i.licensee_id
      WHERE i.licensee_id = ANY(ents) AND i.created_at::date BETWEEN _from AND _to
      LIMIT 300
    ) s;
  ELSIF _stage IN ('enforcement','compliance') THEN
    SELECT COALESCE(jsonb_agg(x ORDER BY x->>'occurred_at' DESC), '[]'::jsonb) INTO out_rows
    FROM (
      SELECT jsonb_build_object(
        'id', e.id, 'ref', e.case_number, 'title', COALESCE(e.enforcement_type, 'Enforcement action'),
        'status', e.status, 'severity', NULL,
        'entity', l.name, 'occurred_at', e.date_opened, 'kind', 'enforcement',
        'href', '/enforcement/' || e.id
      ) x
      FROM (SELECT * FROM public.enforcement_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) e
      LEFT JOIN public.licensees l ON l.id = e.entity_id
      WHERE e.entity_id = ANY(ents) AND e.date_opened::date BETWEEN _from AND _to
        AND (_stage = 'enforcement' OR e.resolution_date IS NOT NULL OR e.closed_at IS NOT NULL
             OR e.status IN ('closed','resolved','complied','completed'))
      LIMIT 300
    ) s;
  ELSIF _stage IN ('monitoring','recurrences') THEN
    SELECT COALESCE(jsonb_agg(x ORDER BY x->>'occurred_at' DESC), '[]'::jsonb) INTO out_rows
    FROM (
      SELECT jsonb_build_object(
        'id', m.id, 'ref', 'MON-' || LEFT(m.id::text, 8), 'title', COALESCE(m.entity_reporting_requirement, 'Post-closure monitoring'),
        'status', m.status, 'severity', NULL,
        'entity', l.name, 'occurred_at', COALESCE(m.start_date::timestamptz, m.created_at), 'kind', 'monitoring',
        'href', '/conduct/investigations/' || m.investigation_id
      ) x
      FROM (SELECT * FROM public.conduct_post_closure_monitoring WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) m
      LEFT JOIN public.licensees l ON l.id = m.licensee_id
      WHERE m.licensee_id = ANY(ents)
        AND (_stage = 'monitoring' OR EXISTS (
          SELECT 1 FROM (SELECT * FROM public.conduct_monitoring_results WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) r
          WHERE r.entity_id = m.licensee_id AND r.matched
            AND r.evaluated_at >= COALESCE(m.start_date, m.created_at::date)
        ))
      LIMIT 300
    ) s;
  ELSE
    out_rows := '[]'::jsonb;
  END IF;

  RETURN out_rows;
END;
$function$;

CREATE OR REPLACE FUNCTION public.conduct_supervision_loop_summary(_entity_id uuid DEFAULT NULL::uuid, _from date DEFAULT ((CURRENT_DATE - '1 year'::interval))::date, _to date DEFAULT CURRENT_DATE, _sector_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v jsonb;
  ents uuid[];
BEGIN
  IF NOT public.can_view_conduct_intelligence() THEN
    RAISE EXCEPTION 'Not authorised to view conduct supervision data';
  END IF;

  SELECT array_agg(l.id) INTO ents
  FROM public.licensees l
  WHERE (_entity_id IS NULL OR l.id = _entity_id)
    AND (_sector_id IS NULL OR l.sector_id = _sector_id);

  ents := COALESCE(ents, ARRAY[]::uuid[]);

  WITH c AS (
    SELECT * FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) complaints
    WHERE licensee_id = ANY(ents)
      AND created_at::date BETWEEN _from AND _to
  ), inv AS (
    SELECT * FROM (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_investigations
    WHERE licensee_id = ANY(ents)
      AND created_at::date BETWEEN _from AND _to
  ), enf AS (
    SELECT * FROM (SELECT * FROM public.enforcement_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) enforcement_actions
    WHERE entity_id = ANY(ents)
      AND date_opened::date BETWEEN _from AND _to
  ), mon AS (
    SELECT * FROM (SELECT * FROM public.conduct_post_closure_monitoring WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_post_closure_monitoring
    WHERE licensee_id = ANY(ents)
  ), rec AS (
    SELECT DISTINCT m.id
    FROM (SELECT * FROM public.conduct_post_closure_monitoring WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) m
    JOIN (SELECT * FROM public.conduct_monitoring_results WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) r
      ON r.entity_id = m.licensee_id AND r.matched
     AND r.evaluated_at >= COALESCE(m.start_date, m.created_at::date)
    WHERE m.licensee_id = ANY(ents)
  ), t2e AS (
    SELECT e.id,
           (SELECT MIN(x.created_at) FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) x
             WHERE x.licensee_id = e.entity_id AND x.created_at <= e.date_opened) AS first_complaint,
           e.date_opened, e.resolution_date, e.closed_at, e.status, e.entity_id
    FROM enf e
  ), prepost AS (
    SELECT e.entity_id, e.date_opened,
      (SELECT COUNT(*) FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) x
        WHERE x.licensee_id = e.entity_id
          AND x.created_at >= e.date_opened - INTERVAL '180 days'
          AND x.created_at < e.date_opened) AS pre_ct,
      (SELECT COUNT(*) FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) x
        WHERE x.licensee_id = e.entity_id
          AND x.created_at > e.date_opened
          AND x.created_at <= e.date_opened + INTERVAL '180 days') AS post_ct
    FROM enf e
  )
  SELECT jsonb_build_object(
    'entity_count', cardinality(ents),
    'funnel', jsonb_build_object(
      'complaints_received', (SELECT COUNT(*) FROM c),
      'classified', (SELECT COUNT(*) FROM c WHERE conduct_risk_category_id IS NOT NULL OR complaint_type_id IS NOT NULL),
      'investigated', (SELECT COUNT(*) FROM inv),
      'enforcement', (SELECT COUNT(*) FROM enf),
      'compliance', (SELECT COUNT(*) FROM enf WHERE resolution_date IS NOT NULL OR closed_at IS NOT NULL OR status IN ('closed','resolved','complied','completed')),
      'closed', (SELECT COUNT(*) FROM c WHERE closed_at IS NOT NULL OR resolved_at IS NOT NULL OR status IN ('closed','resolved')),
      'monitoring', (SELECT COUNT(*) FROM mon),
      'recurrences', (SELECT COUNT(*) FROM rec)
    ),
    'severity_mix', COALESCE((
      SELECT jsonb_object_agg(COALESCE(severity,'unspecified'), n)
      FROM (SELECT severity, COUNT(*) n FROM c GROUP BY severity) s
    ), '{}'::jsonb),
    'effectiveness', jsonb_build_object(
      'time_to_enforcement_avg_days', (SELECT ROUND(AVG(EXTRACT(EPOCH FROM (date_opened - first_complaint))/86400)::numeric,1) FROM t2e WHERE first_complaint IS NOT NULL),
      'time_to_enforcement_min_days', (SELECT ROUND(MIN(EXTRACT(EPOCH FROM (date_opened - first_complaint))/86400)::numeric,1) FROM t2e WHERE first_complaint IS NOT NULL),
      'time_to_enforcement_max_days', (SELECT ROUND(MAX(EXTRACT(EPOCH FROM (date_opened - first_complaint))/86400)::numeric,1) FROM t2e WHERE first_complaint IS NOT NULL),
      'time_to_compliance_avg_days', (SELECT ROUND(AVG(EXTRACT(EPOCH FROM (COALESCE(resolution_date::timestamptz, closed_at) - date_opened))/86400)::numeric,1) FROM t2e WHERE COALESCE(resolution_date::timestamptz, closed_at) IS NOT NULL),
      'interventions', (SELECT COUNT(*) FROM prepost),
      'pre_intervention_avg', (SELECT ROUND(AVG(pre_ct)::numeric,2) FROM prepost),
      'post_intervention_avg', (SELECT ROUND(AVG(post_ct)::numeric,2) FROM prepost),
      'improved_interventions', (SELECT COUNT(*) FROM prepost WHERE post_ct < pre_ct),
      'recurrence_rate', CASE WHEN (SELECT COUNT(*) FROM mon) > 0
        THEN ROUND(((SELECT COUNT(*) FROM rec)::numeric / (SELECT COUNT(*) FROM mon)) * 100, 1) ELSE 0 END
    ),
    'period', jsonb_build_object('from', _from, 'to', _to)
  ) INTO v;

  RETURN v;
END;
$function$;

CREATE OR REPLACE FUNCTION public.entity_conduct_summary(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _res jsonb;
BEGIN
  PERFORM public.conduct_require('market_conduct', 'view');
  SELECT jsonb_build_object(
    'open_items', count(*) FILTER (WHERE NOT i.is_terminal),
    'breached_items', count(*) FILTER (WHERE NOT i.is_terminal AND i.sla_state = 'breached'),
    'complaints_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'COMPLAINT'),
    'complaints_total', count(*) FILTER (WHERE i.kind = 'COMPLAINT'),
    'alerts_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'ALERT'),
    'investigations_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'INVESTIGATION'),
    'findings_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'FINDING'),
    'remediation_open', count(*) FILTER (WHERE NOT i.is_terminal AND i.kind = 'ACTION'),
    'items', coalesce(jsonb_agg(jsonb_build_object(
        'kind', i.kind, 'kind_label', i.kind_label, 'reference', i.reference,
        'subject', i.subject, 'stage_label', i.stage_label, 'sla_state', i.sla_state,
        'assigned_to_name', i.assigned_to_name, 'last_activity_at', i.last_activity_at,
        'canonical_href', i.canonical_href)
      ORDER BY i.last_activity_at DESC) FILTER (WHERE NOT i.is_terminal), '[]'::jsonb))
    INTO _res
  FROM (SELECT * FROM public.v_conduct_work_items WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) i
  WHERE i.entity_id = _entity_id;
  RETURN coalesce(_res, '{}'::jsonb);
END; $function$;

CREATE OR REPLACE FUNCTION public.can_view_conduct_investigation(_investigation_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) ci
    WHERE ci.id = _investigation_id
      AND (
        public.is_super_admin(auth.uid())
        OR public.has_scoped_permission(auth.uid(),'conduct_investigations','view', ci.id, ci.licensee_id,
             (SELECT l.sector_id FROM public.licensees l WHERE l.id = ci.licensee_id), NULL::uuid)
        OR public.has_scoped_permission(auth.uid(),'market_conduct_investigation','view', ci.id, ci.licensee_id,
             (SELECT l.sector_id FROM public.licensees l WHERE l.id = ci.licensee_id), NULL::uuid)
        OR public.has_scoped_permission(auth.uid(),'market_conduct_investigation','access_investigation_workspace', ci.id, ci.licensee_id,
             (SELECT l.sector_id FROM public.licensees l WHERE l.id = ci.licensee_id), NULL::uuid)
      )
  )
$function$;

CREATE OR REPLACE FUNCTION public.conduct_entity_audit_history(_entity_id uuid)
 RETURNS TABLE(logged_at timestamp with time zone, actor_id uuid, action_type text, object_type text, object_id text, justification text, before_value jsonb, after_value jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT cal.timestamp AS logged_at, cal.user_id AS actor_id, cal.action_type::text,
         cal.object_type, cal.object_id::text, cal.justification, cal.before_value, cal.after_value
  FROM public.compliance_audit_logs cal
  WHERE cal.object_type IN ('complaint','conduct_alert','conduct_action','conduct_investigation','conduct_evidence','thematic_review','conduct_monitoring_rule','licensee')
    AND ((SELECT public.conduct_sees_all()) OR (public.has_permission(auth.uid(),'market_conduct','view') AND _entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[])))
    AND (
      cal.object_id = _entity_id::text
      OR cal.object_id IN (SELECT id::text FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) complaints WHERE licensee_id = _entity_id)
      OR cal.object_id IN (SELECT id::text FROM (SELECT * FROM public.conduct_alerts WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_alerts WHERE licensee_id = _entity_id)
      OR cal.object_id IN (SELECT id::text FROM (SELECT * FROM public.conduct_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_actions WHERE entity_id = _entity_id)
      OR cal.object_id IN (SELECT id::text FROM (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_investigations WHERE licensee_id = _entity_id)
    )
  ORDER BY cal.timestamp DESC
  LIMIT 500;
$function$;

CREATE OR REPLACE FUNCTION public.conduct_entity_profile_summary(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'complaints_total',   (SELECT count(*) FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) complaints WHERE licensee_id = _entity_id),
    'complaints_open',    (SELECT count(*) FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) complaints WHERE licensee_id = _entity_id AND status NOT IN ('resolved','closed','rejected')),
    'complaints_high',    (SELECT count(*) FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) complaints WHERE licensee_id = _entity_id AND severity IN ('high','critical')),
    'complaints_repeat',  (SELECT count(*) FROM (SELECT * FROM public.complaints WHERE ((SELECT public.conduct_sees_all()) OR (COALESCE(licensee_id,license_holder_id) IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR COALESCE(licensee_id,license_holder_id)=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) complaints WHERE licensee_id = _entity_id AND coalesce(repeat_complaint_count,0) > 1),
    'alerts_open',        (SELECT count(*) FROM (SELECT * FROM public.conduct_alerts WHERE ((SELECT public.conduct_sees_all()) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.conduct_visible_regulators())::uuid[]))) OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_alerts WHERE licensee_id = _entity_id AND status = 'open'),
    'actions_open',       (SELECT count(*) FROM (SELECT * FROM public.conduct_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_actions WHERE entity_id = _entity_id AND status NOT IN ('completed','waived','cancelled')),
    'investigations_open',(SELECT count(*) FROM (SELECT * FROM public.conduct_investigations WHERE ((SELECT public.conduct_sees_all()) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) conduct_investigations WHERE licensee_id = _entity_id AND status <> 'closed'),
    'thematic_reviews',   (SELECT count(*) FROM thematic_review_entities WHERE licensee_id = _entity_id)
  ) WHERE (SELECT public.conduct_sees_all()) OR (public.has_permission(auth.uid(),'market_conduct','view') AND _entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]));
$function$;

CREATE OR REPLACE FUNCTION public.prudential_entity_audit_history(_entity_id uuid)
 RETURNS TABLE(entry_id uuid, "timestamp" timestamp with time zone, user_id uuid, user_role text, action_type compliance_audit_action, object_type text, object_id text, before_value jsonb, after_value jsonb, justification text, metadata jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT cal.entry_id, cal."timestamp", cal.user_id, cal.user_role,
         cal.action_type, cal.object_type, cal.object_id,
         cal.before_value, cal.after_value, cal.justification, cal.metadata
    FROM public.compliance_audit_logs cal
   WHERE (public.is_super_admin(auth.uid()) OR (public.has_permission(auth.uid(),'prudential_supervision','view') AND public.module_entity_in_scope(auth.uid(),_entity_id,ARRAY['prudential_supervision'])))
     AND ((cal.object_type = 'licensee' AND cal.object_id = _entity_id::text)
      OR (cal.object_type = 'prudential_assessment'
          AND cal.object_id IN (SELECT id::text FROM public.prudential_assessments WHERE entity_id = _entity_id))
      OR (cal.object_type = 'prudential_action'
          AND cal.object_id IN (SELECT id::text FROM public.prudential_actions WHERE entity_id = _entity_id))
      OR (cal.object_type = 'prudential_escalation'
          AND cal.object_id IN (SELECT id::text FROM public.prudential_escalations WHERE entity_id = _entity_id))
      OR (cal.object_type = 'prudential_stress_event'
          AND cal.object_id IN (SELECT id::text FROM public.prudential_stress_events WHERE entity_id = _entity_id)))
   ORDER BY cal."timestamp" DESC
   LIMIT 500;
$function$;

CREATE OR REPLACE FUNCTION public.get_fp_determination_audit_log(_determination_id uuid)
 RETURNS TABLE(id uuid, action text, user_id uuid, actor_name text, created_at timestamp with time zone, metadata jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT al.id, al.action, al.user_id, p.full_name, al.created_at, al.metadata
  FROM public.audit_logs al
  LEFT JOIN public.profiles p ON p.id = al.user_id
  WHERE al.entity_type = 'fp_determination'
    AND al.entity_id = _determination_id::text
    AND public.is_fp_staff(auth.uid())
    AND (public.is_super_admin(auth.uid()) OR (public.has_permission(auth.uid(),'fit_and_proper','view') AND EXISTS(SELECT 1 FROM public.fp_determinations dt WHERE dt.id=_determination_id AND public.fp_staff_covers_assessment(auth.uid(),dt.assessment_id))))
  ORDER BY al.created_at DESC
  LIMIT 100;
$function$;

-- Addresses of an institution's portal users: only the reminder service asks for them.
REVOKE ALL ON FUNCTION public.license_recipients_for_holder(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.license_recipients_for_holder(uuid) TO service_role;
