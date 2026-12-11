-- Fix 8 of 12 (part 1 of 2): prudential assessments and risk of record (PRU-05, PRU-06, PRU-07, PRU-08)
-- Existing assessment rows are not changed. Rows written: one risk-of-record row per institution (backfill, end of file).

ALTER TABLE public.prudential_assessments
  ADD COLUMN IF NOT EXISTS no_filing_relied_on boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS no_filing_reason text;

-- ---------------------------------------------------------------- contributors
CREATE TABLE IF NOT EXISTS public.prudential_assessment_contributors (
  assessment_id uuid NOT NULL REFERENCES public.prudential_assessments(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  first_saved_at timestamptz NOT NULL DEFAULT now(),
  last_saved_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (assessment_id, user_id)
);
CREATE INDEX IF NOT EXISTS prudential_assessment_contributors_user_idx ON public.prudential_assessment_contributors (user_id);
REVOKE ALL ON public.prudential_assessment_contributors FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.prudential_assessment_contributors TO service_role;
ALTER TABLE public.prudential_assessment_contributors ENABLE ROW LEVEL SECURITY;

-- ---------------------------------------------------------------- risk of record
CREATE TABLE IF NOT EXISTS public.prudential_risk_of_record (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  entity_id uuid NOT NULL REFERENCES public.licensees(id) ON DELETE CASCADE,
  version_number integer NOT NULL,
  assessment_id uuid NOT NULL REFERENCES public.prudential_assessments(id) ON DELETE CASCADE,
  overall_rating text,
  component_ratings jsonb NOT NULL DEFAULT '[]'::jsonb,
  period_start date,
  period_end date,
  return_filing_id uuid REFERENCES public.return_filings(id),
  return_filing_version_id uuid REFERENCES public.return_filing_versions(id),
  evidence jsonb NOT NULL DEFAULT '{}'::jsonb,
  reviewed_by uuid,
  approved_by uuid,
  approved_at timestamptz,
  published_at timestamptz NOT NULL DEFAULT now(),
  is_current boolean NOT NULL DEFAULT false,
  superseded_at timestamptz,
  superseded_by uuid REFERENCES public.prudential_risk_of_record(id),
  source text NOT NULL DEFAULT 'approval' CHECK (source IN ('approval','backfill')),
  CONSTRAINT prudential_risk_of_record_version_uq UNIQUE (entity_id, version_number),
  CONSTRAINT prudential_risk_of_record_assessment_uq UNIQUE (assessment_id)
);
CREATE UNIQUE INDEX IF NOT EXISTS prudential_risk_of_record_one_current
  ON public.prudential_risk_of_record (entity_id) WHERE is_current;
CREATE INDEX IF NOT EXISTS prudential_risk_of_record_filing_idx ON public.prudential_risk_of_record (return_filing_id);
CREATE INDEX IF NOT EXISTS prudential_risk_of_record_version_idx ON public.prudential_risk_of_record (return_filing_version_id);
CREATE INDEX IF NOT EXISTS prudential_risk_of_record_superseded_by_idx ON public.prudential_risk_of_record (superseded_by);

REVOKE ALL ON public.prudential_risk_of_record FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.prudential_risk_of_record TO authenticated;
GRANT ALL ON public.prudential_risk_of_record TO service_role;
ALTER TABLE public.prudential_risk_of_record ENABLE ROW LEVEL SECURITY;

-- Staff only: an institution link or membership never qualifies.
CREATE OR REPLACE FUNCTION public.prudential_risk_of_record_can_read(_user uuid, _entity_id uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
  SELECT _user IS NOT NULL AND (
    public.is_super_admin(_user)
    OR (public.is_internal_staff(_user) AND (
          public.has_permission(_user,'prudential_supervision','view_all_entities')
          OR (public.has_permission(_user,'prudential_supervision','view')
              AND public.user_has_entity_assignment(_user, _entity_id,
                    public.regulatory_function_for_module('prudential_supervision')))
       ))
  );
$fn$;
REVOKE ALL ON FUNCTION public.prudential_risk_of_record_can_read(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_risk_of_record_can_read(uuid, uuid) TO authenticated, service_role;

DROP POLICY IF EXISTS prudential_risk_of_record_read ON public.prudential_risk_of_record;
CREATE POLICY prudential_risk_of_record_read ON public.prudential_risk_of_record
  FOR SELECT TO authenticated
  USING (public.prudential_risk_of_record_can_read(auth.uid(), entity_id));

CREATE OR REPLACE FUNCTION public.trg_prudential_risk_of_record_guard()
RETURNS trigger
LANGUAGE plpgsql SET search_path TO 'public'
AS $fn$
BEGIN
  IF current_user IN ('authenticated', 'anon') THEN
    RAISE EXCEPTION 'prudential_risk_of_record_via_approval_only' USING ERRCODE = '42501';
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  IF TG_OP = 'UPDATE' THEN
    IF (to_jsonb(NEW) - 'is_current' - 'superseded_at' - 'superseded_by')
       IS DISTINCT FROM (to_jsonb(OLD) - 'is_current' - 'superseded_at' - 'superseded_by') THEN
      RAISE EXCEPTION 'prudential_risk_of_record_entry_is_immutable' USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END $fn$;
DROP TRIGGER IF EXISTS trg_prudential_risk_of_record_guard ON public.prudential_risk_of_record;
CREATE TRIGGER trg_prudential_risk_of_record_guard
  BEFORE INSERT OR UPDATE OR DELETE ON public.prudential_risk_of_record
  FOR EACH ROW EXECUTE FUNCTION public.trg_prudential_risk_of_record_guard();

-- ---------------------------------------------------------------- internal helpers
CREATE OR REPLACE FUNCTION public.prudential_assessment_contributor_record(_assessment_id uuid)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $fn$
BEGIN
  IF auth.uid() IS NULL THEN RETURN; END IF;
  INSERT INTO public.prudential_assessment_contributors(assessment_id, user_id)
  VALUES (_assessment_id, auth.uid())
  ON CONFLICT (assessment_id, user_id) DO UPDATE SET last_saved_at = now();
END $fn$;

CREATE OR REPLACE FUNCTION public.prudential_assessment_is_author(_assessment_id uuid, _user uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
  SELECT _user IS NOT NULL AND (
    EXISTS (SELECT 1 FROM public.prudential_assessments a WHERE a.id = _assessment_id AND a.created_by = _user)
    OR EXISTS (SELECT 1 FROM public.prudential_assessment_contributors c
                WHERE c.assessment_id = _assessment_id AND c.user_id = _user)
    OR EXISTS (SELECT 1 FROM public.prudential_assessment_component_ratings r
                WHERE r.assessment_id = _assessment_id AND (r.created_by = _user OR r.updated_by = _user))
    OR EXISTS (SELECT 1 FROM public.audit_logs l
                WHERE l.entity_type = 'prudential_assessment'
                  AND l.entity_id = _assessment_id::text
                  AND l.user_id = _user
                  AND l.action IN ('prudential_assessment_created','prudential_assessment_draft_saved',
                                   'prudential_component_rating_saved'))
  );
$fn$;

CREATE OR REPLACE FUNCTION public.prudential_assessment_signal_snapshot_build(_filing_id uuid, _version_id uuid)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
  SELECT jsonb_build_object(
    'built_by', 'server',
    'built_at', now(),
    'return_filing_id', _filing_id,
    'return_filing_version_id', _version_id,
    'filing_reference', (SELECT f.filing_reference FROM public.return_filings f WHERE f.id = _filing_id),
    'version_number', (SELECT v.version_number FROM public.return_filing_versions v WHERE v.id = _version_id),
    'metrics', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
               'metric_code', m.code, 'metric_name', m.name, 'unit', m.unit,
               'value_numeric', mv.value_numeric, 'availability', mv.availability) ORDER BY m.code)
        FROM public.return_metric_values mv
        JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
       WHERE mv.return_filing_version_id = _version_id), '[]'::jsonb),
    'breaches', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
               'id', b.id, 'metric_key', b.metric_key, 'level', b.level, 'risk_level', b.risk_level,
               'value', b.value, 'threshold_value', b.threshold_value, 'comparator', b.comparator,
               'detected_at', b.detected_at) ORDER BY b.metric_key, b.id)
        FROM public.v_prudential_current_breaches b
       WHERE b.return_filing_id = _filing_id), '[]'::jsonb),
    'stress_events', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
               'id', s.id, 'indicator_id', s.indicator_id, 'label', i.label, 'severity', i.severity,
               'observed_value', s.observed_value, 'triggered_at', s.triggered_at,
               'resolved_at', s.resolved_at) ORDER BY s.triggered_at, s.id)
        FROM public.prudential_stress_events s
        LEFT JOIN public.prudential_stress_indicators i ON i.id = s.indicator_id
       WHERE s.return_filing_id = _filing_id), '[]'::jsonb)
  );
