-- Returns data foundation (RET-01, RET-02, RET-15, PRU-16), 2026-12-07. No business rows are changed.
-- Rollback: .lovable/reviews/returns-prudential-fix/0088-metric-extraction.ROLLBACK.sql
--
-- RET-01  Entered return answers never reached the metrics: extraction read only form_submission_values,
--         which nothing writes. Metrics are now taken from the answers themselves (form_responses.response_data)
--         through the field -> metric binding on form_field_definitions. form_submission_values, where present,
--         still takes priority, so certification datasets behave as before.
-- RET-02  Answers of a submitted, under-review or accepted return could still be changed by their author.
--         They are now locked once the return version is sealed; attaching an answer set checks that it
--         belongs to that part of the return.
-- PRU-32  (found while testing) Whole-number inputs were substituted as integer literals, so a ratio such as
--         1200 / 10000 * 100 evaluated with integer division to 0. Every number in a resolved formula is now a
--         decimal before evaluation.
-- RET-15 / PRU-16  The calculation ran every active rule on every return, in "number of inputs" order.
--         It now runs the latest active rule version per metric, in true dependency order, only for metrics
--         effective on the period end and only when all inputs belong to this return.

-- Safe date reader for answers typed as text.
CREATE OR REPLACE FUNCTION public.returns_try_date(_raw text)
RETURNS date LANGUAGE plpgsql IMMUTABLE SET search_path = public AS $$
BEGIN
  IF _raw IS NULL OR btrim(_raw) = '' THEN RETURN NULL; END IF;
  RETURN left(btrim(_raw), 10)::date;
EXCEPTION WHEN others THEN
  RETURN NULL;
