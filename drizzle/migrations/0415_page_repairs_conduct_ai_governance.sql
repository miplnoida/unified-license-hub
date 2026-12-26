-- Functional repairs found by the screen check of 2026-12-26.
-- 1. Five conduct registers failed because a column and an output name are both called entity_id.

CREATE OR REPLACE FUNCTION public.conduct_action_register(_statuses text[] DEFAULT NULL::text[], _source_types text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _assigned_to uuid DEFAULT NULL::uuid, _unassigned boolean DEFAULT false, _overdue_only boolean DEFAULT false, _search text DEFAULT NULL::text, _include_closed boolean DEFAULT false, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, action_reference text, title text, description text, action_type text, source_type text, source_id uuid, source_reference text, source_href text, finding_id uuid, finding_reference text, entity_id uuid, entity_name text, status text, stage_label text, is_terminal boolean, assigned_to uuid, assigned_to_name text, assigned_team text, due_date date, sla_due_at timestamp with time zone, sla_state text, is_overdue boolean, evidence_status text, evidence_count bigint, waiting_on text, next_action_label text, last_activity_at timestamp with time zone, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
#variable_conflict use_column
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

CREATE OR REPLACE FUNCTION public.conduct_finding_register(_statuses text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _source_type text DEFAULT NULL::text, _investigation_id uuid DEFAULT NULL::uuid, _complaint_id uuid DEFAULT NULL::uuid, _search text DEFAULT NULL::text, _include_closed boolean DEFAULT false, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, finding_reference text, title text, source_type text, source_id uuid, source_href text, investigation_id uuid, complaint_id uuid, entity_id uuid, entity_name text, category text, severity text, risk_rating text, status text, owner_id uuid, owner_name text, owner_team text, remediation_required boolean, open_remediation bigint, evidence_count bigint, enforcement_referred_at timestamp with time zone, opened_at timestamp with time zone, closed_at timestamp with time zone, last_activity_at timestamp with time zone, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
#variable_conflict use_column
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

CREATE OR REPLACE FUNCTION public.conduct_signal_register(_statuses text[] DEFAULT NULL::text[], _severities text[] DEFAULT NULL::text[], _source_types text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _owner_id uuid DEFAULT NULL::uuid, _search text DEFAULT NULL::text, _include_disposed boolean DEFAULT false, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, reference text, title text, summary text, source_type text, signal_category text, severity text, risk_score numeric, systemic_potential text, status text, entity_id uuid, entity_name text, sector_id uuid, product_name text, channel_name text, risk_category_name text, owner_id uuid, owner_name text, rationale text, disposition text, disposition_reason text, created_at timestamp with time zone, validated_at timestamp with time zone, dismissed_at timestamp with time zone, escalated_at timestamp with time zone, escalated_alert_id uuid, alert_links bigint, source_links bigint, evidence_count bigint, last_activity_at timestamp with time zone, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
#variable_conflict use_column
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

CREATE OR REPLACE FUNCTION public.conduct_alert_register(_statuses text[] DEFAULT NULL::text[], _severities text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _search text DEFAULT NULL::text, _include_closed boolean DEFAULT false, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, reference text, kind text, source text, entity_id uuid, entity_name text, product_name text, channel_name text, risk_category_name text, rule_id uuid, rule_version integer, threshold_value numeric, severity text, status text, disposition text, disposition_reason text, explanation text, observation_start timestamp with time zone, observation_end timestamp with time zone, generated_at timestamp with time zone, acknowledged_by uuid, acknowledged_by_name text, acknowledged_at timestamp with time zone, complaint_id uuid, complaint_href text, investigation_id uuid, investigation_href text, title text, last_activity_at timestamp with time zone, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
#variable_conflict use_column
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

CREATE OR REPLACE FUNCTION public.conduct_cluster_register(_statuses text[] DEFAULT NULL::text[], _pattern_types text[] DEFAULT NULL::text[], _severities text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _rule_id uuid DEFAULT NULL::uuid, _search text DEFAULT NULL::text, _limit integer DEFAULT 50, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, reference text, title text, pattern_type text, rule_id uuid, rule_code text, rule_version integer, metric text, metric_value numeric, metric_unit text, threshold_value numeric, comparison_operator text, window_start timestamp with time zone, window_end timestamp with time zone, window_days integer, member_count integer, severity text, systemic_member_count integer, distinct_entity_count integer, entity_id uuid, entity_name text, sector_id uuid, product_name text, channel_name text, status text, reviewer_id uuid, reviewer_name text, reviewed_at timestamp with time zone, raised_signal_id uuid, raised_alert_id uuid, match_explanation text, first_detected_at timestamp with time zone, last_evaluated_at timestamp with time zone, evaluation_count integer, evidence_count bigint, canonical_href text, total_count bigint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
#variable_conflict use_column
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


-- 2. Licence and institution lists worked out the reader's rights again for every row. The same rights are
--    now worked out once per request, as a list of records. can_read_license / can_read_licensee are unchanged
--    and remain the authority for single records; the lists below must always equal them.
CREATE OR REPLACE FUNCTION public.licensee_readable_ids(_user uuid)
 RETURNS uuid[] LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  _lm jsonb; _li jsonb; _lm_view boolean; _li_view boolean; _external boolean; _open boolean; _regs uuid[]; _explicit boolean; _ids uuid[];
BEGIN
  IF _user IS NULL THEN RETURN '{}'; END IF;
  IF public.is_super_admin(_user) OR public.has_permission(_user, 'licensee_management', 'view_all_entities')
     OR public.has_permission(_user, 'license_management', 'view_all_entities') THEN
    RETURN COALESCE((SELECT array_agg(id) FROM public.licensees), '{}');
  END IF;
  _external := public.has_external_role(_user);
  _li_view := public.has_permission(_user, 'licensee_management', 'view');
  _lm_view := public.has_permission(_user, 'license_management', 'view');
  _li := public.user_scope_for(_user, 'licensee_management', 'view');
  _lm := public.user_scope_for(_user, 'license_management', 'view');
  _open := public.institution_scope_open(_user, 'record');
  _explicit := (_li ->> 'scope') IN ('institution','assigned') OR (_lm ->> 'scope') IN ('institution','assigned');
  _regs := public.institution_staff_regulators(_user);
  SELECT COALESCE(array_agg(e.id), '{}') INTO _ids FROM public.licensees e
   WHERE (NOT _external AND (
            (_li_view AND CASE _li ->> 'scope' WHEN 'all' THEN true
               WHEN 'sector' THEN COALESCE(e.sector_id IS NOT NULL AND _li -> 'sectors' ? e.sector_id::text, false)
               WHEN 'institution' THEN COALESCE(_li -> 'licensees' ? e.id::text, false)
               WHEN 'assigned' THEN COALESCE(public.is_record_assigned_to_user(_user, 'licensee_management', e.id), false) ELSE false END)
            OR (_lm_view AND CASE _lm ->> 'scope' WHEN 'all' THEN true
               WHEN 'sector' THEN COALESCE(e.sector_id IS NOT NULL AND _lm -> 'sectors' ? e.sector_id::text, false)
               WHEN 'institution' THEN COALESCE(_lm -> 'licensees' ? e.id::text, false)
               WHEN 'assigned' THEN COALESCE(public.is_record_assigned_to_user(_user, 'license_management', e.id), false) ELSE false END))
          AND (_open OR _explicit
            OR COALESCE(public.institution_regulator_ids(e.id) && _regs, false)
            OR EXISTS (SELECT 1 FROM public.entity_user_memberships m WHERE m.user_id = _user AND m.entity_id = e.id
                        AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))
            OR EXISTS (SELECT 1 FROM public.entity_user_access u WHERE u.user_id = _user AND u.entity_id = e.id
                        AND public.entity_link_current(u.is_active, u.start_date, u.end_date))))
      OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user AND p.licensee_id = e.id)
      OR EXISTS (SELECT 1 FROM public.ppoc_entity_mappings m WHERE m.ppoc_user_id = _user AND m.licensee_id = e.id AND m.is_active)
      OR _user IN (e.lead_regulator_id, e.regulator_officer_id, e.alternate_regulator_id, e.assigned_supervisor_id)
      OR (NOT _external AND EXISTS (SELECT 1 FROM public.entity_supervision_assignments a WHERE a.entity_id = e.id
            AND COALESCE(a.status,'active') = 'active' AND (a.effective_to IS NULL OR a.effective_to > now())
            AND _user IN (a.lead_supervisor_user_id, a.alternate_supervisor_user_id, a.supervisor_id)));
  RETURN _ids;
END $function$;

CREATE OR REPLACE FUNCTION public.license_readable_ids(_user uuid)
 RETURNS uuid[] LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  _scope jsonb; _kind text; _view boolean; _open boolean; _case_open boolean; _regs uuid[]; _external boolean; _own_scope uuid[]; _ents uuid[]; _ids uuid[];
BEGIN
  IF _user IS NULL THEN RETURN '{}'; END IF;
  IF public.is_super_admin(_user) THEN RETURN COALESCE((SELECT array_agg(id) FROM public.licenses), '{}'); END IF;
  _view := public.has_permission(_user, 'license_management', 'view');
  _scope := public.user_scope_for(_user, 'license_management', 'view');
  _kind := _scope ->> 'scope';
  _open := public.license_scope_open(_user, 'record');
  _case_open := public.license_scope_open(_user, 'case');
  _regs := public.institution_staff_regulators(_user);
  _external := public.has_external_role(_user);
  _own_scope := CASE WHEN _external AND _view THEN public.license_scope_ids(_user) ELSE '{}'::uuid[] END;
  _ents := public.licensee_readable_ids(_user);
  WITH l AS MATERIALIZED (
    SELECT l.id, l.holder_id, l.sector_id, l.application_id, public.entity_for_license(l.id) AS ent FROM public.licenses l
  )
  SELECT COALESCE(array_agg(l.id), '{}') INTO _ids FROM l
   WHERE l.holder_id = _user
      OR EXISTS (SELECT 1 FROM public.applications a WHERE a.id = l.application_id AND a.applicant_id = _user)
      OR l.ent = ANY (_ents) OR l.holder_id = ANY (_ents)
      OR EXISTS (SELECT 1 FROM public.entity_user_access ea WHERE ea.user_id = _user AND ea.entity_id = l.ent AND ea.is_active
                   AND (ea.end_date IS NULL OR ea.end_date >= CURRENT_DATE) AND public.entity_link_current(ea.is_active, ea.start_date, ea.end_date))
      OR (_view AND CASE _kind WHEN 'all' THEN true
             WHEN 'sector' THEN COALESCE(l.sector_id IS NOT NULL AND _scope -> 'sectors' ? l.sector_id::text, false)
             WHEN 'institution' THEN COALESCE(_scope -> 'licensees' ? l.holder_id::text, false)
             WHEN 'assigned' THEN COALESCE(l.holder_id IS NOT NULL AND public.is_record_assigned_to_user(_user, 'license_management', l.holder_id), false)
             ELSE false END
          AND (_open OR _case_open OR _kind IN ('institution','assigned')
               OR l.id = ANY (_own_scope)
               OR EXISTS (SELECT 1 FROM public.entity_supervision_assignments a WHERE a.entity_id = l.ent
                            AND COALESCE(a.status,'active') = 'active' AND (a.effective_to IS NULL OR a.effective_to > now())
                            AND _user IN (a.lead_supervisor_user_id, a.alternate_supervisor_user_id, a.supervisor_id))
               OR (public.license_regulator_of(l.id) = ANY (_regs) AND public.license_within_responsibility(_user, l.id))));
  RETURN _ids;
END $function$;

REVOKE ALL ON FUNCTION public.licensee_readable_ids(uuid), public.license_readable_ids(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.licensee_readable_ids(uuid), public.license_readable_ids(uuid) TO authenticated, service_role;


-- 3. The AI governance activity list read three withheld columns (provider, model, version) with the reader's
--    own rights and was refused. They stay withheld: a server helper returns the presentation wording, and the
--    raw values only to people allowed to see technical provenance.
CREATE OR REPLACE FUNCTION public.ai_gov_runtime_labels(_kind text, _id uuid)
 RETURNS TABLE(governance_service_label text, governance_model_label text, governance_version_label text, provider text, model text, model_version text)
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  WITH x AS (
    SELECT i.provider, i.model, i.model_version FROM public.conduct_ai_insights i WHERE _kind = 'INSIGHT' AND i.id = _id
    UNION ALL
    SELECT t.provider, t.model, t.model_version FROM public.ai_governance_activity_attempts t WHERE _kind = 'ATTEMPT' AND t.id = _id
  ), may AS (SELECT public.ai_gov_can_view_technical_provenance(auth.uid()) AS raw)
  SELECT COALESCE(public.ai_gov_display_alias('SERVICE', x.provider), 'Managed AI Runtime'),
         COALESCE(public.ai_gov_display_alias('MODEL', x.model), 'Regulatory AI'),
         COALESCE(public.ai_gov_display_alias('MODEL_VERSION', x.model_version), public.ai_gov_display_alias('MODEL_VERSION', x.model)),
         CASE WHEN may.raw THEN x.provider END, CASE WHEN may.raw THEN x.model END, CASE WHEN may.raw THEN x.model_version END
    FROM x, may WHERE public.ai_gov_can_read(auth.uid())
$function$;
REVOKE ALL ON FUNCTION public.ai_gov_runtime_labels(text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ai_gov_runtime_labels(text, uuid) TO authenticated, service_role;

CREATE OR REPLACE VIEW public.ai_governance_activity_v WITH (security_invoker = true) AS
 SELECT i.id AS activity_id,
    'INSIGHT'::text AS activity_kind,
    i.generated_at AS occurred_at,
    COALESCE(uc.owning_module, 'market_conduct'::text) AS owning_module,
    i.use_case_code,
    uc.label AS use_case_label,
    uc.advisory_classification,
    uc.lifecycle_state::text AS use_case_lifecycle,
    i.entity_id,
    i.regulator_id,
    i.sector_id,
    i.generated_by AS requested_by,
    a.requested_role,
    'SUCCESS'::text AS outcome,
    NULL::text AS reason_code,
    r.provider,
    r.model,
    r.model_version,
    i.prompt_template_code,
    i.prompt_template_version,
    i.snapshot_fingerprint,
    i.window_start,
    i.window_end,
    i.confidence,
    i.uncertainty,
    i.limitations,
    i.staleness_state,
    i.staleness_checked_at,
    i.review_state,
    i.reviewed_by,
    i.reviewed_at,
    i.human_rationale,
    i.human_output IS NOT NULL AS has_human_wording,
    jsonb_array_length(COALESCE(i.source_references, '[]'::jsonb)) AS citation_count,
    a.latency_ms,
    i.id AS conduct_ai_insight_id,
    r.governance_service_label,
    r.governance_model_label,
    r.governance_version_label
   FROM conduct_ai_insights i
     LEFT JOIN conduct_ai_use_cases uc ON uc.code = i.use_case_code
     LEFT JOIN LATERAL ( SELECT t.requested_role,
            t.latency_ms
           FROM ai_governance_activity_attempts t
          WHERE t.conduct_ai_insight_id = i.id
          ORDER BY t.created_at DESC
         LIMIT 1) a ON true
     LEFT JOIN LATERAL public.ai_gov_runtime_labels('INSIGHT', i.id) r ON true
UNION ALL
 SELECT t.id AS activity_id,
    'ATTEMPT'::text AS activity_kind,
    t.requested_at AS occurred_at,
    t.owning_module,
    t.use_case_code,
    uc.label AS use_case_label,
    uc.advisory_classification,
    uc.lifecycle_state::text AS use_case_lifecycle,
    t.entity_id,
    NULL::uuid AS regulator_id,
    NULL::uuid AS sector_id,
    t.requested_by,
    t.requested_role,
    t.outcome,
    t.reason_code,
    r.provider,
    r.model,
    r.model_version,
    t.instruction_template_code AS prompt_template_code,
    t.instruction_version AS prompt_template_version,
    t.snapshot_fingerprint,
    t.window_start,
    t.window_end,
    NULL::numeric AS confidence,
    NULL::text AS uncertainty,
    '{}'::text[] AS limitations,
    NULL::text AS staleness_state,
    NULL::timestamp with time zone AS staleness_checked_at,
    'NOT_APPLICABLE'::text AS review_state,
    NULL::uuid AS reviewed_by,
    NULL::timestamp with time zone AS reviewed_at,
    NULL::text AS human_rationale,
    false AS has_human_wording,
    0 AS citation_count,
    t.latency_ms,
    NULL::uuid AS conduct_ai_insight_id,
    r.governance_service_label,
    r.governance_model_label,
    r.governance_version_label
   FROM ai_governance_activity_attempts t
     LEFT JOIN conduct_ai_use_cases uc ON uc.code = t.use_case_code
     LEFT JOIN LATERAL public.ai_gov_runtime_labels('ATTEMPT', t.id) r ON true
  WHERE t.conduct_ai_insight_id IS NULL;

CREATE OR REPLACE VIEW public.ai_governance_activity_presentation_v AS
 SELECT activity_id,
    activity_kind,
    occurred_at,
    owning_module,
    use_case_code,
    use_case_label,
    advisory_classification,
    use_case_lifecycle,
    entity_id,
    regulator_id,
    sector_id,
    requested_by,
    requested_role,
    outcome,
    reason_code,
    governance_service_label,
    governance_model_label,
    governance_version_label,
    prompt_template_code,
    prompt_template_version,
    snapshot_fingerprint,
    window_start,
    window_end,
    confidence,
    uncertainty,
    limitations,
    staleness_state,
    staleness_checked_at,
    review_state,
    reviewed_by,
    reviewed_at,
    human_rationale,
    has_human_wording,
    citation_count,
    latency_ms,
    conduct_ai_insight_id,
    ai_gov_can_view_technical_provenance(auth.uid()) AS technical_provenance_available,
        CASE
            WHEN ai_gov_can_view_technical_provenance(auth.uid()) THEN provider
            ELSE NULL::text
        END AS provider,
        CASE
            WHEN ai_gov_can_view_technical_provenance(auth.uid()) THEN model
            ELSE NULL::text
        END AS model,
        CASE
            WHEN ai_gov_can_view_technical_provenance(auth.uid()) THEN model_version
            ELSE NULL::text
        END AS model_version
   FROM ai_governance_activity_v v
  WHERE ai_gov_can_read(auth.uid());

REVOKE ALL ON public.ai_governance_activity_v, public.ai_governance_activity_presentation_v, public.ai_governance_attempts_presentation_v FROM anon;
