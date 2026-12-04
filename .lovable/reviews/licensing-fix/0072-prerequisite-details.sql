-- 0072: Actionable, server-authoritative detail for the forms-and-documents prerequisite.
-- Read-only routines only. No table, policy, row or gate decision is changed:
-- public.application_licensing_readiness is NOT modified.

-- JS String(value ?? '') for a stored answer, as the form's own rules read it.
CREATE OR REPLACE FUNCTION public.form_rule_value_text(_v jsonb)
RETURNS text LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $fn$
  SELECT CASE jsonb_typeof(_v)
    WHEN 'string' THEN _v #>> '{}'
    WHEN 'number' THEN _v #>> '{}'
    WHEN 'boolean' THEN _v #>> '{}'
    WHEN 'array' THEN COALESCE((SELECT string_agg(public.form_rule_value_text(e.value), ',' ORDER BY e.ord)
                                  FROM jsonb_array_elements(_v) WITH ORDINALITY AS e(value, ord)), '')
    WHEN 'object' THEN '[object Object]'
    ELSE '' END
$fn$;

-- JS Number(text): blank is 0, a plain decimal is its value, anything else is not a number (NULL).
CREATE OR REPLACE FUNCTION public.form_rule_number(_t text)
RETURNS numeric LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $fn$
  SELECT CASE
    WHEN btrim(COALESCE(_t,'')) = '' THEN 0::numeric
    WHEN btrim(_t) ~ '^[+-]?([0-9]+\.?[0-9]*|\.[0-9]+)([eE][+-]?[0-9]{1,3})?$' THEN btrim(_t)::numeric
    ELSE NULL END
$fn$;

-- One conditional rule, evaluated exactly as the form does in the browser.
-- _field_names maps field id -> answer key.
CREATE OR REPLACE FUNCTION public.form_rule_matches(_rule jsonb, _field_names jsonb, _data jsonb)
RETURNS boolean LANGUAGE plpgsql IMMUTABLE SET search_path TO 'public' AS $fn$
DECLARE
  v_name text;
  v text;
  rv text := _rule->>'value';
BEGIN
  IF NOT (_field_names ? COALESCE(_rule->>'fieldId','')) THEN RETURN false; END IF;
  v_name := _field_names->>(_rule->>'fieldId');
  v := public.form_rule_value_text(CASE WHEN v_name IS NULL THEN NULL ELSE _data->v_name END);
  RETURN COALESCE(CASE _rule->>'operator'
    WHEN 'equals' THEN rv IS NOT NULL AND v = rv
    WHEN 'not_equals' THEN rv IS NULL OR v <> rv
    WHEN 'contains' THEN position(COALESCE(rv,'') IN v) > 0 OR COALESCE(rv,'') = ''
    WHEN 'not_contains' THEN NOT (position(COALESCE(rv,'') IN v) > 0 OR COALESCE(rv,'') = '')
    WHEN 'is_empty' THEN v = ''
    WHEN 'is_not_empty' THEN v <> ''
    WHEN 'greater_than' THEN public.form_rule_number(v) > public.form_rule_number(COALESCE(NULLIF(rv,''),'0'))
    WHEN 'less_than' THEN public.form_rule_number(v) < public.form_rule_number(COALESCE(NULLIF(rv,''),'0'))
    ELSE false END, false);
END $fn$;

-- Mandatory items with no answer, for one form definition and one set of answers.
-- Pure: same inputs always give the same list. Repeatable and hidden sections are
-- reported as not evaluated; nothing in them is ever listed as missing.
CREATE OR REPLACE FUNCTION public.form_missing_required_items(_sections jsonb, _data jsonb)
RETURNS jsonb LANGUAGE plpgsql IMMUTABLE SET search_path TO 'public' AS $fn$
DECLARE
  v_data jsonb := CASE WHEN jsonb_typeof(_data) = 'object' THEN _data ELSE '{}'::jsonb END;
  v_names jsonb := '{}'::jsonb;
  v_missing jsonb := '[]'::jsonb;
  v_skipped jsonb := '[]'::jsonb;
  v_sec jsonb; v_f jsonb; v_rule jsonb;
  v_type text; v_visible boolean; v_required boolean; v_res boolean; v_val jsonb;
  v_has_mandatory boolean; v_special text;