END $$;
REVOKE ALL ON FUNCTION public.returns_try_date(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_try_date(text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.returns_extract_metrics(_version_id uuid)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v record; v_count int := 0;
BEGIN
  SELECT v2.id, v2.status, f.entity_id, f.reporting_period_id INTO v
    FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;

  -- A sealed version's reported values are part of its record and are never rewritten.
  IF v.status IN ('DRAFT','CORRECTION_REQUESTED') THEN
    DELETE FROM public.return_metric_values
     WHERE return_filing_version_id = _version_id AND source_kind <> 'LEGACY_EVIDENCE';

    INSERT INTO public.return_metric_values(
      return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id,
      value_numeric, value_text, value_boolean, value_date, availability, availability_reason, source_kind,
      source_form_response_id, source_form_version_id, source_field_definition_id)
    SELECT DISTINCT ON (src.metric_id)
           _version_id, v.entity_id, src.metric_id, v.reporting_period_id,
           src.num, src.txt, src.bool, src.dt,
           CASE
             WHEN src.num IS NULL AND src.txt IS NULL AND src.bool IS NULL AND src.dt IS NULL THEN 'NOT_AVAILABLE'
             WHEN src.data_type IN ('NUMERIC','INTEGER','PERCENTAGE','CURRENCY') AND src.num IS NULL THEN 'ERROR'
             WHEN src.data_type = 'BOOLEAN' AND src.bool IS NULL THEN 'ERROR'
             WHEN src.data_type = 'DATE' AND src.dt IS NULL THEN 'ERROR'
             ELSE 'AVAILABLE'
           END,
           CASE
             WHEN src.num IS NULL AND src.txt IS NULL AND src.bool IS NULL AND src.dt IS NULL
               THEN 'No value was reported for this measurement'
             WHEN src.data_type IN ('NUMERIC','INTEGER','PERCENTAGE','CURRENCY') AND src.num IS NULL
               THEN 'The reported value is not a number: ' || left(src.txt, 60)
             WHEN src.data_type = 'BOOLEAN' AND src.bool IS NULL
               THEN 'The reported value is not yes or no: ' || left(src.txt, 60)
             WHEN src.data_type = 'DATE' AND src.dt IS NULL
               THEN 'The reported value is not a date: ' || left(src.txt, 60)
           END,
           'REPORTED', src.response_id, src.form_version_id, src.field_id
      FROM (
        -- 1) Structured values, where a writer produced them (certification datasets).
        SELECT 1 AS prio, fd.regulatory_metric_id AS metric_id, m.data_type,
               sv.value_number AS num, sv.value_text AS txt, sv.value_boolean AS bool, sv.value_date AS dt,
               sv.response_id, sv.form_version_id, fd.id AS field_id, sv.created_at AS ts
          FROM public.return_filing_form_requirements r
          JOIN public.form_submission_values sv ON sv.response_id = r.form_response_id
          JOIN public.form_field_definitions fd ON fd.id = sv.form_field_definition_id
          JOIN public.regulatory_metrics m ON m.id = fd.regulatory_metric_id
         WHERE r.return_filing_version_id = _version_id
           AND fd.regulatory_metric_id IS NOT NULL
           AND COALESCE(sv.repeat_index, 0) = 0
        UNION ALL
        -- 2) The answers as entered: response_data keyed by the bound field's field_key.
        SELECT 2, fd.regulatory_metric_id, m.data_type,
               CASE WHEN m.data_type IN ('NUMERIC','INTEGER','PERCENTAGE','CURRENCY')
                    THEN public.returns_parse_numeric(a.raw) END,
               a.raw,
               CASE WHEN m.data_type = 'BOOLEAN' THEN
                      CASE WHEN lower(a.raw) IN ('true','yes','y','1') THEN true
                           WHEN lower(a.raw) IN ('false','no','n','0') THEN false END END,
               CASE WHEN m.data_type = 'DATE' THEN public.returns_try_date(a.raw) END,
               resp.id, resp.version_id, fd.id, resp.updated_at
          FROM public.return_filing_form_requirements r
          JOIN public.form_responses resp ON resp.id = r.form_response_id
          JOIN public.form_field_definitions fd
            ON fd.template_id = r.form_template_id AND fd.is_active AND fd.regulatory_metric_id IS NOT NULL
          JOIN public.regulatory_metrics m ON m.id = fd.regulatory_metric_id
          CROSS JOIN LATERAL (
            SELECT NULLIF(btrim(
                     CASE WHEN jsonb_typeof(j.val) IN ('string','number','boolean') THEN j.val #>> '{}' END), '') AS raw
              FROM (SELECT CASE WHEN jsonb_typeof(resp.response_data -> fd.field_key) = 'object'
                                     AND (resp.response_data -> fd.field_key) ? 'value'
                                THEN resp.response_data -> fd.field_key -> 'value'
                                ELSE resp.response_data -> fd.field_key END AS val) j
          ) a
         WHERE r.return_filing_version_id = _version_id
           AND resp.response_data ? fd.field_key
      ) src
     ORDER BY src.metric_id, src.prio, src.ts DESC
    ON CONFLICT (return_filing_version_id, regulatory_metric_id) DO NOTHING;
  END IF;

  SELECT count(*) INTO v_count FROM public.return_metric_values
   WHERE return_filing_version_id = _version_id;
  RETURN v_count;
END $$;
REVOKE EXECUTE ON FUNCTION public.returns_extract_metrics(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_extract_metrics(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.returns_calculate_metrics(_version_id uuid)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v record; rule record; dep text; v_expr text; v_val numeric;
        v_missing boolean; v_dep_val numeric; v_count int := 0;
        v_done uuid[] := '{}'; v_progress boolean; v_pass int := 0;
BEGIN
  SELECT v2.id, f.entity_id, f.reporting_period_id, p.period_end INTO v
    FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
    LEFT JOIN public.reporting_periods p ON p.id = f.reporting_period_id
   WHERE v2.id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;

  -- Each pass calculates the metrics whose inputs all exist for this return (reported, or calculated in an
  -- earlier pass), so a ratio built on other ratios always uses this run's values. Rules whose inputs are
  -- not part of this return are not applicable and write nothing.
  LOOP
    v_pass := v_pass + 1;
    v_progress := false;
    FOR rule IN
      SELECT DISTINCT ON (mcr.regulatory_metric_id) mcr.*, rm.id AS metric_id
        FROM public.metric_calculation_rules mcr
        JOIN public.regulatory_metrics rm ON rm.id = mcr.regulatory_metric_id
       WHERE mcr.is_active AND rm.is_active
         AND NOT (rm.id = ANY (v_done))
         AND (v.period_end IS NULL
              OR (rm.effective_from <= v.period_end AND (rm.effective_to IS NULL OR rm.effective_to >= v.period_end)))
       ORDER BY mcr.regulatory_metric_id, mcr.version DESC
    LOOP
      IF EXISTS (
        SELECT 1 FROM unnest(COALESCE(rule.dependency_metric_codes, '{}'::text[])) d(code)
         WHERE NOT EXISTS (
           SELECT 1 FROM public.return_metric_values mv
             JOIN public.regulatory_metrics m2 ON m2.id = mv.regulatory_metric_id
            WHERE mv.return_filing_version_id = _version_id AND m2.code = d.code
              AND (mv.source_kind <> 'CALCULATED' OR m2.id = ANY (v_done)))
      ) THEN
        CONTINUE;  -- not applicable yet (or not at all) for this return
      END IF;

      v_done := v_done || rule.metric_id;
      v_progress := true;
      v_expr := rule.expression; v_missing := false;
      FOREACH dep IN ARRAY COALESCE(rule.dependency_metric_codes, '{}'::text[]) LOOP
        SELECT mv.value_numeric INTO v_dep_val
          FROM public.return_metric_values mv
          JOIN public.regulatory_metrics m2 ON m2.id = mv.regulatory_metric_id
         WHERE mv.return_filing_version_id = _version_id AND m2.code = dep
           AND mv.availability = 'AVAILABLE';
        IF v_dep_val IS NULL THEN v_missing := true; EXIT; END IF;
        v_expr := regexp_replace(v_expr, '\m' || dep || '\M', '(' || v_dep_val::text || ')', 'gi');
      END LOOP;

      IF v_missing THEN
        INSERT INTO public.return_metric_values(
          return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id,
          availability, availability_reason, source_kind, calculation_rule_id, calculated_at)
        VALUES (_version_id, v.entity_id, rule.metric_id, v.reporting_period_id,
          CASE WHEN rule.on_missing_dependency = 'ERROR' THEN 'ERROR' ELSE 'NOT_AVAILABLE' END,
          'A required input measurement was not reported for this period',
          'CALCULATED', rule.id, now())
        ON CONFLICT (return_filing_version_id, regulatory_metric_id) DO UPDATE
          SET value_numeric = NULL,
              availability = EXCLUDED.availability,
              availability_reason = EXCLUDED.availability_reason,
              source_kind = 'CALCULATED',
              calculation_rule_id = EXCLUDED.calculation_rule_id,
              calculation_inputs = NULL,
              calculated_at = now();
        v_count := v_count + 1;
        CONTINUE;
      END IF;

      IF v_expr !~ '^[0-9+\-*/(). ]+$' THEN
        RAISE EXCEPTION 'Formula for metric % could not be resolved safely', rule.metric_id;
      END IF;
      -- Every whole number becomes a decimal so division is exact (1200 / 10000 was integer division = 0).
      v_expr := regexp_replace(v_expr, '(?<![0-9.])([0-9]+)(?![0-9.])', '\1.0', 'g');

      BEGIN
        EXECUTE format('SELECT (%s)::numeric', v_expr) INTO v_val;
      EXCEPTION WHEN OTHERS THEN
        v_val := NULL;
      END;

      INSERT INTO public.return_metric_values(
        return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id,
        value_numeric, availability, availability_reason, source_kind,
        calculation_rule_id, calculation_inputs, calculated_at)
      VALUES (_version_id, v.entity_id, rule.metric_id, v.reporting_period_id, v_val,
        CASE WHEN v_val IS NULL THEN 'ERROR' ELSE 'AVAILABLE' END,
        CASE WHEN v_val IS NULL THEN 'The formula could not be evaluated for this period (for example a division by zero)' END,
        'CALCULATED', rule.id,
        jsonb_build_object('expression', rule.expression, 'resolved', v_expr,
                           'rule_version', rule.version, 'pass', v_pass), now())
      ON CONFLICT (return_filing_version_id, regulatory_metric_id) DO UPDATE
        SET value_numeric = EXCLUDED.value_numeric,
            availability = EXCLUDED.availability,
            availability_reason = EXCLUDED.availability_reason,
            source_kind = 'CALCULATED',
            calculation_rule_id = EXCLUDED.calculation_rule_id,
            calculation_inputs = EXCLUDED.calculation_inputs,
            calculated_at = now();
      v_count := v_count + 1;
    END LOOP;
    EXIT WHEN NOT v_progress OR v_pass >= 25;
  END LOOP;

  RETURN v_count;
END $$;
REVOKE EXECUTE ON FUNCTION public.returns_calculate_metrics(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_calculate_metrics(uuid) TO service_role;

-- RET-02: answers of a sealed return version cannot be changed, replaced or deleted.
CREATE OR REPLACE FUNCTION public.returns_requirement_editable(_requirement_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT COALESCE((
    SELECT v.status IN ('DRAFT','CORRECTION_REQUESTED')
      FROM public.return_filing_form_requirements r
      JOIN public.return_filing_versions v ON v.id = r.return_filing_version_id
     WHERE r.id = _requirement_id), true);
$$;
REVOKE ALL ON FUNCTION public.returns_requirement_editable(uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.tg_form_responses_return_lock()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
BEGIN
  IF COALESCE(current_setting('app.workflow_mutation_context', true), '') = 'trusted' THEN
    RETURN COALESCE(NEW, OLD);
  END IF;
  IF TG_OP IN ('UPDATE','DELETE') THEN
    IF EXISTS (SELECT 1
                 FROM public.return_filing_form_requirements r
                 JOIN public.return_filing_versions v ON v.id = r.return_filing_version_id
                WHERE r.form_response_id = OLD.id
                  AND v.status NOT IN ('DRAFT','CORRECTION_REQUESTED'))
       OR (OLD.entity_type = 'return_filing_requirement' AND OLD.entity_id IS NOT NULL
           AND NOT public.returns_requirement_editable(OLD.entity_id)) THEN
      RAISE EXCEPTION 'RETURN_LOCKED: This return has been submitted and its answers can no longer be changed.'
        USING ERRCODE = '42501';
    END IF;
  END IF;
  IF TG_OP IN ('INSERT','UPDATE') AND NEW.entity_type = 'return_filing_requirement' AND NEW.entity_id IS NOT NULL
     AND NOT public.returns_requirement_editable(NEW.entity_id) THEN
    RAISE EXCEPTION 'RETURN_LOCKED: This return has been submitted and its answers can no longer be changed.'
      USING ERRCODE = '42501';
  END IF;
  RETURN COALESCE(NEW, OLD);
END $fn$;
REVOKE ALL ON FUNCTION public.tg_form_responses_return_lock() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_form_responses_return_lock ON public.form_responses;
CREATE TRIGGER trg_form_responses_return_lock
  BEFORE INSERT OR UPDATE OR DELETE ON public.form_responses
  FOR EACH ROW EXECUTE FUNCTION public.tg_form_responses_return_lock();

-- RET-02: an answer set can be attached only to the part of the return it was written for, on the
-- pinned form version.
CREATE OR REPLACE FUNCTION public.returns_attach_form_response(_requirement_id uuid, _form_response_id uuid, _completion text DEFAULT 'COMPLETED'::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_entity uuid; v_status text; v_obligation uuid; v_template uuid; v_form_version uuid; resp record;
BEGIN
  SELECT f.entity_id, v.status, f.entity_reporting_obligation_id, r.form_template_id, r.form_version_id
    INTO v_entity, v_status, v_obligation, v_template, v_form_version
    FROM public.return_filing_form_requirements r
    JOIN public.return_filing_versions v ON v.id = r.return_filing_version_id
    JOIN public.return_filings f ON f.id = v.return_filing_id
   WHERE r.id = _requirement_id;
  IF v_entity IS NULL THEN RAISE EXCEPTION 'Form requirement not found'; END IF;
  IF NOT public.returns_can_prepare_obligation(v_obligation) THEN
    RAISE EXCEPTION 'You are not authorised to prepare returns for this entity' USING ERRCODE='42501';
  END IF;
  IF v_status NOT IN ('DRAFT','CORRECTION_REQUESTED') THEN
    RAISE EXCEPTION 'This filing version is no longer editable';
  END IF;
  IF COALESCE(_completion, 'COMPLETED') NOT IN ('COMPLETED','IN_PROGRESS') THEN
    RAISE EXCEPTION 'Unknown completion status %', _completion USING ERRCODE = '22023';
  END IF;

  SELECT id, template_id, version_id, entity_type, entity_id INTO resp
    FROM public.form_responses WHERE id = _form_response_id;
  IF resp.id IS NULL
     OR resp.template_id IS DISTINCT FROM v_template
     OR resp.version_id IS DISTINCT FROM v_form_version
     OR NOT (resp.entity_type IS NULL
             OR (resp.entity_type = 'return_filing_requirement' AND resp.entity_id = _requirement_id)) THEN
    RAISE EXCEPTION 'These answers do not belong to this part of the return' USING ERRCODE = '42501';
  END IF;

  UPDATE public.return_filing_form_requirements
     SET form_response_id = _form_response_id,
         completion_status = COALESCE(_completion, 'COMPLETED')
   WHERE id = _requirement_id;
END $function$;
REVOKE ALL ON FUNCTION public.returns_attach_form_response(uuid, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.returns_attach_form_response(uuid, uuid, text) TO authenticated;
