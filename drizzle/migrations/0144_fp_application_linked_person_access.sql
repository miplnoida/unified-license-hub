-- 1. Linked-person gate: caller check + per-person redaction.
CREATE OR REPLACE FUNCTION public.application_fp_gate(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_entity uuid;
  v_rows jsonb;
  v_pending int := 0;
  v_adverse int := 0;
  v_conditional int := 0;
  v_linkage text;
  v_explicit int := 0;
  v_uid uuid := auth.uid();
  -- A request carrying a user token is a user call, however many owner-rights
  -- routines sit between the user and this one. Only the trusted backend
  -- (service role) and internal jobs without a user token are exempt.
  v_user_call boolean := auth.uid() IS NOT NULL
                         OR COALESCE(auth.role(), '') IN ('authenticated', 'anon');
BEGIN
  IF v_user_call AND NOT public.can_read_application(v_uid, _application_id) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  SELECT entity_id INTO v_entity FROM applications WHERE id = _application_id;

  SELECT count(*) INTO v_explicit
    FROM application_fp_links WHERE application_id = _application_id;

  IF v_explicit = 0 AND v_entity IS NULL THEN
    RETURN jsonb_build_object('required', false, 'linked', '[]'::jsonb, 'linkage', 'none',
      'pending', 0, 'adverse', 0, 'conditional', 0, 'blocking', false);
  END IF;

  v_linkage := CASE WHEN v_explicit > 0 THEN 'explicit' ELSE 'entity_inferred' END;

  SELECT coalesce(jsonb_agg(x.row ORDER BY x.person), '[]'::jsonb),
         count(*) FILTER (WHERE x.outcome IS NULL AND x.is_required),
         count(*) FILTER (WHERE lower(coalesce(x.outcome, '')) IN ('not_fit','adverse','rejected','fail','refused')),
         count(*) FILTER (WHERE lower(coalesce(x.outcome, '')) IN ('conditional','fit_with_conditions'))
    INTO v_rows, v_pending, v_adverse, v_conditional
  FROM (
    SELECT coalesce(i.full_name, 'Unknown') AS person,
           d.outcome AS outcome,
           coalesce(l.is_required, true) AS is_required,
           CASE WHEN vis.ok THEN
             jsonb_build_object(
               'assessment_id', a.id,
               'person', coalesce(i.full_name, 'Unknown'),
               'role', coalesce(l.role_note, r.role_title, r.role_type, a.assessment_type),
               'stage', a.status,
               'status', a.status,
               'determination', d.outcome,
               'determined_at', d.determined_at,
               'is_required', coalesce(l.is_required, true),
               'linkage', CASE WHEN l.id IS NOT NULL THEN 'explicit' ELSE 'entity_inferred' END,
               'licensing_blocker',
                 (coalesce(l.is_required, true) AND d.outcome IS NULL)
                 OR lower(coalesce(d.outcome, '')) IN ('not_fit','adverse','rejected','fail','refused'),
               'href', '/fpa/assessments/' || a.id)
           ELSE
             jsonb_build_object(
               'restricted', true,
               'person', 'Restricted',
               'is_required', coalesce(l.is_required, true),
               'linkage', CASE WHEN l.id IS NOT NULL THEN 'explicit' ELSE 'entity_inferred' END,
               'licensing_blocker',
                 (coalesce(l.is_required, true) AND d.outcome IS NULL)
                 OR lower(coalesce(d.outcome, '')) IN ('not_fit','adverse','rejected','fail','refused'))
           END AS row
      FROM fp_assessments a
      LEFT JOIN application_fp_links l
             ON l.assessment_id = a.id AND l.application_id = _application_id
      LEFT JOIN fp_individuals i ON i.id = a.individual_id
      LEFT JOIN fp_individual_roles r ON r.id = a.role_id
      LEFT JOIN fp_determinations d ON d.assessment_id = a.id AND coalesce(d.is_current, true)
      CROSS JOIN LATERAL (
        SELECT (NOT v_user_call)
               OR public.can_read_fp_assessment(v_uid, a.id)
               OR public.can_read_fp_individual(v_uid, a.individual_id) AS ok
      ) vis
     WHERE coalesce(a.status, '') NOT IN ('withdrawn', 'cancelled')
       AND (
         (v_explicit > 0 AND l.id IS NOT NULL)
         OR (v_explicit = 0 AND v_entity IS NOT NULL AND a.licensee_id = v_entity)
       )
  ) x;

  RETURN jsonb_build_object(
    'required', jsonb_array_length(coalesce(v_rows, '[]'::jsonb)) > 0,
    'linkage', v_linkage,
    'linked', coalesce(v_rows, '[]'::jsonb),
    'pending', coalesce(v_pending, 0),
    'adverse', coalesce(v_adverse, 0),
    'conditional', coalesce(v_conditional, 0),
    'blocking', coalesce(v_pending, 0) > 0 OR coalesce(v_adverse, 0) > 0
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.application_fp_gate(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.application_fp_gate(uuid) TO authenticated, service_role;

-- 2. Internal readiness routines: reached only through owner-rights callers.
REVOKE ALL ON FUNCTION public.application_fp_readiness(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_fp_readiness(uuid) TO service_role;
REVOKE ALL ON FUNCTION public.post_license_fp_readiness(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.post_license_fp_readiness(uuid) TO service_role;

-- 3. The application's Fit & Proper card: same readiness result as the approval gate.
CREATE OR REPLACE FUNCTION public.post_license_fp_overview(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app public.applications;
  v_uid uuid := auth.uid();
  v_res jsonb;
  v_ready jsonb;
  v_gate_state text;
  v_pl_required boolean;
  v_gate_required boolean;
  v_satisfied boolean;
  v_required_count text;
  v_staff boolean;
  v_member boolean;
  v_links jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_app FROM public.applications WHERE id = _application_id;
  IF v_app.id IS NULL THEN
    IF public.is_fp_staff(v_uid) OR public.has_permission(v_uid,'application_management','view') THEN
      RETURN jsonb_build_object('found', false);
    END IF;
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  v_staff := (public.is_fp_staff(v_uid)
              OR public.has_permission(v_uid,'application_management','view'))
             AND public.can_read_application(v_uid, _application_id);
  v_member := v_app.applicant_id = v_uid
              OR EXISTS (SELECT 1 FROM public.entity_user_memberships m
                          WHERE (m.entity_id = v_app.entity_id AND m.user_id = v_uid
                            AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to));
  IF NOT (v_staff OR v_member) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  v_res := public.post_license_fp_subjects(_application_id);
  v_ready := public.application_fp_readiness(_application_id);
  v_gate_state := v_ready->>'state';
  v_pl_required := COALESCE((v_res->>'fp_required')::boolean, false);
  -- PASS is only ever returned when people are linked or registered, so it means "required and met".
  v_gate_required := v_gate_state IN ('PASS', 'REQUIRED_AND_INCOMPLETE');

  IF NOT (v_pl_required OR v_gate_required) THEN
    RETURN jsonb_build_object('found', true, 'fp_required', false,
                              'state', v_res->>'state',
                              'gate_state', v_gate_state,
                              'audience', CASE WHEN v_staff THEN 'regulator' ELSE 'entity' END);
  END IF;

  v_satisfied := v_gate_state = 'PASS'
                 AND (NOT v_pl_required OR public.post_license_fp_satisfied(_application_id));
  v_required_count := CASE
    WHEN v_pl_required THEN v_res->>'required_count'
    ELSE COALESCE(v_ready->>'required_count',
                  (SELECT count(*)::text FROM public.fp_individual_roles ir
                    WHERE ir.licensee_id = v_app.entity_id AND ir.is_current = true))
  END;

  IF NOT v_staff THEN
    RETURN jsonb_build_object('found', true, 'fp_required', true, 'audience','entity',
      'state', CASE WHEN v_pl_required THEN v_res->>'state'
                    WHEN v_satisfied THEN 'OK' ELSE 'FP_DETERMINATION_REQUIRED' END,
      'gate_state', v_gate_state,
      'safe_status', CASE WHEN v_satisfied
                          THEN 'Fit & Proper assessment complete'
                          ELSE 'Fit & Proper assessment pending' END,
      'subject_count', v_required_count);
  END IF;

  SELECT COALESCE(jsonb_agg(
           CASE WHEN public.can_read_fp_assessment(v_uid, a.id)
                  OR public.can_read_fp_individual(v_uid, a.individual_id) THEN
             jsonb_build_object(
               'link_id', l.id,
               'assessment_id', a.id,
               'assessment_status', a.status,
               'assessment_type', a.assessment_type,
               'individual_id', a.individual_id,
               'subject_name', i.full_name,
               'proposed_role', COALESCE(sl.proposed_role, l.role_note),
               'provenance', sl.provenance,
               'reuse_basis', sl.reuse_basis,
               'is_required', COALESCE(l.is_required, true),
               'determination', d.outcome,
               'determined_at', d.determined_at,
               'effective_from', d.effective_from,
               'effective_to', d.effective_to,
               'is_current', d.is_current,
               'href', '/fpa/assessments/' || a.id)
           ELSE
             jsonb_build_object(
               'link_id', l.id,
               'restricted', true,
               'is_required', COALESCE(l.is_required, true))
           END ORDER BY i.full_name), '[]'::jsonb)
    INTO v_links
    FROM public.application_fp_links l
    JOIN public.fp_assessments a ON a.id = l.assessment_id
    LEFT JOIN public.fp_individuals i ON i.id = a.individual_id
    LEFT JOIN public.post_license_fp_subject_links sl ON sl.link_id = l.id
    LEFT JOIN LATERAL (
      SELECT outcome, determined_at, effective_from, effective_to, is_current
        FROM public.fp_determinations
       WHERE assessment_id = a.id AND is_current
       ORDER BY determined_at DESC NULLS LAST LIMIT 1) d ON true
   WHERE l.application_id = _application_id;

  RETURN jsonb_build_object('found', true, 'fp_required', true, 'audience','regulator',
    'state', CASE WHEN v_pl_required THEN v_res->>'state'
                  WHEN v_satisfied THEN 'OK'
                  WHEN jsonb_array_length(v_links) = 0 THEN 'FP_LINK_REQUIRED'
                  ELSE 'FP_DETERMINATION_REQUIRED' END,
    'gate_state', v_gate_state,
    'gate_basis', v_ready->>'basis',
    'outstanding_count', jsonb_array_length(COALESCE(v_ready->'outstanding', '[]'::jsonb)),
    'service_code', v_res->>'service_code',
    'service_name', v_res->>'service_name',
    'required_count', v_required_count,
    'subjects', v_res->'subjects',
    'links', v_links,
    'satisfied', v_satisfied);
END $function$;

REVOKE ALL ON FUNCTION public.post_license_fp_overview(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.post_license_fp_overview(uuid) TO authenticated, service_role;