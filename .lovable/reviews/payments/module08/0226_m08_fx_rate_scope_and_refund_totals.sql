-- Module 08: exchange rates follow the officer's regulators, and collections show refunds.
CREATE OR REPLACE FUNCTION public.fx_rate_scope_allows(_uid uuid, _regulator_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $fn$
  -- A rate for one regulator needs fee authority over that regulator; a rate shared by
  -- every regulator is a platform decision and stays with the Super Administrator.
  SELECT _uid IS NOT NULL AND (public.is_super_admin(_uid)
     OR (_regulator_id IS NOT NULL AND public.fee_can_administer_regulator(_uid, _regulator_id)));
$fn$;
REVOKE EXECUTE ON FUNCTION public.fx_rate_scope_allows(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fx_rate_scope_allows(uuid, uuid) TO authenticated, service_role;


CREATE OR REPLACE FUNCTION public.fx_rate_propose(_from text, _to text, _rate numeric, _effective_from date, _regime text DEFAULT 'EFFECTIVE_UNTIL_CHANGED'::text, _quote_convention text DEFAULT 'UNITS_OF_TO_PER_ONE_FROM'::text, _effective_to date DEFAULT NULL::date, _rate_source text DEFAULT 'REGULATOR_MAINTAINED'::text, _rate_type text DEFAULT 'MID'::text, _provenance_reference text DEFAULT NULL::text, _regulator_id uuid DEFAULT NULL::uuid, _notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  c public.monetary_configs;
  v_id uuid; v_backdated boolean;
BEGIN
  IF NOT public.fx_rate_scope_allows(v_uid, _regulator_id) THEN
    RAISE EXCEPTION 'FX_FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  IF NULLIF(btrim(COALESCE(_from,'')),'') IS NULL OR NULLIF(btrim(COALESCE(_to,'')),'') IS NULL THEN
    RAISE EXCEPTION 'FX_CURRENCY_REQUIRED' USING ERRCODE = '22023';
  END IF;
  IF upper(btrim(_from)) = upper(btrim(_to)) THEN
    RAISE EXCEPTION 'FX_SAME_CURRENCY' USING ERRCODE = '22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.currencies WHERE code = upper(btrim(_from)) AND is_active)
     OR NOT EXISTS (SELECT 1 FROM public.currencies WHERE code = upper(btrim(_to)) AND is_active) THEN
    RAISE EXCEPTION 'FX_CURRENCY_UNSUPPORTED' USING ERRCODE = '22023';
  END IF;
  IF _effective_to IS NOT NULL AND _effective_from IS NOT NULL AND _effective_to < _effective_from THEN
    RAISE EXCEPTION 'FX_EFFECTIVE_RANGE_INVALID' USING ERRCODE = '22023';
  END IF;
  IF _rate IS NULL OR _rate <= 0 THEN
    RAISE EXCEPTION 'FX_RATE_INVALID' USING ERRCODE = '22023';
  END IF;
  IF _effective_from IS NULL THEN
    RAISE EXCEPTION 'FX_EFFECTIVE_DATE_REQUIRED' USING ERRCODE = '22023';
  END IF;

  c := public.monetary_config_resolve(_regulator_id);
  v_backdated := _effective_from < CURRENT_DATE;
  IF v_backdated AND c.backdating_requires_authority
     AND NOT (public.is_super_admin(v_uid) OR public.has_permission(v_uid,'settings','edit')) THEN
    RAISE EXCEPTION 'FX_BACKDATING_NOT_AUTHORISED' USING ERRCODE = '42501',
      DETAIL = 'Backdated exchange rates require explicit configuration authority.';
  END IF;

  INSERT INTO public.fx_rates(regulator_id, from_currency, to_currency, rate, quote_convention,
    effective_from, effective_to, regime, rate_source, rate_type, provenance_reference,
    notes, created_by, status)
  VALUES (_regulator_id, upper(btrim(_from)), upper(btrim(_to)), _rate,
          COALESCE(_quote_convention,'UNITS_OF_TO_PER_ONE_FROM'), _effective_from, _effective_to,
          COALESCE(_regime,'EFFECTIVE_UNTIL_CHANGED'), COALESCE(_rate_source,'REGULATOR_MAINTAINED'),
          COALESCE(_rate_type,'MID'), _provenance_reference, _notes, v_uid, 'PROPOSED')
  RETURNING id INTO v_id;

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, new_value)
  VALUES (v_uid, 'fx.rate.proposed', 'fx_rate', v_id,
          jsonb_build_object('pair', upper(btrim(_from))||'/'||upper(btrim(_to)),
                             'rate', _rate, 'effective_from', _effective_from,
                             'regime', COALESCE(_regime,'EFFECTIVE_UNTIL_CHANGED'),
                             'backdated', v_backdated));
  RETURN jsonb_build_object('ok', true, 'fx_rate_id', v_id, 'status','PROPOSED','backdated', v_backdated);
END $function$;

CREATE OR REPLACE FUNCTION public.fx_rate_decide(_rate_id uuid, _approve boolean, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid(); r public.fx_rates; v_prev uuid; v_superseded int := 0;
BEGIN
  IF v_uid IS NULL OR NOT (public.is_super_admin(v_uid) OR public.has_permission(v_uid,'fee_management','edit')) THEN
    RAISE EXCEPTION 'FX_FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO r FROM public.fx_rates WHERE id = _rate_id FOR UPDATE;
  IF r.id IS NULL OR NOT public.fx_rate_scope_allows(v_uid, r.regulator_id) THEN
    RAISE EXCEPTION 'FX_RATE_NOT_FOUND' USING ERRCODE = 'P0002';
  END IF;
  IF r.status <> 'PROPOSED' THEN
    RAISE EXCEPTION 'FX_RATE_ALREADY_DECIDED' USING ERRCODE = '22023';
  END IF;
  IF _approve AND r.created_by IS NOT DISTINCT FROM v_uid AND NOT public.is_super_admin(v_uid) THEN
    RAISE EXCEPTION 'FX_MAKER_CHECKER' USING ERRCODE = '42501',
      DETAIL = 'An exchange rate must be approved by a different officer.';
  END IF;

  IF NOT _approve THEN
    UPDATE public.fx_rates
       SET status = 'REJECTED', decision_reason = btrim(_reason),
           approved_by = v_uid, approved_at = now()
     WHERE id = _rate_id;
    INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, old_value, new_value)
    VALUES (v_uid, 'fx.rate.rejected', 'fx_rate', _rate_id,
            jsonb_build_object('status','PROPOSED'),
            jsonb_build_object('status','REJECTED','reason', btrim(_reason)));
    RETURN jsonb_build_object('ok', true, 'fx_rate_id', _rate_id, 'status','REJECTED');
  END IF;

  -- Close open-ended predecessors for the same governed pair/scope.
  FOR v_prev IN
    SELECT f.id FROM public.fx_rates f
     WHERE f.status = 'APPROVED'
       AND f.from_currency = r.from_currency AND f.to_currency = r.to_currency
       AND f.regulator_id IS NOT DISTINCT FROM r.regulator_id
       AND f.id <> r.id
       AND (f.effective_to IS NULL OR f.effective_to >= r.effective_from)
  LOOP
    UPDATE public.fx_rates
       SET effective_to = LEAST(COALESCE(effective_to, r.effective_from - 1), r.effective_from - 1),
           status = CASE WHEN r.effective_from <= effective_from THEN 'SUPERSEDED' ELSE status END,
           superseded_by = r.id
     WHERE id = v_prev;
    UPDATE public.fx_rates SET status = 'SUPERSEDED'
     WHERE id = v_prev AND effective_to < effective_from;
    v_superseded := v_superseded + 1;
  END LOOP;

  UPDATE public.fx_rates
     SET status = 'APPROVED', approved_by = v_uid, approved_at = now(),
         decision_reason = btrim(_reason),
         version = COALESCE((SELECT max(version) FROM public.fx_rates x
                              WHERE x.from_currency = r.from_currency
                                AND x.to_currency = r.to_currency
                                AND x.regulator_id IS NOT DISTINCT FROM r.regulator_id
                                AND x.status IN ('APPROVED','SUPERSEDED')), 0) + 1
   WHERE id = _rate_id;

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid, 'fx.rate.approved', 'fx_rate', _rate_id,
          jsonb_build_object('status','PROPOSED'),
          jsonb_build_object('status','APPROVED','rate', r.rate,
                             'pair', r.from_currency||'/'||r.to_currency,
                             'effective_from', r.effective_from,
                             'predecessors_closed', v_superseded,
                             'reason', btrim(_reason)));
  RETURN jsonb_build_object('ok', true, 'fx_rate_id', _rate_id, 'status','APPROVED',
                            'predecessors_closed', v_superseded);
END $function$;

CREATE OR REPLACE FUNCTION public.fx_rate_supersede(_rate_id uuid, _reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); r public.fx_rates;
BEGIN
  IF v_uid IS NULL OR NOT (public.is_super_admin(v_uid) OR public.has_permission(v_uid,'fee_management','edit')) THEN
    RAISE EXCEPTION 'FX_FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  IF COALESCE(length(btrim(_reason)),0) < 10 THEN
    RAISE EXCEPTION 'REASON_REQUIRED' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO r FROM public.fx_rates WHERE id = _rate_id FOR UPDATE;
  IF r.id IS NULL OR NOT public.fx_rate_scope_allows(v_uid, r.regulator_id) THEN
    RAISE EXCEPTION 'FX_RATE_NOT_FOUND' USING ERRCODE = 'P0002';
  END IF;
  IF r.status <> 'APPROVED' THEN
    RAISE EXCEPTION 'FX_RATE_NOT_APPROVED' USING ERRCODE = '22023';
  END IF;
  UPDATE public.fx_rates
     SET status = 'SUPERSEDED',
         effective_to = LEAST(COALESCE(effective_to, CURRENT_DATE), CURRENT_DATE),
         decision_reason = btrim(_reason)
   WHERE id = _rate_id;
  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, old_value, new_value)
  VALUES (v_uid, 'fx.rate.superseded', 'fx_rate', _rate_id,
          jsonb_build_object('status','APPROVED','rate', r.rate),
          jsonb_build_object('status','SUPERSEDED','reason', btrim(_reason)));
  RETURN jsonb_build_object('ok', true, 'fx_rate_id', _rate_id, 'status','SUPERSEDED');
