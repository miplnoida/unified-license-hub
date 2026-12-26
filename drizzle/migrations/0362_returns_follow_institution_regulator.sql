-- Returns follow the regulator of the institution. The returns right alone never opened another regulator's returns for
-- approval, but it did for reading, filing, assigning and comparing. Institution users keep their own rules.


CREATE OR REPLACE FUNCTION public.can_read_entity_returns(_user_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _user_id IS NOT NULL AND (
    public.is_super_admin(_user_id)
    OR (
      public.sec_is_internal_user(_user_id)
      AND (
        (public.has_permission(_user_id, 'returns_management', 'view') AND public.module_entity_in_scope(_user_id, _entity_id, ARRAY['returns_management']))
        OR public.user_has_entity_assignment(_user_id, _entity_id)
      )
    )
    OR (
      NOT public.sec_is_internal_user(_user_id)
      AND public.entity_external_read_access(_user_id, _entity_id)
    )
  );
$function$;

CREATE OR REPLACE FUNCTION public.returns_can_view_filing_scope(_entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(auth.uid())
      OR (public.sec_is_internal_user(auth.uid())
          AND NOT public.has_external_role(auth.uid())
          AND public.has_permission(auth.uid(),'returns_management','view')
              AND public.module_entity_in_scope(auth.uid(), _entity_id, ARRAY['returns_management']))
      OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view');
$function$;

CREATE OR REPLACE FUNCTION public.returns_can_file(_entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT auth.uid() IS NOT NULL AND (
    public.is_super_admin(auth.uid())
    OR (
      public.sec_is_internal_user(auth.uid())
      AND NOT public.has_external_role(auth.uid())
      AND public.has_permission(auth.uid(), 'returns_management', 'create')
      AND public.module_entity_in_scope(auth.uid(), _entity_id, ARRAY['returns_management'])
    )
    OR (
      public.entity_membership_capability(auth.uid(), _entity_id, 'returns.submit')
      AND public.returns_entitlement_ok(auth.uid(), _entity_id)
    )
  );
$function$;

CREATE OR REPLACE FUNCTION public.returns_filing_detail(_filing_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE f record; v_result jsonb; v_current uuid;
BEGIN
  SELECT * INTO f FROM public.return_filings WHERE id = _filing_id;
  IF f.id IS NULL THEN RAISE EXCEPTION 'Filing not found'; END IF;
  IF NOT (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view')
              AND public.module_entity_in_scope(auth.uid(), f.entity_id, ARRAY['returns_management']))
          OR public.entity_membership_capability(auth.uid(), f.entity_id, 'returns.view')) THEN
    RAISE EXCEPTION 'Not authorised to view this filing' USING ERRCODE='42501';
  END IF;

  SELECT ver.id INTO v_current
    FROM public.return_filing_versions ver
   WHERE ver.return_filing_id = f.id
   ORDER BY ver.version_number DESC LIMIT 1;

  SELECT jsonb_build_object(
    'filing', to_jsonb(f),
    'entity_name', (SELECT l.name FROM public.licensees l WHERE l.id = f.entity_id),
    'definition', (SELECT to_jsonb(d) FROM public.return_definitions d WHERE d.id = f.return_definition_id),
    'period', (SELECT to_jsonb(p) FROM public.reporting_periods p WHERE p.id = f.reporting_period_id),
    'versions', (SELECT COALESCE(jsonb_agg(to_jsonb(ver) ORDER BY ver.version_number DESC), '[]'::jsonb)
                   FROM public.return_filing_versions ver WHERE ver.return_filing_id = f.id),
    'forms', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                    'id', r.id, 'form_template_id', r.form_template_id,
                    'form_version_id', r.form_version_id, 'template_name', t.name,
                    'form_version', fv.version, 'is_required', r.is_required,
                    'sequence', r.sequence, 'tab_name', r.tab_name,
                    'form_response_id', r.form_response_id,
                    'completion_status', r.completion_status,
                    'return_filing_version_id', r.return_filing_version_id) ORDER BY r.sequence), '[]'::jsonb)
                 FROM public.return_filing_form_requirements r
                 LEFT JOIN public.form_templates t ON t.id = r.form_template_id
                 LEFT JOIN public.form_versions fv ON fv.id = r.form_version_id
                WHERE r.return_filing_version_id = v_current),
    -- Every version's forms, so earlier submitted answers stay readable after a correction.
    'version_forms', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                    'id', r.id, 'form_template_id', r.form_template_id,
                    'form_version_id', r.form_version_id, 'template_name', t.name,
                    'form_version', fv.version, 'is_required', r.is_required,
                    'sequence', r.sequence, 'tab_name', r.tab_name,
                    'form_response_id', r.form_response_id,
                    'completion_status', r.completion_status,
                    'return_filing_version_id', r.return_filing_version_id) ORDER BY r.sequence), '[]'::jsonb)
                 FROM public.return_filing_form_requirements r
                 LEFT JOIN public.form_templates t ON t.id = r.form_template_id
                 LEFT JOIN public.form_versions fv ON fv.id = r.form_version_id
                WHERE r.return_filing_version_id IN (SELECT ver.id FROM public.return_filing_versions ver
                                                      WHERE ver.return_filing_id = f.id)),
    'metrics', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                    'code', m.code, 'name', m.name, 'unit', m.unit,
                    'value_numeric', mv.value_numeric, 'value_text', mv.value_text,
                    'availability', mv.availability, 'availability_reason', mv.availability_reason,
                    'source_kind', mv.source_kind,
                    'calculation_inputs', mv.calculation_inputs) ORDER BY m.code), '[]'::jsonb)
                  FROM public.return_metric_values mv
                  JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
                 WHERE mv.return_filing_version_id = v_current),
    'findings', (SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.severity, r.detected_at), '[]'::jsonb)
                   FROM public.return_filing_validation_results r WHERE r.return_filing_id = f.id),
    'requests', (SELECT COALESCE(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC), '[]'::jsonb)
                   FROM public.return_filing_requests q WHERE q.return_filing_id = f.id)
  ) INTO v_result;
  RETURN v_result;
END $function$;