$fn$;

CREATE OR REPLACE FUNCTION public.prudential_assessment_snapshot_diff(_submitted jsonb, _fresh jsonb)
RETURNS text
LANGUAGE plpgsql IMMUTABLE SET search_path TO 'public'
AS $fn$
DECLARE v_metrics text; v_new text; v_gone text;
BEGIN
  SELECT string_agg(q.code, ', ' ORDER BY q.code) INTO v_metrics
    FROM (
      SELECT COALESCE(a.c, b.c) AS code
        FROM (SELECT x->>'metric_code' AS c, x->>'value_numeric' AS v
                FROM jsonb_array_elements(COALESCE(_submitted->'metrics','[]'::jsonb)) x) a
        FULL JOIN (SELECT x->>'metric_code' AS c, x->>'value_numeric' AS v
                     FROM jsonb_array_elements(COALESCE(_fresh->'metrics','[]'::jsonb)) x) b ON a.c = b.c
       WHERE a.v IS DISTINCT FROM b.v) q;

  SELECT string_agg(DISTINCT f.k, ', ') INTO v_new
    FROM (SELECT (x->>'metric_key') || ' (' || COALESCE(x->>'level','') || ')' AS k
            FROM jsonb_array_elements(COALESCE(_fresh->'breaches','[]'::jsonb)) x) f
   WHERE f.k NOT IN (SELECT (y->>'metric_key') || ' (' || COALESCE(y->>'level','') || ')'
                       FROM jsonb_array_elements(COALESCE(_submitted->'breaches','[]'::jsonb)) y);

  SELECT string_agg(DISTINCT f.k, ', ') INTO v_gone
    FROM (SELECT (x->>'metric_key') || ' (' || COALESCE(x->>'level','') || ')' AS k
            FROM jsonb_array_elements(COALESCE(_submitted->'breaches','[]'::jsonb)) x) f
   WHERE f.k NOT IN (SELECT (y->>'metric_key') || ' (' || COALESCE(y->>'level','') || ')'
                       FROM jsonb_array_elements(COALESCE(_fresh->'breaches','[]'::jsonb)) y);

  RETURN NULLIF(concat_ws('; ',
    CASE WHEN v_metrics IS NOT NULL THEN 'metric values changed: ' || v_metrics END,
    CASE WHEN v_new IS NOT NULL THEN 'new breaches: ' || v_new END,
    CASE WHEN v_gone IS NOT NULL THEN 'breaches no longer current: ' || v_gone END), '');
