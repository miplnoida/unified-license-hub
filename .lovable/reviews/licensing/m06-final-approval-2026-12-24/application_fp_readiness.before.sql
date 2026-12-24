CREATE OR REPLACE FUNCTION public.application_fp_readiness(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_entity uuid;
  v_applicability text;
  v_links int := 0;
  v_outstanding jsonb := '[]'::jsonb;
  r record;
BEGIN
  SELECT l.id INTO v_entity
    FROM public.applications a
    JOIN public.licensees l ON l.id = a.entity_id
   WHERE a.id = _application_id;

  v_applicability := public.licensing_gate_applicability(_application_id, 'fit_and_proper');

  -- 1. Explicit application <-> F&P assessment links are authoritative.
  SELECT count(*) INTO v_links
    FROM public.application_fp_links fl
   WHERE fl.application_id = _application_id AND COALESCE(fl.is_required, true);

  IF v_links > 0 THEN
    FOR r IN
      SELECT fl.assessment_id, fa.individual_id, fa.status AS assessment_status,
             d.outcome, d.is_current
        FROM public.application_fp_links fl
        JOIN public.fp_assessments fa ON fa.id = fl.assessment_id
        LEFT JOIN LATERAL (
          SELECT public.fp_licensing_outcome(outcome, id) AS outcome, is_current FROM public.fp_determinations
           WHERE assessment_id = fl.assessment_id AND is_current = true
           ORDER BY determined_at DESC NULLS LAST LIMIT 1
        ) d ON true
       WHERE fl.application_id = _application_id
         AND COALESCE(fl.is_required, true)
         AND (d.outcome IS NULL OR NOT (lower(d.outcome) = ANY (public.fp_positive_outcomes())))
    LOOP
      v_outstanding := v_outstanding || jsonb_build_object(
        'kind','fit_and_proper',
        'assessment_id', r.assessment_id,
        'individual_id', r.individual_id,
        'assessment_status', r.assessment_status,
        'latest_outcome', COALESCE(r.outcome,'none'));
    END LOOP;

    RETURN jsonb_build_object(
      'gate','fit_and_proper',
      'state', CASE WHEN jsonb_array_length(v_outstanding) = 0 THEN 'PASS' ELSE 'REQUIRED_AND_INCOMPLETE' END,
      'basis','explicit_application_fp_links',
      'entity_id', v_entity,
      'required_count', v_links,
      'outstanding', v_outstanding);
  END IF;

  -- 2. No explicit links: fall back to current controlled functions at the
  --    canonical entity (applications.entity_id -> licensees.id).
  IF v_entity IS NOT NULL THEN
    FOR r IN
      SELECT ir.individual_id, ir.role_type, ir.role_title, d.outcome
        FROM public.fp_individual_roles ir
        LEFT JOIN LATERAL (
          SELECT public.fp_licensing_outcome(outcome, id) AS outcome FROM public.fp_determinations
           WHERE individual_id = ir.individual_id AND is_current = true
           ORDER BY determined_at DESC NULLS LAST LIMIT 1
        ) d ON true
       WHERE ir.licensee_id = v_entity
         AND ir.is_current = true
         AND (d.outcome IS NULL OR NOT (lower(d.outcome) = ANY (public.fp_positive_outcomes())))
    LOOP
      v_outstanding := v_outstanding || jsonb_build_object(
        'kind','fit_and_proper',
        'individual_id', r.individual_id,
        'role_type', r.role_type,
        'role_title', r.role_title,
        'latest_outcome', COALESCE(r.outcome,'none'));
    END LOOP;

    IF jsonb_array_length(v_outstanding) > 0 THEN
      RETURN jsonb_build_object('gate','fit_and_proper','state','REQUIRED_AND_INCOMPLETE',
        'basis','canonical_entity_controlled_functions','entity_id', v_entity,
        'outstanding', v_outstanding);
    END IF;

    IF EXISTS (SELECT 1 FROM public.fp_individual_roles ir
                WHERE ir.licensee_id = v_entity AND ir.is_current = true) THEN
      RETURN jsonb_build_object('gate','fit_and_proper','state','PASS',
        'basis','canonical_entity_controlled_functions','entity_id', v_entity,
        'outstanding','[]'::jsonb);
    END IF;
  END IF;

  -- 3. Nothing linked and nothing registered: only an explicit regulator
  --    configuration may decide. Absent configuration is never a silent pass.
  IF v_applicability = 'NOT_APPLICABLE' THEN
    RETURN jsonb_build_object('gate','fit_and_proper','state','NOT_APPLICABLE',
      'basis','licensing_gate_configs','entity_id', v_entity);
  ELSIF v_applicability = 'REQUIRED' THEN
    RETURN jsonb_build_object('gate','fit_and_proper','state','REQUIRED_AND_INCOMPLETE',
      'basis','licensing_gate_configs','entity_id', v_entity,
      'outstanding', jsonb_build_array(jsonb_build_object(
        'kind','fit_and_proper','reason','No fit & proper assessment is linked to this application')));
  END IF;

  RETURN jsonb_build_object('gate','fit_and_proper','state','BUSINESS_CONFIGURATION_REQUIRED',
    'basis','licensing_gate_configs','entity_id', v_entity,
    'reason','Regulator has not declared whether fit & proper applies to this licence type');
END $function$
;