CREATE OR REPLACE FUNCTION public.returns_metric_series(_entity_id uuid, _metric_codes text[] DEFAULT NULL::text[], _limit integer DEFAULT 24)
 RETURNS TABLE(metric_code text, metric_name text, unit text, period_label text, period_end date, value_numeric numeric, availability text, source_kind text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  -- One value per metric and period: the filing's accepted version, otherwise its latest
  -- submitted (or under review) version.
  WITH pick AS (
    SELECT COALESCE(f.accepted_version_id,
             (SELECT v.id FROM public.return_filing_versions v
               WHERE v.return_filing_id = f.id AND v.status IN ('SUBMITTED','UNDER_REVIEW')
               ORDER BY v.version_number DESC LIMIT 1)) AS version_id
      FROM public.return_filings f
     WHERE f.entity_id = _entity_id
  )
  SELECT m.code, m.name, m.unit, p.period_label, p.period_end,
         mv.value_numeric, mv.availability, mv.source_kind
    FROM public.return_metric_values mv
    JOIN pick ON pick.version_id = mv.return_filing_version_id
    JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
    JOIN public.reporting_periods p ON p.id = mv.reporting_period_id
   WHERE mv.entity_id = _entity_id
     AND (_metric_codes IS NULL OR m.code = ANY(_metric_codes))
     AND (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view')
              AND public.module_entity_in_scope(auth.uid(), _entity_id, ARRAY['returns_management']))
          OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view'))
   ORDER BY m.code, p.period_end DESC
   LIMIT GREATEST(COALESCE(_limit, 24), 1) * 40;
$function$;

CREATE OR REPLACE FUNCTION public.returns_entity_calendar(_entity_id uuid)
 RETURNS TABLE(obligation_id uuid, period_id uuid, definition_code text, definition_name text, frequency text, period_label text, period_start date, period_end date, due_date date, period_status text, filing_id uuid, filing_reference text, filing_status text, current_version_id uuid, is_overdue boolean, days_remaining integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT o.id, p.id, d.code, d.name, o.frequency, p.period_label, p.period_start,
         p.period_end, p.due_date, p.status, f.id, f.filing_reference, f.status,
         (SELECT v.id FROM public.return_filing_versions v
           WHERE v.return_filing_id = f.id ORDER BY v.version_number DESC LIMIT 1),
         (p.due_date < CURRENT_DATE AND COALESCE(f.status,'DRAFT') NOT IN ('ACCEPTED','SUBMITTED','UNDER_REVIEW')
          AND f.accepted_version_id IS NULL),
         (p.due_date - CURRENT_DATE)
    FROM public.entity_reporting_obligations o
    JOIN public.reporting_periods p ON p.entity_reporting_obligation_id = o.id
    JOIN public.return_definitions d ON d.id = o.return_definition_id
    LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
   WHERE o.entity_id = _entity_id
     AND o.status = 'ACTIVE'
     AND (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view')
              AND public.module_entity_in_scope(auth.uid(), _entity_id, ARRAY['returns_management']))
          OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view'))
   ORDER BY p.due_date DESC
   LIMIT 300;
$function$;

CREATE OR REPLACE FUNCTION public.returns_filing_queue(_status text DEFAULT NULL::text, _entity_id uuid DEFAULT NULL::uuid, _limit integer DEFAULT 200)
 RETURNS TABLE(filing_id uuid, filing_reference text, entity_id uuid, entity_name text, definition_code text, definition_name text, frequency text, period_label text, period_end date, due_date date, status text, current_version_number integer, current_version_id uuid, submitted_at timestamp with time zone, is_overdue boolean, days_late integer, blocking_errors bigint, open_requests bigint)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT f.id, f.filing_reference, f.entity_id, l.name, d.code, d.name, o.frequency,
         p.period_label, p.period_end, p.due_date, f.status, f.current_version_number,
         (SELECT v.id FROM public.return_filing_versions v
           WHERE v.return_filing_id = f.id ORDER BY v.version_number DESC LIMIT 1),
         f.submitted_at,
         (f.status NOT IN ('ACCEPTED','WITHDRAWN') AND f.accepted_version_id IS NULL AND p.due_date < CURRENT_DATE),
         GREATEST(0, (COALESCE(f.submitted_at::date, CURRENT_DATE) - p.due_date)),
         (SELECT count(*) FROM public.return_filing_validation_results r
           WHERE r.return_filing_id = f.id AND r.is_blocking),
         (SELECT count(*) FROM public.return_filing_requests rq
           WHERE rq.return_filing_id = f.id AND rq.status = 'OPEN')
    FROM public.return_filings f
    JOIN public.reporting_periods p ON p.id = f.reporting_period_id
    JOIN public.entity_reporting_obligations o ON o.id = f.entity_reporting_obligation_id
    JOIN public.return_definitions d ON d.id = f.return_definition_id
    LEFT JOIN public.licensees l ON l.id = f.entity_id
   WHERE (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view')
              AND public.module_entity_in_scope(auth.uid(), f.entity_id, ARRAY['returns_management']))
          OR public.entity_membership_capability(auth.uid(), f.entity_id, 'returns.view'))
     AND (_status IS NULL OR f.status = _status)
     AND (_entity_id IS NULL OR f.entity_id = _entity_id)
   ORDER BY p.due_date DESC
   LIMIT LEAST(COALESCE(_limit, 200), 500);
$function$;

CREATE OR REPLACE FUNCTION public.returns_new_return_options(_entity_id uuid)
 RETURNS TABLE(sector_id uuid, sector_name text, reporting_year integer, definition_id uuid, definition_code text, definition_name text, frequency text, obligation_id uuid, period_id uuid, period_label text, period_start date, period_end date, due_date date, period_status text, filing_id uuid, filing_reference text, filing_status text, current_version_id uuid, is_overdue boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH allowed AS (
    SELECT (public.is_super_admin(auth.uid())
            OR (public.sec_is_internal_user(auth.uid())
                AND NOT public.has_external_role(auth.uid())
                AND public.has_permission(auth.uid(),'returns_management','view')
              AND public.module_entity_in_scope(auth.uid(), _entity_id, ARRAY['returns_management']))
            OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view')) AS ok
  ),
  eligible AS (
    -- Canonical licence entitlement resolver: only sectors of licences that
    -- currently permit new regulated activity, resolved through the alias map.
    SELECT DISTINCT
      e.sector_id,
      public.sector_effective_id(e.sector_id) AS effective_sector_id,
      e.sub_sector_id
    FROM public.entity_license_entitlements(_entity_id) e
    WHERE e.is_eligible_for_new_activity
      AND e.sector_id IS NOT NULL
  ),
  obligations AS (
    SELECT o.id AS obligation_id,
           o.return_definition_id,
           o.frequency,
           r.sector_id AS rule_sector_id,
           r.sub_sector_id AS rule_sub_sector_id
      FROM public.entity_reporting_obligations o
      LEFT JOIN public.reporting_obligation_rules r ON r.id = o.source_rule_id
     WHERE o.entity_id = _entity_id
       AND o.status = 'ACTIVE'
  ),
  scoped AS (
    -- Obligations carrying a sector rule must match an eligible licensed sector.
    SELECT ob.obligation_id, ob.return_definition_id, ob.frequency,
           el.sector_id, ob.rule_sub_sector_id AS sub_sector_id
      FROM obligations ob
      JOIN eligible el
        ON public.sector_effective_id(ob.rule_sector_id) = el.effective_sector_id
     WHERE ob.rule_sector_id IS NOT NULL
    UNION ALL
    -- Legacy obligations without a sector rule are attributed to the entity's
    -- eligible licensed sector(s) so nothing currently filable disappears.
    SELECT ob.obligation_id, ob.return_definition_id, ob.frequency,
           el.sector_id, NULL::uuid
      FROM obligations ob
      CROSS JOIN eligible el
     WHERE ob.rule_sector_id IS NULL
  )
  SELECT s.sector_id,
         sec.name,
         EXTRACT(YEAR FROM p.period_end)::int,
         d.id, d.code, d.name,
         COALESCE(s.frequency, d.frequency),
         s.obligation_id,
         p.id, p.period_label, p.period_start, p.period_end, p.due_date, p.status,
         f.id, f.filing_reference, f.status,
         (SELECT v.id FROM public.return_filing_versions v
           WHERE v.return_filing_id = f.id ORDER BY v.version_number DESC LIMIT 1),
         (p.due_date < CURRENT_DATE
          AND COALESCE(f.status,'DRAFT') NOT IN ('ACCEPTED','SUBMITTED','UNDER_REVIEW')
          AND f.accepted_version_id IS NULL)
    FROM scoped s
    JOIN public.return_definitions d ON d.id = s.return_definition_id
    JOIN public.reporting_periods p ON p.entity_reporting_obligation_id = s.obligation_id
    LEFT JOIN public.sectors sec ON sec.id = s.sector_id
    LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
   WHERE (SELECT ok FROM allowed)
     AND COALESCE(p.status,'OPEN') <> 'WAIVED'
     AND public.returns_entitlement_ok(auth.uid(), _entity_id, s.sector_id, s.sub_sector_id)
   ORDER BY 3 DESC, d.name, p.period_start;
$function$;

CREATE OR REPLACE FUNCTION public.returns_entity_summary(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_obl int; v_next jsonb; v_overdue int; v_recent jsonb; v_metrics jsonb; v_corr int;
BEGIN
  IF NOT public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view') THEN
    PERFORM public.returns_require('view');
    IF NOT public.module_entity_in_scope(auth.uid(), _entity_id, ARRAY['returns_management']) THEN
      RAISE EXCEPTION 'This institution is outside your regulatory scope' USING ERRCODE='42501';
    END IF;
  END IF;

  SELECT count(*) INTO v_obl FROM public.entity_reporting_obligations
   WHERE entity_id = _entity_id AND status = 'ACTIVE';

  SELECT to_jsonb(x) INTO v_next FROM (
    SELECT d.code AS definition_code, d.name AS definition_name, p.period_label, p.due_date
      FROM public.reporting_periods p
      JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
      JOIN public.return_definitions d ON d.id = o.return_definition_id
     WHERE o.entity_id = _entity_id AND o.status = 'ACTIVE' AND p.due_date >= CURRENT_DATE
       AND NOT EXISTS (SELECT 1 FROM public.return_filings f WHERE f.reporting_period_id = p.id AND f.status = 'ACCEPTED')
     ORDER BY p.due_date ASC LIMIT 1) x;

  SELECT count(*) INTO v_overdue FROM public.reporting_periods p
    JOIN public.entity_reporting_obligations o ON o.id = p.entity_reporting_obligation_id
   WHERE o.entity_id = _entity_id AND o.status = 'ACTIVE' AND p.due_date < CURRENT_DATE
     AND NOT EXISTS (SELECT 1 FROM public.return_filings f WHERE f.reporting_period_id = p.id
                        AND (f.status IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED')
                             OR f.accepted_version_id IS NOT NULL));

  SELECT COALESCE(jsonb_agg(to_jsonb(y) ORDER BY y.period_end DESC), '[]'::jsonb) INTO v_recent FROM (
    SELECT f.id AS filing_id, f.filing_reference, f.status, f.current_version_number,
           d.code AS definition_code, d.name AS definition_name, p.period_label, p.period_end, p.due_date, f.submitted_at
      FROM public.return_filings f
      JOIN public.return_definitions d ON d.id = f.return_definition_id
      JOIN public.reporting_periods p ON p.id = f.reporting_period_id
     WHERE f.entity_id = _entity_id ORDER BY p.period_end DESC LIMIT 8) y;

  SELECT COALESCE(jsonb_agg(to_jsonb(z) ORDER BY z.code), '[]'::jsonb) INTO v_metrics FROM (
    SELECT DISTINCT ON (m.code) m.code, m.name, m.unit, mv.value_numeric, mv.availability, p.period_label, p.period_end
      FROM public.return_metric_values mv
      JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
      JOIN public.return_filing_versions v ON v.id = mv.return_filing_version_id
      JOIN public.return_filings f ON f.id = v.return_filing_id
      JOIN public.reporting_periods p ON p.id = f.reporting_period_id
     WHERE mv.entity_id = _entity_id AND f.accepted_version_id = v.id
     ORDER BY m.code, p.period_end DESC) z;

  SELECT count(*) INTO v_corr FROM public.return_filings WHERE entity_id = _entity_id AND status = 'CORRECTION_REQUESTED';

  RETURN jsonb_build_object('entity_id', _entity_id, 'active_obligations', v_obl, 'next_due', v_next,
    'overdue_count', v_overdue, 'correction_requested_count', v_corr,
    'recent_filings', v_recent, 'latest_accepted_metrics', v_metrics);
END $function$;

CREATE OR REPLACE FUNCTION public.returns_compare_filing_versions(_version_a uuid, _version_b uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE va record; vb record; v_forms jsonb := '[]'::jsonb; v_metrics jsonb; v_val jsonb; v_req jsonb;
        fr record;
BEGIN
  PERFORM public.returns_require('view');
  SELECT v.*, f.filing_reference INTO va
    FROM public.return_filing_versions v JOIN public.return_filings f ON f.id = v.return_filing_id
   WHERE v.id = _version_a;
  SELECT v.*, f.filing_reference INTO vb
    FROM public.return_filing_versions v JOIN public.return_filings f ON f.id = v.return_filing_id
   WHERE v.id = _version_b;
  IF va.id IS NULL OR vb.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;
  IF NOT public.module_entity_in_scope(auth.uid(), (SELECT f.entity_id FROM public.return_filings f WHERE f.id = va.return_filing_id), ARRAY['returns_management']) THEN
    RAISE EXCEPTION 'This return is outside your regulatory scope' USING ERRCODE='42501';
  END IF;
  IF va.return_filing_id <> vb.return_filing_id THEN RAISE EXCEPTION 'Versions belong to different filings'; END IF;

  -- form response field diffs, keyed by template
  FOR fr IN
    SELECT COALESCE(a.form_template_id, b.form_template_id) AS template_id,
           t.name AS template_name,
           a.form_version_id AS a_form_version_id, b.form_version_id AS b_form_version_id,
           a.completion_status AS a_completion, b.completion_status AS b_completion,
           ra.response_data AS a_data, rb.response_data AS b_data
      FROM (SELECT * FROM public.return_filing_form_requirements WHERE return_filing_version_id = _version_a) a
      FULL JOIN (SELECT * FROM public.return_filing_form_requirements WHERE return_filing_version_id = _version_b) b
        ON b.form_template_id = a.form_template_id
      LEFT JOIN public.form_templates t ON t.id = COALESCE(a.form_template_id, b.form_template_id)
      LEFT JOIN public.form_responses ra ON ra.id = a.form_response_id
      LEFT JOIN public.form_responses rb ON rb.id = b.form_response_id
  LOOP
    v_forms := v_forms || jsonb_build_object(
      'template_id', fr.template_id,
      'template_name', fr.template_name,
      'a_form_version_id', fr.a_form_version_id,
      'b_form_version_id', fr.b_form_version_id,
      'form_version_pinning_changed', fr.a_form_version_id IS DISTINCT FROM fr.b_form_version_id,
      'a_completion', fr.a_completion,
      'b_completion', fr.b_completion,
      'field_changes', COALESCE((
        SELECT jsonb_agg(jsonb_build_object(
                 'field', k,
                 'old_value', (fr.a_data -> k),
                 'new_value', (fr.b_data -> k),
                 'change', CASE
                   WHEN NOT (COALESCE(fr.a_data,'{}'::jsonb) ? k) THEN 'ADDED'
                   WHEN NOT (COALESCE(fr.b_data,'{}'::jsonb) ? k) THEN 'REMOVED'
                   ELSE 'CHANGED' END)
                 ORDER BY k)
          FROM (SELECT jsonb_object_keys(COALESCE(fr.a_data,'{}'::jsonb) || COALESCE(fr.b_data,'{}'::jsonb)) AS k) keys
         WHERE (fr.a_data -> k) IS DISTINCT FROM (fr.b_data -> k)
      ), '[]'::jsonb)
    );
  END LOOP;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'code', m.code, 'name', m.name, 'unit', m.unit,
           'a_value', a.value_numeric, 'b_value', b.value_numeric,
           'a_availability', a.availability, 'b_availability', b.availability,
           'delta', CASE WHEN a.value_numeric IS NOT NULL AND b.value_numeric IS NOT NULL
                         THEN b.value_numeric - a.value_numeric END,
           'changed', a.value_numeric IS DISTINCT FROM b.value_numeric
                      OR a.availability IS DISTINCT FROM b.availability) ORDER BY m.code), '[]'::jsonb)
    INTO v_metrics
    FROM public.regulatory_metrics m
    LEFT JOIN public.return_metric_values a ON a.regulatory_metric_id = m.id AND a.return_filing_version_id = _version_a
    LEFT JOIN public.return_metric_values b ON b.regulatory_metric_id = m.id AND b.return_filing_version_id = _version_b
   WHERE a.id IS NOT NULL OR b.id IS NOT NULL;

  SELECT jsonb_build_object(
    'a', COALESCE((SELECT jsonb_agg(jsonb_build_object('rule_code', rule_code, 'severity', severity,
            'message', message, 'is_blocking', is_blocking) ORDER BY rule_code)
          FROM public.return_filing_validation_results WHERE return_filing_version_id = _version_a), '[]'::jsonb),
    'b', COALESCE((SELECT jsonb_agg(jsonb_build_object('rule_code', rule_code, 'severity', severity,
            'message', message, 'is_blocking', is_blocking) ORDER BY rule_code)
          FROM public.return_filing_validation_results WHERE return_filing_version_id = _version_b), '[]'::jsonb)
  ) INTO v_val;

  SELECT COALESCE(jsonb_agg(jsonb_build_object('request_kind', request_kind, 'message', message,
           'status', status, 'response_text', response_text, 'created_at', created_at,
           'responded_at', responded_at) ORDER BY created_at), '[]'::jsonb)
    INTO v_req
    FROM public.return_filing_requests
   WHERE return_filing_version_id IN (_version_a, _version_b);

  RETURN jsonb_build_object(
    'filing_reference', va.filing_reference,
    'a', jsonb_build_object('id', va.id, 'version_number', va.version_number, 'status', va.status,
           'submitted_at', va.submitted_at, 'accepted_at', va.accepted_at, 'rejected_at', va.rejected_at,
           'rejection_reason', va.rejection_reason, 'declaration_accepted_at', va.declaration_accepted_at,
           'is_immutable', va.is_immutable),
    'b', jsonb_build_object('id', vb.id, 'version_number', vb.version_number, 'status', vb.status,
           'submitted_at', vb.submitted_at, 'accepted_at', vb.accepted_at, 'rejected_at', vb.rejected_at,
           'rejection_reason', vb.rejection_reason, 'declaration_accepted_at', vb.declaration_accepted_at,
           'is_immutable', vb.is_immutable),
    'forms', v_forms,
    'metrics', COALESCE(v_metrics, '[]'::jsonb),
    'validation', v_val,
    'requests', v_req
  );
END $function$;

CREATE OR REPLACE FUNCTION public.returns_assign_filing(_filing_id uuid, _owner_user_id uuid, _team text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before jsonb; v_after jsonb;
BEGIN
  IF NOT (public.is_super_admin(auth.uid())
          OR public.has_permission(auth.uid(),'returns_management','review')) THEN
    RAISE EXCEPTION 'Not authorised to assign return filings' USING ERRCODE = '42501';
  END IF;
  SELECT jsonb_build_object('assigned_reviewer_id', assigned_reviewer_id, 'assigned_team', assigned_team)
    INTO v_before FROM public.return_filings WHERE id = _filing_id;
  IF v_before IS NULL THEN RAISE EXCEPTION 'Filing not found'; END IF;
  IF NOT public.module_entity_in_scope(auth.uid(), (SELECT f.entity_id FROM public.return_filings f WHERE f.id = _filing_id), ARRAY['returns_management']) THEN
    RAISE EXCEPTION 'This return is outside your regulatory scope' USING ERRCODE='42501';
  END IF;
  IF _owner_user_id IS NOT NULL AND NOT (public.is_internal_staff(_owner_user_id)
       AND public.module_entity_in_scope(_owner_user_id, (SELECT f.entity_id FROM public.return_filings f WHERE f.id = _filing_id), ARRAY['returns_management'])) THEN
    RAISE EXCEPTION 'The chosen officer is not responsible for this institution' USING ERRCODE='42501';
  END IF;

  UPDATE public.return_filings
     SET assigned_reviewer_id = _owner_user_id,
         assigned_team = _team,
         assigned_at = now(),
         assigned_by = auth.uid(),
         updated_at = now()
   WHERE id = _filing_id;

  v_after := jsonb_build_object('assigned_reviewer_id', _owner_user_id, 'assigned_team', _team);
  PERFORM public.log_compliance_audit('UPDATE'::compliance_audit_action, 'return_filing',
    _filing_id::text, v_before, v_after, 'Return filing ownership assignment');
  RETURN v_after;
END $function$;

CREATE OR REPLACE FUNCTION public.returns_rebase_filing_currency(_filing_id uuid, _reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); f record; v_res jsonb; v_old text;
BEGIN
  IF _reason IS NULL OR length(btrim(_reason)) < 10 THEN
    RAISE EXCEPTION 'RETURN_CURRENCY_REBASE_REASON_REQUIRED' USING ERRCODE='22023';
  END IF;
  SELECT fi.*, p.period_end INTO f
    FROM public.return_filings fi JOIN public.reporting_periods p ON p.id = fi.reporting_period_id
   WHERE fi.id = _filing_id FOR UPDATE OF fi;
  IF f.id IS NULL THEN RAISE EXCEPTION 'RETURN_FILING_NOT_FOUND' USING ERRCODE='P0002'; END IF;
  IF NOT (public.is_super_admin(v_uid)
          OR public.has_permission(v_uid,'returns_management','edit')
          OR public.has_permission(v_uid,'licensee_management','edit')) THEN
    RAISE EXCEPTION 'RETURN_CURRENCY_REBASE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF NOT public.module_entity_in_scope(v_uid, f.entity_id, ARRAY['returns_management','licensee_management']) THEN
    RAISE EXCEPTION 'This return is outside your regulatory scope' USING ERRCODE='42501';
  END IF;
  IF f.status <> 'DRAFT' THEN
    RAISE EXCEPTION 'RETURN_CURRENCY_REBASE_ONLY_DRAFT' USING ERRCODE='42501';
  END IF;
  v_old := f.reporting_currency;
  v_res := public.entity_reporting_currency_resolve(f.entity_id, f.period_end, f.return_definition_id, NULL);
  UPDATE public.return_filings
     SET reporting_currency = v_res->>'currency',
         currency_source = v_res->>'source',
         entity_currency_profile_id = NULLIF(v_res->>'entity_currency_profile_id','')::uuid,
         currency_as_of = f.period_end,
         monetary_config_id = NULLIF(v_res->>'monetary_config_id','')::uuid,
         regulator_id = NULLIF(v_res->>'regulator_id','')::uuid,
         regulator_source = v_res->>'regulator_source',
         currency_snapshot_at = now()
   WHERE id = _filing_id;
  PERFORM public.create_audit_log('return_filing', _filing_id, 'CURRENCY_REBASED',
    jsonb_build_object('from', v_old, 'to', v_res->>'currency', 'reason', btrim(_reason)));
  RETURN v_res || jsonb_build_object('previous_currency', v_old);
END $function$;

CREATE OR REPLACE FUNCTION public.returns_snapshot_filing_currency(_filing_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE f record; v_res jsonb; v_at date;
BEGIN
  SELECT fi.id, fi.status, fi.reporting_currency, fi.entity_id, fi.return_definition_id,
         p.period_end, p.period_start
    INTO f
    FROM public.return_filings fi
    JOIN public.reporting_periods p ON p.id = fi.reporting_period_id
   WHERE fi.id = _filing_id;
  IF f.id IS NULL THEN RAISE EXCEPTION 'RETURN_FILING_NOT_FOUND' USING ERRCODE='P0002'; END IF;
  IF auth.uid() IS NOT NULL AND NOT public.can_read_entity_returns(auth.uid(), f.entity_id) THEN
    RAISE EXCEPTION 'This return is outside your regulatory scope' USING ERRCODE='42501';
  END IF;
  IF f.reporting_currency IS NOT NULL THEN
    RETURN jsonb_build_object('ok', true, 'already_snapshotted', true, 'currency', f.reporting_currency);
  END IF;
  v_at := f.period_end;
  v_res := public.entity_reporting_currency_resolve(f.entity_id, v_at, f.return_definition_id, NULL);
  UPDATE public.return_filings
     SET reporting_currency = v_res->>'currency',
         currency_source = v_res->>'source',
         entity_currency_profile_id = NULLIF(v_res->>'entity_currency_profile_id','')::uuid,
         currency_as_of = v_at,
         monetary_config_id = NULLIF(v_res->>'monetary_config_id','')::uuid,
         regulator_id = NULLIF(v_res->>'regulator_id','')::uuid,
         regulator_source = v_res->>'regulator_source',
         currency_snapshot_at = now()
   WHERE id = _filing_id;
  PERFORM public.create_audit_log('return_filing', _filing_id, 'CURRENCY_SNAPSHOT', v_res);
  RETURN v_res || jsonb_build_object('already_snapshotted', false);
END $function$;

CREATE OR REPLACE FUNCTION public.evaluate_stress_indicators_for_filing(_return_filing_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  ent_id uuid;
  ent_sector uuid;
  ent_sub uuid;
  v_version_id uuid;
  new_events jsonb := '[]'::jsonb;
  updated_events jsonb := '[]'::jsonb;
  ind RECORD;
  fact RECORD;
  match boolean;
  ins_id uuid;
  was_new boolean;
BEGIN
  IF NOT (public.is_super_admin(auth.uid())
          OR public.has_permission(auth.uid(), 'prudential_supervision', 'edit')) THEN
    RAISE EXCEPTION 'not authorised to evaluate stress indicators';
  END IF;

  SELECT w.entity_id, COALESCE(w.accepted_version_id, w.current_version_id)
    INTO ent_id, v_version_id
    FROM public.v_return_filing_workflow_state w
   WHERE w.filing_id = _return_filing_id
     AND w.status <> 'WITHDRAWN';

  IF ent_id IS NULL OR v_version_id IS NULL THEN
    RETURN jsonb_build_object('new_events','[]'::jsonb,'updated_events','[]'::jsonb);
  END IF;

  IF NOT public.supervision_entity_in_scope(auth.uid(), ent_id, 'PRUDENTIAL') THEN
    RAISE EXCEPTION 'This institution is outside your regulatory scope' USING ERRCODE='42501';
  END IF;

  SELECT l.sector_id, l.sub_sector_id INTO ent_sector, ent_sub
    FROM public.licensees l WHERE l.id = ent_id;

  FOR ind IN
    SELECT * FROM public.prudential_stress_indicators
    WHERE is_active = true
      AND (sector_id IS NULL OR sector_id = ent_sector)
      AND (sub_sector_id IS NULL OR sub_sector_id = ent_sub)
  LOOP
    FOR fact IN
      SELECT mv.value_numeric AS value
        FROM public.return_metric_values mv
        JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
       WHERE mv.return_filing_version_id = v_version_id
         AND mv.value_numeric IS NOT NULL
         AND upper(m.code) = upper(ind.metric_key)
    LOOP
      match := CASE ind.direction
        WHEN 'gt'  THEN fact.value >  ind.threshold_value
        WHEN 'gte' THEN fact.value >= ind.threshold_value
        WHEN 'lt'  THEN fact.value <  ind.threshold_value
        WHEN 'lte' THEN fact.value <= ind.threshold_value
        WHEN 'eq'  THEN fact.value =  ind.threshold_value
        ELSE false END;
      IF match THEN
        WITH up AS (
          INSERT INTO public.prudential_stress_events
            (indicator_id, entity_id, return_filing_id, return_filing_version_id, observed_value)
          VALUES (ind.id, ent_id, _return_filing_id, v_version_id, fact.value)
          ON CONFLICT (indicator_id, return_filing_id) WHERE return_filing_id IS NOT NULL
          DO UPDATE SET observed_value = EXCLUDED.observed_value,
                        return_filing_version_id = EXCLUDED.return_filing_version_id
          RETURNING id, (xmax = 0) AS inserted
        )
        SELECT id, inserted INTO ins_id, was_new FROM up;
        IF was_new THEN
          new_events := new_events || jsonb_build_object(
            'event_id', ins_id, 'indicator_id', ind.id, 'metric_key', ind.metric_key,
            'label', ind.label, 'severity', ind.severity, 'observed_value', fact.value,
            'threshold_value', ind.threshold_value, 'direction', ind.direction,
            'escalate', ind.escalate, 'entity_id', ent_id,
            'return_filing_id', _return_filing_id, 'return_filing_version_id', v_version_id
          );
        ELSE
          updated_events := updated_events || jsonb_build_object(
            'event_id', ins_id, 'indicator_id', ind.id, 'metric_key', ind.metric_key,
            'label', ind.label, 'severity', ind.severity, 'observed_value', fact.value,
            'threshold_value', ind.threshold_value, 'direction', ind.direction,
            'escalate', ind.escalate, 'entity_id', ent_id,
            'return_filing_id', _return_filing_id, 'return_filing_version_id', v_version_id
          );
        END IF;
      END IF;
    END LOOP;
  END LOOP;

  RETURN jsonb_build_object('new_events', new_events, 'updated_events', updated_events);
END;
$function$;

CREATE OR REPLACE FUNCTION public.returns_validate_filing(_version_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v record; v_errors int; v_warnings int; v_rows int; v_uid uuid := auth.uid();
BEGIN
  SELECT v2.id, v2.status, v2.return_filing_id, f.entity_id INTO v
    FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;

  -- Sealed versions are never recalculated: return what is on record.
  IF v.status NOT IN ('DRAFT','CORRECTION_REQUESTED') THEN
    IF NOT public.returns_can_view_filing_scope(v.entity_id) THEN
      RAISE EXCEPTION 'Not authorised to view this filing' USING ERRCODE = '42501';
    END IF;
    SELECT count(*) FILTER (WHERE severity = 'ERROR'), count(*) FILTER (WHERE severity = 'WARNING'), count(*)
      INTO v_errors, v_warnings, v_rows
      FROM public.return_filing_validation_results WHERE return_filing_version_id = _version_id;
    RETURN jsonb_build_object('errors', v_errors, 'warnings', v_warnings,
                              'can_submit', v_errors = 0,
                              'sealed', true, 'results_on_record', v_rows > 0);
  END IF;

  -- Unsealed versions: only someone who may file, prepare or review this institution's return.
  IF NOT (public.is_super_admin(v_uid)
          OR public.returns_can_file(v.entity_id)
          OR public.returns_can_prepare(v.entity_id)
          OR (public.sec_is_internal_user(v_uid)
              AND NOT public.has_external_role(v_uid)
              AND public.has_permission(v_uid,'returns_management','review')
              AND public.module_entity_in_scope(v_uid, v.entity_id, ARRAY['returns_management']))) THEN
    RAISE EXCEPTION 'Not authorised to validate this filing' USING ERRCODE = '42501';
  END IF;

  DELETE FROM public.return_filing_validation_results WHERE return_filing_version_id = _version_id;

  -- Owner decision 2026-12-22: a return with no form attached is never submitted.
  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope, message, is_blocking)
  SELECT v.return_filing_id, _version_id, 'ERROR', 'NO_FORM_ATTACHED', 'FILING',
         'This return has no form attached, so it cannot be submitted. Please contact the regulator.', true
   WHERE NOT EXISTS (SELECT 1 FROM public.return_filing_form_requirements r
                      WHERE r.return_filing_version_id = _version_id);

  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope,
    form_template_id, message, is_blocking)
  SELECT v.return_filing_id, _version_id, 'ERROR', 'REQUIRED_FORM_INCOMPLETE', 'FORM',
         r.form_template_id,
         'A required part of this return has not been completed: ' || COALESCE(t.name, 'form'), true
    FROM public.return_filing_form_requirements r
    LEFT JOIN public.form_templates t ON t.id = r.form_template_id
   WHERE r.return_filing_version_id = _version_id
     AND r.is_required AND (r.form_response_id IS NULL OR r.completion_status <> 'COMPLETED');

  -- Mandatory fields of a required form must hold an answer (hidden conditional
  -- fields are not counted; same rules as the screen via form_missing_required_items).
  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope,
    form_template_id, message, is_blocking)
  SELECT v.return_filing_id, _version_id, 'ERROR', 'REQUIRED_FIELD_MISSING', 'FORM',
         m.form_template_id,
         'Mandatory fields are blank in ' || COALESCE(m.template_name, 'form') || ': '
           || (SELECT string_agg(x.value->>'label', ', ' ORDER BY x.ord)
                 FROM jsonb_array_elements(m.missing) WITH ORDINALITY AS x(value, ord) WHERE x.ord <= 5)
           || CASE WHEN jsonb_array_length(m.missing) > 5
                   THEN ' and ' || (jsonb_array_length(m.missing) - 5)::text || ' more' ELSE '' END,
         true
    FROM (
      SELECT r.form_template_id, t.name AS template_name,
             public.form_missing_required_items(fv.schema_snapshot, resp.response_data)->'missing' AS missing
        FROM public.return_filing_form_requirements r
        JOIN public.form_responses resp ON resp.id = r.form_response_id
        JOIN public.form_versions fv ON fv.id = r.form_version_id
        LEFT JOIN public.form_templates t ON t.id = r.form_template_id
       WHERE r.return_filing_version_id = _version_id AND r.is_required
    ) m
   WHERE jsonb_typeof(m.missing) = 'array' AND jsonb_array_length(m.missing) > 0;

  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope,
    form_template_id, message, is_blocking)
  SELECT v.return_filing_id, _version_id, 'ERROR', 'DECLARATION_DATE_PAST', 'FORM',
         r.form_template_id,
         'Declaration date cannot be in the past: ' || COALESCE(t.name, 'form'), true
    FROM public.return_filing_form_requirements r
    JOIN public.form_responses resp ON resp.id = r.form_response_id
    LEFT JOIN public.form_templates t ON t.id = r.form_template_id
   WHERE r.return_filing_version_id = _version_id
     AND public.declaration_date_answer_error(resp.version_id, resp.response_data) IS NOT NULL;

  -- Configured financial rules (e.g. balance sheet accounting equation)
  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope,
    form_template_id, message, is_blocking)
  SELECT v.return_filing_id, _version_id, e.severity, e.rule_code, 'FORM',
         e.form_template_id,
         replace(replace(replace(e.message_template,
           '{lhs}', to_char(e.lhs, 'FM999,999,999,999,990.00')),
           '{rhs}', to_char(e.rhs, 'FM999,999,999,999,990.00')),
           '{diff}', to_char(abs(e.lhs - e.rhs), 'FM999,999,999,999,990.00')),
         e.is_blocking
    FROM (
      SELECT rule.rule_code, rule.severity, rule.is_blocking, rule.message_template,
             r.form_template_id,
             COALESCE(public.returns_parse_numeric(resp.response_data->>rule.lhs_field), 0) AS lhs,
             COALESCE((
               SELECT sum(COALESCE(public.returns_parse_numeric(resp.response_data->>fk), 0))
                 FROM unnest(rule.rhs_fields) AS fk
             ), 0) AS rhs,
             rule.tolerance
        FROM public.return_filing_form_requirements r
        JOIN public.return_form_validation_rules rule
          ON rule.form_template_id = r.form_template_id AND rule.is_active
        JOIN public.form_responses resp ON resp.id = r.form_response_id
       WHERE r.return_filing_version_id = _version_id
    ) e
   WHERE abs(e.lhs - e.rhs) > e.tolerance;

  INSERT INTO public.return_filing_validation_results(
    return_filing_id, return_filing_version_id, severity, rule_code, scope,
    regulatory_metric_id, message, is_blocking)
  SELECT v.return_filing_id, _version_id, 'WARNING', 'METRIC_NOT_AVAILABLE', 'METRIC',
         mv.regulatory_metric_id,
         'A measurement could not be determined for this period: ' || m.name, false
    FROM public.return_metric_values mv
    JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
   WHERE mv.return_filing_version_id = _version_id AND mv.availability <> 'AVAILABLE';

  SELECT count(*) FILTER (WHERE severity = 'ERROR'), count(*) FILTER (WHERE severity = 'WARNING')
    INTO v_errors, v_warnings
    FROM public.return_filing_validation_results WHERE return_filing_version_id = _version_id;

  RETURN jsonb_build_object('errors', v_errors, 'warnings', v_warnings,
                            'can_submit', v_errors = 0,
                            'sealed', false, 'results_on_record', true);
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
  IF NOT public.module_entity_in_scope(auth.uid(), _entity_id, ARRAY['returns_management']) THEN
    RAISE EXCEPTION 'This institution is outside your regulatory scope' USING ERRCODE='42501';
  END IF;
  v := public.returns_derive_entity_obligations_internal(_entity_id, auth.uid(), NULL);
  RETURN v - 'obligation_ids';
END $function$;

CREATE OR REPLACE FUNCTION public.returns_generate_periods(_obligation_id uuid, _through date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.returns_require('manage_config');
  IF NOT public.module_entity_in_scope(auth.uid(), (SELECT o.entity_id FROM public.entity_reporting_obligations o WHERE o.id = _obligation_id), ARRAY['returns_management']) THEN
    RAISE EXCEPTION 'This institution is outside your regulatory scope' USING ERRCODE='42501';
  END IF;
  RETURN public.returns_generate_periods_internal(_obligation_id, _through, NULL);
END $function$;

CREATE OR REPLACE FUNCTION public.prudential_sector_risk(_lookback_days integer DEFAULT 365)
 RETURNS TABLE(sector_id uuid, sector_name text, entity_count integer, ratio_breaches integer, severe_ewi integer, adverse_assessments integer, group_risk_signals integer, open_actions integer, evidence_count integer, score numeric, band text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _since timestamptz := now() - make_interval(days => GREATEST(COALESCE(_lookback_days, 365), 1));
BEGIN
  IF auth.uid() IS NULL
     OR NOT public.user_has_permission(auth.uid(), 'prudential_supervision', 'view') THEN
    RAISE EXCEPTION 'insufficient_privilege: prudential_supervision.view required'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  WITH ent AS (
    SELECT l.id, l.sector_id
    FROM public.licensees l
    WHERE l.sector_id IS NOT NULL
      AND ((SELECT public.case_scope_open(auth.uid())) OR l.id = ANY ((SELECT public.module_entity_ids(auth.uid(), ARRAY['prudential_supervision']))::uuid[]))
  ),
  breaches AS (
    SELECT e.sector_id, count(*)::int AS n
    FROM public.return_threshold_breaches b
    JOIN public.returns_filed rf ON rf.id = b.return_id
    JOIN ent e ON e.id = rf.entity_id
    WHERE b.detected_at >= _since
      AND b.acknowledged_at IS NULL
      AND (lower(COALESCE(b.level, '')) IN ('breach', 'critical', 'high')
           OR lower(COALESCE(b.risk_level, '')) IN ('high', 'critical'))
    GROUP BY e.sector_id
  ),
  ewi AS (
    SELECT e.sector_id, count(*)::int AS n
    FROM public.prudential_ewi_alerts a
    JOIN ent e ON e.id = a.entity_id
    WHERE a.executed_at >= _since
      AND lower(COALESCE(a.severity, '')) IN ('high', 'critical')
      AND lower(COALESCE(a.status, '')) NOT IN ('closed', 'resolved', 'dismissed', 'cancelled', 'false_positive')
    GROUP BY e.sector_id
  ),
  -- Fix 8: institutions whose current risk-of-record rating is adverse (4 or 5).
  assess AS (
    SELECT e.sector_id, count(*)::int AS n
    FROM public.prudential_risk_of_record pa
    JOIN ent e ON e.id = pa.entity_id
    WHERE pa.is_current
      AND (btrim(COALESCE(pa.overall_rating, '')) ~ '^[45]'
           OR upper(COALESCE(pa.overall_rating, '')) IN ('HIGH', 'CRITICAL', 'ADVERSE', 'UNSATISFACTORY'))
    GROUP BY e.sector_id
  ),
  grp AS (
    SELECT DISTINCT e.sector_id, gm.group_id, gs.band
    FROM public.group_risk_scores gs
    JOIN public.financial_group_members gm ON gm.group_id = gs.group_id
    JOIN ent e ON e.id = gm.licensee_id
    WHERE gs.is_current
      AND lower(COALESCE(gs.band, '')) IN ('high', 'critical')
      AND (gm.end_date IS NULL OR gm.end_date >= current_date)
  ),
  grp_agg AS (
    SELECT g.sector_id, count(*)::int AS n FROM grp g GROUP BY g.sector_id
  ),
  acts AS (
    SELECT e.sector_id, count(*)::int AS n
    FROM public.prudential_actions pact
    JOIN ent e ON e.id = pact.entity_id
    WHERE lower(COALESCE(pact.severity, '')) IN ('high', 'critical')
      AND lower(COALESCE(pact.status, '')) NOT IN ('closed', 'cancelled', 'completed', 'withdrawn')
    GROUP BY e.sector_id
  ),
  base AS (
    SELECT s.id AS sector_id,
           s.name AS sector_name,
           (SELECT count(*) FROM ent e WHERE e.sector_id = s.id)::int AS entity_count,
           COALESCE(breaches.n, 0) AS ratio_breaches,
           COALESCE(ewi.n, 0) AS severe_ewi,
           COALESCE(assess.n, 0) AS adverse_assessments,
           COALESCE(grp_agg.n, 0) AS group_risk_signals,
           COALESCE(acts.n, 0) AS open_actions
    FROM public.sectors s
    LEFT JOIN breaches ON breaches.sector_id = s.id
    LEFT JOIN ewi ON ewi.sector_id = s.id
    LEFT JOIN assess ON assess.sector_id = s.id
    LEFT JOIN grp_agg ON grp_agg.sector_id = s.id
    LEFT JOIN acts ON acts.sector_id = s.id
  ),
  scored AS (
    SELECT b.*,
           (b.ratio_breaches + b.severe_ewi + b.adverse_assessments
            + b.group_risk_signals + b.open_actions) AS evidence_count,
           (b.ratio_breaches * 3 + b.severe_ewi * 4 + b.adverse_assessments * 5
            + b.group_risk_signals * 3 + b.open_actions * 2)::numeric AS weighted
    FROM base b
  )
  SELECT sc.sector_id,
         sc.sector_name,
         sc.entity_count,
         sc.ratio_breaches,
         sc.severe_ewi,
         sc.adverse_assessments,
         sc.group_risk_signals,
         sc.open_actions,
         sc.evidence_count,
         CASE WHEN sc.evidence_count = 0 THEN NULL
              ELSE round(sc.weighted / GREATEST(sc.entity_count, 1), 2) END AS score,
         CASE
           WHEN sc.evidence_count = 0 THEN 'INSUFFICIENT_DATA'
           WHEN sc.weighted / GREATEST(sc.entity_count, 1) >= 8 THEN 'CRITICAL'
           WHEN sc.weighted / GREATEST(sc.entity_count, 1) >= 4 THEN 'HIGH'
           WHEN sc.weighted / GREATEST(sc.entity_count, 1) >= 1.5 THEN 'MEDIUM'
           ELSE 'LOW'
         END AS band
  FROM scored sc
  ORDER BY (sc.evidence_count = 0), sc.weighted / GREATEST(sc.entity_count, 1) DESC, sc.sector_name;
END;
$function$;

CREATE OR REPLACE FUNCTION public.prudential_sector_risk_distribution()
 RETURNS TABLE(sector_id uuid, sector_name text, entity_count bigint, breach_count bigint)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT s.id, s.name,
         COUNT(DISTINCT l.id) AS entity_count,
         COUNT(b.id) AS breach_count
  FROM public.sectors s
  LEFT JOIN public.licensees l ON l.sector_id = s.id
       AND ((SELECT public.is_super_admin(auth.uid())) OR ((SELECT public.has_permission(auth.uid(), 'prudential_supervision', 'view'))
            AND l.id = ANY ((SELECT public.module_entity_ids(auth.uid(), ARRAY['prudential_supervision']))::uuid[])))
  LEFT JOIN public.returns_filed rf ON rf.entity_id = l.id
  LEFT JOIN public.return_threshold_breaches b ON b.return_id = rf.id
  GROUP BY s.id, s.name
  ORDER BY s.name;
$function$;

REVOKE EXECUTE ON FUNCTION public.returns_obligation_scope(uuid) FROM PUBLIC, anon, authenticated;


-- Older returns: one check for every command that takes a return.
CREATE FUNCTION public.return_filed_require(_return_id uuid) RETURNS void
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
BEGIN
  IF auth.uid() IS NULL THEN
    IF public.is_trusted_service_request() THEN RETURN; END IF;
    RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501';
  END IF;
  IF EXISTS (SELECT 1 FROM public.returns_filed r WHERE r.id = _return_id)
     AND NOT public.can_read_return_filed(auth.uid(), _return_id) THEN
    RAISE EXCEPTION 'This return is outside your regulatory scope' USING ERRCODE='42501';
  END IF;
END $f$;
REVOKE ALL ON FUNCTION public.return_filed_require(uuid) FROM PUBLIC, anon, authenticated;


CREATE OR REPLACE FUNCTION public.start_return_workflow(_return_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_workflow_id uuid;
  v_first_step uuid;
  v_instance_id uuid;
  v_existing_instance uuid;
  v_existing_step uuid;
  v_existing_status text;
  v_ret record;
BEGIN
  PERFORM public.return_filed_require(_return_id);
  SELECT id, workflow_id, current_step_id, workflow_status
    INTO v_ret
    FROM public.returns_filed
   WHERE id = _return_id
   FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Return not found','code','NOT_FOUND','http',404);
  END IF;

  SELECT id, current_step_id, status
    INTO v_existing_instance, v_existing_step, v_existing_status
    FROM public.workflow_instances
   WHERE entity_id = _return_id
     AND entity_type = 'return'
     AND status IN ('active','paused')
   ORDER BY created_at DESC
   LIMIT 1;

  IF v_existing_instance IS NOT NULL THEN
    SELECT workflow_id INTO v_workflow_id FROM public.workflow_instances WHERE id = v_existing_instance;
    UPDATE public.returns_filed
       SET current_step_id = COALESCE(v_existing_step, current_step_id),
           workflow_id = COALESCE(v_workflow_id, workflow_id),
           updated_at = now()
     WHERE id = _return_id;

    RETURN jsonb_build_object(
      'success', true,
      'reused', true,
      'instance_id', v_existing_instance,
      'workflow_id', v_workflow_id,
      'step_id', v_existing_step,
      'http', 200
    );
  END IF;

  -- Prefer the cached workflow_id on the row, but fall back to the dynamic
  -- routing resolver so returns whose workflow_id was never persisted still
  -- start correctly.
  v_workflow_id := v_ret.workflow_id;
  IF v_workflow_id IS NULL THEN
    v_workflow_id := public.resolve_return_workflow(_return_id);
  END IF;

  IF v_workflow_id IS NULL THEN
    RETURN jsonb_build_object('success', true, 'no_workflow', true, 'http', 200);
  END IF;

  SELECT id INTO v_first_step
    FROM public.approval_steps
   WHERE workflow_id = v_workflow_id
   ORDER BY step_order ASC
   LIMIT 1;

  IF v_first_step IS NULL THEN
    RETURN jsonb_build_object('error','Workflow has no steps','code','NO_STEPS','http',422);
  END IF;

  INSERT INTO public.workflow_instances (workflow_id, entity_type, entity_id, current_step_id, status, started_at)
  VALUES (v_workflow_id, 'return', _return_id, v_first_step, 'active', now())
  RETURNING id INTO v_instance_id;

  UPDATE public.returns_filed
     SET current_step_id = v_first_step,
         workflow_id = v_workflow_id,
         updated_at = now()
   WHERE id = _return_id;

  INSERT INTO public.return_audit_log
    (return_id, action, previous_status, new_status, comments, performed_by,
     previous_step_id, new_step_id, actor_role, metadata, event_key, source)
  VALUES
    (_return_id, 'workflow_started', v_ret.workflow_status::text, v_ret.workflow_status::text,
     'Workflow started', NULL, v_ret.current_step_id, v_first_step, NULL,
     jsonb_build_object('workflow_id', v_workflow_id, 'instance_id', v_instance_id),
     'return.workflow_started', 'rpc:start_return_workflow'),
    (_return_id, 'workflow_step_assigned', v_ret.workflow_status::text, v_ret.workflow_status::text,
     'Initial workflow step assigned', NULL, v_ret.current_step_id, v_first_step, NULL,
     jsonb_build_object('workflow_id', v_workflow_id, 'instance_id', v_instance_id, 'step_id', v_first_step),
     'return.workflow_step_assigned', 'rpc:start_return_workflow');

  RETURN jsonb_build_object(
    'success', true,
    'reused', false,
    'instance_id', v_instance_id,
    'workflow_id', v_workflow_id,
    'step_id', v_first_step,
    'http', 200
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.evaluate_return_validations(_return_id uuid, _form_data jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_cfg uuid; v_rules jsonb;
BEGIN
  PERFORM public.return_filed_require(_return_id);
  SELECT rf.return_configuration_id INTO v_cfg FROM public.returns_filed rf WHERE rf.id = _return_id;
  IF v_cfg IS NULL THEN
    RETURN jsonb_build_object('return_id', _return_id, 'rules', '[]'::jsonb, 'form_data', COALESCE(_form_data,'{}'::jsonb));
  END IF;
  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.severity DESC, r.name), '[]'::jsonb)
  INTO v_rules FROM public.return_validation_rules r
  WHERE r.return_config_id = v_cfg AND r.is_active = true;
  RETURN jsonb_build_object('return_id', _return_id, 'return_config_id', v_cfg, 'rules', v_rules, 'form_data', COALESCE(_form_data,'{}'::jsonb));
END; $function$;

CREATE OR REPLACE FUNCTION public.recompute_return_ratios(_return_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_cfg uuid; v_ratios jsonb; v_data jsonb;
BEGIN
  PERFORM public.return_filed_require(_return_id);
  SELECT rf.return_configuration_id INTO v_cfg FROM public.returns_filed rf WHERE rf.id = _return_id;
  SELECT COALESCE(jsonb_object_agg(g.form_id::text, g.fields), '{}'::jsonb)
  INTO v_data
  FROM (
    SELECT rfd.form_id, jsonb_object_agg(rfd.field_name, to_jsonb(rfd.field_value)) AS fields
    FROM public.return_form_data rfd
    WHERE rfd.return_id = _return_id AND rfd.field_name IS NOT NULL
    GROUP BY rfd.form_id
  ) g;
  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.label), '[]'::jsonb)
  INTO v_ratios FROM public.prudential_ratios r WHERE r.return_config_id = v_cfg AND r.is_active = true;
  RETURN jsonb_build_object('return_id', _return_id, 'return_config_id', v_cfg, 'ratios', v_ratios, 'form_data', v_data);
END; $function$;

CREATE OR REPLACE FUNCTION public.resolve_return_workflow(_return_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_sector uuid;
  v_sub uuid;
  v_regulator uuid;
  v_workflow_id uuid;
BEGIN
  PERFORM public.return_filed_require(_return_id);
  SELECT rf.sector_id,
         COALESCE(rf.subsector_id, rcs.subsector_id, rcn.sub_sector_id),
         COALESCE(s.regulator_id, s2.regulator_id, rcn.regulator_id)
    INTO v_sector, v_sub, v_regulator
    FROM public.returns_filed rf
    LEFT JOIN public.return_configs rcs ON rcs.id = rf.return_configuration_id
    LEFT JOIN public.return_configurations rcn ON rcn.id = rf.return_configuration_id
    LEFT JOIN public.sectors s ON s.id = rf.sector_id
    LEFT JOIN public.sectors s2 ON s2.id = rcs.sector_id
   WHERE rf.id = _return_id;

  IF v_sector IS NULL THEN
    v_sector := (SELECT rcs.sector_id FROM public.returns_filed rf
                   LEFT JOIN public.return_configs rcs ON rcs.id = rf.return_configuration_id
                  WHERE rf.id = _return_id);
  END IF;

  -- A workflow's scoped column matches when it's NULL (covers everything below
  -- it) OR equal to the return's value. When the return itself has no value
  -- for a given scope (v_* IS NULL), we accept any workflow at that scope
  -- level rather than refusing to route — the admin's scoping intent still
  -- wins via the ORDER BY below (most-specific match first).
  SELECT id INTO v_workflow_id
    FROM public.approval_workflows
   WHERE entity_type IN ('return', 'compliance')
     AND is_active = true
     AND (regulator_id IS NULL OR v_regulator IS NULL OR regulator_id = v_regulator)
     AND (sector_id IS NULL OR v_sector IS NULL OR sector_id = v_sector)
     AND (sub_sector_id IS NULL OR v_sub IS NULL OR sub_sector_id = v_sub)
     AND category_id IS NULL
   ORDER BY (sub_sector_id IS NOT NULL AND sub_sector_id = v_sub)::int DESC,
            (sector_id IS NOT NULL AND sector_id = v_sector)::int DESC,
            (regulator_id IS NOT NULL AND regulator_id = v_regulator)::int DESC,
            created_at ASC
   LIMIT 1;

  RETURN v_workflow_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.log_validation_run(_return_id uuid, _results jsonb, _context text DEFAULT 'submit'::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _batch uuid := gen_random_uuid(); _r jsonb;
BEGIN
  PERFORM public.return_filed_require(_return_id);
  FOR _r IN SELECT jsonb_array_elements(_results) LOOP
    INSERT INTO public.return_validation_run_log(batch_id, return_id, rule_id, rule_version, rule_name, severity, passed, message, context, executed_by)
    VALUES (_batch, _return_id, NULLIF(_r->>'rule_id','')::uuid, NULLIF(_r->>'rule_version','')::int,
            _r->>'rule_name', COALESCE(_r->>'severity','error'), COALESCE((_r->>'passed')::boolean, false),
            _r->>'message', _context, auth.uid());
  END LOOP;
  UPDATE public.returns_filed SET latest_validation_batch_id = _batch WHERE id = _return_id;
  PERFORM public.log_compliance_audit('UPDATE','returns_filed', _return_id::text, NULL,
    jsonb_build_object('batch_id',_batch,'count',jsonb_array_length(_results)),
    'Validation executed', NULL, NULL, jsonb_build_object('event','RETURN_VALIDATED','context',_context));
  RETURN _batch;
END $function$;

CREATE OR REPLACE FUNCTION public.import_return_form_data(_return_id uuid, _strategy text, _rows jsonb)
 RETURNS TABLE(values_written integer, forms_touched uuid[])
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_row JSONB;
  v_form_id UUID;
  v_version_id UUID;
  v_field_id TEXT;
  v_field_name TEXT;
  v_field_value TEXT;
  v_existing TEXT;
  v_written INT := 0;
  v_forms UUID[] := '{}';
  v_authorized BOOLEAN;
BEGIN
  PERFORM public.return_filed_require(_return_id);
  IF _strategy NOT IN ('replace','fill_blanks') THEN
    RAISE EXCEPTION 'invalid strategy %', _strategy USING ERRCODE = '22023';
  END IF;

  SELECT EXISTS(
    SELECT 1 FROM public.returns_filed r
    LEFT JOIN public.profiles p ON p.id = auth.uid()
    WHERE r.id = _return_id
      AND (
        (p.licensee_id IS NOT NULL
          AND (p.licensee_id = r.entity_id OR p.licensee_id = r.on_behalf_of_licensee_id))
        OR r.entity_id IN (SELECT ppoc_mapped_licensee_ids(auth.uid()))
        OR r.on_behalf_of_licensee_id IN (SELECT ppoc_mapped_licensee_ids(auth.uid()))
        OR public.external_can_access_return_filed(auth.uid(), r.id, 'can_submit_returns')
        OR has_role(auth.uid(), 'admin'::app_role)
        OR has_role(auth.uid(), 'super_admin'::app_role)
      )
  ) INTO v_authorized;

  IF NOT v_authorized THEN
    RAISE EXCEPTION 'not authorized to import into this return' USING ERRCODE = '42501';
  END IF;

  FOR v_row IN SELECT * FROM jsonb_array_elements(_rows)
  LOOP
    v_form_id := (v_row->>'form_id')::UUID;
    v_version_id := NULLIF(v_row->>'form_version_id','')::UUID;
    v_field_id := v_row->>'field_id';
    v_field_name := v_row->>'field_name';
    v_field_value := v_row->>'field_value';

    IF v_form_id IS NULL OR v_field_id IS NULL OR v_field_name IS NULL THEN
      CONTINUE;
    END IF;

    IF _strategy = 'fill_blanks' THEN
      SELECT field_value INTO v_existing
      FROM public.return_form_data
      WHERE return_id = _return_id AND form_id = v_form_id AND field_id = v_field_id;
      IF v_existing IS NOT NULL AND v_existing <> '' THEN
        CONTINUE;
      END IF;
    END IF;

    INSERT INTO public.return_form_data
      (return_id, form_id, field_id, field_name, field_value, form_version_id)
    VALUES
      (_return_id, v_form_id, v_field_id, v_field_name, COALESCE(v_field_value,''), v_version_id)
    ON CONFLICT (return_id, form_id, field_id)
    DO UPDATE SET
      field_value = EXCLUDED.field_value,
      field_name = EXCLUDED.field_name,
      form_version_id = COALESCE(EXCLUDED.form_version_id, public.return_form_data.form_version_id),
      updated_at = now();

    v_written := v_written + 1;
    IF NOT (v_form_id = ANY(v_forms)) THEN
      v_forms := array_append(v_forms, v_form_id);
    END IF;
  END LOOP;

  values_written := v_written;
  forms_touched := v_forms;
  RETURN NEXT;
END;
$function$;

CREATE OR REPLACE FUNCTION public.reject_return(_return_id uuid, _reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
BEGIN
  PERFORM public.return_filed_require(_return_id);
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'not authenticated' USING ERRCODE = '42501';
  END IF;

  IF _return_id IS NULL THEN
    RAISE EXCEPTION 'return_id required' USING ERRCODE = '22023';
  END IF;

  IF _reason IS NULL OR btrim(_reason) = '' THEN
    RAISE EXCEPTION 'reason required' USING ERRCODE = '22023';
  END IF;

  PERFORM public.enforce_permission('returns_management', 'reject');

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (
    _uid,
    'reject_return',
    'returns_filed',
    _return_id::text,
    jsonb_build_object('reason', _reason, 'module', 'returns_management', 'permission_action', 'reject')
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.legacy_return_review_decision(_return_id uuid, _decision text, _comments text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _before jsonb; _after jsonb; _target text; _status text;
BEGIN
  PERFORM public.return_filed_require(_return_id);
  IF _decision NOT IN ('approve','request_edit','reject') THEN
    RAISE EXCEPTION 'Invalid decision %', _decision USING ERRCODE='22023';
  END IF;
  PERFORM public.returns_require(CASE WHEN _decision='approve' THEN 'approve' ELSE 'review' END);
  _uid := auth.uid();
  SELECT to_jsonb(r) INTO _before FROM public.returns_filed r WHERE r.id=_return_id;
  IF _before IS NULL THEN RAISE EXCEPTION 'Return not found' USING ERRCODE='P0002'; END IF;
  _status := upper(coalesce(_before->>'workflow_status',''));
  IF _status NOT IN ('SUB','TBR') THEN
    RAISE EXCEPTION 'Return is not awaiting review (status %)', _status USING ERRCODE='22023';
  END IF;
  IF _decision <> 'approve' AND coalesce(length(btrim(_comments)),0) < 10 THEN
    RAISE EXCEPTION 'A rationale of at least 10 characters is required' USING ERRCODE='22023';
  END IF;
  _target := CASE _decision WHEN 'approve' THEN 'VAL' WHEN 'request_edit' THEN 'TBR' ELSE 'REJ' END;
  UPDATE public.returns_filed SET workflow_status=_target, updated_by=_uid, updated_at=now()
  WHERE id=_return_id RETURNING to_jsonb(returns_filed) INTO _after;
  PERFORM public.log_compliance_audit(
    (CASE WHEN _decision='approve' THEN 'APPROVE' WHEN _decision='reject' THEN 'REJECT' ELSE 'WORKFLOW_TRANSITION' END)::compliance_audit_action,
    'legacy_return',_return_id::text,_before,_after,_comments);
  RETURN _after;
END; $function$;

CREATE OR REPLACE FUNCTION public.snapshot_return_revision(_return_id uuid, _reason text, _previous_status text DEFAULT NULL::text, _new_status text DEFAULT NULL::text, _actor_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_snapshot JSONB;
  v_versions JSONB;
  v_next INT;
  v_id UUID;
  v_actor UUID;
BEGIN
  PERFORM public.return_filed_require(_return_id);
  IF _reason NOT IN ('submitted','edit_requested','resubmitted','admin_edit') THEN
    RAISE EXCEPTION 'invalid snapshot_reason: %', _reason;
  END IF;

  v_actor := COALESCE(auth.uid(), _actor_id);

  -- Aggregate current form data grouped by form_id
  SELECT
    COALESCE(jsonb_object_agg(form_id, data), '{}'::jsonb),
    COALESCE(jsonb_object_agg(form_id, ver), '{}'::jsonb)
  INTO v_snapshot, v_versions
  FROM (
    SELECT
      form_id::text AS form_id,
      jsonb_object_agg(field_name, to_jsonb(field_value)) AS data,
      COALESCE(MAX(form_version_id::text), NULL) AS ver
    FROM public.return_form_data
    WHERE return_id = _return_id
    GROUP BY form_id
  ) grouped;

  SELECT COALESCE(MAX(revision_number), 0) + 1
  INTO v_next
  FROM public.return_data_revisions
  WHERE return_id = _return_id;

  INSERT INTO public.return_data_revisions
    (return_id, revision_number, snapshot_reason, previous_status, new_status, snapshot, form_version_ids, created_by)
  VALUES
    (_return_id, v_next, _reason, _previous_status, _new_status, COALESCE(v_snapshot,'{}'::jsonb), COALESCE(v_versions,'{}'::jsonb), v_actor)
  RETURNING id INTO v_id;

  -- Best-effort audit entry
  BEGIN
    INSERT INTO public.return_audit_log (return_id, action, previous_status, new_status, performed_by, event_key, source, metadata)
    VALUES (
      _return_id,
      'revision_snapshot_created',
      _previous_status,
      _new_status,
      v_actor,
      'return.revision.snapshot',
      'rpc:snapshot_return_revision',
      jsonb_build_object('revision_id', v_id, 'revision_number', v_next, 'reason', _reason)
    );
  EXCEPTION WHEN OTHERS THEN NULL;
  END;

  RETURN v_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.decide_return_edit_request(_request_id uuid, _decision text, _comment text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_req public.return_edit_requests%ROWTYPE;
  v_return public.returns_filed%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED','http',401);
  END IF;
  IF NOT (has_role(v_uid,'super_admin') OR has_role(v_uid,'admin') OR has_role(v_uid,'supervisor')) THEN
    RETURN jsonb_build_object('error','Only regulators can decide edit requests','code','FORBIDDEN','http',403);
  END IF;
  IF _decision NOT IN ('allowed','denied') THEN
    RETURN jsonb_build_object('error','Decision must be allowed or denied','code','BAD_REQUEST','http',400);
  END IF;

  SELECT * INTO v_req FROM public.return_edit_requests WHERE id = _request_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Request not found','code','NOT_FOUND','http',404);
  END IF;
  IF v_req.status <> 'pending' THEN
    RETURN jsonb_build_object('error','Request has already been decided','code','ALREADY_DECIDED','http',409);
  END IF;

  PERFORM public.return_filed_require(v_req.return_id);
  SELECT * INTO v_return FROM public.returns_filed WHERE id = v_req.return_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Return not found','code','NOT_FOUND','http',404);
  END IF;

  UPDATE public.return_edit_requests
  SET status = _decision,
      decided_by = v_uid,
      decision_comment = nullif(btrim(coalesce(_comment,'')), ''),
      decided_at = now()
  WHERE id = _request_id;

  IF _decision = 'allowed' THEN
    -- Move return to TBR and open a return_requests row so the existing
    -- TBR/resubmit-return path works unchanged.
    UPDATE public.returns_filed
    SET workflow_status = 'TBR', updated_by = v_uid
    WHERE id = v_req.return_id;

    BEGIN
      INSERT INTO public.return_requests(return_id, reasons, status, requested_by)
      VALUES (v_req.return_id, v_req.reason, 'active', v_req.requested_by);
    EXCEPTION WHEN OTHERS THEN NULL;
    END;

    BEGIN
      INSERT INTO public.return_audit_log(return_id, action, previous_status, new_status, comments, performed_by, created_at)
      VALUES (v_req.return_id, 'edit_request_allowed', v_return.workflow_status, 'TBR', nullif(btrim(coalesce(_comment,'')), ''), v_uid, now());
    EXCEPTION WHEN OTHERS THEN NULL;
    END;
  ELSE
    BEGIN
      INSERT INTO public.return_audit_log(return_id, action, previous_status, new_status, comments, performed_by, created_at)
      VALUES (v_req.return_id, 'edit_request_denied', v_return.workflow_status, v_return.workflow_status, nullif(btrim(coalesce(_comment,'')), ''), v_uid, now());
    EXCEPTION WHEN OTHERS THEN NULL;
    END;
  END IF;

  RETURN jsonb_build_object('ok', true, 'decision', _decision, 'return_id', v_req.return_id);
END $function$;

CREATE OR REPLACE FUNCTION public.legacy_return_can_file(_uid uuid, _entity_id uuid, _on_behalf uuid DEFAULT NULL::uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _uid IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_uid) THEN RETURN true; END IF;
  IF public.has_permission(_uid, 'returns_management', 'submit') AND public.module_entity_in_scope(_uid, COALESCE(_entity_id, _on_behalf), ARRAY['returns_management']) THEN RETURN true; END IF;
  IF _entity_id IS NOT NULL AND _entity_id = ANY (COALESCE(public.external_user_entity_ids(_uid), ARRAY[]::uuid[]))
     AND public.returns_entitlement_ok(_uid, _entity_id) THEN RETURN true; END IF;
  IF _on_behalf IS NOT NULL AND _on_behalf = ANY (COALESCE(public.ppoc_mapped_licensee_ids(_uid), ARRAY[]::uuid[]))
     AND public.returns_entitlement_ok(_uid, _on_behalf) THEN RETURN true; END IF;
  IF _entity_id IS NOT NULL AND _entity_id = ANY (COALESCE(public.ppoc_mapped_licensee_ids(_uid), ARRAY[]::uuid[]))
     AND public.returns_entitlement_ok(_uid, _entity_id) THEN RETURN true; END IF;
  RETURN false;
END; $function$;

CREATE OR REPLACE FUNCTION public.can_mutate_return_filed(_user_id uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r public.returns_filed%ROWTYPE; editable_statuses text[] := ARRAY['TEMP','WIP','TBR'];
BEGIN
  IF _user_id IS NULL OR _return_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;
  IF public.has_permission(_user_id, 'returns_management', 'edit') AND EXISTS (SELECT 1 FROM public.returns_filed x
       WHERE x.id = _return_id AND public.module_entity_in_scope(_user_id, COALESCE(x.entity_id, x.on_behalf_of_licensee_id), ARRAY['returns_management'])) THEN RETURN true; END IF;
  SELECT * INTO r FROM public.returns_filed WHERE id = _return_id;
  IF NOT FOUND THEN RETURN false; END IF;
  IF (r.workflow_status::text = ANY (editable_statuses)) THEN
    IF r.created_by = _user_id THEN RETURN true; END IF;
    IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user_id AND p.licensee_id IS NOT NULL
               AND (p.licensee_id = r.entity_id OR p.licensee_id = r.on_behalf_of_licensee_id))
      THEN RETURN true; END IF;
    IF EXISTS (SELECT 1 FROM public.ppoc_mapped_licensee_ids(_user_id) AS m(licensee_id)
               WHERE m.licensee_id = r.entity_id OR m.licensee_id = r.on_behalf_of_licensee_id)
      THEN RETURN true; END IF;
    IF public.external_can_access_return_filed(_user_id, r.id, 'can_submit_returns')
      THEN RETURN true; END IF;
  END IF;
  RETURN false;
END $function$;

CREATE OR REPLACE FUNCTION public.perform_return_workflow_transition(_return_id uuid, _instance_id uuid, _step_id uuid, _action_type text, _comments text, _actor_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_ret record;
  v_instance record;
  v_step record;
  v_auth jsonb;
  v_allowed_actions text[];
  v_steps_total int;
  v_current_idx int;
  v_is_last boolean;
  v_next_step record;
  v_prev_step record;
  v_new_step_id uuid;
  v_new_status text;
  v_new_instance_status text;
  v_now timestamptz := now();
  v_prev_status text;
  v_prev_step_id uuid;
  v_action_key text;
  v_event_key text;
  v_actor_role text;
  v_effective_action text;
BEGIN
  IF _actor_id IS NULL THEN
    RETURN jsonb_build_object('error','UNAUTHORIZED','code','UNAUTHORIZED','http',401);
  END IF;

  IF _action_type NOT IN ('approve','reject','send_back','escalate','request_resubmission','save_comment') THEN
    RETURN jsonb_build_object('error','Invalid action_type','code','BAD_ACTION','http',400);
  END IF;

  v_effective_action := CASE WHEN _action_type = 'save_comment' THEN 'approve' ELSE _action_type END;

  IF _action_type IN ('approve','reject','request_resubmission','save_comment')
     AND (_comments IS NULL OR length(trim(_comments)) = 0) THEN
    RETURN jsonb_build_object('error','Remarks are mandatory for this action','code','REMARKS_REQUIRED','http',422);
  END IF;

  SELECT id, unique_id, workflow_status, workflow_id, current_step_id
    INTO v_ret
    FROM public.returns_filed
   WHERE id = _return_id
   FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Return not found','code','NOT_FOUND','http',404);
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.returns_filed x WHERE x.id = _return_id
                   AND public.module_entity_in_scope(_actor_id, COALESCE(x.entity_id, x.on_behalf_of_licensee_id), ARRAY['returns_management'])) THEN
    RETURN jsonb_build_object('error','This return is outside your regulatory scope','code','FORBIDDEN','http',403);
  END IF;

  v_prev_status := v_ret.workflow_status::text;
  v_prev_step_id := v_ret.current_step_id;

  IF upper(v_prev_status) <> 'SUB' THEN
    RETURN jsonb_build_object('error', format('Return is in ''%s'' status', v_ret.workflow_status), 'code','INVALID_STATUS','http',409);
  END IF;

  SELECT id, workflow_id, current_step_id, status
    INTO v_instance
    FROM public.workflow_instances
   WHERE entity_id = _return_id
     AND entity_type = 'return'
     AND status = 'active'
   ORDER BY created_at DESC
   LIMIT 1
   FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','No active workflow instance','code','NO_ACTIVE_INSTANCE','http',409);
  END IF;

  IF _instance_id IS NOT NULL AND _instance_id <> v_instance.id THEN
    RETURN jsonb_build_object('error','Stale workflow instance','code','STALE_INSTANCE','http',409);
  END IF;

  SELECT s.* INTO v_step FROM public.approval_steps s WHERE s.id = v_instance.current_step_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Current step missing','code','BAD_STEP','http',409);
  END IF;

  IF _step_id IS NOT NULL AND _step_id <> v_step.id THEN
    RETURN jsonb_build_object('error','Stale step','code','STALE_STEP','http',409);
  END IF;

  SELECT public.user_can_act_on_workflow_step(_actor_id, v_step.id) INTO v_auth;
  IF NOT COALESCE((v_auth->>'can_act')::boolean, false) THEN
    -- save_comment: allow if user is internal even without full role match
    IF NOT (_action_type = 'save_comment' AND COALESCE((v_auth->>'is_internal')::boolean, false)) THEN
      PERFORM public.log_workflow_authz_denial(_actor_id, v_step.id, _action_type, COALESCE(v_auth->>'reason','WRONG_APPROVER'), v_auth);
      RETURN jsonb_build_object('error','You are not authorized to act on this step','code','FORBIDDEN','http',403);
    END IF;
  END IF;

  IF _action_type <> 'save_comment' THEN
    v_allowed_actions := COALESCE(ARRAY(SELECT jsonb_array_elements_text(v_auth->'allowed_actions')), ARRAY[]::text[]);
    IF NOT (_action_type = ANY(v_allowed_actions)) THEN
      RETURN jsonb_build_object('error', format('Action ''%s'' not allowed at this step', _action_type), 'code','ACTION_NOT_ALLOWED','http',403);
    END IF;
  END IF;

  v_actor_role := NULLIF(COALESCE(v_auth->>'required_role_name', v_auth->>'required_role_id'), '');

  SELECT count(*) INTO v_steps_total FROM public.approval_steps WHERE workflow_id = v_instance.workflow_id;
  SELECT count(*) INTO v_current_idx
    FROM public.approval_steps
   WHERE workflow_id = v_instance.workflow_id
     AND step_order <= v_step.step_order;
  v_is_last := v_current_idx = v_steps_total;

  SELECT * INTO v_next_step
    FROM public.approval_steps
   WHERE workflow_id = v_instance.workflow_id
     AND step_order > v_step.step_order
   ORDER BY step_order ASC
   LIMIT 1;

  SELECT * INTO v_prev_step
    FROM public.approval_steps
   WHERE workflow_id = v_instance.workflow_id
     AND step_order < v_step.step_order
   ORDER BY step_order DESC
   LIMIT 1;

  IF _action_type = 'send_back' AND v_prev_step.id IS NULL THEN
    RETURN jsonb_build_object('error','Cannot send back from the first step','code','CANNOT_SEND_BACK','http',422);
  END IF;

  IF _action_type = 'escalate' AND v_next_step.id IS NULL THEN
    RETURN jsonb_build_object('error','Cannot escalate from the last step','code','CANNOT_ESCALATE','http',422);
  END IF;

  IF v_effective_action = 'approve' THEN
    IF v_is_last THEN
      v_new_step_id := v_step.id;
      v_new_status := 'VAL';
      v_new_instance_status := 'completed';
      v_action_key := CASE WHEN _action_type = 'save_comment' THEN 'comment_saved' ELSE 'return_approved' END;
      v_event_key  := CASE WHEN _action_type = 'save_comment' THEN 'return.comment_saved' ELSE 'return.approved' END;
    ELSE
      v_new_step_id := v_next_step.id;
      v_new_status := v_prev_status;
      v_action_key := CASE WHEN _action_type = 'save_comment' THEN 'comment_saved' ELSE 'workflow_step_approved' END;
      v_event_key  := CASE WHEN _action_type = 'save_comment' THEN 'return.comment_saved' ELSE 'return.workflow_step_approved' END;
    END IF;
  ELSIF _action_type = 'reject' THEN
    v_new_step_id := v_step.id;
    v_new_status := 'REJ';
    v_new_instance_status := 'completed';
    v_action_key := 'return_rejected';
    v_event_key := 'return.rejected';
  ELSIF _action_type = 'send_back' THEN
    v_new_step_id := v_prev_step.id;
    v_new_status := v_prev_status;
    v_action_key := 'return_sent_back';
    v_event_key := 'return.send_back';
  ELSIF _action_type = 'request_resubmission' THEN
    v_new_step_id := v_step.id;
    v_new_status := 'TBR';
    v_new_instance_status := 'paused';
    v_action_key := 'edit_requested';
    v_event_key := 'return.edit_requested';

    INSERT INTO public.return_requests (return_id, reasons, status, requested_by)
    VALUES (_return_id, _comments, 'active', _actor_id);
  ELSIF _action_type = 'escalate' THEN
    v_new_step_id := v_next_step.id;
    v_new_status := v_prev_status;
    v_action_key := 'workflow_step_escalated';
    v_event_key := 'return.workflow_step_escalated';
  END IF;

  IF _action_type = 'save_comment' THEN
    DELETE FROM public.approval_actions
     WHERE entity_type = 'return'
       AND entity_id = _return_id
       AND step_id = v_step.id
       AND actor_id = _actor_id
       AND action_type = 'save_comment';
  END IF;

  INSERT INTO public.approval_actions
    (entity_type, entity_id, application_id, workflow_instance_id, step_id, actor_id, action, action_type, comments)
  VALUES
    ('return', _return_id, NULL, v_instance.id, v_step.id, _actor_id,
     CASE WHEN _action_type = 'save_comment' THEN 'comment_saved' ELSE _action_type END,
     _action_type, _comments);

  INSERT INTO public.return_audit_log
    (return_id, action, previous_status, new_status, comments, performed_by,
     previous_step_id, new_step_id, actor_role, metadata, event_key, source)
  VALUES
    (_return_id, v_action_key, v_prev_status, COALESCE(v_new_status, v_prev_status),
     _comments, _actor_id,
     v_prev_step_id, v_new_step_id, v_actor_role,
     jsonb_build_object(
       'workflow_id', v_instance.workflow_id,
       'instance_id', v_instance.id,
       'action_type', _action_type,
       'is_final', v_is_last,
       'step_order', v_step.step_order
     ),
     v_event_key, 'rpc:perform_return_workflow_transition');

  IF v_new_step_id IS DISTINCT FROM v_prev_step_id AND _action_type IN ('approve','save_comment','send_back','escalate') THEN
    INSERT INTO public.return_audit_log
      (return_id, action, previous_status, new_status, comments, performed_by,
       previous_step_id, new_step_id, actor_role, metadata, event_key, source)
    VALUES
      (_return_id, 'workflow_step_changed', v_prev_status, COALESCE(v_new_status, v_prev_status),
       CASE
         WHEN _action_type = 'send_back' THEN 'Workflow sent back to previous step'
         WHEN _action_type = 'escalate' THEN 'Workflow escalated to next step'
         ELSE 'Workflow step changed'
       END,
       _actor_id,
       v_prev_step_id, v_new_step_id, v_actor_role,
       jsonb_build_object('workflow_id', v_instance.workflow_id, 'instance_id', v_instance.id, 'action_type', _action_type),
       'return.workflow_step_changed', 'rpc:perform_return_workflow_transition');
  END IF;

  IF v_new_step_id IS DISTINCT FROM v_prev_step_id AND v_effective_action = 'approve' AND NOT v_is_last THEN
    INSERT INTO public.return_audit_log
      (return_id, action, previous_status, new_status, comments, performed_by,
       previous_step_id, new_step_id, actor_role, metadata, event_key, source)
    VALUES
      (_return_id, 'workflow_step_moved', v_prev_status, COALESCE(v_new_status, v_prev_status),
       'Workflow advanced to next step', _actor_id,
       v_prev_step_id, v_new_step_id, v_actor_role,
       jsonb_build_object('workflow_id', v_instance.workflow_id, 'instance_id', v_instance.id),
       'return.workflow_step_moved', 'rpc:perform_return_workflow_transition');
  END IF;

  IF v_new_status IS NOT NULL AND v_new_status <> v_prev_status THEN
    INSERT INTO public.return_audit_log
      (return_id, action, previous_status, new_status, comments, performed_by, actor_role, metadata, event_key, source)
    VALUES
      (_return_id, 'status_changed', v_prev_status, v_new_status,
       'Status changed by workflow action', _actor_id, v_actor_role,
       jsonb_build_object('from', v_prev_status, 'to', v_new_status, 'action_type', _action_type),
       'return.status_changed', 'rpc:perform_return_workflow_transition');

    IF v_new_status = 'TBR' THEN
      INSERT INTO public.return_audit_log
        (return_id, action, previous_status, new_status, comments, performed_by, actor_role, metadata, event_key, source)
      VALUES
        (_return_id, 'status_changed_to_tbr', v_prev_status, 'TBR',
         COALESCE(_comments, 'Return moved to TBR'), _actor_id, v_actor_role,
         jsonb_build_object('action_type', _action_type),
         'return.status_changed_to_tbr', 'rpc:perform_return_workflow_transition');
    END IF;
  END IF;

  UPDATE public.workflow_instances
     SET current_step_id = v_new_step_id,
         status = COALESCE(v_new_instance_status, status),
         completed_at = CASE WHEN COALESCE(v_new_instance_status, '') = 'completed' THEN v_now ELSE completed_at END,
         updated_at = v_now
   WHERE id = v_instance.id;

  IF v_new_status IS NOT NULL THEN
    UPDATE public.returns_filed
       SET workflow_status = v_new_status::public.return_workflow_status,
           current_step_id = CASE WHEN v_new_instance_status = 'completed' THEN NULL ELSE v_new_step_id END,
           updated_by = _actor_id,
           updated_at = v_now
     WHERE id = _return_id;
  ELSE
    UPDATE public.returns_filed
       SET current_step_id = v_new_step_id,
           updated_by = _actor_id,
           updated_at = v_now
     WHERE id = _return_id;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'action_type', _action_type,
    'action_key', v_action_key,
    'event_key', v_event_key,
    'return_id', _return_id,
    'unique_id', v_ret.unique_id,
    'new_step_id', v_new_step_id,
    'previous_step_id', v_prev_step_id,
    'new_status', COALESCE(v_new_status, v_prev_status),
    'previous_status', v_prev_status,
    'instance_id', v_instance.id,
    'http', 200
  );
END;
$function$;

-- This command takes the acting person from its caller, so only the approval service may run it.
REVOKE EXECUTE ON FUNCTION public.perform_return_workflow_transition(uuid,uuid,uuid,text,text,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.perform_return_workflow_transition(uuid,uuid,uuid,text,text,uuid) TO service_role;


CREATE OR REPLACE FUNCTION public.can_read_compliance_return(_user uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user IS NULL OR _return_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'compliance_management', 'view_all_entities')
         AND EXISTS (SELECT 1 FROM public.compliance_returns r WHERE r.id = _return_id
           AND (public.module_entity_in_scope(_user, COALESCE(r.on_behalf_of_licensee_id, public.entity_for_license(r.license_id)), ARRAY['compliance_management','returns_management'])
                OR public.license_case_in_scope(_user, r.license_id))) THEN true
    WHEN public.has_permission(_user, 'compliance_management', 'view')
         AND NOT public.has_external_role(_user)
         AND EXISTS (SELECT 1 FROM public.compliance_returns r WHERE r.id = _return_id
           AND (public.module_entity_in_scope(_user, COALESCE(r.on_behalf_of_licensee_id, public.entity_for_license(r.license_id)), ARRAY['compliance_management','returns_management'])
                OR public.license_case_in_scope(_user, r.license_id))) THEN true
    WHEN EXISTS (
      SELECT 1 FROM public.compliance_returns r
      WHERE r.id = _return_id
        AND (
          r.submitter_id = _user
          OR r.on_behalf_of_licensee_id IN (SELECT public.ppoc_mapped_licensee_ids(_user))
          OR r.license_id IN (SELECT public.ppoc_accessible_license_ids(_user))
        )
    ) THEN true
    WHEN public.has_external_role(_user)
         AND (public.external_can_access_compliance_return(_user, _return_id, 'can_view_status')
              OR public.external_can_access_compliance_return(_user, _return_id, 'can_submit_returns'))
      THEN true
    ELSE false
  END;
$function$;

CREATE OR REPLACE FUNCTION public.can_mutate_compliance_return(_user uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user IS NULL OR _return_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'compliance_management', 'edit')
         AND EXISTS (SELECT 1 FROM public.compliance_returns r WHERE r.id = _return_id
           AND (public.module_entity_in_scope(_user, COALESCE(r.on_behalf_of_licensee_id, public.entity_for_license(r.license_id)), ARRAY['compliance_management','returns_management'])
                OR public.license_case_in_scope(_user, r.license_id))) THEN true
    WHEN public.has_permission(_user, 'compliance_management', 'workflow_action')
         AND EXISTS (SELECT 1 FROM public.compliance_returns r WHERE r.id = _return_id
           AND (public.module_entity_in_scope(_user, COALESCE(r.on_behalf_of_licensee_id, public.entity_for_license(r.license_id)), ARRAY['compliance_management','returns_management'])
                OR public.license_case_in_scope(_user, r.license_id))) THEN true
    WHEN EXISTS (
      SELECT 1 FROM public.compliance_returns r
      WHERE r.id = _return_id
        AND r.submitter_id = _user
        AND r.status = ANY (ARRAY['draft','pending','resubmission_requested','rejected'])
    ) THEN true
    WHEN public.has_external_role(_user)
         AND public.external_can_access_compliance_return(_user, _return_id, 'can_submit_returns')
      THEN true
    ELSE false
  END;
$function$;

-- Child records of older returns follow the return, whatever general right the person holds.

CREATE POLICY return_follows_institution ON public.return_calculated_ratios AS RESTRICTIVE FOR ALL TO authenticated USING ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id)) WITH CHECK ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id));

CREATE POLICY return_follows_institution ON public.return_consolidated_analysis AS RESTRICTIVE FOR ALL TO authenticated USING ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id)) WITH CHECK ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id));

CREATE POLICY return_follows_institution ON public.return_requests AS RESTRICTIVE FOR ALL TO authenticated USING ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id)) WITH CHECK ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id));