END $fn$;

-- Returns the version the server binds: the accepted version, otherwise the current one.
CREATE OR REPLACE FUNCTION public.prudential_assessment_filing_bind_check(_entity_id uuid, _filing_id uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
DECLARE v_f public.return_filings; v_version uuid;
BEGIN
  SELECT * INTO v_f FROM public.return_filings WHERE id = _filing_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'FILING_NOT_FOUND: the linked filing does not exist' USING ERRCODE = '22023';
  END IF;
  IF v_f.entity_id IS DISTINCT FROM _entity_id THEN
    RAISE EXCEPTION 'FILING_NOT_OWNED: the filing belongs to another institution' USING ERRCODE = '42501';
  END IF;
  v_version := v_f.accepted_version_id;
  IF v_version IS NULL THEN
    SELECT v.id INTO v_version FROM public.return_filing_versions v
     WHERE v.return_filing_id = _filing_id AND v.version_number = v_f.current_version_number;
  END IF;
  RETURN jsonb_build_object(
    'version_id', v_version,
    'reporting_period_id', v_f.reporting_period_id,
    'legacy_return_id', v_f.legacy_return_filed_id,
    'is_accepted', v_f.accepted_version_id IS NOT NULL);
END $fn$;

CREATE OR REPLACE FUNCTION public.prudential_risk_of_record_publish(_assessment_id uuid)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $fn$
DECLARE
  v_a public.prudential_assessments;
  v_cur public.prudential_risk_of_record;
  v_id uuid;
  v_version integer;
  v_becomes boolean;
  v_filing jsonb;
  v_note text;
  v_evidence jsonb;
  v_components jsonb;
BEGIN
  SELECT * INTO v_a FROM public.prudential_assessments WHERE id = _assessment_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'assessment % not found', _assessment_id USING ERRCODE = 'P0002'; END IF;
  IF v_a.status <> 'approved' THEN
    RAISE EXCEPTION 'risk of record is published only for an approved assessment' USING ERRCODE = '55000';
  END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended('prudential_risk_of_record:' || v_a.entity_id::text, 0));

  SELECT id INTO v_id FROM public.prudential_risk_of_record WHERE assessment_id = _assessment_id;
  IF v_id IS NOT NULL THEN RETURN v_id; END IF;

  IF v_a.return_filing_id IS NOT NULL THEN
    SELECT jsonb_build_object(
             'return_filing_id', f.id, 'filing_reference', f.filing_reference,
             'return_filing_version_id', v_a.return_filing_version_id,
             'version_number', (SELECT v.version_number FROM public.return_filing_versions v
                                 WHERE v.id = v_a.return_filing_version_id),
             'accepted_at', f.accepted_at,
             'period_label', (SELECT rp.period_label FROM public.reporting_periods rp WHERE rp.id = f.reporting_period_id))
      INTO v_filing
      FROM public.return_filings f WHERE f.id = v_a.return_filing_id;
    v_note := public.prudential_assessment_snapshot_diff(
                v_a.signal_snapshot,
                public.prudential_assessment_signal_snapshot_build(v_a.return_filing_id, v_a.return_filing_version_id));
  END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'component_code', r.component_code, 'rating', r.rating, 'narrative', r.narrative)
           ORDER BY r.component_code), '[]'::jsonb)
    INTO v_components
    FROM public.prudential_assessment_component_ratings r WHERE r.assessment_id = _assessment_id;

  v_evidence := jsonb_strip_nulls(jsonb_build_object(
    'filing', v_filing,
    'no_filing_relied_on', CASE WHEN v_a.return_filing_id IS NULL AND v_a.no_filing_relied_on
                                THEN 'no filing relied on: ' || v_a.no_filing_reason END,
    'signal_snapshot', v_a.signal_snapshot,
    'signal_snapshot_frozen_at', v_a.submitted_at,
    'changed_since_submission', CASE WHEN v_note IS NOT NULL THEN 'changed since submission: ' || v_note END,
    'evidence_refs', v_a.evidence_refs,
    'rationale', v_a.rationale,
    'conclusion', v_a.conclusion));

  SELECT * INTO v_cur FROM public.prudential_risk_of_record
   WHERE entity_id = v_a.entity_id AND is_current FOR UPDATE;

  -- Latest period stays current; the same period means a re-assessment, so the later approval wins.
  v_becomes := v_cur.id IS NULL
               OR COALESCE(v_a.period_end, '-infinity'::date) >= COALESCE(v_cur.period_end, '-infinity'::date);

  SELECT COALESCE(max(version_number), 0) + 1 INTO v_version
    FROM public.prudential_risk_of_record WHERE entity_id = v_a.entity_id;

  IF v_becomes AND v_cur.id IS NOT NULL THEN
    UPDATE public.prudential_risk_of_record SET is_current = false, superseded_at = now() WHERE id = v_cur.id;
  END IF;

  INSERT INTO public.prudential_risk_of_record(
    entity_id, version_number, assessment_id, overall_rating, component_ratings, period_start, period_end,
    return_filing_id, return_filing_version_id, evidence, reviewed_by, approved_by, approved_at, is_current, source)
  VALUES (v_a.entity_id, v_version, v_a.id, v_a.overall_rating, v_components, v_a.period_start, v_a.period_end,
    v_a.return_filing_id, v_a.return_filing_version_id, v_evidence, v_a.reviewed_by, v_a.approved_by, v_a.approved_at,
    v_becomes, 'approval')
  RETURNING id INTO v_id;

  IF v_becomes AND v_cur.id IS NOT NULL THEN
    UPDATE public.prudential_risk_of_record SET superseded_by = v_id WHERE id = v_cur.id;
  END IF;

  PERFORM public.prudential_audit_event('prudential_risk_of_record_published','prudential_assessment', _assessment_id,
    NULL, jsonb_build_object('risk_of_record_id', v_id, 'version_number', v_version, 'is_current', v_becomes,
                             'overall_rating', v_a.overall_rating),
    jsonb_build_object('entity_id', v_a.entity_id), NULL, 'APPROVE');
  RETURN v_id;
