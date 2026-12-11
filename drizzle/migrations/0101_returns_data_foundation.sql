-- Fix 2 of 12: Returns data foundation (RET-01, RET-02, PRU-32, RET-15 / PRU-16).
-- Routine and trigger definitions only. No business rows are inserted, updated or deleted.
-- Rollback: .lovable/reviews/returns-prudential/rollback-0101.sql

CREATE INDEX IF NOT EXISTS idx_rffr_form_response
  ON public.return_filing_form_requirements (form_response_id)
  WHERE form_response_id IS NOT NULL;

-- ---------------------------------------------------------------------------
-- PRU-32: decimal-only arithmetic evaluator (+ - * / and brackets). No dynamic SQL.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.returns_eval_arithmetic(_expr text)
 RETURNS numeric
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
DECLARE
  v_clean text := regexp_replace(COALESCE(_expr, ''), '\s', '', 'g');
  v_tokens text[]; v_tok text; v_top text; v_prev text := 'start';
  v_out text[] := '{}'; v_ops text[] := '{}'; v_stack numeric[] := '{}';
  v_prec int; v_top_prec int; v_a numeric; v_b numeric; v_n int;
BEGIN
  IF v_clean = '' OR v_clean !~ '^[0-9+\-*/().]+$' THEN
    RAISE EXCEPTION 'Formula is not plain arithmetic';
  END IF;
  SELECT array_agg(m[1]) INTO v_tokens
    FROM regexp_matches(v_clean, '(\d+\.?\d*|\.\d+|[-+*/()])', 'g') AS m;
  IF v_tokens IS NULL OR array_to_string(v_tokens, '') <> v_clean THEN
    RAISE EXCEPTION 'Formula is not plain arithmetic';
  END IF;

  FOREACH v_tok IN ARRAY v_tokens LOOP
    IF v_tok ~ '^[0-9.]' THEN
      IF v_prev = 'value' THEN RAISE EXCEPTION 'Formula is malformed'; END IF;
      v_out := v_out || v_tok; v_prev := 'value';
    ELSIF v_tok = '(' THEN
      IF v_prev = 'value' THEN RAISE EXCEPTION 'Formula is malformed'; END IF;
      v_ops := v_ops || v_tok; v_prev := 'open';
    ELSIF v_tok = ')' THEN
      IF v_prev <> 'value' THEN RAISE EXCEPTION 'Formula is malformed'; END IF;
      LOOP
        v_n := cardinality(v_ops);
        IF v_n = 0 THEN RAISE EXCEPTION 'Formula has unbalanced brackets'; END IF;
        v_top := v_ops[v_n]; v_ops := v_ops[1:v_n - 1];
        EXIT WHEN v_top = '(';
        v_out := v_out || v_top;
      END LOOP;
      v_prev := 'value';
    ELSIF v_tok IN ('+','-') AND v_prev <> 'value' THEN
      -- unary sign
      IF v_tok = '-' THEN v_ops := v_ops || 'u'::text; END IF;
      v_prev := 'operator';
    ELSE
      IF v_prev <> 'value' THEN RAISE EXCEPTION 'Formula is malformed'; END IF;
      v_prec := CASE WHEN v_tok IN ('*','/') THEN 2 ELSE 1 END;
      LOOP
        v_n := cardinality(v_ops);
        EXIT WHEN v_n = 0;
        v_top := v_ops[v_n];
        EXIT WHEN v_top = '(';
        v_top_prec := CASE WHEN v_top = 'u' THEN 3 WHEN v_top IN ('*','/') THEN 2 ELSE 1 END;
        EXIT WHEN v_top_prec < v_prec;
        v_out := v_out || v_top; v_ops := v_ops[1:v_n - 1];
      END LOOP;
      v_ops := v_ops || v_tok; v_prev := 'operator';
    END IF;
  END LOOP;
  IF v_prev <> 'value' THEN RAISE EXCEPTION 'Formula is malformed'; END IF;
  LOOP
    v_n := cardinality(v_ops);
    EXIT WHEN v_n = 0;
    v_top := v_ops[v_n]; v_ops := v_ops[1:v_n - 1];
    IF v_top = '(' THEN RAISE EXCEPTION 'Formula has unbalanced brackets'; END IF;
    v_out := v_out || v_top;
  END LOOP;

  FOREACH v_tok IN ARRAY v_out LOOP
    v_n := cardinality(v_stack);
    IF v_tok ~ '^[0-9.]' THEN
      v_stack := v_stack || v_tok::numeric;
    ELSIF v_tok = 'u' THEN
      IF v_n < 1 THEN RAISE EXCEPTION 'Formula is malformed'; END IF;
      v_stack[v_n] := -v_stack[v_n];
    ELSE
      IF v_n < 2 THEN RAISE EXCEPTION 'Formula is malformed'; END IF;
      v_a := v_stack[v_n - 1]; v_b := v_stack[v_n];
      v_stack := v_stack[1:v_n - 2];
      v_stack := v_stack || CASE v_tok WHEN '+' THEN v_a + v_b WHEN '-' THEN v_a - v_b
                                       WHEN '*' THEN v_a * v_b ELSE v_a / v_b END;
    END IF;
  END LOOP;
  IF cardinality(v_stack) <> 1 THEN RAISE EXCEPTION 'Formula is malformed'; END IF;
  RETURN v_stack[1];