CREATE POLICY return_follows_institution ON public.return_edit_requests AS RESTRICTIVE FOR ALL TO authenticated USING ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id)) WITH CHECK ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id));

CREATE POLICY return_follows_institution ON public.return_form_data AS RESTRICTIVE FOR ALL TO authenticated USING ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id)) WITH CHECK ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id));

CREATE POLICY return_follows_institution ON public.return_validation_run_log AS RESTRICTIVE FOR ALL TO authenticated USING ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id)) WITH CHECK ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id));

CREATE POLICY return_follows_institution ON public.return_comments AS RESTRICTIVE FOR ALL TO authenticated USING ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id)) WITH CHECK ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id));

CREATE POLICY return_follows_institution ON public.return_documents AS RESTRICTIVE FOR ALL TO authenticated USING ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id)) WITH CHECK ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id));

CREATE POLICY return_follows_institution ON public.return_data_revisions AS RESTRICTIVE FOR ALL TO authenticated USING ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id)) WITH CHECK ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id));

CREATE POLICY return_follows_institution ON public.return_audit_log AS RESTRICTIVE FOR ALL TO authenticated USING ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id)) WITH CHECK ((SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id));

CREATE POLICY return_follows_institution ON public.return_threshold_breaches AS RESTRICTIVE FOR ALL TO authenticated USING (return_id IS NULL OR (SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id)) WITH CHECK (return_id IS NULL OR (SELECT public.is_super_admin(auth.uid())) OR public.can_read_return_filed((SELECT auth.uid()), return_id));

