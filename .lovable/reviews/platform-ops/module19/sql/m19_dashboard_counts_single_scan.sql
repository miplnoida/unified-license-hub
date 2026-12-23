-- Module 19 / DEF-E3-279: calculate the dashboard's application totals in one
-- caller-scoped pass instead of running the full application list eleven times.
-- The visibility, sector, status, SLA and priority-row rules below deliberately
-- mirror get_application_list_page; only the number of scans changes.
CREATE OR REPLACE FUNCTION public.supervisory_dashboard_application_summary(
  _sector_id uuid DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_is_internal boolean;
  v_self_licensee_id uuid;
  v_submitted_set text[] := ARRAY['submitted','in_progress'];
  v_sla_cutoff timestamptz := now() - interval '30 days';
  result jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHORIZED' USING ERRCODE = 'insufficient_privilege';
  END IF;

  v_is_internal := public.has_role(v_uid, 'super_admin'::app_role)
                OR public.has_role(v_uid, 'admin'::app_role)
                OR public.has_role(v_uid, 'supervisor'::app_role)
                OR public.has_role(v_uid, 'licensing_officer'::app_role)
                OR public.has_role(v_uid, 'analyst'::app_role);

  SELECT p.licensee_id INTO v_self_licensee_id
  FROM public.profiles p
  WHERE p.id = v_uid;

  WITH access_scope AS (
    SELECT DISTINCT target_licensee_id
    FROM (
      SELECT CASE
        WHEN v_is_internal THEN NULL::uuid
        WHEN v_self_licensee_id IS NOT NULL THEN v_self_licensee_id
        ELSE NULL::uuid
      END AS target_licensee_id
    ) s
    WHERE target_licensee_id IS NOT NULL
  ),
  linked_applications AS (
    SELECT DISTINCT a.id AS application_id
    FROM public.applications a
    WHERE a.applicant_id = v_uid

    UNION

    SELECT DISTINCT lic.application_id AS application_id
    FROM access_scope sc
    JOIN public.licensees l ON l.id = sc.target_licensee_id
    JOIN public.licenses lic ON lic.id = l.license_id
    WHERE lic.application_id IS NOT NULL

    UNION

    SELECT DISTINCT a.id AS application_id
    FROM access_scope sc
    JOIN public.applications a
      ON NULLIF(a.data->>'licensee_id', '')::uuid = sc.target_licensee_id

    UNION

    SELECT DISTINCT a.id AS application_id
    FROM access_scope sc
    JOIN public.licensees l ON l.id = sc.target_licensee_id
    JOIN public.profiles p ON p.licensee_id = l.id
    JOIN public.applications a ON a.applicant_id = p.id
  ),
  enriched AS (
    SELECT a.id, a.application_number, a.status, a.submitted_at, a.created_at
    FROM public.applications a
    LEFT JOIN public.licenses lic ON lic.application_id = a.id
    LEFT JOIN public.licensees l ON l.id = public.entity_for_license(lic.id)
    WHERE (
      v_is_internal OR a.id IN (SELECT la.application_id FROM linked_applications la)
    )
    AND (
      NOT v_is_internal
      OR (
        a.status <> 'draft'
        AND NOT (
          a.status = 'in_progress'
          AND a.submitted_at IS NULL
          AND a.workflow_id IS NULL
          AND a.current_step_id IS NULL
        )
      )
    )
    AND (
      _sector_id IS NULL
      OR COALESCE(NULLIF(a.data->>'sector_id', '')::uuid, lic.sector_id, l.sector_id) = _sector_id
    )
  ),
  totals AS (
    SELECT jsonb_build_object(
      'all', count(*),
      'pending', count(*) FILTER (WHERE status = ANY(v_submitted_set)),
      'slaBreached', count(*) FILTER (
        WHERE status = ANY(v_submitted_set)
          AND submitted_at IS NOT NULL AND submitted_at < v_sla_cutoff
      ),
      'slaDueSoon', count(*) FILTER (
        WHERE status = ANY(v_submitted_set)
          AND submitted_at IS NOT NULL
          AND submitted_at < now() - interval '20 days'
          AND submitted_at >= v_sla_cutoff
      ),
      'draft', count(*) FILTER (WHERE status = 'draft'),
      'submitted', count(*) FILTER (WHERE status = 'submitted'),
      'inProgress', count(*) FILTER (WHERE status = 'in_progress'),
      'approved', count(*) FILTER (WHERE status = 'approved'),
      'rejected', count(*) FILTER (WHERE status = 'rejected'),
      'returned', count(*) FILTER (WHERE status IN ('resubmission_requested','query_raised'))
    ) AS value
    FROM enriched
  ),
  priority AS (
    SELECT coalesce(jsonb_agg(
      jsonb_build_object(
        'id', p.id,
        'application_number', p.application_number,
        'created_at', p.created_at,
        'status', p.status
      ) ORDER BY p.created_at ASC
    ), '[]'::jsonb) AS value
    FROM (
      SELECT e.id, e.application_number, e.created_at, e.status
      FROM enriched e
      WHERE e.status = ANY(v_submitted_set)
      ORDER BY e.created_at ASC
      LIMIT 5
    ) p
  )
  SELECT jsonb_build_object(
    'applications', (SELECT value FROM totals),
    'pending_applications', (SELECT value FROM priority)
  ) INTO result;

  RETURN result;
END;
$$;

REVOKE ALL ON FUNCTION public.supervisory_dashboard_application_summary(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervisory_dashboard_application_summary(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.supervisory_dashboard_operational_summary(
  _sector_id uuid DEFAULT NULL,
  _regulator_id uuid DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  ents uuid[];
  today date := (now() AT TIME ZONE 'utc')::date;
  lic jsonb; lce jsonb; pay jsonb; exm jsonb; enf jsonb; cmp jsonb; rsk jsonb;
  exp_rows jsonb; risk_rows jsonb; enf_rows jsonb; pay_amt jsonb;
  ret jsonb; app_summary jsonb;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '42501';
  END IF;

  IF _sector_id IS NOT NULL THEN
    SELECT coalesce(array_agg(id), ARRAY['00000000-0000-0000-0000-000000000000'::uuid])
      INTO ents FROM public.licensees WHERE sector_id = _sector_id;
  END IF;

  SELECT jsonb_build_object(
    'total', count(*),
    'active', count(*) FILTER (WHERE status = 'active'),
    'expired', count(*) FILTER (WHERE status = 'expired'),
    'suspended', count(*) FILTER (WHERE status = 'suspended'),
    'revoked', count(*) FILTER (WHERE status = 'revoked'),
    'expiring_30d', count(*) FILTER (WHERE status = 'active' AND valid_until >= now() AND valid_until <= now() + interval '30 days'),
    'expiring_90d', count(*) FILTER (WHERE status = 'active' AND valid_until >= now() AND valid_until <= now() + interval '90 days'))
  INTO lic FROM public.licenses
  WHERE (_sector_id IS NULL OR sector_id = _sector_id) AND (_regulator_id IS NULL OR regulator_id = _regulator_id);

  SELECT coalesce(jsonb_agg(x), '[]') INTO exp_rows FROM (
    SELECT id, license_number, valid_until FROM public.licenses
    WHERE status = 'active' AND valid_until >= now() AND valid_until <= now() + interval '30 days'
      AND (_sector_id IS NULL OR sector_id = _sector_id)
    ORDER BY valid_until ASC LIMIT 5) x;

  SELECT jsonb_build_object('total', count(*), 'active', count(*) FILTER (WHERE status = 'active'))
  INTO lce FROM public.licensees WHERE (_sector_id IS NULL OR sector_id = _sector_id);

  SELECT jsonb_build_object(
    'pending', count(*) FILTER (WHERE status IN ('pending','awaiting_verification')),
    'paid', count(*) FILTER (WHERE status IN ('paid','completed','verified')),
    'failed', count(*) FILTER (WHERE status IN ('failed','rejected')))
  INTO pay FROM public.payments;

  -- Preserve the dashboard's existing bounded 1000-row amount sample.
  SELECT jsonb_build_object(
    'outstanding_amount', coalesce(sum(amount) FILTER (WHERE status IN ('pending','awaiting_verification')), 0),
    'revenue_month', coalesce(sum(amount) FILTER (WHERE status IN ('paid','completed','verified') AND paid_at >= date_trunc('month', now())), 0))
  INTO pay_amt FROM (SELECT amount, status, paid_at FROM public.payments LIMIT 1000) p;

  SELECT jsonb_build_object(
    'scheduled', count(*) FILTER (WHERE stage IN ('planned','scoping')),
    'completed', count(*) FILTER (WHERE stage = 'closed'),
    'overdue', count(*) FILTER (WHERE stage IN ('planned','scoping') AND fieldwork_start < today))
  INTO exm FROM public.examinations WHERE (ents IS NULL OR entity_id = ANY(ents));

  SELECT jsonb_build_object(
    'open', count(*) FILTER (WHERE status IN ('open','investigation','pending')),
    'new_this_month', count(*) FILTER (WHERE date_opened >= today - 30),
    'pending_action', count(*) FILTER (WHERE status = 'pending'),
    'closed', count(*) FILTER (WHERE status = 'closed'))
  INTO enf FROM public.enforcement_actions WHERE (ents IS NULL OR entity_id = ANY(ents));

  SELECT coalesce(jsonb_agg(x), '[]') INTO enf_rows FROM (
    SELECT id, case_number, status FROM public.enforcement_actions
    WHERE status IN ('open','investigation','pending') AND (ents IS NULL OR entity_id = ANY(ents))
    ORDER BY date_opened ASC LIMIT 5) x;

  SELECT jsonb_build_object(
    'open', count(*) FILTER (WHERE status IN ('open','submitted','pending','under_investigation')),
    'under_investigation', count(*) FILTER (WHERE status = 'under_investigation'),
    'closed', count(*) FILTER (WHERE status IN ('closed','resolved')))
  INTO cmp FROM public.complaints
  WHERE (ents IS NULL OR licensee_id = ANY(ents)) AND (_regulator_id IS NULL OR regulator_id = _regulator_id);

  SELECT jsonb_build_object(
    'high', count(*) FILTER (WHERE overall_rating ILIKE 'high%'),
    'medium', count(*) FILTER (WHERE overall_rating ILIKE 'medium%'),
    'low', count(*) FILTER (WHERE overall_rating ILIKE 'low%'))
  INTO rsk FROM public.risk_ratings WHERE (ents IS NULL OR entity_id = ANY(ents));

  SELECT coalesce(jsonb_agg(x), '[]') INTO risk_rows FROM (
    SELECT id, entity_id, overall_rating FROM public.risk_ratings
    WHERE overall_rating ILIKE 'high%' AND (ents IS NULL OR entity_id = ANY(ents))
    ORDER BY assessment_date DESC LIMIT 5) x;

  app_summary := public.supervisory_dashboard_application_summary(_sector_id);
  ret := public.returns_supervisory_summary(_sector_id);

  RETURN jsonb_build_object(
    'licenses', lic, 'licensees', lce, 'payments', pay || pay_amt,
    'examinations', exm, 'enforcement', enf, 'complaints', cmp, 'risk', rsk,
    'applications', app_summary->'applications', 'returns', ret,
    'priority', jsonb_build_object(
      'pending_applications', app_summary->'pending_applications',
      'license_expiries', exp_rows,
      'high_risk', risk_rows,
      'open_enforcement', enf_rows
    ));
END;
$$;

REVOKE ALL ON FUNCTION public.supervisory_dashboard_operational_summary(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervisory_dashboard_operational_summary(uuid, uuid) TO authenticated;