BEGIN
  IF jsonb_typeof(_sections) IS DISTINCT FROM 'array' THEN
    RETURN jsonb_build_object('evaluation','NOT_EVALUATED','missing','[]'::jsonb,'not_evaluated','[]'::jsonb);
  END IF;

  SELECT COALESCE(jsonb_object_agg(f.value->>'id', f.value->'fieldName'), '{}'::jsonb) INTO v_names
    FROM jsonb_array_elements(_sections) s
    CROSS JOIN LATERAL jsonb_array_elements(
      CASE WHEN jsonb_typeof(s.value) = 'object' AND jsonb_typeof(s.value->'fields') = 'array'
           THEN s.value->'fields' ELSE '[]'::jsonb END) f
   WHERE jsonb_typeof(f.value) = 'object' AND f.value->>'id' IS NOT NULL;

  FOR v_sec IN SELECT s.value FROM jsonb_array_elements(_sections) WITH ORDINALITY AS s(value, ord) ORDER BY s.ord LOOP
    CONTINUE WHEN jsonb_typeof(v_sec) <> 'object' OR jsonb_typeof(v_sec->'fields') IS DISTINCT FROM 'array';

    v_special := CASE WHEN v_sec->'isRepeatable' = 'true'::jsonb THEN 'REPEATABLE_SECTION'
                      WHEN v_sec->'isVisible' = 'false'::jsonb THEN 'HIDDEN_SECTION' END;
    IF v_special IS NOT NULL THEN
      SELECT EXISTS (
        SELECT 1 FROM jsonb_array_elements(v_sec->'fields') f
         WHERE jsonb_typeof(f.value) = 'object'
           AND lower(btrim(COALESCE(f.value->>'type',''))) NOT IN ('heading','paragraph','static_text','section_title','divider','info')
           AND (f.value->'required' = 'true'::jsonb
                OR EXISTS (SELECT 1 FROM jsonb_array_elements(
                             CASE WHEN jsonb_typeof(f.value->'conditionalLogic') = 'array'
                                  THEN f.value->'conditionalLogic' ELSE '[]'::jsonb END) r
                            WHERE r.value->>'action' = 'require'))) INTO v_has_mandatory;
      IF v_has_mandatory THEN
        v_skipped := v_skipped || jsonb_build_object(
          'section_id', v_sec->>'id', 'section_title', v_sec->>'title', 'reason', v_special);
      END IF;
      CONTINUE;
    END IF;

    FOR v_f IN SELECT f.value FROM jsonb_array_elements(v_sec->'fields') WITH ORDINALITY AS f(value, ord) ORDER BY f.ord LOOP
      CONTINUE WHEN jsonb_typeof(v_f) <> 'object';
      v_type := lower(btrim(COALESCE(v_f->>'type','')));
      v_visible := true;
      v_required := COALESCE(v_f->'required' = 'true'::jsonb, false);

      IF jsonb_typeof(v_f->'conditionalLogic') = 'array' THEN
        FOR v_rule IN SELECT r.value FROM jsonb_array_elements(v_f->'conditionalLogic') WITH ORDINALITY AS r(value, ord) ORDER BY r.ord LOOP
          v_res := public.form_rule_matches(v_rule, v_names, v_data);
          IF v_rule->>'action' = 'show' AND NOT v_res THEN v_visible := false; END IF;
          IF v_rule->>'action' = 'hide' AND v_res THEN v_visible := false; END IF;
          IF v_rule->>'action' = 'require' AND v_res THEN v_required := true; END IF;
          IF v_rule->>'action' = 'unrequire' AND v_res THEN v_required := false; END IF;
        END LOOP;
      END IF;

      CONTINUE WHEN NOT v_visible;
      CONTINUE WHEN v_type IN ('heading','paragraph','static_text','section_title','divider','info');
      CONTINUE WHEN NOT v_required;

      v_val := CASE WHEN v_f->>'fieldName' IS NULL THEN NULL ELSE v_data->(v_f->>'fieldName') END;
      IF v_val IS NULL OR jsonb_typeof(v_val) = 'null' OR v_val = '""'::jsonb
         OR (jsonb_typeof(v_val) = 'array' AND jsonb_array_length(v_val) = 0) THEN
        v_missing := v_missing || jsonb_build_object(
          'section_id', v_sec->>'id',
          'section_title', v_sec->>'title',
          'field_id', v_f->>'id',
          'field_name', v_f->>'fieldName',
          'label', COALESCE(NULLIF(v_f->>'label',''), v_f->>'fieldName'),
          'kind', CASE WHEN v_type = 'file' THEN 'document' ELSE 'field' END);
      END IF;
    END LOOP;
  END LOOP;

  RETURN jsonb_build_object(
    'evaluation', CASE WHEN jsonb_array_length(v_skipped) = 0 THEN 'EVALUATED' ELSE 'PARTIAL' END,
    'missing', v_missing,
    'not_evaluated', v_skipped);