CREATE POLICY return_follows_institution ON public.returns_filed AS RESTRICTIVE FOR ALL TO authenticated USING ((SELECT public.case_scope_open(auth.uid())) OR created_by = (SELECT auth.uid()) OR COALESCE(entity_id, on_behalf_of_licensee_id) = ANY ((SELECT public.module_entity_ids(auth.uid(), ARRAY['returns_management']))::uuid[])) WITH CHECK ((SELECT public.case_scope_open(auth.uid())) OR COALESCE(entity_id, on_behalf_of_licensee_id) = ANY ((SELECT public.module_entity_ids(auth.uid(), ARRAY['returns_management']))::uuid[]));

CREATE POLICY return_follows_institution ON public.return_upload_attempts AS RESTRICTIVE FOR ALL TO authenticated USING ((return_id IS NULL AND (uploaded_by = (SELECT auth.uid()))) OR (SELECT public.is_super_admin(auth.uid())) OR (return_id IS NOT NULL AND public.can_read_return_filed((SELECT auth.uid()), return_id))) WITH CHECK ((return_id IS NULL AND (uploaded_by = (SELECT auth.uid()))) OR (SELECT public.is_super_admin(auth.uid())) OR (return_id IS NOT NULL AND public.can_read_return_filed((SELECT auth.uid()), return_id)));