END $fn$;

REVOKE ALL ON FUNCTION public.prudential_assessment_contributor_record(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_assessment_is_author(uuid, uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_assessment_signal_snapshot_build(uuid, uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_assessment_snapshot_diff(jsonb, jsonb) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_assessment_filing_bind_check(uuid, uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_risk_of_record_publish(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.prudential_assessment_contributor_record(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.prudential_assessment_is_author(uuid, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.prudential_assessment_signal_snapshot_build(uuid, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.prudential_assessment_snapshot_diff(jsonb, jsonb) TO service_role;
GRANT EXECUTE ON FUNCTION public.prudential_assessment_filing_bind_check(uuid, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.prudential_risk_of_record_publish(uuid) TO service_role;

-- ---------------------------------------------------------------- client readers
CREATE OR REPLACE FUNCTION public.prudential_risk_of_record_current(_entity_id uuid)
RETURNS jsonb
LANGUAGE sql STABLE SET search_path TO 'public'
AS $fn$
  SELECT jsonb_build_object(
           'id', r.id, 'version_number', r.version_number, 'assessment_id', r.assessment_id,
           'overall_rating', r.overall_rating, 'period_start', r.period_start, 'period_end', r.period_end,
           'approved_at', r.approved_at, 'published_at', r.published_at, 'source', r.source)
    FROM public.prudential_risk_of_record r
   WHERE r.entity_id = _entity_id AND r.is_current;
$fn$;
REVOKE ALL ON FUNCTION public.prudential_risk_of_record_current(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_risk_of_record_current(uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.prudential_risk_of_record_history(_entity_id uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
BEGIN
  IF NOT public.prudential_risk_of_record_can_read(auth.uid(), _entity_id) THEN
    RAISE EXCEPTION 'FORBIDDEN: the prudential risk of record is not available to you' USING ERRCODE = '42501';
  END IF;
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
             'id', r.id, 'version_number', r.version_number, 'assessment_id', r.assessment_id,
             'overall_rating', r.overall_rating, 'period_start', r.period_start, 'period_end', r.period_end,
             'approved_at', r.approved_at, 'approved_by', r.approved_by,
             'approved_by_name', (SELECT p.full_name FROM public.profiles p WHERE p.id = r.approved_by),
             'is_current', r.is_current, 'superseded_at', r.superseded_at, 'source', r.source,
             'no_filing_relied_on', r.evidence->>'no_filing_relied_on',
             'changed_since_submission', r.evidence->>'changed_since_submission',
             'filing_reference', r.evidence->'filing'->>'filing_reference')
           ORDER BY r.version_number DESC)
      FROM public.prudential_risk_of_record r WHERE r.entity_id = _entity_id), '[]'::jsonb);
END $fn$;
REVOKE ALL ON FUNCTION public.prudential_risk_of_record_history(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_risk_of_record_history(uuid) TO authenticated, service_role;

-- What the signed-in person is on this assessment (drives disabled stage buttons).
CREATE OR REPLACE FUNCTION public.prudential_assessment_actor_role(_assessment_id uuid)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
  SELECT COALESCE((
    SELECT jsonb_build_object(
             'is_author', public.prudential_assessment_is_author(a.id, auth.uid()),
             'is_reviewer', a.reviewed_by IS NOT NULL AND a.reviewed_by = auth.uid())
      FROM public.prudential_assessments a
     WHERE a.id = _assessment_id AND public.can_read_prudential_entity(auth.uid(), a.entity_id)),
    jsonb_build_object('is_author', false, 'is_reviewer', false));
$fn$;
REVOKE ALL ON FUNCTION public.prudential_assessment_actor_role(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_assessment_actor_role(uuid) TO authenticated, service_role;

-- ---------------------------------------------------------------- PRU-06 / PRU-07: create
CREATE OR REPLACE FUNCTION public.prudential_assessment_create(_entity_id uuid, _period_start date, _period_end date, _return_filing_id uuid DEFAULT NULL::uuid, _return_filing_version_id uuid DEFAULT NULL::uuid, _ratings jsonb DEFAULT '{}'::jsonb, _rationale text DEFAULT NULL::text, _signal_snapshot jsonb DEFAULT '{}'::jsonb, _auto_suggested_rating text DEFAULT NULL::text)
 RETURNS prudential_assessments
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_row public.prudential_assessments; v_bind jsonb; v_version uuid; v_snapshot jsonb := '{}'::jsonb;
BEGIN
  -- _return_filing_version_id, _signal_snapshot and _auto_suggested_rating are accepted for
  -- compatibility and ignored: the server picks the version, builds the snapshot and stores no suggestion.
  PERFORM public.prudential_enforce('record_camels_assessment', _entity_id);
  IF _entity_id IS NULL OR _period_start IS NULL OR _period_end IS NULL THEN
    RAISE EXCEPTION 'entity and assessment period are required' USING ERRCODE='22023';
  END IF;
  IF _return_filing_id IS NOT NULL THEN
    v_bind := public.prudential_assessment_filing_bind_check(_entity_id, _return_filing_id);
    v_version := (v_bind->>'version_id')::uuid;
    v_snapshot := public.prudential_assessment_signal_snapshot_build(_return_filing_id, v_version);
  END IF;
  INSERT INTO public.prudential_assessments(
    entity_id, return_id, return_filing_id, return_filing_version_id, reporting_period_id,
    period_start, period_end, ratings, rationale, signal_snapshot, auto_suggested_rating, status, created_by)
  VALUES (_entity_id, (v_bind->>'legacy_return_id')::uuid, _return_filing_id, v_version,
    (v_bind->>'reporting_period_id')::uuid,
    _period_start, _period_end, COALESCE(_ratings,'{}'::jsonb), _rationale,
    v_snapshot, NULL, 'draft', auth.uid())
  RETURNING * INTO v_row;
  PERFORM public.prudential_assessment_contributor_record(v_row.id);
  PERFORM public.prudential_audit_event('prudential_assessment_created','prudential_assessment',v_row.id,
    NULL, to_jsonb(v_row), jsonb_build_object('entity_id',_entity_id,'return_filing_id',_return_filing_id), _rationale, 'CREATE');
  RETURN v_row;
END; $function$;

-- ---------------------------------------------------------------- PRU-06 / PRU-07: save draft
CREATE OR REPLACE FUNCTION public.prudential_assessment_save_draft(_assessment_id uuid, _patch jsonb)
 RETURNS prudential_assessments
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_before public.prudential_assessments; v_after public.prudential_assessments;
  p jsonb := COALESCE(_patch,'{}'::jsonb); v_clean jsonb;
  v_new_filing uuid; v_bind jsonb; v_mark boolean; v_reason text;
BEGIN
  SELECT * INTO v_before FROM public.prudential_assessments WHERE id = _assessment_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'assessment % not found', _assessment_id USING ERRCODE='P0002'; END IF;
  PERFORM public.prudential_enforce('record_camels_assessment', v_before.entity_id);
  IF v_before.status NOT IN ('draft','returned_for_revision') THEN
    RAISE EXCEPTION 'assessment % is not editable in status %', _assessment_id, v_before.status USING ERRCODE='55000';
  END IF;
  -- Suggestion, snapshot and filing version sent by the browser are ignored.
  v_clean := jsonb_strip_nulls(jsonb_build_object(
    'overall_rating', p->>'overall_rating',
    'ratings', p->'ratings',
    'rationale', p->>'rationale',
    'evidence_refs', p->'evidence_refs',
    'conclusion', p->>'conclusion',
    'recommended_response', p->>'recommended_response',
    'override_reason', p->>'override_reason',
    'period_start', p->>'period_start',
    'period_end', p->>'period_end',
    'return_filing_id', p->>'return_filing_id',
    'no_filing_relied_on', p->'no_filing_relied_on',
    'no_filing_reason', p->>'no_filing_reason'));
  IF (v_clean ? 'overall_rating')
     AND v_before.auto_suggested_rating IS NOT NULL
     AND (v_clean->>'overall_rating') IS DISTINCT FROM v_before.auto_suggested_rating THEN
    PERFORM public.prudential_require_rationale(COALESCE(v_clean->>'override_reason', v_before.override_reason), 10, 'override justification');
  END IF;

  v_new_filing := (v_clean->>'return_filing_id')::uuid;
  v_mark := CASE WHEN v_clean ? 'no_filing_relied_on' THEN (v_clean->>'no_filing_relied_on')::boolean
                 ELSE v_before.no_filing_relied_on END;
  IF v_mark THEN
    IF COALESCE(v_new_filing, v_before.return_filing_id) IS NOT NULL THEN
      RAISE EXCEPTION 'FILING_LINKED: a filing is linked, so "no filing relied on" cannot be recorded' USING ERRCODE='22023';
    END IF;
    v_reason := COALESCE(NULLIF(btrim(v_clean->>'no_filing_reason'), ''), v_before.no_filing_reason);
    IF length(btrim(COALESCE(v_reason, ''))) < 10 THEN
      RAISE EXCEPTION 'NO_FILING_REASON_REQUIRED: give the reason no filing was relied on (at least 10 characters)' USING ERRCODE='22023';
    END IF;
  END IF;
  IF v_new_filing IS NOT NULL AND v_new_filing IS DISTINCT FROM v_before.return_filing_id THEN
    v_bind := public.prudential_assessment_filing_bind_check(v_before.entity_id, v_new_filing);
  END IF;

  UPDATE public.prudential_assessments a
  SET overall_rating = COALESCE(v_clean->>'overall_rating', a.overall_rating),
      ratings = COALESCE(v_clean->'ratings', a.ratings),
      rationale = COALESCE(v_clean->>'rationale', a.rationale),
      evidence_refs = COALESCE(v_clean->'evidence_refs', a.evidence_refs),
      conclusion = COALESCE(v_clean->>'conclusion', a.conclusion),
      recommended_response = COALESCE(v_clean->>'recommended_response', a.recommended_response),
      override_reason = COALESCE(v_clean->>'override_reason', a.override_reason),
      period_start = COALESCE((v_clean->>'period_start')::date, a.period_start),
      period_end = COALESCE((v_clean->>'period_end')::date, a.period_end),
      return_filing_id = COALESCE(v_new_filing, a.return_filing_id),
      return_filing_version_id = CASE WHEN v_bind IS NOT NULL THEN (v_bind->>'version_id')::uuid ELSE a.return_filing_version_id END,
      reporting_period_id = CASE WHEN v_bind IS NOT NULL THEN (v_bind->>'reporting_period_id')::uuid ELSE a.reporting_period_id END,
      return_id = CASE WHEN v_bind IS NOT NULL THEN (v_bind->>'legacy_return_id')::uuid ELSE a.return_id END,
      signal_snapshot = CASE WHEN v_bind IS NOT NULL
                             THEN public.prudential_assessment_signal_snapshot_build(v_new_filing, (v_bind->>'version_id')::uuid)
                             ELSE a.signal_snapshot END,
      no_filing_relied_on = v_mark,
      no_filing_reason = CASE WHEN v_mark THEN v_reason ELSE NULL END,
      updated_at = now()
  WHERE a.id = _assessment_id
  RETURNING * INTO v_after;
  PERFORM public.prudential_assessment_contributor_record(_assessment_id);
  PERFORM public.prudential_audit_event('prudential_assessment_draft_saved','prudential_assessment',_assessment_id,
    to_jsonb(v_before), to_jsonb(v_after), jsonb_build_object('entity_id',v_before.entity_id), v_after.rationale, 'UPDATE');
  RETURN v_after;
END; $function$;

-- ---------------------------------------------------------------- PRU-06 / PRU-08: component ratings
CREATE OR REPLACE FUNCTION public.prudential_component_rating_save(_assessment_id uuid, _component_code text, _rating text, _narrative text DEFAULT NULL::text, _component_id uuid DEFAULT NULL::uuid, _evidence jsonb DEFAULT '[]'::jsonb, _auto_suggested_rating text DEFAULT NULL::text, _suggestion_source jsonb DEFAULT NULL::jsonb, _override_justification text DEFAULT NULL::text)
 RETURNS prudential_assessment_component_ratings
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_a public.prudential_assessments; v_before public.prudential_assessment_component_ratings; v_after public.prudential_assessment_component_ratings;
BEGIN
  -- _auto_suggested_rating and _suggestion_source are accepted for compatibility and ignored.
  SELECT * INTO v_a FROM public.prudential_assessments WHERE id = _assessment_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'assessment % not found', _assessment_id USING ERRCODE='P0002'; END IF;
  PERFORM public.prudential_enforce('record_camels_assessment', v_a.entity_id);
  IF v_a.status NOT IN ('draft','returned_for_revision') THEN
    RAISE EXCEPTION 'COMPONENT_RATINGS_FROZEN: component ratings cannot change once the assessment is %', v_a.status USING ERRCODE='55000';
  END IF;
  IF _rating IS NOT NULL THEN
    PERFORM public.prudential_require_rationale(_narrative, 10, 'component narrative');
  END IF;

  SELECT * INTO v_before FROM public.prudential_assessment_component_ratings
   WHERE assessment_id = _assessment_id AND component_code = _component_code;

  -- Only a suggestion already stored on an existing rating still asks for a justification.
  IF v_before.auto_suggested_rating IS NOT NULL AND _rating IS NOT NULL AND _rating <> v_before.auto_suggested_rating THEN
    PERFORM public.prudential_require_rationale(COALESCE(_override_justification, v_before.override_justification), 10, 'override justification');
  END IF;

  IF v_before.id IS NULL THEN
    INSERT INTO public.prudential_assessment_component_ratings(
      assessment_id, component_id, component_code, rating, narrative, evidence,
      auto_suggested_rating, suggestion_source, override_justification, created_by, updated_by)
    VALUES (_assessment_id, _component_id, _component_code, _rating, _narrative, COALESCE(_evidence,'[]'::jsonb),
      NULL, '{}'::jsonb, _override_justification, auth.uid(), auth.uid())
    RETURNING * INTO v_after;
  ELSE
    UPDATE public.prudential_assessment_component_ratings r
    SET component_id = COALESCE(_component_id, r.component_id),
        rating = _rating,
        narrative = COALESCE(_narrative, r.narrative),
        evidence = COALESCE(_evidence, r.evidence),
        override_justification = COALESCE(_override_justification, r.override_justification),
        updated_by = auth.uid(), updated_at = now()
    WHERE r.id = v_before.id
    RETURNING * INTO v_after;
  END IF;

  PERFORM public.prudential_assessment_contributor_record(_assessment_id);
  PERFORM public.prudential_audit_event('prudential_component_rating_saved','prudential_assessment',_assessment_id,
    to_jsonb(v_before), to_jsonb(v_after),
    jsonb_build_object('entity_id',v_a.entity_id,'component_code',_component_code), COALESCE(_override_justification,_narrative), 'UPDATE');
  RETURN v_after;
END; $function$;

CREATE OR REPLACE FUNCTION public.tg_pacr_finalised_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE v_status text;
BEGIN
  SELECT status INTO v_status FROM public.prudential_assessments
   WHERE id = COALESCE(NEW.assessment_id, OLD.assessment_id);
  IF v_status IN ('approved','closed') THEN
    RAISE EXCEPTION 'component ratings of a finalised assessment are immutable';
  END IF;
  IF v_status IN ('submitted','reviewed') THEN
    RAISE EXCEPTION 'COMPONENT_RATINGS_FROZEN: component ratings are frozen from submission until the assessment is returned'
      USING ERRCODE = '55000';
  END IF;
  RETURN COALESCE(NEW, OLD);
END $function$;

-- ---------------------------------------------------------------- PRU-07 / PRU-08 / PRU-05: transition
CREATE OR REPLACE FUNCTION public.prudential_assessment_transition(_assessment_id uuid, _to_status text, _reason text DEFAULT NULL::text)
 RETURNS prudential_assessments
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_before public.prudential_assessments; v_after public.prudential_assessments; v_uid uuid := auth.uid();
  v_bind jsonb; v_version uuid; v_snapshot jsonb; v_f public.return_filings; v_is_author boolean;
BEGIN
  SELECT * INTO v_before FROM public.prudential_assessments WHERE id = _assessment_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'assessment % not found', _assessment_id USING ERRCODE='P0002'; END IF;
  IF _to_status NOT IN ('submitted','reviewed','returned_for_revision','approved','closed') THEN
    RAISE EXCEPTION 'unsupported assessment transition target %', _to_status USING ERRCODE='22023';
  END IF;

  v_version := v_before.return_filing_version_id;
  v_snapshot := v_before.signal_snapshot;

  IF _to_status = 'submitted' THEN
    PERFORM public.prudential_enforce('record_camels_assessment', v_before.entity_id);
    IF v_before.status NOT IN ('draft','returned_for_revision') THEN
      RAISE EXCEPTION 'cannot submit assessment in status %', v_before.status USING ERRCODE='55000'; END IF;
    -- The evidence snapshot is built by the server and frozen here.
    IF v_before.return_filing_id IS NOT NULL THEN
      v_bind := public.prudential_assessment_filing_bind_check(v_before.entity_id, v_before.return_filing_id);
      v_version := (v_bind->>'version_id')::uuid;
      v_snapshot := public.prudential_assessment_signal_snapshot_build(v_before.return_filing_id, v_version);
    ELSE
      v_snapshot := jsonb_build_object('built_by','server','built_at',now(),
                                       'metrics','[]'::jsonb,'breaches','[]'::jsonb,'stress_events','[]'::jsonb);
    END IF;
  ELSE
    PERFORM public.prudential_enforce('workflow_action', v_before.entity_id);
    v_is_author := public.prudential_assessment_is_author(_assessment_id, v_uid);

    IF _to_status = 'reviewed' AND v_before.status <> 'submitted' THEN
      RAISE EXCEPTION 'assessment must be submitted before review (current %)', v_before.status USING ERRCODE='55000'; END IF;
    IF _to_status = 'returned_for_revision' AND v_before.status NOT IN ('submitted','reviewed') THEN
      RAISE EXCEPTION 'only a submitted or reviewed assessment can be returned (current %)', v_before.status USING ERRCODE='55000'; END IF;
    IF _to_status = 'approved' AND v_before.status <> 'reviewed' THEN
      RAISE EXCEPTION 'APPROVAL_REQUIRES_REVIEW: the assessment must be reviewed before approval (current %)', v_before.status USING ERRCODE='55000'; END IF;
    IF _to_status = 'closed' AND v_before.status <> 'approved' THEN
      RAISE EXCEPTION 'only approved assessments can be closed (current %)', v_before.status USING ERRCODE='55000'; END IF;

    IF _to_status IN ('reviewed','returned_for_revision') AND v_is_author THEN
      RAISE EXCEPTION 'REVIEWER_IS_AUTHOR: a person who prepared this assessment cannot review or return it' USING ERRCODE='42501'; END IF;

    IF _to_status = 'approved' THEN
      IF v_is_author THEN
        RAISE EXCEPTION 'APPROVER_IS_AUTHOR: a person who prepared this assessment cannot approve it' USING ERRCODE='42501'; END IF;
      IF v_before.reviewed_by IS NULL OR v_before.reviewed_by = v_uid THEN
        RAISE EXCEPTION 'APPROVER_IS_REVIEWER: approval must come from someone other than the reviewer' USING ERRCODE='42501'; END IF;
      IF v_before.return_filing_id IS NULL THEN
        IF NOT v_before.no_filing_relied_on OR length(btrim(COALESCE(v_before.no_filing_reason,''))) < 10 THEN
          RAISE EXCEPTION 'FILING_REQUIRED: link an accepted filing of the institution, or return the assessment so the author can record why no filing was relied on' USING ERRCODE='55000'; END IF;
      ELSE
        SELECT * INTO v_f FROM public.return_filings WHERE id = v_before.return_filing_id;
        IF v_f.entity_id IS DISTINCT FROM v_before.entity_id THEN
          RAISE EXCEPTION 'FILING_NOT_OWNED: the linked filing belongs to another institution' USING ERRCODE='42501'; END IF;
        IF v_f.accepted_version_id IS NULL OR v_f.accepted_version_id IS DISTINCT FROM v_before.return_filing_version_id THEN
          RAISE EXCEPTION 'FILING_VERSION_NOT_ACCEPTED: the linked filing version is not the accepted version; return the assessment so the link can be refreshed' USING ERRCODE='55000'; END IF;
      END IF;
    END IF;
  END IF;

  IF _to_status IN ('returned_for_revision','approved','closed') THEN
    PERFORM public.prudential_require_rationale(_reason, 10, 'decision rationale');
  END IF;

  UPDATE public.prudential_assessments a
  SET status = _to_status,
      submitted_at = CASE WHEN _to_status='submitted' THEN now() ELSE a.submitted_at END,
      return_filing_version_id = v_version,
      signal_snapshot = v_snapshot,
      reviewed_at = CASE WHEN v_before.status='submitted' AND _to_status IN ('reviewed','returned_for_revision') THEN now() ELSE a.reviewed_at END,
      reviewed_by = CASE WHEN v_before.status='submitted' AND _to_status IN ('reviewed','returned_for_revision') THEN v_uid ELSE a.reviewed_by END,
      approved_at = CASE WHEN _to_status='approved' THEN now() ELSE a.approved_at END,
      approved_by = CASE WHEN _to_status='approved' THEN v_uid ELSE a.approved_by END,
      closed_at = CASE WHEN _to_status='closed' THEN now() ELSE a.closed_at END,
      review_notes = COALESCE(_reason, a.review_notes),
      updated_at = now()
  WHERE a.id = _assessment_id
  RETURNING * INTO v_after;

  IF _to_status = 'approved' THEN
    PERFORM public.prudential_risk_of_record_publish(_assessment_id);
  END IF;

  PERFORM public.prudential_audit_event('prudential_assessment_'||_to_status,'prudential_assessment',_assessment_id,
    to_jsonb(v_before), to_jsonb(v_after),
    jsonb_build_object('entity_id',v_before.entity_id,'from_status',v_before.status,'to_status',_to_status),
    _reason,
    CASE WHEN _to_status='approved' THEN 'APPROVE'::public.compliance_audit_action
         WHEN _to_status='returned_for_revision' THEN 'REJECT'::public.compliance_audit_action
         ELSE 'WORKFLOW_TRANSITION'::public.compliance_audit_action END);
  RETURN v_after;
END; $function$;

-- ---------------------------------------------------------------- content write guard: new columns
CREATE OR REPLACE FUNCTION public.trg_prudential_assessments_content_write_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF current_user NOT IN ('authenticated', 'anon') THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF NEW.overall_rating IS NOT NULL
       OR COALESCE(NEW.ratings, '{}'::jsonb) <> '{}'::jsonb
       OR NEW.auto_suggested_rating IS NOT NULL
       OR NEW.override_reason IS NOT NULL
       OR COALESCE(NEW.evidence_refs, '[]'::jsonb) <> '[]'::jsonb
       OR COALESCE(NEW.signal_snapshot, '{}'::jsonb) <> '{}'::jsonb
       OR NEW.return_id IS NOT NULL
       OR NEW.return_filing_id IS NOT NULL
       OR NEW.return_filing_version_id IS NOT NULL
       OR NEW.reporting_period_id IS NOT NULL
       OR NEW.supervisory_assessment_id IS NOT NULL
       OR NEW.rationale IS NOT NULL
       OR NEW.conclusion IS NOT NULL
       OR NEW.recommended_response IS NOT NULL
       OR NEW.review_notes IS NOT NULL
       OR COALESCE(NEW.no_filing_relied_on, false)
       OR NEW.no_filing_reason IS NOT NULL THEN
      RAISE EXCEPTION 'prudential_assessment_content_via_routine_only' USING ERRCODE = '42501';
    END IF;
  ELSE
    IF NEW.overall_rating IS DISTINCT FROM OLD.overall_rating
       OR NEW.ratings IS DISTINCT FROM OLD.ratings
       OR NEW.auto_suggested_rating IS DISTINCT FROM OLD.auto_suggested_rating
       OR NEW.override_reason IS DISTINCT FROM OLD.override_reason
       OR NEW.evidence_refs IS DISTINCT FROM OLD.evidence_refs
       OR NEW.signal_snapshot IS DISTINCT FROM OLD.signal_snapshot
       OR NEW.return_id IS DISTINCT FROM OLD.return_id
       OR NEW.return_filing_id IS DISTINCT FROM OLD.return_filing_id
       OR NEW.return_filing_version_id IS DISTINCT FROM OLD.return_filing_version_id
       OR NEW.reporting_period_id IS DISTINCT FROM OLD.reporting_period_id
       OR NEW.supervisory_assessment_id IS DISTINCT FROM OLD.supervisory_assessment_id
       OR NEW.entity_id IS DISTINCT FROM OLD.entity_id
       OR NEW.period_start IS DISTINCT FROM OLD.period_start
       OR NEW.period_end IS DISTINCT FROM OLD.period_end
       OR NEW.rationale IS DISTINCT FROM OLD.rationale
       OR NEW.conclusion IS DISTINCT FROM OLD.conclusion
       OR NEW.recommended_response IS DISTINCT FROM OLD.recommended_response
       OR NEW.review_notes IS DISTINCT FROM OLD.review_notes
       OR NEW.no_filing_relied_on IS DISTINCT FROM OLD.no_filing_relied_on
       OR NEW.no_filing_reason IS DISTINCT FROM OLD.no_filing_reason THEN
      RAISE EXCEPTION 'prudential_assessment_content_via_routine_only' USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END $function$;

-- ---------------------------------------------------------------- backfill (PRU-05)
-- One entry per institution: its approved or closed assessment with the latest period end, then the latest approval.
INSERT INTO public.prudential_risk_of_record(
  entity_id, version_number, assessment_id, overall_rating, component_ratings, period_start, period_end,
  return_filing_id, return_filing_version_id, evidence, reviewed_by, approved_by, approved_at, is_current, source)
SELECT a.entity_id, 1, a.id, a.overall_rating,
       COALESCE((SELECT jsonb_agg(jsonb_build_object('component_code', r.component_code, 'rating', r.rating,
                                                     'narrative', r.narrative) ORDER BY r.component_code)
                   FROM public.prudential_assessment_component_ratings r WHERE r.assessment_id = a.id), '[]'::jsonb),
       a.period_start, a.period_end, a.return_filing_id, a.return_filing_version_id,
       jsonb_strip_nulls(jsonb_build_object(
         'note', 'Created from the assessment approved before the risk of record existed; evidence copied as stored.',
         'filing', CASE WHEN a.return_filing_id IS NOT NULL THEN jsonb_build_object(
                     'return_filing_id', a.return_filing_id,
                     'return_filing_version_id', a.return_filing_version_id,
                     'filing_reference', (SELECT f.filing_reference FROM public.return_filings f WHERE f.id = a.return_filing_id)) END,
         'signal_snapshot', a.signal_snapshot,
         'evidence_refs', a.evidence_refs,
         'rationale', a.rationale,
         'conclusion', a.conclusion)),
       a.reviewed_by, a.approved_by, a.approved_at, true, 'backfill'
  FROM (
    SELECT DISTINCT ON (pa.entity_id) pa.*
      FROM public.prudential_assessments pa
     WHERE pa.status IN ('approved','closed')
     ORDER BY pa.entity_id, pa.period_end DESC NULLS LAST, pa.approved_at DESC NULLS LAST, pa.created_at DESC
  ) a
 WHERE NOT EXISTS (SELECT 1 FROM public.prudential_risk_of_record x WHERE x.entity_id = a.entity_id);