END $fn$;

-- The definition the form itself renders for a version: the stored layout when it
-- is usable, otherwise the per-field rows. NULL when the version has neither.
CREATE OR REPLACE FUNCTION public.form_version_sections(_version_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE
  v_snapshot jsonb;
  v_sections jsonb;
BEGIN
  IF _version_id IS NULL THEN RETURN NULL; END IF;
  SELECT fv.schema_snapshot INTO v_snapshot FROM public.form_versions fv WHERE fv.id = _version_id;
  IF NOT FOUND THEN RETURN NULL; END IF;

  IF jsonb_typeof(v_snapshot) = 'array' AND jsonb_array_length(v_snapshot) > 0
     AND NOT EXISTS (
       SELECT 1 FROM jsonb_array_elements(v_snapshot) s
        WHERE jsonb_typeof(s.value) <> 'object'
           OR jsonb_typeof(s.value->'id') IS DISTINCT FROM 'string'
           OR jsonb_typeof(s.value->'title') IS DISTINCT FROM 'string'
           OR jsonb_typeof(s.value->'fields') IS DISTINCT FROM 'array'
           OR EXISTS (SELECT 1 FROM jsonb_array_elements(
                        CASE WHEN jsonb_typeof(s.value->'fields') = 'array' THEN s.value->'fields' ELSE '[]'::jsonb END) f
                       WHERE jsonb_typeof(f.value) <> 'object')) THEN
    RETURN v_snapshot;
  END IF;

  SELECT jsonb_agg(x.sec ORDER BY x.ord, x.first_sort) INTO v_sections
    FROM (
      SELECT min(ff.section_order) AS ord, min(ff.sort_order) AS first_sort,
             jsonb_build_object(
               'id', ff.section_id,
               'title', max(ff.section_title),
               'isRepeatable', COALESCE(bool_or(ff.section_is_repeatable), false),
               'isVisible', COALESCE(bool_and(COALESCE(ff.section_is_visible, true)), true),
               'fields', jsonb_agg(jsonb_build_object(
                  'id', ff.id::text,
                  'type', ff.field_type,
                  'label', ff.label,
                  'fieldName', ff.field_name,
                  'required', COALESCE(ff.required, false),
                  'conditionalLogic', COALESCE((
                     SELECT jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
                              'fieldId', fc.watch_field_id::text,
                              'operator', fc.operator,
                              'value', NULLIF(fc.value, ''),
                              'action', fc.action)) ORDER BY fc.created_at, fc.id)
                       FROM public.field_conditions fc WHERE fc.field_id = ff.id), '[]'::jsonb)
                ) ORDER BY ff.sort_order, ff.created_at, ff.id)) AS sec
        FROM public.form_fields ff
       WHERE ff.version_id = _version_id
       GROUP BY ff.section_id) x;
  RETURN v_sections;
END $fn$;

-- Why a bound requirement is, or is not, outstanding. Pure decision table.
CREATE OR REPLACE FUNCTION public.form_requirement_diagnosis(
  _outstanding boolean, _status text, _template_ok boolean, _version_ok boolean,
  _has_submitted_same_version boolean, _has_submitted_other_version boolean,
  _has_definition boolean, _has_draft boolean, _fields_evaluated boolean, _missing_count integer)
RETURNS text LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $fn$
  SELECT CASE
    WHEN NOT COALESCE(_outstanding, true) THEN
      CASE WHEN lower(COALESCE(_status,'')) = 'waived' THEN 'WAIVED' ELSE 'CLEAR' END
    WHEN NOT COALESCE(_template_ok, false) OR NOT COALESCE(_version_ok, false) THEN 'CONFIGURATION_MISSING'
    WHEN COALESCE(_has_submitted_same_version, false) THEN 'SUBMITTED_NOT_LINKED'
    WHEN COALESCE(_has_submitted_other_version, false) THEN 'VERSION_MISMATCH'
    WHEN NOT COALESCE(_has_definition, false) THEN 'CONFIGURATION_MISSING'
    WHEN COALESCE(_has_draft, false) THEN
      CASE WHEN COALESCE(_fields_evaluated, false) AND COALESCE(_missing_count, 0) > 0
           THEN 'DRAFT_INCOMPLETE' ELSE 'DRAFT_NOT_SUBMITTED' END
    ELSE 'NOT_STARTED' END