CREATE POLICY return_follows_institution ON public.return_upload_imports AS RESTRICTIVE FOR ALL TO authenticated USING (EXISTS (SELECT 1 FROM public.return_upload_attempts a WHERE a.id = return_upload_imports.upload_id)) WITH CHECK (EXISTS (SELECT 1 FROM public.return_upload_attempts a WHERE a.id = return_upload_imports.upload_id));

CREATE POLICY return_follows_institution ON public.compliance_returns AS RESTRICTIVE FOR INSERT TO authenticated WITH CHECK ((SELECT public.case_scope_open(auth.uid())) OR public.module_entity_in_scope((SELECT auth.uid()), COALESCE(on_behalf_of_licensee_id, public.entity_for_license(license_id)), ARRAY['compliance_management','returns_management']) OR public.license_case_in_scope((SELECT auth.uid()), license_id));

CREATE POLICY return_follows_institution_delete ON public.compliance_returns AS RESTRICTIVE FOR DELETE TO authenticated USING (public.can_mutate_compliance_return((SELECT auth.uid()), id));

ALTER POLICY return_uploads_read ON storage.objects USING ((bucket_id = 'return-uploads') AND ((owner = auth.uid()) OR public.is_super_admin(auth.uid())
  OR EXISTS (SELECT 1 FROM public.return_upload_attempts a WHERE a.storage_path = objects.name AND (a.uploaded_by = auth.uid() OR (a.return_id IS NOT NULL AND public.can_read_return_filed(auth.uid(), a.return_id))))
  OR EXISTS (SELECT 1 FROM public.return_documents d WHERE d.file_path = objects.name AND public.can_read_return_filed(auth.uid(), d.return_id))));