END $function$;

CREATE OR REPLACE FUNCTION public.fee_arrears_report(_regulator_id uuid DEFAULT NULL::uuid, _as_of date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_sa boolean := public.is_super_admin(auth.uid());
  v_regs uuid[] := public.sec_user_regulators(auth.uid());
  v_as_of date := COALESCE(_as_of, CURRENT_DATE);
  v_out jsonb;
BEGIN
  IF v_uid IS NULL OR NOT (v_sa OR ((public.has_permission(v_uid,'fee_management','view')
                                     OR public.has_permission(v_uid,'fee_management','edit'))
                                    AND cardinality(v_regs) > 0)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF _regulator_id IS NOT NULL AND NOT v_sa AND NOT (_regulator_id = ANY (v_regs)) THEN
    RAISE EXCEPTION 'FEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF v_as_of > CURRENT_DATE THEN
    RAISE EXCEPTION 'INVALID_AS_OF_DATE' USING ERRCODE='22023';
  END IF;

  WITH scoped AS (
    SELECT fa.id, fa.assessment_number, upper(fa.currency) AS currency, fa.assessed_total, fa.assessed_at,
           COALESCE(fa.request_kind, 'INITIAL') AS request_kind, fa.matter_kind,
           a.id AS application_id, a.application_number, a.status AS application_status,
           a.regulator_id, rg.name AS regulator_name, a.entity_id,
           COALESCE(NULLIF(btrim(le.name),''), NULLIF(btrim(pr.full_name),''), NULLIF(btrim(pr.email),''), 'Not recorded') AS party_name,
           ((fa.assessed_at AT TIME ZONE 'UTC')::date
              + COALESCE((SELECT max(b.due_days) FROM public.fee_assessment_lines l
                            JOIN public.license_fee_bindings b ON b.id = l.binding_id
                           WHERE l.assessment_id = fa.id), 0)) AS due_date,
           COALESCE((SELECT ROUND(GREATEST(sum(l.amount),0),2) FROM public.fee_ledger_entries l
                      WHERE l.assessment_id = fa.id
                        AND (l.created_at AT TIME ZONE 'UTC')::date <= v_as_of), 0) AS outstanding,
           COALESCE((SELECT ROUND(sum(p.amount),2) FROM public.payments p
                      WHERE p.application_id = a.id AND p.status = 'pending_verification'), 0) AS awaiting_finance
      FROM public.fee_assessments fa
      JOIN public.applications a ON a.id = fa.application_id
      LEFT JOIN public.regulators rg ON rg.id = a.regulator_id
      LEFT JOIN public.licensees le ON le.id = a.entity_id
      LEFT JOIN public.profiles pr ON pr.id = a.applicant_id
     WHERE fa.status <> 'VOID'
       AND (fa.assessed_at AT TIME ZONE 'UTC')::date <= v_as_of
       AND (_regulator_id IS NULL OR a.regulator_id = _regulator_id)
       AND (v_sa OR a.regulator_id = ANY (v_regs))
  ), unpaid AS (
    SELECT s.*, (v_as_of - s.due_date) AS days_overdue,
           public.fee_age_bucket(v_as_of - s.due_date) AS bucket
      FROM scoped s WHERE s.outstanding > 0
  ), open_items AS (
    SELECT * FROM unpaid WHERE lower(COALESCE(application_status,'')) NOT IN ('cancelled','withdrawn','rejected')
  ), alloc AS (
    -- Scope follows the application's regulator; the stamped regulator is used only when the
    -- allocation has no application, so a record moved between regulators never shows twice.
    SELECT COALESCE(ap.regulator_id, al.regulator_id) AS regulator_id, upper(al.currency) AS currency,
           al.amount, al.base_amount, al.base_currency, al.reporting_amount, al.reporting_currency,
           -- Money paid back out of this payment for this fee, up to the position date.
           LEAST(al.amount, COALESCE((SELECT sum(l.amount) FROM public.fee_ledger_entries l
                      WHERE l.entry_type = 'REFUND' AND l.payment_id = al.payment_id
                        AND l.assessment_id = al.assessment_id
                        AND (l.created_at AT TIME ZONE 'UTC')::date <= v_as_of), 0)) AS refunded
      FROM public.fee_payment_allocations al
      LEFT JOIN public.fee_assessments fa ON fa.id = al.assessment_id
      LEFT JOIN public.applications ap ON ap.id = fa.application_id
     WHERE al.reversed_at IS NULL
       AND (al.allocated_at AT TIME ZONE 'UTC')::date <= v_as_of
       AND (_regulator_id IS NULL OR COALESCE(ap.regulator_id, al.regulator_id) = _regulator_id)
       AND (v_sa OR COALESCE(ap.regulator_id, al.regulator_id) = ANY (v_regs))
  )
  SELECT jsonb_build_object(
    'as_of', v_as_of,
    'generated_at', now(),
    'row_count', (SELECT count(*) FROM open_items),
    'excluded_closed', (SELECT count(*) FROM unpaid) - (SELECT count(*) FROM open_items),
    'rows', COALESCE((SELECT jsonb_agg(to_jsonb(r) ORDER BY r.days_overdue DESC, r.assessment_number)
                        FROM (SELECT o.id AS assessment_id, o.assessment_number, o.application_id, o.application_number,
                                     o.application_status, o.request_kind, o.matter_kind, o.regulator_name,
                                     o.party_name, o.entity_id, o.currency, o.assessed_total, o.outstanding,
                                     o.awaiting_finance, o.assessed_at, o.due_date, o.days_overdue, o.bucket
                                FROM open_items o ORDER BY o.days_overdue DESC, o.assessment_number LIMIT 500) r), '[]'::jsonb),
    'totals_by_currency', COALESCE((SELECT jsonb_agg(to_jsonb(t) ORDER BY t.currency)
                        FROM (SELECT o.currency, count(*) AS assessments, ROUND(sum(o.outstanding),2) AS outstanding,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'CURRENT'),0),2) AS current,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D1_30'),0),2) AS d1_30,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D31_60'),0),2) AS d31_60,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D61_90'),0),2) AS d61_90,
                                     ROUND(COALESCE(sum(o.outstanding) FILTER (WHERE o.bucket = 'D90_PLUS'),0),2) AS d90_plus
                                FROM open_items o GROUP BY o.currency) t), '[]'::jsonb),
    'balances_by_party', COALESCE((SELECT jsonb_agg(to_jsonb(b) ORDER BY b.outstanding DESC, b.party_name)
                        FROM (SELECT o.party_name, o.entity_id, o.regulator_name, o.currency, count(*) AS assessments,
                                     ROUND(sum(o.outstanding),2) AS outstanding, max(o.days_overdue) AS oldest_days_overdue
                                FROM open_items o GROUP BY o.party_name, o.entity_id, o.regulator_name, o.currency
                               ORDER BY sum(o.outstanding) DESC LIMIT 200) b), '[]'::jsonb),
    'collections', COALESCE((SELECT jsonb_agg(to_jsonb(c) ORDER BY c.regulator_name, c.currency)
                        FROM (SELECT COALESCE(rg.name,'Not recorded') AS regulator_name, x.currency,
                                     count(*) AS allocations, ROUND(sum(x.amount),2) AS collected,
                                     ROUND(COALESCE(sum(x.refunded),0),2) AS refunded,
                                     ROUND(sum(x.amount) - COALESCE(sum(x.refunded),0),2) AS net_collected,
                                     mc.base_currency, mc.reporting_currency,
                                     ROUND(COALESCE(sum(CASE WHEN x.base_currency = mc.base_currency THEN x.base_amount
                                                             WHEN x.currency = mc.base_currency THEN x.amount END),0),2) AS base_amount,
                                     ROUND(COALESCE(sum(CASE WHEN x.reporting_currency = mc.reporting_currency THEN x.reporting_amount
                                                             WHEN x.currency = mc.reporting_currency THEN x.amount
                                                             WHEN x.base_currency = mc.reporting_currency THEN x.base_amount END),0),2) AS reporting_amount,
                                     count(*) FILTER (WHERE x.reporting_currency IS DISTINCT FROM mc.reporting_currency
                                                        AND x.currency <> mc.reporting_currency
                                                        AND x.base_currency IS DISTINCT FROM mc.reporting_currency) AS unconverted_allocations
                                FROM alloc x
                                LEFT JOIN public.regulators rg ON rg.id = x.regulator_id
                                CROSS JOIN LATERAL public.monetary_config_resolve(x.regulator_id) mc
                               GROUP BY rg.name, x.currency, mc.base_currency, mc.reporting_currency) c), '[]'::jsonb)
  ) INTO v_out;
  RETURN v_out;
END $function$;