$fn$;

-- Per-requirement diagnosis for one application. Internal: called only by the two
-- authorised views below. Reads only; never links, pins or changes a status.
CREATE OR REPLACE FUNCTION public.application_form_requirement_details(_application_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE
  v_app record;
  v_out jsonb := '[]'::jsonb;
  r record;
  v_linked record; v_same record; v_other record; v_draft record;
  v_app_answers jsonb;
  v_answers jsonb; v_source text;
  v_sections jsonb; v_eval jsonb;
  v_outstanding boolean; v_template_ok boolean; v_version_ok boolean;
  v_has_draft boolean; v_fields_evaluated boolean; v_missing_count int;
  v_diag text; v_reason text; v_response jsonb; v_field_eval text;
BEGIN
  SELECT a.id, a.data INTO v_app FROM public.applications a WHERE a.id = _application_id;
  IF NOT FOUND THEN RETURN '[]'::jsonb; END IF;

  FOR r IN
    SELECT q.id, q.template_id, q.form_version_id, q.is_required, q.status, q.response_id, q.sequence,
           t.id AS t_id, t.name AS template_name,
           fv.id AS fv_id, fv.version AS version_no, fv.semantic_version
      FROM public.application_form_requirements q
      LEFT JOIN public.form_templates t ON t.id = q.template_id
      LEFT JOIN public.form_versions fv ON fv.id = q.form_version_id
     WHERE q.application_id = _application_id
     ORDER BY q.sequence NULLS LAST, q.created_at, q.id
  LOOP
    -- identical to the forms-and-documents prerequisite in application_licensing_readiness
    v_outstanding := lower(COALESCE(r.status,'pending')) NOT IN ('complete','completed','submitted','approved','waived');
    v_template_ok := r.t_id IS NOT NULL;
    v_version_ok := r.form_version_id IS NULL OR r.fv_id IS NOT NULL;

    SELECT f.id, f.status, f.version_id, f.submitted_at, f.response_data INTO v_linked
      FROM public.form_responses f WHERE f.id = r.response_id;

    -- same match the reconciliation step uses
    SELECT f.id, f.status, f.version_id, f.submitted_at, f.response_data INTO v_same
      FROM public.form_responses f
     WHERE f.entity_type = 'application' AND f.entity_id = _application_id
       AND f.template_id = r.template_id
       AND (r.form_version_id IS NULL OR f.version_id = r.form_version_id)
       AND lower(COALESCE(f.status,'')) IN ('submitted','complete','completed','approved')
     ORDER BY f.submitted_at DESC NULLS LAST, f.updated_at DESC NULLS LAST LIMIT 1;

    SELECT f.id, f.status, f.version_id, f.submitted_at, f.response_data INTO v_other
      FROM public.form_responses f
     WHERE f.entity_type = 'application' AND f.entity_id = _application_id
       AND f.template_id = r.template_id
       AND r.form_version_id IS NOT NULL AND f.version_id IS DISTINCT FROM r.form_version_id
       AND lower(COALESCE(f.status,'')) IN ('submitted','complete','completed','approved')
     ORDER BY f.submitted_at DESC NULLS LAST, f.updated_at DESC NULLS LAST LIMIT 1;

    SELECT f.id, f.status, f.version_id, f.submitted_at, f.response_data INTO v_draft
      FROM public.form_responses f
     WHERE f.entity_type = 'application' AND f.entity_id = _application_id
       AND f.template_id = r.template_id
       AND lower(COALESCE(f.status,'')) NOT IN ('submitted','complete','completed','approved')
     ORDER BY f.updated_at DESC NULLS LAST LIMIT 1;

    v_app_answers := v_app.data->'forms_data'->(r.template_id::text);
    IF jsonb_typeof(v_app_answers) IS DISTINCT FROM 'object' OR v_app_answers = '{}'::jsonb THEN
      v_app_answers := NULL;
    END IF;

    v_answers := NULL; v_source := NULL; v_response := NULL;
    IF NOT v_outstanding THEN
      IF v_linked.id IS NOT NULL THEN
        v_answers := v_linked.response_data; v_source := 'linked_response';
        v_response := jsonb_build_object('id', v_linked.id, 'status', v_linked.status,
          'submitted_at', v_linked.submitted_at, 'version_id', v_linked.version_id);
      END IF;
    ELSIF v_same.id IS NOT NULL THEN
      v_answers := v_same.response_data; v_source := 'submitted_response';
      v_response := jsonb_build_object('id', v_same.id, 'status', v_same.status,
        'submitted_at', v_same.submitted_at, 'version_id', v_same.version_id);
    ELSIF v_other.id IS NOT NULL THEN
      v_source := 'submitted_response_other_version';
      v_response := jsonb_build_object('id', v_other.id, 'status', v_other.status,
        'submitted_at', v_other.submitted_at, 'version_id', v_other.version_id);
    ELSIF v_app_answers IS NOT NULL THEN
      v_answers := v_app_answers; v_source := 'application_draft';
      v_response := jsonb_build_object('id', NULL::uuid, 'status', 'draft', 'submitted_at', NULL::timestamptz,
        'version_id', NULLIF(v_app.data->'form_version_ids'->>(r.template_id::text), ''));
    ELSIF v_draft.id IS NOT NULL THEN
      v_answers := v_draft.response_data; v_source := 'response_draft';
      v_response := jsonb_build_object('id', v_draft.id, 'status', v_draft.status,
        'submitted_at', v_draft.submitted_at, 'version_id', v_draft.version_id);
    END IF;
    IF v_response IS NOT NULL THEN v_response := v_response || jsonb_build_object('source', v_source); END IF;

    v_sections := CASE WHEN r.form_version_id IS NOT NULL THEN public.form_version_sections(r.form_version_id)
                       WHEN v_response IS NOT NULL AND NULLIF(v_response->>'version_id','') IS NOT NULL
                         THEN public.form_version_sections((v_response->>'version_id')::uuid)
                       ELSE NULL END;

    IF v_answers IS NOT NULL AND v_sections IS NOT NULL THEN
      v_eval := public.form_missing_required_items(v_sections, v_answers);
    ELSE
      v_eval := jsonb_build_object('evaluation',
        CASE WHEN v_source IS NULL THEN 'NOT_APPLICABLE' ELSE 'NOT_EVALUATED' END,
        'missing', '[]'::jsonb, 'not_evaluated', '[]'::jsonb);
    END IF;
    v_field_eval := v_eval->>'evaluation';
    v_fields_evaluated := v_field_eval IN ('EVALUATED','PARTIAL');
    v_missing_count := jsonb_array_length(v_eval->'missing');
    v_has_draft := COALESCE(v_source IN ('application_draft','response_draft'), false);

    v_diag := public.form_requirement_diagnosis(
      v_outstanding, r.status, v_template_ok, v_version_ok,
      v_same.id IS NOT NULL, v_other.id IS NOT NULL,
      v_sections IS NOT NULL, v_has_draft, v_fields_evaluated, v_missing_count);

    v_reason := CASE v_diag
      WHEN 'CLEAR' THEN 'Submitted and linked to this requirement.'
      WHEN 'WAIVED' THEN 'Waived by the regulator.'
      WHEN 'NOT_STARTED' THEN 'This form has not been started.'
      WHEN 'DRAFT_INCOMPLETE' THEN format('Saved as a draft with %s mandatory item(s) still missing. The form has not been submitted.', v_missing_count)
      WHEN 'DRAFT_NOT_SUBMITTED' THEN
        CASE WHEN v_field_eval = 'EVALUATED' THEN 'All mandatory items are answered in the saved draft, but the form has not been submitted.'
             WHEN v_field_eval = 'PARTIAL' THEN 'A draft is saved but the form has not been submitted. Some sections could not be checked item by item.'
             ELSE 'A draft is saved but the form has not been submitted. Mandatory items could not be checked item by item.' END
      WHEN 'SUBMITTED_NOT_LINKED' THEN 'A submitted response exists for this form, but the requirement is not linked to it. The form is not incomplete. The link is made automatically when the application is submitted or final approval is attempted.'
      WHEN 'VERSION_MISMATCH' THEN 'A response was submitted on a different version of this form than the version pinned to this application, so it cannot be linked to the requirement.'
      WHEN 'CONFIGURATION_MISSING' THEN
        CASE WHEN NOT v_template_ok THEN 'The form bound to this requirement no longer exists. Regulator configuration is required.'
             WHEN NOT v_version_ok THEN 'The form version pinned to this application is not available. Regulator configuration is required.'
             ELSE 'The pinned form version has no field definitions, so it cannot be completed. Regulator configuration is required.' END
      END;

    v_out := v_out || jsonb_build_object(
      'requirement_id', r.id,
      'template_id', r.template_id,
      'form_name', COALESCE(r.template_name, 'Unknown form'),
      'form_version_id', r.form_version_id,
      'form_version_label', COALESCE(NULLIF(r.semantic_version,''), CASE WHEN r.version_no IS NOT NULL THEN 'v' || r.version_no END),
      'is_required', COALESCE(r.is_required, true),
      'requirement_status', r.status,
      'outstanding', v_outstanding,
      'blocking', v_outstanding AND COALESCE(r.is_required, true),
      'diagnosis', v_diag,
      'reason', v_reason,
      'auto_resolves', v_diag = 'SUBMITTED_NOT_LINKED',
      'response', v_response,
      'field_evaluation', v_field_eval,
      'missing_items', v_eval->'missing',
      'not_evaluated', v_eval->'not_evaluated');
  END LOOP;

  RETURN v_out;
END $fn$;

-- Staff view: the unchanged readiness result, with the per-form diagnosis attached
-- to the forms-and-documents prerequisite. Authorisation is unchanged.
CREATE OR REPLACE FUNCTION public.application_licensing_readiness_view(_application_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE
  v_uid uuid := auth.uid();
  v_result jsonb;
  v_gates jsonb;
BEGIN
  IF v_uid IS NULL OR NOT (
       public.is_super_admin(v_uid)
       OR (public.has_permission(v_uid, 'application_management', 'view')
           AND NOT public.has_external_role(v_uid)
           AND public.can_read_application(v_uid, _application_id))) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  v_result := public.application_licensing_readiness(_application_id);
  IF jsonb_typeof(v_result->'gates') = 'array' THEN
    SELECT jsonb_agg(
             CASE WHEN g.value->>'gate' = 'forms_documents'
                  THEN g.value || jsonb_build_object('requirements',
                         public.application_form_requirement_details(_application_id))
                  ELSE g.value END ORDER BY g.ord)
      INTO v_gates
      FROM jsonb_array_elements(v_result->'gates') WITH ORDINALITY AS g(value, ord);
    v_result := jsonb_set(v_result, '{gates}', COALESCE(v_gates, '[]'::jsonb));
  END IF;
  RETURN v_result;
END $fn$;

-- Applicant view: forms and documents only, for the applicant or an authorised
-- submitter of this application. Nothing about other prerequisites is returned.
CREATE OR REPLACE FUNCTION public.application_requirements_status_view(_application_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE
  v_uid uuid := auth.uid();
  v_applicant uuid;
  v_gate jsonb;
BEGIN
  IF v_uid IS NULL OR _application_id IS NULL THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  SELECT a.applicant_id INTO v_applicant FROM public.applications a WHERE a.id = _application_id;
  IF NOT FOUND OR NOT (COALESCE(v_applicant = v_uid, false) OR COALESCE(public.can_submit_application(_application_id), false)) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  SELECT g.value INTO v_gate
    FROM jsonb_array_elements(COALESCE(public.application_licensing_readiness(_application_id)->'gates','[]'::jsonb)) g
   WHERE g.value->>'gate' = 'forms_documents' LIMIT 1;

  RETURN jsonb_build_object(
    'application_id', _application_id,
    'can_edit', public.application_applicant_can_edit(_application_id),
    'state', v_gate->>'state',
    'reason', v_gate->>'reason',
    'required_count', v_gate->'required_count',
    'outstanding_count', v_gate->'outstanding_count',
    'requirements', public.application_form_requirement_details(_application_id),
    'evaluated_at', now());
END $fn$;

REVOKE ALL ON FUNCTION public.form_rule_value_text(jsonb) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.form_rule_number(text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.form_rule_matches(jsonb, jsonb, jsonb) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.form_missing_required_items(jsonb, jsonb) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.form_version_sections(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.form_requirement_diagnosis(boolean, text, boolean, boolean, boolean, boolean, boolean, boolean, boolean, integer) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.application_form_requirement_details(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.application_requirements_status_view(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.form_rule_value_text(jsonb), public.form_rule_number(text),
  public.form_rule_matches(jsonb, jsonb, jsonb), public.form_missing_required_items(jsonb, jsonb),
  public.form_version_sections(uuid),
  public.form_requirement_diagnosis(boolean, text, boolean, boolean, boolean, boolean, boolean, boolean, boolean, integer),
  public.application_form_requirement_details(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.application_requirements_status_view(uuid) TO authenticated, service_role;

-- Self-test: the shared parity samples (src/test/fixtures/formMissingItemsParity.json) and the
-- diagnosis table. Any mismatch aborts the migration; nothing is written.
DO $selftest$
DECLARE
  fx jsonb := $json$[{"name":"all mandatory answered","sections":[{"id":"s1","title":"Institution","fields":[{"id":"f1","type":"text","label":"Legal name","fieldName":"legal_name","required":true},{"id":"f2","type":"text","label":"Trading name","fieldName":"trading_name","required":false}]}],"data":{"legal_name":"Lakeside Credit Union"},"missing":[],"notEvaluated":[]},{"name":"missing text, empty string, empty list and missing document","sections":[{"id":"s1","title":"Institution","fields":[{"id":"f1","type":"text","label":"Legal name","fieldName":"legal_name","required":true},{"id":"f2","type":"date","label":"Date of incorporation","fieldName":"incorporation_date","required":true},{"id":"f3","type":"heading","label":"Contact details","fieldName":"h1","required":true}]},{"id":"s2","title":"Supporting documents","fields":[{"id":"f4","type":"file","label":"Certificate of incorporation","fieldName":"certificate","required":true},{"id":"f5","type":"file","label":"Bylaws","fieldName":"bylaws","required":true},{"id":"f6","type":"multi_select","label":"Services offered","fieldName":"services","required":true},{"id":"f7","type":"checkbox","label":"Declaration accepted","fieldName":"declaration","required":true}]}],"data":{"incorporation_date":"","bylaws":{"name":"bylaws.pdf","size":1200},"services":[],"declaration":false},"missing":["legal_name","incorporation_date","certificate","services"],"notEvaluated":[]},{"name":"field hidden by a show rule is not required","sections":[{"id":"s1","title":"Ownership","fields":[{"id":"f1","type":"radio","label":"Foreign shareholders","fieldName":"has_foreign","required":true},{"id":"f2","type":"textarea","label":"Foreign shareholder details","fieldName":"foreign_details","required":true,"conditionalLogic":[{"fieldId":"f1","operator":"equals","value":"Yes","action":"show"}]}]}],"data":{"has_foreign":"No"},"missing":[],"notEvaluated":[]},{"name":"field shown by a show rule is required","sections":[{"id":"s1","title":"Ownership","fields":[{"id":"f1","type":"radio","label":"Foreign shareholders","fieldName":"has_foreign","required":true},{"id":"f2","type":"textarea","label":"Foreign shareholder details","fieldName":"foreign_details","required":true,"conditionalLogic":[{"fieldId":"f1","operator":"equals","value":"Yes","action":"show"}]}]}],"data":{"has_foreign":"Yes"},"missing":["foreign_details"],"notEvaluated":[]},{"name":"require, unrequire and hide rules with numeric and text operators","sections":[{"id":"s1","title":"Capital","fields":[{"id":"f1","type":"number","label":"Paid-up capital","fieldName":"capital","required":true},{"id":"f2","type":"file","label":"Auditor confirmation","fieldName":"auditor_letter","required":false,"conditionalLogic":[{"fieldId":"f1","operator":"greater_than","value":"1000000","action":"require"}]},{"id":"f3","type":"text","label":"Parent company","fieldName":"parent","required":true,"conditionalLogic":[{"fieldId":"f4","operator":"is_empty","action":"unrequire"}]},{"id":"f4","type":"text","label":"Group name","fieldName":"group_name","required":false},{"id":"f5","type":"text","label":"Branch count","fieldName":"branches","required":true,"conditionalLogic":[{"fieldId":"f6","operator":"contains","value":"single","action":"hide"}]},{"id":"f6","type":"text","label":"Operating model","fieldName":"model","required":false},{"id":"f7","type":"text","label":"Regulated abroad","fieldName":"abroad","required":true,"conditionalLogic":[{"fieldId":"missing-field","operator":"equals","value":"x","action":"hide"}]},{"id":"f8","type":"text","label":"Reserve ratio","fieldName":"reserve","required":false,"conditionalLogic":[{"fieldId":"f1","operator":"less_than","value":"10","action":"require"},{"fieldId":"f6","operator":"not_equals","value":"none","action":"require"}]}]}],"data":{"capital":2500000,"model":"single office"},"missing":["auditor_letter","abroad","reserve"],"notEvaluated":[]},{"name":"repeatable and hidden sections are reported, never guessed","sections":[{"id":"s1","title":"Directors","isRepeatable":true,"fields":[{"id":"f1","type":"text","label":"Director name","fieldName":"director_name","required":true}]},{"id":"s2","title":"Internal use","isVisible":false,"fields":[{"id":"f2","type":"text","label":"Reference","fieldName":"ref","required":true}]},{"id":"s3","title":"Notes","isRepeatable":true,"fields":[{"id":"f3","type":"text","label":"Note","fieldName":"note","required":false}]},{"id":"s4","title":"Contact","fields":[{"id":"f4","type":"email","label":"Contact email","fieldName":"email","required":true}]}],"data":{},"missing":["email"],"notEvaluated":["Directors","Internal use"]}]$json$::jsonb;
  c jsonb; v jsonb; v_names jsonb; v_skipped jsonb; v_sig text;
BEGIN
  FOR c IN SELECT value FROM jsonb_array_elements(fx) LOOP
    v := public.form_missing_required_items(c->'sections', c->'data');
    SELECT COALESCE(jsonb_agg(x.value->>'field_name' ORDER BY x.ord), '[]'::jsonb) INTO v_names
      FROM jsonb_array_elements(v->'missing') WITH ORDINALITY x(value, ord);
    SELECT COALESCE(jsonb_agg(x.value->>'section_title' ORDER BY x.ord), '[]'::jsonb) INTO v_skipped
      FROM jsonb_array_elements(v->'not_evaluated') WITH ORDINALITY x(value, ord);
    IF v_names <> c->'missing' OR v_skipped <> c->'notEvaluated' THEN
      RAISE EXCEPTION 'parity sample failed: %: missing=% not_evaluated=%', c->>'name', v_names, v_skipped;
    END IF;
  END LOOP;

  IF public.form_requirement_diagnosis(false,'SUBMITTED',true,true,true,false,true,false,true,0) <> 'CLEAR'
     OR public.form_requirement_diagnosis(false,'WAIVED',true,true,false,false,true,false,false,0) <> 'WAIVED'
     OR public.form_requirement_diagnosis(true,'PENDING',true,true,false,false,true,false,false,0) <> 'NOT_STARTED'
     OR public.form_requirement_diagnosis(true,'IN_PROGRESS',true,true,false,false,true,true,true,3) <> 'DRAFT_INCOMPLETE'
     OR public.form_requirement_diagnosis(true,'IN_PROGRESS',true,true,false,false,true,true,true,0) <> 'DRAFT_NOT_SUBMITTED'
     OR public.form_requirement_diagnosis(true,'PENDING',true,true,false,false,true,true,false,0) <> 'DRAFT_NOT_SUBMITTED'
     OR public.form_requirement_diagnosis(true,'PENDING',true,true,true,false,true,false,true,0) <> 'SUBMITTED_NOT_LINKED'
     OR public.form_requirement_diagnosis(true,'PENDING',true,true,true,true,true,true,true,2) <> 'SUBMITTED_NOT_LINKED'
     OR public.form_requirement_diagnosis(true,'PENDING',true,true,false,true,true,false,false,0) <> 'VERSION_MISMATCH'
     OR public.form_requirement_diagnosis(true,'PENDING',false,true,true,false,true,false,false,0) <> 'CONFIGURATION_MISSING'
     OR public.form_requirement_diagnosis(true,'PENDING',true,false,false,false,false,false,false,0) <> 'CONFIGURATION_MISSING'
     OR public.form_requirement_diagnosis(true,'PENDING',true,true,false,false,false,true,false,0) <> 'CONFIGURATION_MISSING' THEN
    RAISE EXCEPTION 'diagnosis table self-test failed';
  END IF;

  IF public.form_rule_value_text('["a",1,null]'::jsonb) <> 'a,1,' OR public.form_rule_value_text('{"a":1}'::jsonb) <> '[object Object]'
     OR public.form_rule_value_text(NULL) <> '' OR public.form_rule_number('abc') IS NOT NULL OR public.form_rule_number(' ') <> 0 THEN
    RAISE EXCEPTION 'rule value coercion self-test failed';
  END IF;

  -- reading the details never changes a requirement
  SELECT md5(string_agg(q.id::text || q.status || COALESCE(q.response_id::text,'') || q.updated_at::text, '|' ORDER BY q.id))
    INTO v_sig FROM public.application_form_requirements q;
  PERFORM public.application_form_requirement_details(q.application_id)
     FROM (SELECT DISTINCT application_id FROM public.application_form_requirements) q;
  IF (SELECT md5(string_agg(q.id::text || q.status || COALESCE(q.response_id::text,'') || q.updated_at::text, '|' ORDER BY q.id))
        FROM public.application_form_requirements q) IS DISTINCT FROM v_sig THEN
    RAISE EXCEPTION 'requirement rows changed while reading details';
  END IF;
END $selftest$;