END $function$;

REVOKE ALL ON FUNCTION public.returns_eval_arithmetic(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.returns_eval_arithmetic(text) TO service_role;

-- ---------------------------------------------------------------------------
-- RET-01: extract reported metrics from the answers themselves.
-- form_submission_values (when present) still wins; legacy evidence rows are kept.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.returns_extract_metrics(_version_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v record; a record; v_count int := 0;
        v_num numeric; v_text text; v_bool boolean; v_date date; v_raw text;
BEGIN
  SELECT v2.id, f.entity_id, f.reporting_period_id INTO v
    FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
   WHERE v2.id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;

  DELETE FROM public.return_metric_values
   WHERE return_filing_version_id = _version_id AND source_kind <> 'LEGACY_EVIDENCE';

  -- Source 1 (priority): normalised submission values.
  INSERT INTO public.return_metric_values(
    return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id,
    value_numeric, value_text, value_boolean, value_date, availability, source_kind,
    source_form_response_id, source_form_version_id, source_field_definition_id)
  SELECT DISTINCT ON (fd.regulatory_metric_id)
         _version_id, v.entity_id, fd.regulatory_metric_id, v.reporting_period_id,
         sv.value_number, sv.value_text, sv.value_boolean, sv.value_date,
         CASE WHEN sv.value_number IS NULL AND sv.value_text IS NULL
                   AND sv.value_boolean IS NULL AND sv.value_date IS NULL
              THEN 'NOT_AVAILABLE' ELSE 'AVAILABLE' END,
         'REPORTED', sv.response_id, sv.form_version_id, fd.id
    FROM public.return_filing_form_requirements r
    JOIN public.form_submission_values sv ON sv.response_id = r.form_response_id
    JOIN public.form_field_definitions fd ON fd.id = sv.form_field_definition_id
   WHERE r.return_filing_version_id = _version_id
     AND fd.regulatory_metric_id IS NOT NULL
     AND COALESCE(sv.repeat_index, 0) = 0
   ORDER BY fd.regulatory_metric_id, sv.created_at DESC
  ON CONFLICT (return_filing_version_id, regulatory_metric_id) DO NOTHING;

  -- Source 2: the answers (form_responses.response_data) of each part of this version,
  -- through the field-to-metric binding of the form version pinned on that part.
  FOR a IN
    SELECT DISTINCT ON (fd.regulatory_metric_id)
           fd.regulatory_metric_id AS metric_id, fd.id AS field_definition_id,
           m.data_type, resp.id AS response_id, r.form_version_id,
           CASE WHEN jsonb_typeof(resp.response_data -> ff.field_name) IN ('object','array','null')
                THEN NULL ELSE NULLIF(btrim(resp.response_data ->> ff.field_name), '') END AS raw
      FROM public.return_filing_form_requirements r
      JOIN public.form_responses resp ON resp.id = r.form_response_id
      JOIN public.form_fields ff ON ff.version_id = r.form_version_id
      JOIN public.form_field_definitions fd
        ON (fd.id = ff.form_field_definition_id
            OR (ff.form_field_definition_id IS NULL
                AND fd.template_id = r.form_template_id AND fd.field_key = ff.field_name))
      JOIN public.regulatory_metrics m ON m.id = fd.regulatory_metric_id
     WHERE r.return_filing_version_id = _version_id
       AND fd.regulatory_metric_id IS NOT NULL
     ORDER BY fd.regulatory_metric_id,
              (CASE WHEN jsonb_typeof(resp.response_data -> ff.field_name) IN ('object','array','null')
                    THEN NULL ELSE NULLIF(btrim(resp.response_data ->> ff.field_name), '') END) IS NULL,
              r.sequence, ff.section_order, ff.sort_order, ff.id
  LOOP
    v_num := NULL; v_text := NULL; v_bool := NULL; v_date := NULL; v_raw := a.raw;
    IF v_raw IS NOT NULL THEN
      IF a.data_type IN ('NUMERIC','INTEGER','PERCENTAGE','CURRENCY') THEN
        v_num := public.returns_parse_numeric(v_raw);
      ELSIF a.data_type = 'BOOLEAN' THEN
        v_bool := CASE WHEN lower(v_raw) IN ('true','yes','y','1') THEN true
                       WHEN lower(v_raw) IN ('false','no','n','0') THEN false END;
      ELSIF a.data_type = 'DATE' THEN
        BEGIN
          v_date := v_raw::date;
        EXCEPTION WHEN OTHERS THEN
          v_date := NULL;
        END;
      ELSE
        v_text := v_raw;
      END IF;
    END IF;

    INSERT INTO public.return_metric_values(
      return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id,
      value_numeric, value_text, value_boolean, value_date, availability, availability_reason,
      source_kind, source_form_response_id, source_form_version_id, source_field_definition_id)
    VALUES (_version_id, v.entity_id, a.metric_id, v.reporting_period_id,
      v_num, v_text, v_bool, v_date,
      CASE WHEN v_num IS NULL AND v_text IS NULL AND v_bool IS NULL AND v_date IS NULL
           THEN 'NOT_AVAILABLE' ELSE 'AVAILABLE' END,
      CASE WHEN v_num IS NULL AND v_text IS NULL AND v_bool IS NULL AND v_date IS NULL
           THEN 'No usable answer was entered for this measurement' END,
      'REPORTED', a.response_id, a.form_version_id, a.field_definition_id)
    ON CONFLICT (return_filing_version_id, regulatory_metric_id) DO NOTHING;
  END LOOP;

  SELECT count(*) INTO v_count FROM public.return_metric_values
   WHERE return_filing_version_id = _version_id;
  RETURN v_count;
END $function$;

-- ---------------------------------------------------------------------------
-- PRU-32 + RET-15 / PRU-16: decimal arithmetic; one rule per metric (latest active
-- version), metrics effective on the period end, inputs belonging to this return,
-- true dependency order.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.returns_calculate_metrics(_version_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v record; rule record; dep text; v_expr text; v_val numeric;
        v_missing boolean; v_dep_val numeric; v_count int := 0;
        v_cands jsonb; v_reported text[]; v_scope uuid[]; v_next uuid[];
        v_scope_codes text[]; v_done text[] := '{}'; v_progress boolean;
BEGIN
  SELECT v2.id, f.entity_id, f.reporting_period_id, p.period_end INTO v
    FROM public.return_filing_versions v2
    JOIN public.return_filings f ON f.id = v2.return_filing_id
    JOIN public.reporting_periods p ON p.id = f.reporting_period_id
   WHERE v2.id = _version_id;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Filing version not found'; END IF;

  -- One rule per metric: the latest active version, for metrics effective on the period end.
  SELECT COALESCE(jsonb_agg(to_jsonb(c)), '[]'::jsonb) INTO v_cands
    FROM (
      SELECT DISTINCT ON (mcr.regulatory_metric_id)
             mcr.id, mcr.regulatory_metric_id AS metric_id, rm.code,
             mcr.dependency_metric_codes AS deps, mcr.expression,
             mcr.on_missing_dependency AS on_missing
        FROM public.metric_calculation_rules mcr
        JOIN public.regulatory_metrics rm ON rm.id = mcr.regulatory_metric_id
       WHERE mcr.is_active AND rm.is_active
         AND rm.effective_from <= v.period_end
         AND (rm.effective_to IS NULL OR rm.effective_to >= v.period_end)
       ORDER BY mcr.regulatory_metric_id, mcr.version DESC
    ) c;

  -- Metrics this return collects: bound to a field of a form pinned on this version,
  -- or already holding a reported / evidence value on this version.
  SELECT COALESCE(array_agg(DISTINCT x.code), '{}') INTO v_reported
    FROM (
      SELECT m.code
        FROM public.return_filing_form_requirements r
        JOIN public.form_fields ff ON ff.version_id = r.form_version_id
        JOIN public.form_field_definitions fd
          ON (fd.id = ff.form_field_definition_id
              OR (ff.form_field_definition_id IS NULL
                  AND fd.template_id = r.form_template_id AND fd.field_key = ff.field_name))
        JOIN public.regulatory_metrics m ON m.id = fd.regulatory_metric_id
       WHERE r.return_filing_version_id = _version_id
      UNION
      SELECT m.code
        FROM public.return_metric_values mv
        JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
       WHERE mv.return_filing_version_id = _version_id AND mv.source_kind <> 'CALCULATED'
    ) x;

  -- Rules in scope: every input is collected by this return or produced by another rule in scope.
  SELECT COALESCE(array_agg(c.id), '{}') INTO v_scope
    FROM jsonb_to_recordset(v_cands) AS c(id uuid);
  LOOP
    SELECT COALESCE(array_agg(c.id), '{}') INTO v_next
      FROM jsonb_to_recordset(v_cands) AS c(id uuid, code text, deps text[])
     WHERE c.id = ANY(v_scope)
       AND NOT EXISTS (
         SELECT 1 FROM unnest(c.deps) d
          WHERE d <> ALL(v_reported)
            AND NOT EXISTS (
              SELECT 1 FROM jsonb_to_recordset(v_cands) AS c2(id uuid, code text)
               WHERE c2.id = ANY(v_scope) AND c2.code = d));
    EXIT WHEN cardinality(v_next) = cardinality(v_scope);
    v_scope := v_next;
  END LOOP;

  SELECT COALESCE(array_agg(c.code), '{}') INTO v_scope_codes
    FROM jsonb_to_recordset(v_cands) AS c(id uuid, code text)
   WHERE c.id = ANY(v_scope);

  -- Dependency order: a rule runs once every calculated input it uses has been run.
  LOOP
    v_progress := false;
    FOR rule IN
      SELECT c.id, c.metric_id, c.code, c.deps, c.expression, c.on_missing
        FROM jsonb_to_recordset(v_cands)
               AS c(id uuid, metric_id uuid, code text, deps text[], expression text, on_missing text)
       WHERE c.id = ANY(v_scope)
         AND c.code <> ALL(v_done)
         AND NOT EXISTS (SELECT 1 FROM unnest(c.deps) d
                          WHERE d = ANY(v_scope_codes) AND d <> ALL(v_done))
       ORDER BY c.code
    LOOP
      v_progress := true;
      v_done := v_done || rule.code;
      v_expr := rule.expression; v_missing := false;
      FOREACH dep IN ARRAY rule.deps LOOP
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
          CASE WHEN rule.on_missing = 'ERROR' THEN 'ERROR' ELSE 'NOT_AVAILABLE' END,
          'A required input measurement was not reported for this period',
          'CALCULATED', rule.id, now())
        ON CONFLICT (return_filing_version_id, regulatory_metric_id) DO UPDATE
          SET availability = EXCLUDED.availability,
              availability_reason = EXCLUDED.availability_reason,
              calculation_rule_id = EXCLUDED.calculation_rule_id,
              calculated_at = now();
        CONTINUE;
      END IF;

      IF v_expr !~ '^[0-9+\-*/(). ]+$' THEN
        RAISE EXCEPTION 'Formula for metric % could not be resolved safely', rule.metric_id;
      END IF;

      -- PRU-32: evaluated in decimal arithmetic only (no integer division, no dynamic SQL).
      BEGIN
        v_val := public.returns_eval_arithmetic(v_expr);
      EXCEPTION WHEN OTHERS THEN
        v_val := NULL;
      END;

      INSERT INTO public.return_metric_values(
        return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id,
        value_numeric, availability, availability_reason, source_kind,
        calculation_rule_id, calculation_inputs, calculated_at)
      VALUES (_version_id, v.entity_id, rule.metric_id, v.reporting_period_id, v_val,
        CASE WHEN v_val IS NULL THEN 'ERROR' ELSE 'AVAILABLE' END,
        CASE WHEN v_val IS NULL THEN 'The formula could not be evaluated for this period' END,
        'CALCULATED', rule.id,
        jsonb_build_object('expression', rule.expression, 'resolved', v_expr), now())
      ON CONFLICT (return_filing_version_id, regulatory_metric_id) DO UPDATE
        SET value_numeric = EXCLUDED.value_numeric,
            availability = EXCLUDED.availability,
            availability_reason = EXCLUDED.availability_reason,
            calculation_rule_id = EXCLUDED.calculation_rule_id,
            calculation_inputs = EXCLUDED.calculation_inputs,
            calculated_at = now();
      v_count := v_count + 1;
    END LOOP;
    EXIT WHEN NOT v_progress;
  END LOOP;

  -- Whatever is left depends on itself through other calculated metrics.
  FOR rule IN
    SELECT c.id, c.metric_id, c.code
      FROM jsonb_to_recordset(v_cands) AS c(id uuid, metric_id uuid, code text)
     WHERE c.id = ANY(v_scope) AND c.code <> ALL(v_done)
  LOOP
    INSERT INTO public.return_metric_values(
      return_filing_version_id, entity_id, regulatory_metric_id, reporting_period_id,
      availability, availability_reason, source_kind, calculation_rule_id, calculated_at)
    VALUES (_version_id, v.entity_id, rule.metric_id, v.reporting_period_id,
      'ERROR', 'The calculation rule for this measurement depends on itself (circular rule)',
      'CALCULATED', rule.id, now())
    ON CONFLICT (return_filing_version_id, regulatory_metric_id) DO UPDATE
      SET availability = EXCLUDED.availability,
          availability_reason = EXCLUDED.availability_reason,
          calculation_rule_id = EXCLUDED.calculation_rule_id,
          calculated_at = now();
  END LOOP;

  RETURN v_count;
END $function$;

-- ---------------------------------------------------------------------------
-- RET-02: an attached answer set must belong to that part of the return.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.returns_attach_form_response(_requirement_id uuid, _form_response_id uuid, _completion text DEFAULT 'COMPLETED'::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_entity uuid; v_status text; v_obligation uuid;
        v_template uuid; v_form_version uuid; resp record;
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

  IF _form_response_id IS NOT NULL THEN
    SELECT fr.id, fr.template_id, fr.version_id, fr.entity_type, fr.entity_id INTO resp
      FROM public.form_responses fr WHERE fr.id = _form_response_id;
    IF resp.id IS NULL THEN
      RAISE EXCEPTION 'The answers could not be found' USING ERRCODE='22023';
    END IF;
    IF resp.entity_type IS DISTINCT FROM 'return_filing_requirement'
       OR resp.entity_id IS DISTINCT FROM _requirement_id THEN
      RAISE EXCEPTION 'These answers do not belong to this part of the return' USING ERRCODE='22023';
    END IF;
    IF resp.template_id IS DISTINCT FROM v_template OR resp.version_id IS DISTINCT FROM v_form_version THEN
      RAISE EXCEPTION 'These answers were entered on a different form or form version than this part of the return requires' USING ERRCODE='22023';
    END IF;
    IF EXISTS (SELECT 1 FROM public.return_filing_form_requirements o
                WHERE o.form_response_id = _form_response_id AND o.id <> _requirement_id) THEN
      RAISE EXCEPTION 'These answers are already attached to another part of a return' USING ERRCODE='22023';
    END IF;
  END IF;

  UPDATE public.return_filing_form_requirements
     SET form_response_id = _form_response_id,
         completion_status = COALESCE(_completion, 'COMPLETED')
   WHERE id = _requirement_id;
END $function$;

-- ---------------------------------------------------------------------------
-- RET-02: answers are locked once the return version is sealed.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.tg_form_responses_return_lock()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_sealed boolean := false;
BEGIN
  -- Trusted backend (no signed-in user), same exemption as the application lock.
  IF auth.uid() IS NULL THEN
    RETURN COALESCE(NEW, OLD);
  END IF;

  IF TG_OP IN ('UPDATE','DELETE') THEN
    IF OLD.entity_type = 'return_filing_requirement' AND OLD.entity_id IS NOT NULL THEN
      SELECT EXISTS (
        SELECT 1 FROM public.return_filing_form_requirements r
          JOIN public.return_filing_versions v ON v.id = r.return_filing_version_id
         WHERE r.id = OLD.entity_id AND v.status NOT IN ('DRAFT','CORRECTION_REQUESTED')) INTO v_sealed;
    END IF;
    IF NOT v_sealed THEN
      -- Indexed lookup; answer sets no return part points to leave here at once.
      SELECT EXISTS (
        SELECT 1 FROM public.return_filing_form_requirements r
          JOIN public.return_filing_versions v ON v.id = r.return_filing_version_id
         WHERE r.form_response_id = OLD.id AND v.status NOT IN ('DRAFT','CORRECTION_REQUESTED')) INTO v_sealed;
    END IF;
  END IF;

  IF NOT v_sealed AND TG_OP IN ('INSERT','UPDATE') THEN
    IF NEW.entity_type = 'return_filing_requirement' AND NEW.entity_id IS NOT NULL THEN
      SELECT EXISTS (
        SELECT 1 FROM public.return_filing_form_requirements r
          JOIN public.return_filing_versions v ON v.id = r.return_filing_version_id
         WHERE r.id = NEW.entity_id AND v.status NOT IN ('DRAFT','CORRECTION_REQUESTED')) INTO v_sealed;
    END IF;
  END IF;

  IF v_sealed THEN
    RAISE EXCEPTION 'RETURN_LOCKED: This return has been submitted and its answers can no longer be changed.'
      USING ERRCODE = '42501';
  END IF;
  RETURN COALESCE(NEW, OLD);
END $function$;

REVOKE ALL ON FUNCTION public.tg_form_responses_return_lock() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_form_responses_return_lock ON public.form_responses;
CREATE TRIGGER trg_form_responses_return_lock
  BEFORE INSERT OR UPDATE OR DELETE ON public.form_responses
  FOR EACH ROW EXECUTE FUNCTION public.tg_form_responses_return_lock();