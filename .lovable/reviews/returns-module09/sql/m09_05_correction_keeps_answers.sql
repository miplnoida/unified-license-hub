-- Module 09: (1) a return sent back for correction opened as a blank form, so the
-- institution had to retype every figure; (2) the answers of an earlier submitted
-- version could not be opened once a newer version existed.

-- (1) When a new version is opened from an earlier one (correction or approved
-- amendment), each part starts from a copy of the earlier answers, marked "in
-- progress" so the filer must review and complete it again. The earlier version's
-- answers are never touched.
CREATE OR REPLACE FUNCTION public.returns_carry_answers_to_new_version()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_prev uuid; src record; v_new_response uuid;
BEGIN
  IF NEW.form_response_id IS NOT NULL THEN RETURN NEW; END IF;
  SELECT v.supersedes_version_id INTO v_prev
    FROM public.return_filing_versions v WHERE v.id = NEW.return_filing_version_id;
  IF v_prev IS NULL THEN RETURN NEW; END IF;

  SELECT fr.template_id, fr.version_id, fr.user_id, fr.response_data INTO src
    FROM public.return_filing_form_requirements r
    JOIN public.form_responses fr ON fr.id = r.form_response_id
   WHERE r.return_filing_version_id = v_prev
     AND r.form_template_id = NEW.form_template_id
     AND r.form_version_id IS NOT DISTINCT FROM NEW.form_version_id
     AND r.sequence IS NOT DISTINCT FROM NEW.sequence
   ORDER BY r.id LIMIT 1;
  IF src.template_id IS NULL THEN RETURN NEW; END IF;

  INSERT INTO public.form_responses(template_id, version_id, user_id, response_data, status, entity_type, entity_id)
  VALUES (src.template_id, src.version_id, src.user_id, src.response_data, 'draft',
          'return_filing_requirement', NEW.id)
  RETURNING id INTO v_new_response;

  NEW.form_response_id := v_new_response;
  NEW.completion_status := 'IN_PROGRESS';
  RETURN NEW;
END $function$;
REVOKE ALL ON FUNCTION public.returns_carry_answers_to_new_version() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_returns_carry_answers_to_new_version ON public.return_filing_form_requirements;
CREATE TRIGGER trg_returns_carry_answers_to_new_version
  BEFORE INSERT ON public.return_filing_form_requirements
  FOR EACH ROW EXECUTE FUNCTION public.returns_carry_answers_to_new_version();

-- (2) The filing detail also lists the forms of every version (same access check as before).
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
              AND public.has_permission(auth.uid(),'returns_management','view'))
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
