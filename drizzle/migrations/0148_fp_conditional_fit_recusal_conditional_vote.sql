
-- Decisions 2, 3 and 4: Conditionally Fit at the licensing gates, recusal, conditional voting.

ALTER TABLE public.fp_conditions ADD COLUMN IF NOT EXISTS pre_licensing_required boolean;
ALTER TABLE public.fp_conditions ADD COLUMN IF NOT EXISTS source_proposal_id uuid;
COMMENT ON COLUMN public.fp_conditions.pre_licensing_required IS
  'true = must be satisfied or waived before a licence can be approved; false = ongoing; NULL = recorded before this rule existed and treated as true';
ALTER TABLE public.fp_committee_votes ADD COLUMN IF NOT EXISTS proposed_conditions jsonb;
ALTER TABLE public.fp_determinations ADD COLUMN IF NOT EXISTS proposed_conditions_resolution jsonb;

CREATE TABLE IF NOT EXISTS public.fp_committee_recusals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  assessment_id uuid NOT NULL REFERENCES public.fp_assessments(id),
  committee_id uuid NOT NULL REFERENCES public.fp_committees(id),
  member_id uuid NOT NULL REFERENCES public.fp_committee_members(id),
  reason text NOT NULL CHECK (length(btrim(reason)) >= 10),
  recorded_by uuid,
  recorded_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (assessment_id, member_id)
);
ALTER TABLE public.fp_committee_recusals ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.fp_committee_recusals FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.fp_committee_recusals TO authenticated;
GRANT ALL ON public.fp_committee_recusals TO service_role;
DROP POLICY IF EXISTS fp_committee_recusals_read ON public.fp_committee_recusals;
CREATE POLICY fp_committee_recusals_read ON public.fp_committee_recusals FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid())
         OR ((public.has_permission(auth.uid(),'fit_and_proper','view_all_entities')
              OR EXISTS (SELECT 1 FROM public.fp_committee_members m
                          WHERE m.committee_id = fp_committee_recusals.committee_id AND m.user_id = auth.uid()))
             AND public.fp_staff_covers_assessment(auth.uid(), assessment_id)));

CREATE OR REPLACE FUNCTION public.fp_recusal_append_only()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public' AS $f$
BEGIN
  RAISE EXCEPTION 'Recusal records are permanent and cannot be changed or removed' USING ERRCODE = 'insufficient_privilege';
END $f$;
DROP TRIGGER IF EXISTS tg_fp_recusal_append_only ON public.fp_committee_recusals;
CREATE TRIGGER tg_fp_recusal_append_only BEFORE UPDATE OR DELETE ON public.fp_committee_recusals
  FOR EACH ROW EXECUTE FUNCTION public.fp_recusal_append_only();
DROP TRIGGER IF EXISTS trg_fp_b_scope_guard ON public.fp_committee_recusals;
CREATE TRIGGER trg_fp_b_scope_guard BEFORE INSERT ON public.fp_committee_recusals
  FOR EACH ROW EXECUTE FUNCTION public.fp_scope_guard('by_assessment');

-- ---------- Decision 2: one licensing rule for Conditionally Fit ----------
CREATE OR REPLACE FUNCTION public.fp_pre_licensing_outstanding(_determination_id uuid)
RETURNS integer LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT count(*)::int FROM public.fp_conditions c
   WHERE c.determination_id = _determination_id
     AND COALESCE(c.pre_licensing_required, true)
     AND c.status NOT IN ('satisfied','waived');
$f$;

-- The outcome a licensing gate must judge: a Conditionally Fit determination counts as
-- positive only once every before-licensing condition is satisfied or waived.
CREATE OR REPLACE FUNCTION public.fp_licensing_outcome(_outcome text, _determination_id uuid)
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT CASE WHEN lower(COALESCE(_outcome,'')) IN ('conditional','fit_with_conditions')
               AND public.fp_pre_licensing_outstanding(_determination_id) = 0
              THEN 'conditional_cleared' ELSE _outcome END;
$f$;
REVOKE ALL ON FUNCTION public.fp_pre_licensing_outstanding(uuid), public.fp_licensing_outcome(text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_pre_licensing_outstanding(uuid), public.fp_licensing_outcome(text, uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.fp_positive_outcomes()
RETURNS text[] LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $f$
  SELECT ARRAY['approved','fit','fit_and_proper','cleared','pass','conditional_cleared']::text[]
$f$;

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
END $function$;
CREATE OR REPLACE FUNCTION public.check_decision_gates(_application_id uuid, _license_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  blockers jsonb := '[]'::jsonb;
  r record;
  app_row applications%ROWTYPE;
  lic_row licenses%ROWTYPE;
  target_licensee uuid;
  v_uid uuid := auth.uid();
  v_user_call boolean := auth.uid() IS NOT NULL
                         OR COALESCE(auth.role(), '') IN ('authenticated', 'anon');
  v_seen uuid[] := ARRAY[]::uuid[];
BEGIN
  -- A user token is a user call however it arrives; only the trusted backend
  -- and internal jobs without a user token skip the application read check.
  IF _application_id IS NOT NULL AND v_user_call
     AND NOT public.can_read_application(v_uid, _application_id) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  IF _application_id IS NOT NULL THEN
    SELECT * INTO app_row FROM applications WHERE id = _application_id;
    -- Canonical entity identity (F2): applications.entity_id -> licensees.id.
    -- Never a user account id.
    SELECT l.id INTO target_licensee FROM licensees l WHERE l.id = app_row.entity_id;
  END IF;

  IF _license_id IS NOT NULL THEN
    SELECT * INTO lic_row FROM licenses WHERE id = _license_id;
    IF target_licensee IS NULL THEN
      SELECT l.id INTO target_licensee FROM licensees l WHERE l.id = lic_row.holder_id;
    END IF;
  END IF;

  FOR r IN
    SELECT cf.id, cf.flag_type, cf.title, cf.case_id
    FROM coordination_flags cf
    WHERE cf.status = 'open'
      AND cf.flag_type IN ('blocker','concurrent_review')
      AND (
        (_application_id IS NOT NULL AND cf.linked_application_id = _application_id)
        OR (_license_id IS NOT NULL AND cf.linked_license_id = _license_id)
      )
  LOOP
    blockers := blockers || jsonb_build_object(
      'kind','coordination_flag','flag_id',r.id,'flag_type',r.flag_type,
      'case_id',r.case_id,'title',r.title);
  END LOOP;

  FOR r IN
    SELECT ce.id, ce.tier, ce.status, ce.case_id
    FROM coordination_escalations ce
    JOIN coordination_flags cf ON cf.case_id = ce.case_id
    WHERE ce.status IN ('open','in_review')
      AND (
        (_application_id IS NOT NULL AND cf.linked_application_id = _application_id)
        OR (_license_id IS NOT NULL AND cf.linked_license_id = _license_id)
      )
  LOOP
    blockers := blockers || jsonb_build_object(
      'kind','coordination_escalation','escalation_id',r.id,'tier',r.tier,
      'status',r.status,'case_id',r.case_id);
  END LOOP;

  -- People explicitly linked to this application as required, without a
  -- current positive determination on the linked assessment (same test as
  -- application_fp_readiness).
  IF _application_id IS NOT NULL THEN
    FOR r IN
      SELECT fa.individual_id, ir.role_type, ir.role_title, d.outcome AS latest_outcome
        FROM application_fp_links fl
        JOIN fp_assessments fa ON fa.id = fl.assessment_id
        LEFT JOIN fp_individual_roles ir ON ir.id = fa.role_id
        LEFT JOIN LATERAL (
          SELECT public.fp_licensing_outcome(outcome, id) AS outcome FROM fp_determinations
           WHERE assessment_id = fl.assessment_id AND is_current = true
           ORDER BY determined_at DESC NULLS LAST LIMIT 1
        ) d ON true
       WHERE fl.application_id = _application_id
         AND COALESCE(fl.is_required, true)
         AND (d.outcome IS NULL OR NOT (lower(d.outcome) = ANY (public.fp_positive_outcomes())))
    LOOP
      v_seen := v_seen || r.individual_id;
      blockers := blockers || jsonb_build_object(
        'kind','fit_and_proper','individual_id',r.individual_id,'role_type',r.role_type,
        'role_title',r.role_title,'latest_outcome',COALESCE(r.latest_outcome,'none'),
        'basis','application_link');
    END LOOP;
  END IF;

  IF target_licensee IS NOT NULL THEN
    FOR r IN
      SELECT ir.individual_id, ir.role_type, ir.role_title, d.outcome AS latest_outcome
      FROM fp_individual_roles ir
      LEFT JOIN LATERAL (
        SELECT public.fp_licensing_outcome(outcome, id) AS outcome FROM fp_determinations
        WHERE individual_id = ir.individual_id AND is_current = true
        ORDER BY determined_at DESC NULLS LAST LIMIT 1
      ) d ON true
      WHERE ir.licensee_id = target_licensee
        AND ir.is_current = true
        AND (ir.role_type IS NULL OR ir.role_type IN (
          'director','ceo','cfo','coo','chairperson','shareholder',
          'controller','key_person','md','executive_director','compliance_officer'
        ))
        AND (d.outcome IS NULL OR NOT (lower(d.outcome) = ANY (public.fp_positive_outcomes())))
        AND NOT (ir.individual_id = ANY (v_seen))
    LOOP
      blockers := blockers || jsonb_build_object(
        'kind','fit_and_proper','individual_id',r.individual_id,'role_type',r.role_type,
        'role_title',r.role_title,'latest_outcome',COALESCE(r.latest_outcome,'none'));
    END LOOP;
  END IF;

  RETURN blockers;
END;
$function$;
CREATE OR REPLACE FUNCTION public.post_license_fp_readiness(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_res     jsonb;
  v_subj    jsonb;
  v_missing int := 0;
  v_linked  int := 0;
  v_pos     int := 0;
  v_links   int := 0;
  v_state   text;
  v_total   int;
BEGIN
  v_res := public.post_license_fp_subjects(_application_id);

  IF v_res->>'state' IN ('NOT_REQUIRED','NOT_POST_LICENSE','APPLICATION_NOT_FOUND') THEN
    RETURN jsonb_build_object('fp_required', false, 'state','NOT_REQUIRED', 'satisfied', true,
                              'subject_count', 0, 'link_count', 0, 'linked_subjects', 0,
                              'positive_count', 0);
  END IF;

  SELECT count(*) INTO v_links
    FROM public.application_fp_links l
   WHERE l.application_id = _application_id AND COALESCE(l.is_required, true);

  IF v_res->>'state' <> 'OK' THEN
    RETURN jsonb_build_object('fp_required', true, 'state', v_res->>'state', 'satisfied', false,
                              'subject_count', 0, 'link_count', v_links, 'linked_subjects', 0,
                              'positive_count', 0);
  END IF;

  v_total := jsonb_array_length(v_res->'subjects');

  FOR v_subj IN SELECT * FROM jsonb_array_elements(v_res->'subjects') LOOP
    IF NOT EXISTS (
      SELECT 1
        FROM public.application_fp_links l
        JOIN public.fp_assessments a ON a.id = l.assessment_id
       WHERE l.application_id = _application_id
         AND COALESCE(l.is_required, true)
         AND a.individual_id = (v_subj->>'individual_id')::uuid
    ) THEN
      v_missing := v_missing + 1;
      CONTINUE;
    END IF;

    v_linked := v_linked + 1;

    IF EXISTS (
      SELECT 1
        FROM public.application_fp_links l
        JOIN public.fp_assessments a ON a.id = l.assessment_id
        JOIN public.fp_determinations d ON d.assessment_id = a.id
       WHERE l.application_id = _application_id
         AND COALESCE(l.is_required, true)
         AND a.individual_id = (v_subj->>'individual_id')::uuid
         AND d.individual_id = a.individual_id
         AND d.is_current
         AND lower(public.fp_licensing_outcome(d.outcome, d.id)) = ANY (public.fp_positive_outcomes())
         AND (d.effective_from IS NULL OR d.effective_from <= current_date)
         AND (d.effective_to   IS NULL OR d.effective_to   >= current_date)
    ) THEN
      v_pos := v_pos + 1;
    END IF;
  END LOOP;

  v_state := CASE
               WHEN v_total = 0 THEN 'FP_SUBJECT_REQUIRED'
               WHEN v_missing > 0 THEN 'FP_LINK_REQUIRED'
               WHEN v_pos < v_total THEN 'FP_DETERMINATION_REQUIRED'
               ELSE 'OK'
             END;

  RETURN jsonb_build_object(
    'fp_required', true,
    'state', v_state,
    'satisfied', v_state = 'OK',
    'subject_count', v_total,
    'link_count', v_links,
    'linked_subjects', v_linked,
    'missing_links', v_missing,
    'positive_count', v_pos,
    'service_code', v_res->>'service_code');
END $function$;
CREATE OR REPLACE FUNCTION public.assert_post_license_fp_effect_alignment(_application_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_res   jsonb;
  v_subj  jsonb;
  v_prov  int;
  v_total int;
BEGIN
  v_res := public.post_license_fp_subjects(_application_id);

  IF NOT COALESCE((v_res->>'fp_required')::boolean, false) THEN
    RETURN;
  END IF;

  IF v_res->>'state' <> 'OK' THEN
    RAISE EXCEPTION 'FP_EFFECT_ALIGNMENT_FAILED' USING ERRCODE = '22023',
      DETAIL = COALESCE(v_res->>'state','FP_SUBJECT_REQUIRED');
  END IF;

  v_total := jsonb_array_length(v_res->'subjects');

  SELECT count(*) INTO v_prov
    FROM public.post_license_fp_subject_links sl
   WHERE sl.application_id = _application_id;

  IF v_prov <> v_total THEN
    RAISE EXCEPTION 'FP_EFFECT_ALIGNMENT_FAILED' USING ERRCODE = '22023',
      DETAIL = format('subject/provenance cardinality mismatch (subjects=%s provenance=%s)', v_total, v_prov);
  END IF;

  FOR v_subj IN SELECT * FROM jsonb_array_elements(v_res->'subjects') LOOP
    IF NOT EXISTS (
      SELECT 1
        FROM public.post_license_fp_subject_links sl
        JOIN public.application_fp_links l
             ON l.id = sl.link_id AND l.application_id = sl.application_id
        JOIN public.fp_assessments a
             ON a.id = l.assessment_id AND a.id = sl.assessment_id
        JOIN public.fp_determinations d
             ON d.assessment_id = a.id AND d.individual_id = a.individual_id
       WHERE sl.application_id = _application_id
         AND sl.subject_key    = v_subj->>'subject_key'
         AND sl.individual_id  = (v_subj->>'individual_id')::uuid
         AND a.individual_id   = sl.individual_id
         AND sl.entity_id  IS NOT DISTINCT FROM (v_res->>'entity_id')::uuid
         AND sl.license_id IS NOT DISTINCT FROM (v_res->>'license_id')::uuid
         AND sl.service_id IS NOT DISTINCT FROM (v_res->>'service_id')::uuid
         AND COALESCE(l.is_required, true)
         AND d.is_current
         AND lower(public.fp_licensing_outcome(d.outcome, d.id)) = ANY (public.fp_positive_outcomes())
         AND (d.effective_from IS NULL OR d.effective_from <= current_date)
         AND (d.effective_to   IS NULL OR d.effective_to   >= current_date)
    ) THEN
      RAISE EXCEPTION 'FP_EFFECT_ALIGNMENT_FAILED' USING ERRCODE = '22023',
        DETAIL = format('subject %s has no aligned assessed positive determination for this filing',
                        COALESCE(v_subj->>'individual_id','unknown'));
    END IF;
  END LOOP;

  IF EXISTS (
    SELECT 1
      FROM jsonb_array_elements(public.post_license_change_items(_application_id)) it
     WHERE it->>'change_type' = 'APPOINTMENT'
       AND NULLIF(it->'proposed_value'->>'fp_individual_id','') IS NOT NULL
       AND NOT EXISTS (
         SELECT 1 FROM public.post_license_fp_subject_links sl
          WHERE sl.application_id = _application_id
            AND sl.individual_id = (it->'proposed_value'->>'fp_individual_id')::uuid)
  ) THEN
    RAISE EXCEPTION 'FP_EFFECT_SUBJECT_MISMATCH' USING ERRCODE = '22023',
      DETAIL = 'a structural appointment targets an individual who was not fit-and-proper assessed on this filing';
  END IF;

  IF EXISTS (
    SELECT 1
      FROM jsonb_array_elements(public.post_license_change_items(_application_id)) it
     WHERE it->>'change_type' = 'APPOINTMENT'
       AND NULLIF(it->'proposed_value'->>'fp_individual_id','') IS NULL
  ) THEN
    RAISE EXCEPTION 'FP_EFFECT_SUBJECT_AMBIGUOUS' USING ERRCODE = '22023',
      DETAIL = 'a structural appointment carries no canonical fit-and-proper individual';
  END IF;

  IF EXISTS (
    SELECT 1
      FROM jsonb_array_elements(public.post_license_change_items(_application_id)) it
     WHERE it->>'change_type' = 'OWNERSHIP'
       AND NULLIF(it->'proposed_value'->>'fp_individual_id','') IS NOT NULL
       AND NOT EXISTS (
         SELECT 1 FROM public.post_license_fp_subject_links sl
          WHERE sl.application_id = _application_id
            AND sl.individual_id = (it->'proposed_value'->>'fp_individual_id')::uuid)
  ) THEN
    RAISE EXCEPTION 'FP_EFFECT_SUBJECT_MISMATCH' USING ERRCODE = '22023',
      DETAIL = 'an ownership/control change names a natural person who was not assessed on this filing';
  END IF;
END $function$;
CREATE OR REPLACE FUNCTION public.ensure_post_license_fp_links(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_res      jsonb;
  v_actor    uuid := public.workflow_effect_actor();
  v_subject  jsonb;
  v_created  int := 0;
  v_reused   int := 0;
  v_existing int := 0;
  v_assessment uuid;
  v_link_id  uuid;
  v_basis    text;
  v_lic      public.licenses;
  v_details  jsonb := '[]'::jsonb;
BEGIN
  IF COALESCE(current_setting('app.workflow_mutation_context', true), '') <> 'trusted' THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'ensure_post_license_fp_links is only callable from a governed server context';
  END IF;

  v_res := public.post_license_fp_subjects(_application_id);

  IF v_res->>'state' IN ('NOT_REQUIRED','NOT_POST_LICENSE','APPLICATION_NOT_FOUND') THEN
    RETURN jsonb_build_object('success', true, 'fp_required', false,
                              'state', v_res->>'state', 'created', 0, 'reused', 0);
  END IF;

  IF v_res->>'state' <> 'OK' THEN
    RETURN jsonb_build_object('success', false, 'fp_required', true,
      'state', v_res->>'state', 'code', v_res->>'state',
      'created', 0, 'reused', 0, 'subjects', v_res->'subjects',
      'indicators', v_res->'indicators');
  END IF;

  SELECT * INTO v_lic FROM public.licenses WHERE id = (v_res->>'license_id')::uuid;

  FOR v_subject IN SELECT * FROM jsonb_array_elements(v_res->'subjects') LOOP
    SELECT sl.assessment_id INTO v_assessment
      FROM public.post_license_fp_subject_links sl
     WHERE sl.application_id = _application_id
       AND sl.subject_key = v_subject->>'subject_key';
    IF v_assessment IS NOT NULL THEN
      v_existing := v_existing + 1;
      CONTINUE;
    END IF;

    v_assessment := NULL;
    v_basis := NULL;

    SELECT a.id INTO v_assessment
      FROM public.fp_assessments a
     WHERE a.individual_id = (v_subject->>'individual_id')::uuid
       AND a.licensee_id IS NOT DISTINCT FROM (v_res->>'entity_id')::uuid
       AND COALESCE(a.status,'') NOT IN ('withdrawn')
       AND EXISTS (
         SELECT 1 FROM public.fp_determinations d
          WHERE d.assessment_id = a.id AND d.is_current
            AND lower(public.fp_licensing_outcome(d.outcome, d.id)) = ANY (public.fp_positive_outcomes())
            AND (d.effective_from IS NULL OR d.effective_from <= current_date)
            AND (d.effective_to   IS NULL OR d.effective_to   >= current_date))
     ORDER BY a.updated_at DESC NULLS LAST
     LIMIT 1;

    IF v_assessment IS NOT NULL THEN
      v_basis := 'REUSED_CURRENT_POSITIVE_DETERMINATION';
      v_reused := v_reused + 1;
    ELSE
      SELECT a.id INTO v_assessment
        FROM public.fp_assessments a
       WHERE a.individual_id = (v_subject->>'individual_id')::uuid
         AND a.licensee_id IS NOT DISTINCT FROM (v_res->>'entity_id')::uuid
         AND COALESCE(a.status,'') IN ('draft','submitted','screening','awaiting_committee')
       ORDER BY a.created_at DESC
       LIMIT 1;
      IF v_assessment IS NOT NULL THEN
        v_basis := 'REUSED_IN_FLIGHT_ASSESSMENT';
        v_reused := v_reused + 1;
      END IF;
    END IF;

    IF v_assessment IS NULL THEN
      INSERT INTO public.fp_assessments
        (individual_id, licensee_id, regulator_id, assessment_type, status,
         declaration_data, created_by)
      VALUES ((v_subject->>'individual_id')::uuid,
              (v_res->>'entity_id')::uuid,
              v_lic.regulator_id,
              'triggered', 'draft',
              jsonb_build_object(
                'source','post_licensing_service',
                'application_id', _application_id,
                'service_id', v_res->>'service_id',
                'service_code', v_res->>'service_code',
                'license_id', v_res->>'license_id',
                'proposed_role', v_subject->>'proposed_role',
                'subject_provenance', v_subject->>'provenance'),
              v_actor)
      RETURNING id INTO v_assessment;
      v_basis := 'CREATED_FOR_FILING';
      v_created := v_created + 1;
    END IF;

    INSERT INTO public.application_fp_links
      (application_id, assessment_id, role_note, is_required, linked_by)
    VALUES (_application_id, v_assessment,
            COALESCE(v_subject->>'proposed_role', v_res->>'service_code'), true, v_actor)
    ON CONFLICT (application_id, assessment_id) DO UPDATE
      SET is_required = true
    RETURNING id INTO v_link_id;

    INSERT INTO public.post_license_fp_subject_links
      (application_id, link_id, assessment_id, individual_id, license_id, entity_id,
       service_id, service_code, subject_key, party_id, proposed_role, provenance,
       data_concept_id, data_concept_code, form_field_definition_id, response_id,
       repeat_index, reuse_basis, created_by)
    VALUES (_application_id, v_link_id, v_assessment,
            (v_subject->>'individual_id')::uuid,
            (v_res->>'license_id')::uuid, (v_res->>'entity_id')::uuid,
            (v_res->>'service_id')::uuid, v_res->>'service_code',
            v_subject->>'subject_key',
            NULLIF(v_subject->>'party_id','')::uuid,
            v_subject->>'proposed_role',
            v_subject->>'provenance',
            NULLIF(v_subject->>'data_concept_id','')::uuid,
            v_subject->>'data_concept_code',
            NULLIF(v_subject->>'form_field_definition_id','')::uuid,
            NULLIF(v_subject->>'response_id','')::uuid,
            NULLIF(v_subject->>'repeat_index','')::int,
            v_basis, v_actor);

    v_details := v_details || jsonb_build_object(
      'individual_id', v_subject->>'individual_id',
      'assessment_id', v_assessment,
      'reuse_basis', v_basis,
      'provenance', v_subject->>'provenance');
  END LOOP;

  PERFORM public.create_audit_log(v_actor, 'post_license.fp.linkage_ensured', 'application',
    _application_id::text, NULL,
    jsonb_build_object('created', v_created, 'reused', v_reused, 'already_linked', v_existing,
                       'subjects', v_res->'subjects', 'details', v_details), NULL);

  RETURN jsonb_build_object('success', true, 'fp_required', true, 'state','OK',
    'required_count', v_res->>'required_count',
    'created', v_created, 'reused', v_reused, 'already_linked', v_existing,
    'details', v_details);
END $function$;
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
  v_conditional_blocking int := 0;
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
         count(*) FILTER (WHERE lower(coalesce(x.outcome, '')) IN ('conditional','fit_with_conditions')),
         count(*) FILTER (WHERE x.pre_out > 0)
    INTO v_rows, v_pending, v_adverse, v_conditional, v_conditional_blocking
  FROM (
    SELECT coalesce(i.full_name, 'Unknown') AS person,
           d.outcome AS outcome,
           coalesce(l.is_required, true) AS is_required,
           public.fp_pre_licensing_outstanding(d.id) AS pre_out,
           CASE WHEN vis.ok THEN
             jsonb_build_object(
               'assessment_id', a.id,
               'person', coalesce(i.full_name, 'Unknown'),
               'role', coalesce(l.role_note, r.role_title, r.role_type, a.assessment_type),
               'stage', a.status,
               'status', a.status,
               'determination', d.outcome,
               'pre_licensing_outstanding', public.fp_pre_licensing_outstanding(d.id),
               'determined_at', d.determined_at,
               'is_required', coalesce(l.is_required, true),
               'linkage', CASE WHEN l.id IS NOT NULL THEN 'explicit' ELSE 'entity_inferred' END,
               'licensing_blocker',
                 (coalesce(l.is_required, true) AND d.outcome IS NULL)
                 OR lower(coalesce(d.outcome, '')) IN ('not_fit','adverse','rejected','fail','refused')
                 OR public.fp_pre_licensing_outstanding(d.id) > 0,
               'href', '/fpa/assessments/' || a.id)
           ELSE
             jsonb_build_object(
               'restricted', true,
               'person', 'Restricted',
               'is_required', coalesce(l.is_required, true),
               'linkage', CASE WHEN l.id IS NOT NULL THEN 'explicit' ELSE 'entity_inferred' END,
               'licensing_blocker',
                 (coalesce(l.is_required, true) AND d.outcome IS NULL)
                 OR lower(coalesce(d.outcome, '')) IN ('not_fit','adverse','rejected','fail','refused')
                 OR public.fp_pre_licensing_outstanding(d.id) > 0)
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
    'conditional_blocking', coalesce(v_conditional_blocking, 0),
    'blocking', coalesce(v_pending, 0) > 0 OR coalesce(v_adverse, 0) > 0 OR coalesce(v_conditional_blocking, 0) > 0
  );
END;
$function$;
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
               'pre_licensing_outstanding', d.pre_out,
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
      SELECT outcome, determined_at, effective_from, effective_to, is_current,
             public.fp_pre_licensing_outstanding(id) AS pre_out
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

DROP FUNCTION IF EXISTS public.fp_condition_create(uuid, uuid, text, text, date, uuid, text);
CREATE OR REPLACE FUNCTION public.fp_condition_create(_determination_id uuid, _individual_id uuid, _category text, _description text, _due_date date DEFAULT NULL::date, _monitoring_owner uuid DEFAULT NULL::uuid, _evidence_type text DEFAULT NULL::text, _pre_licensing_required boolean DEFAULT false)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _det record; _row record;
BEGIN
  PERFORM public.enforce_permission('fit_and_proper_conditions','create');
  IF _description IS NULL OR btrim(_description) = '' THEN
    RAISE EXCEPTION 'condition description is required' USING ERRCODE='22023';
  END IF;
  SELECT * INTO _det FROM public.fp_determinations WHERE id = _determination_id;
  IF _det IS NULL THEN RAISE EXCEPTION 'determination not found' USING ERRCODE='22023'; END IF;
  IF _det.individual_id <> _individual_id THEN
    RAISE EXCEPTION 'determination does not belong to this individual' USING ERRCODE='22023';
  END IF;
  IF NOT _det.is_current THEN
    RAISE EXCEPTION 'conditions may only be attached to the current determination' USING ERRCODE='22023';
  END IF;
  IF _due_date IS NOT NULL AND _due_date < CURRENT_DATE THEN
    RAISE EXCEPTION 'condition due date cannot be in the past' USING ERRCODE='22023';
  END IF;

  INSERT INTO public.fp_conditions (
    determination_id, individual_id, category, description, due_date,
    monitoring_owner, evidence_type, status, created_by, pre_licensing_required)
  VALUES (
    _determination_id, _individual_id, COALESCE(NULLIF(btrim(COALESCE(_category,'')),''),'other'),
    btrim(_description), _due_date, _monitoring_owner,
    NULLIF(btrim(COALESCE(_evidence_type,'')),''), 'open', _uid, COALESCE(_pre_licensing_required, false))
  RETURNING * INTO _row;

  PERFORM public.fp_audit_event(
    'fp.condition.created','fp_condition',_row.id, NULL,
    jsonb_build_object('category',_row.category,'due_date',_due_date,'status','open',
                       'evidence_type',_row.evidence_type,'pre_licensing_required',_row.pre_licensing_required),
    jsonb_build_object('individual_id',_individual_id,'determination_id',_determination_id,
                       'condition_id',_row.id),
    NULL,'CREATE');
  RETURN to_jsonb(_row);
END; $function$;
REVOKE ALL ON FUNCTION public.fp_condition_create(uuid, uuid, text, text, date, uuid, text, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_condition_create(uuid, uuid, text, text, date, uuid, text, boolean) TO authenticated, service_role;

DROP FUNCTION IF EXISTS public.fp_determination_record(uuid, uuid, text, text, uuid, date, date, boolean, text, jsonb);

CREATE OR REPLACE FUNCTION public.fp_determination_record(_assessment_id uuid, _individual_id uuid, _outcome text, _rationale text, _regulator_id uuid DEFAULT NULL::uuid, _effective_from date DEFAULT NULL::date, _effective_to date DEFAULT NULL::date, _is_committee_override boolean DEFAULT false, _override_reason text DEFAULT NULL::text, _conditions jsonb DEFAULT '[]'::jsonb, _declined_proposals jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _assess record; _prior record; _row record;
  _lens uuid; _cond jsonb; _created_conditions int := 0; _resolution jsonb;
BEGIN
  PERFORM public.enforce_permission('fit_and_proper_determinations','approve');
  IF _is_committee_override THEN
    PERFORM public.enforce_permission('fit_and_proper','override_committee');
  END IF;

  IF _outcome NOT IN ('approved','conditional','rejected','deferred','withdrawn','fit','not_fit') THEN
    RAISE EXCEPTION 'invalid determination outcome %', _outcome USING ERRCODE='22023';
  END IF;
  IF _rationale IS NULL OR length(btrim(_rationale)) < 10 THEN
    RAISE EXCEPTION 'determination rationale must be at least 10 characters' USING ERRCODE='22023';
  END IF;
  IF _is_committee_override AND (_override_reason IS NULL OR length(btrim(_override_reason)) < 20) THEN
    RAISE EXCEPTION 'committee override reason must be at least 20 characters' USING ERRCODE='22023';
  END IF;

  SELECT * INTO _assess FROM public.fp_assessments WHERE id = _assessment_id FOR UPDATE;
  IF _assess IS NULL THEN RAISE EXCEPTION 'assessment not found' USING ERRCODE='22023'; END IF;
  IF _assess.individual_id <> _individual_id THEN
    RAISE EXCEPTION 'assessment does not belong to this individual' USING ERRCODE='22023';
  END IF;
  IF _assess.status NOT IN ('submitted','screening','awaiting_committee') THEN
    RAISE EXCEPTION 'This assessment is currently "%" — a determination can only be recorded once it reaches Submitted, Screening or Awaiting Committee.',
      _assess.status USING ERRCODE='22023';
  END IF;

  -- Maker-checker: the officer who prepared or submitted the assessment may
  -- never record its determination. Segregation of duties is not waivable by
  -- an ordinary F&P role; only a super admin may act on both sides.
  IF _uid IS NOT NULL
     AND (_uid = _assess.created_by OR _uid = _assess.submitted_by)
     AND NOT public.is_super_admin(_uid) THEN
    RAISE EXCEPTION 'Maker-checker violation: the officer who prepared or submitted this assessment cannot record its determination. A separate decision-maker must decide.'
      USING ERRCODE='42501';
  END IF;

  _lens := COALESCE(_assess.regulator_id, _regulator_id);

  SELECT * INTO _prior FROM public.fp_determinations
   WHERE individual_id = _individual_id AND is_current
     AND _lens IS NOT DISTINCT FROM regulator_id
   FOR UPDATE;

  IF _prior.id IS NOT NULL THEN
    UPDATE public.fp_determinations SET is_current = false WHERE id = _prior.id;
  END IF;

  -- Every condition a committee member proposed is either adopted or declined with a reason.
  _resolution := jsonb_build_object(
    'adopted', COALESCE((SELECT jsonb_agg(c->>'proposal_id')
                           FROM jsonb_array_elements(CASE WHEN jsonb_typeof(_conditions) = 'array' THEN _conditions ELSE '[]'::jsonb END) c
                          WHERE NULLIF(c->>'proposal_id','') IS NOT NULL), '[]'::jsonb),
    'declined', CASE WHEN jsonb_typeof(_declined_proposals) = 'array' THEN _declined_proposals ELSE '[]'::jsonb END);

  INSERT INTO public.fp_determinations (
    assessment_id, individual_id, outcome, rationale, determined_by,
    supersedes_id, is_current, effective_from, effective_to, regulator_id,
    is_committee_override, override_reason, proposed_conditions_resolution)
  VALUES (
    _assessment_id, _individual_id, _outcome, btrim(_rationale), _uid,
    _prior.id, true, COALESCE(_effective_from, CURRENT_DATE), _effective_to, _lens,
    COALESCE(_is_committee_override,false),
    CASE WHEN _is_committee_override THEN btrim(_override_reason) ELSE NULL END, _resolution)
  RETURNING * INTO _row;

  UPDATE public.fp_assessments
     SET status = 'determined', determined_at = now()
   WHERE id = _assessment_id;

  IF _conditions IS NOT NULL AND jsonb_typeof(_conditions) = 'array' THEN
    FOR _cond IN SELECT * FROM jsonb_array_elements(_conditions) LOOP
      IF COALESCE(btrim(_cond->>'description'),'') = '' THEN
        RAISE EXCEPTION 'each condition requires a description' USING ERRCODE='22023';
      END IF;
      INSERT INTO public.fp_conditions (
        determination_id, individual_id, category, description, due_date,
        monitoring_owner, evidence_type, status, created_by, pre_licensing_required, source_proposal_id)
      VALUES (
        _row.id, _individual_id, COALESCE(NULLIF(btrim(COALESCE(_cond->>'category','')),''),'other'),
        btrim(_cond->>'description'), NULLIF(_cond->>'due_date','')::date,
        NULLIF(_cond->>'monitoring_owner','')::uuid, NULLIF(_cond->>'evidence_type',''),
        'open', _uid, COALESCE(NULLIF(_cond->>'pre_licensing_required','')::boolean, false),
        NULLIF(_cond->>'proposal_id','')::uuid);
      _created_conditions := _created_conditions + 1;
    END LOOP;
  END IF;

  IF _prior.id IS NOT NULL THEN
    PERFORM public.fp_audit_event(
      'fp.determination.superseded','fp_determination',_prior.id,
      jsonb_build_object('is_current',true,'outcome',_prior.outcome),
      jsonb_build_object('is_current',false,'superseded_by',_row.id),
      jsonb_build_object('individual_id',_individual_id,'assessment_id',_assessment_id,
                         'regulator_id',_lens));
  END IF;

  PERFORM public.fp_audit_event(
    'fp.determination.' || _outcome,'fp_determination',_row.id, NULL,
    jsonb_build_object('outcome',_outcome,'regulator_id',_lens,'supersedes_id',_prior.id,
                       'is_committee_override',COALESCE(_is_committee_override,false),
                       'conditions_created',_created_conditions),
    jsonb_build_object('individual_id',_individual_id,'assessment_id',_assessment_id,
                       'determination_id',_row.id,'regulator_id',_lens),
    CASE WHEN _is_committee_override THEN btrim(_override_reason) ELSE btrim(_rationale) END,
    CASE WHEN _is_committee_override THEN 'OVERRIDE' ELSE 'APPROVE' END::compliance_audit_action);

  RETURN to_jsonb(_row) || jsonb_build_object('conditions_created',_created_conditions);
END; $function$;
REVOKE ALL ON FUNCTION public.fp_determination_record(uuid, uuid, text, text, uuid, date, date, boolean, text, jsonb, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_determination_record(uuid, uuid, text, text, uuid, date, date, boolean, text, jsonb, jsonb) TO authenticated, service_role;
CREATE OR REPLACE FUNCTION public.fp_check_determination_finalize()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_committee_id UUID;
  v_quorum INT;
  v_threshold NUMERIC;
  v_total INT;
  v_approve INT;
  v_conditional INT;
  v_pct NUMERIC;
  v_has_screening BOOLEAN;
  v_open_high_findings INT;
  v_unaddressed INT;
BEGIN
  IF NEW.is_current IS DISTINCT FROM true THEN RETURN NEW; END IF;
  IF NEW.rationale IS NULL OR length(trim(NEW.rationale)) < 10 THEN
    RAISE EXCEPTION 'Determination rationale required (min 10 chars)' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.supersedes_id IS NOT NULL THEN RETURN NEW; END IF;

  SELECT committee_id INTO v_committee_id FROM public.fp_assessments WHERE id = NEW.assessment_id;

  IF v_committee_id IS NOT NULL THEN
    -- Committee attached: quorum/threshold are mandatory. The override flag
    -- does not apply here — attaching a committee is itself the commitment
    -- to go through it.
    SELECT quorum, approval_threshold_pct INTO v_quorum, v_threshold
      FROM public.fp_committees WHERE id = v_committee_id;

    SELECT count(*), count(*) FILTER (WHERE vote = 'approve'), count(*) FILTER (WHERE vote = 'conditional')
      INTO v_total, v_approve, v_conditional
      FROM public.fp_committee_votes WHERE assessment_id = NEW.assessment_id;

    IF v_total < COALESCE(v_quorum, 1) THEN
      RAISE EXCEPTION 'Quorum not met: % votes cast, % required', v_total, v_quorum USING ERRCODE = 'check_violation';
    END IF;

    v_pct := CASE WHEN v_total > 0 THEN ((v_approve + v_conditional)::numeric / v_total) * 100 ELSE 0 END;

    IF NEW.outcome IN ('approved','conditional') AND v_pct < COALESCE(v_threshold, 50) THEN
      RAISE EXCEPTION 'Approval threshold not met: % percent vs required % percent', round(v_pct,1), v_threshold
        USING ERRCODE = 'check_violation';
    END IF;

    -- Conditions proposed by committee members must be adopted or declined with a reason.
    IF NEW.outcome IN ('approved','conditional','fit') THEN
      SELECT count(*) INTO v_unaddressed
        FROM public.fp_committee_votes v
        CROSS JOIN LATERAL jsonb_array_elements(
          CASE WHEN jsonb_typeof(v.proposed_conditions) = 'array' THEN v.proposed_conditions ELSE '[]'::jsonb END) p
       WHERE v.assessment_id = NEW.assessment_id AND v.vote = 'conditional'
         AND NOT (COALESCE(NEW.proposed_conditions_resolution->'adopted','[]'::jsonb) ? (p->>'id'))
         AND NOT EXISTS (
               SELECT 1 FROM jsonb_array_elements(COALESCE(NEW.proposed_conditions_resolution->'declined','[]'::jsonb)) d
                WHERE d->>'proposal_id' = p->>'id' AND length(btrim(COALESCE(d->>'reason',''))) >= 10);
      IF v_unaddressed > 0 THEN
        RAISE EXCEPTION '% condition(s) proposed by the committee have not been addressed - adopt each one or decline it with a reason', v_unaddressed
          USING ERRCODE = 'check_violation';
      END IF;
    END IF;

    RETURN NEW;
  END IF;

  -- No committee attached (fast-track path). Require completed screening —
  -- or an explicit, permissioned, documented override in its place.
  SELECT EXISTS (
    SELECT 1 FROM public.fp_screening_runs
    WHERE assessment_id = NEW.assessment_id AND status = 'completed'
  ) INTO v_has_screening;

  IF v_has_screening THEN
    IF NOT public.is_fp_staff(auth.uid()) THEN
      RAISE EXCEPTION 'Cannot finalize determination without an assigned committee' USING ERRCODE = 'check_violation';
    END IF;

    -- Even with completed screening, don't let a determination finalize
    -- over still-open high/critical findings unless explicitly overridden.
    SELECT count(*) INTO v_open_high_findings
      FROM public.fp_findings
      WHERE assessment_id = NEW.assessment_id
        AND severity IN ('high','critical')
        AND coalesce(is_false_positive, false) IS NOT TRUE
        AND coalesce(resolution_status, 'pending') = 'pending';

    IF v_open_high_findings > 0 AND NOT COALESCE(NEW.is_committee_override, false) THEN
      RAISE EXCEPTION '% unresolved high/critical finding(s) remain — resolve them or use the override action with a documented reason', v_open_high_findings
        USING ERRCODE = 'check_violation';
    END IF;

    RETURN NEW;
  END IF;

  IF COALESCE(NEW.is_committee_override, false) THEN
    IF NEW.override_reason IS NULL OR length(trim(NEW.override_reason)) < 20 THEN
      RAISE EXCEPTION 'Committee/screening override reason must be at least 20 characters' USING ERRCODE = 'check_violation';
    END IF;
    IF NOT (public.is_super_admin(auth.uid()) OR public.has_permission(auth.uid(), 'fit_and_proper', 'override_committee')) THEN
      RAISE EXCEPTION 'Finalizing without completed screening/committee requires the F&P committee-override permission' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;

  RAISE EXCEPTION 'Cannot finalize determination: no completed screening run and no committee assigned — use the override action with a documented reason'
    USING ERRCODE = 'check_violation';
END;
$function$;
CREATE OR REPLACE FUNCTION public.fp_assessment_assign_committee(_assessment_id uuid, _committee_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _prev record; _row record;
BEGIN
  PERFORM public.enforce_permission('fit_and_proper_committee','edit');
  SELECT * INTO _prev FROM public.fp_assessments WHERE id = _assessment_id FOR UPDATE;
  IF _prev IS NULL THEN RAISE EXCEPTION 'assessment not found' USING ERRCODE='22023'; END IF;
  IF _prev.status IN ('determined','closed','withdrawn') THEN
    RAISE EXCEPTION 'assessment is % and can no longer be routed to a committee', _prev.status
      USING ERRCODE='22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.fp_committees WHERE id = _committee_id AND is_active) THEN
    RAISE EXCEPTION 'committee not found or inactive' USING ERRCODE='22023';
  END IF;
  IF EXISTS (SELECT 1 FROM public.fp_committees c
              WHERE c.id = _committee_id AND c.regulator_id IS NOT NULL
                AND NOT (c.regulator_id = ANY (COALESCE(public.fp_assessment_regulators(_assessment_id), '{}'::uuid[])))) THEN
    RAISE EXCEPTION 'this committee belongs to a different regulator than the case' USING ERRCODE='42501';
  END IF;

  UPDATE public.fp_assessments
     SET committee_id = _committee_id, status = 'awaiting_committee'
   WHERE id = _assessment_id RETURNING * INTO _row;

  PERFORM public.fp_audit_event(
    'fp.assessment.committee_assigned','fp_assessment',_assessment_id,
    jsonb_build_object('committee_id',_prev.committee_id,'status',_prev.status),
    jsonb_build_object('committee_id',_committee_id,'status','awaiting_committee'),
    jsonb_build_object('individual_id',_prev.individual_id,'assessment_id',_assessment_id,
                       'committee_id',_committee_id));
  RETURN to_jsonb(_row);
END; $function$;

-- ---------- Decision 3: recusal ----------
CREATE OR REPLACE FUNCTION public.fp_committee_recuse(_assessment_id uuid, _reason text, _member_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE _uid uuid := auth.uid(); _assess record; _member record; _row record;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'authentication required' USING ERRCODE='42501'; END IF;
  IF _reason IS NULL OR length(btrim(_reason)) < 10 THEN
    RAISE EXCEPTION 'a recusal reason of at least 10 characters is required' USING ERRCODE='22023';
  END IF;
  SELECT * INTO _assess FROM public.fp_assessments WHERE id = _assessment_id FOR UPDATE;
  IF _assess IS NULL THEN RAISE EXCEPTION 'assessment not found' USING ERRCODE='22023'; END IF;
  IF _assess.committee_id IS NULL THEN
    RAISE EXCEPTION 'assessment is not routed to a committee' USING ERRCODE='22023';
  END IF;
  IF _assess.status <> 'awaiting_committee'
     OR EXISTS (SELECT 1 FROM public.fp_committee_decision_snapshots s WHERE s.assessment_id = _assessment_id) THEN
    RAISE EXCEPTION 'a recusal can only be recorded while the case is awaiting the committee and before its decision is recorded'
      USING ERRCODE='22023';
  END IF;

  IF _member_id IS NULL THEN
    SELECT * INTO _member FROM public.fp_committee_members
     WHERE committee_id = _assess.committee_id AND user_id = _uid AND is_active;
  ELSE
    SELECT * INTO _member FROM public.fp_committee_members
     WHERE id = _member_id AND committee_id = _assess.committee_id AND is_active;
  END IF;
  IF _member IS NULL THEN
    RAISE EXCEPTION 'no active member of this committee was found for the recusal' USING ERRCODE='42501';
  END IF;
  IF _member.user_id <> _uid THEN
    PERFORM public.enforce_permission('fit_and_proper_committee','edit');
  END IF;
  IF EXISTS (SELECT 1 FROM public.fp_committee_votes
              WHERE assessment_id = _assessment_id AND member_id = _member.id) THEN
    RAISE EXCEPTION 'this member has already voted on the case and can no longer be recused' USING ERRCODE='22023';
  END IF;
  IF EXISTS (SELECT 1 FROM public.fp_committee_recusals
              WHERE assessment_id = _assessment_id AND member_id = _member.id) THEN
    RAISE EXCEPTION 'this member is already recused from the case' USING ERRCODE='22023';
  END IF;

  INSERT INTO public.fp_committee_recusals (assessment_id, committee_id, member_id, reason, recorded_by)
  VALUES (_assessment_id, _assess.committee_id, _member.id, btrim(_reason), _uid)
  RETURNING * INTO _row;

  PERFORM public.fp_audit_event(
    'fp.committee.member_recused','fp_committee_recusal',_row.id, NULL,
    jsonb_build_object('member_id',_member.id,'user_id',_member.user_id,'recorded_by',_uid),
    jsonb_build_object('individual_id',_assess.individual_id,'assessment_id',_assessment_id,
                       'committee_id',_assess.committee_id),
    btrim(_reason),'CREATE');
  RETURN to_jsonb(_row);
END $f$;
REVOKE ALL ON FUNCTION public.fp_committee_recuse(uuid, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_committee_recuse(uuid, text, uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.fp_check_committee_vote()
 RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  v_active BOOLEAN;
  v_exists BOOLEAN;
BEGIN
  SELECT is_active INTO v_active FROM public.fp_committee_members WHERE id = NEW.member_id;
  IF v_active IS NULL OR v_active = false THEN
    RAISE EXCEPTION 'Committee member % is not active', NEW.member_id USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.vote IN ('reject','conditional') AND (NEW.justification IS NULL OR length(trim(NEW.justification)) < 10) THEN
    RAISE EXCEPTION 'Justification (min 10 chars) required for % votes', NEW.vote USING ERRCODE = 'check_violation';
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF EXISTS (SELECT 1 FROM public.fp_committee_recusals r
                WHERE r.assessment_id = NEW.assessment_id AND r.member_id = NEW.member_id) THEN
      RAISE EXCEPTION 'A recused member cannot vote on this case' USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF NEW.vote = 'conditional'
       AND (NEW.proposed_conditions IS NULL OR jsonb_typeof(NEW.proposed_conditions) <> 'array'
            OR jsonb_array_length(NEW.proposed_conditions) = 0) THEN
      RAISE EXCEPTION 'An "approve with conditions" vote must state the proposed conditions' USING ERRCODE = 'check_violation';
    END IF;
    SELECT EXISTS (
      SELECT 1 FROM public.fp_committee_votes
      WHERE assessment_id = NEW.assessment_id AND member_id = NEW.member_id
    ) INTO v_exists;
    IF v_exists THEN
      RAISE EXCEPTION 'Member % has already voted on assessment %', NEW.member_id, NEW.assessment_id
        USING ERRCODE = 'unique_violation';
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

-- ---------- Decision 4: conditional voting ----------
DROP FUNCTION IF EXISTS public.fp_committee_cast_vote(uuid, text, text);
CREATE OR REPLACE FUNCTION public.fp_committee_cast_vote(_assessment_id uuid, _vote text, _justification text DEFAULT NULL::text, _proposed_conditions jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _assess record; _member record; _row record; _props jsonb := NULL;
BEGIN
  PERFORM public.enforce_permission('fit_and_proper_committee','cast_weighted_vote');
  IF _vote NOT IN ('approve','conditional','reject','abstain') THEN
    RAISE EXCEPTION 'invalid vote %', _vote USING ERRCODE='22023';
  END IF;
  SELECT * INTO _assess FROM public.fp_assessments WHERE id = _assessment_id;
  IF _assess IS NULL THEN RAISE EXCEPTION 'assessment not found' USING ERRCODE='22023'; END IF;
  IF _assess.committee_id IS NULL THEN
    RAISE EXCEPTION 'assessment is not routed to a committee' USING ERRCODE='22023';
  END IF;
  IF _assess.status <> 'awaiting_committee' THEN
    RAISE EXCEPTION 'assessment is "%" — voting is only open while Awaiting Committee', _assess.status
      USING ERRCODE='22023';
  END IF;

  SELECT * INTO _member FROM public.fp_committee_members
   WHERE committee_id = _assess.committee_id AND user_id = _uid AND is_active;
  IF _member IS NULL THEN
    RAISE EXCEPTION 'you are not an active member of this committee' USING ERRCODE='42501';
  END IF;
  IF EXISTS (SELECT 1 FROM public.fp_committee_recusals
              WHERE assessment_id = _assessment_id AND member_id = _member.id) THEN
    RAISE EXCEPTION 'you are recused from this case and cannot vote' USING ERRCODE='42501';
  END IF;
  IF EXISTS (SELECT 1 FROM public.fp_committee_votes
              WHERE assessment_id = _assessment_id AND member_id = _member.id) THEN
    RAISE EXCEPTION 'you have already voted on this assessment' USING ERRCODE='22023';
  END IF;
  IF _vote IN ('reject','conditional') AND (_justification IS NULL OR length(btrim(_justification)) < 10) THEN
    RAISE EXCEPTION 'a justification of at least 10 characters is required for reject/conditional votes'
      USING ERRCODE='22023';
  END IF;
  IF _vote = 'conditional' THEN
    SELECT jsonb_agg(jsonb_build_object('id', gen_random_uuid(), 'text', btrim(t.txt)))
      INTO _props
      FROM jsonb_array_elements_text(
             CASE WHEN jsonb_typeof(_proposed_conditions) = 'array' THEN _proposed_conditions ELSE '[]'::jsonb END) AS t(txt)
     WHERE length(btrim(COALESCE(t.txt,''))) >= 5;
    IF _props IS NULL THEN
      RAISE EXCEPTION 'an "approve with conditions" vote must state at least one proposed condition'
        USING ERRCODE='22023';
    END IF;
  END IF;

  INSERT INTO public.fp_committee_votes (
    assessment_id, committee_id, member_id, vote, justification, weight, proposed_conditions)
  VALUES (
    _assessment_id, _assess.committee_id, _member.id, _vote,
    NULLIF(btrim(COALESCE(_justification,'')),''), _member.vote_weight, _props)
  RETURNING * INTO _row;

  PERFORM public.fp_audit_event(
    'fp.committee.vote_cast','fp_committee_vote',_row.id, NULL,
    jsonb_build_object('vote',_vote,'weight',_member.vote_weight,'proposed_conditions',_props),
    jsonb_build_object('individual_id',_assess.individual_id,'assessment_id',_assessment_id,
                       'committee_id',_assess.committee_id),
    NULLIF(btrim(COALESCE(_justification,'')),''),'APPROVE');
  RETURN to_jsonb(_row);
END; $function$;
REVOKE ALL ON FUNCTION public.fp_committee_cast_vote(uuid, text, text, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_committee_cast_vote(uuid, text, text, jsonb) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.fp_record_committee_decision(_assessment_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_committee public.fp_committees;
  v_assessment public.fp_assessments;
  v_roster jsonb;
  v_tally jsonb;
  v_approve numeric := 0;
  v_reject numeric := 0;
  v_abstain numeric := 0;
  v_conditional numeric := 0;
  v_votes integer := 0;
  v_entitled integer := 0;
  v_total numeric := 0;
  v_pct numeric := 0;
  v_quorum_met boolean;
  v_outcome text;
  v_id uuid;
  v_recused integer := 0;
  v_proposals jsonb;
BEGIN
  IF NOT (public.is_super_admin(auth.uid())
          OR public.has_permission(auth.uid(), 'fit_and_proper', 'edit')) THEN
    RAISE EXCEPTION 'Not authorized to record a committee decision' USING ERRCODE = 'insufficient_privilege';
  END IF;

  SELECT * INTO v_assessment FROM public.fp_assessments WHERE id = _assessment_id;
  IF v_assessment.id IS NULL THEN
    RAISE EXCEPTION 'Assessment % not found', _assessment_id USING ERRCODE = 'no_data_found';
  END IF;
  IF v_assessment.committee_id IS NULL THEN
    RAISE EXCEPTION 'Assessment % has no committee assigned', _assessment_id USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM public.fp_committee_decision_snapshots WHERE assessment_id = _assessment_id) THEN
    RAISE EXCEPTION 'Committee decision already snapshotted for assessment %', _assessment_id
      USING ERRCODE = 'unique_violation';
  END IF;

  SELECT * INTO v_committee FROM public.fp_committees WHERE id = v_assessment.committee_id;

  SELECT coalesce(jsonb_agg(jsonb_build_object(
           'member_id', m.id, 'user_id', m.user_id, 'member_role', m.member_role,
           'vote_weight', m.vote_weight, 'is_active', m.is_active,
           'vote', v.vote, 'justification', v.justification, 'voted_at', v.voted_at,
           'proposed_conditions', v.proposed_conditions,
           'recused', rc.id IS NOT NULL, 'recusal_reason', rc.reason, 'recused_at', rc.recorded_at
         ) ORDER BY m.added_at), '[]'::jsonb)
    INTO v_roster
  FROM public.fp_committee_members m
  LEFT JOIN public.fp_committee_votes v
    ON v.member_id = m.id AND v.assessment_id = _assessment_id
  LEFT JOIN public.fp_committee_recusals rc
    ON rc.member_id = m.id AND rc.assessment_id = _assessment_id
  WHERE m.committee_id = v_committee.id AND m.is_active;

  SELECT count(*)::int INTO v_recused
  FROM public.fp_committee_recusals rc WHERE rc.assessment_id = _assessment_id;

  SELECT coalesce(jsonb_agg(p.value || jsonb_build_object('member_id', v.member_id)), '[]'::jsonb)
    INTO v_proposals
  FROM public.fp_committee_votes v
  CROSS JOIN LATERAL jsonb_array_elements(
    CASE WHEN jsonb_typeof(v.proposed_conditions) = 'array' THEN v.proposed_conditions ELSE '[]'::jsonb END) p
  WHERE v.assessment_id = _assessment_id AND v.vote = 'conditional';

  SELECT count(*)::int INTO v_entitled
  FROM public.fp_committee_members m
  WHERE m.committee_id = v_committee.id AND m.is_active
    AND NOT EXISTS (SELECT 1 FROM public.fp_committee_recusals rc
                     WHERE rc.member_id = m.id AND rc.assessment_id = _assessment_id);

  -- Only votes cast by entitled (active) members of this committee count.
  SELECT count(*)::int,
         coalesce(sum(CASE WHEN v.vote = 'approve' THEN coalesce(v.weight,1) ELSE 0 END),0),
         coalesce(sum(CASE WHEN v.vote = 'reject' THEN coalesce(v.weight,1) ELSE 0 END),0),
         coalesce(sum(CASE WHEN v.vote = 'abstain' THEN coalesce(v.weight,1) ELSE 0 END),0),
         coalesce(sum(CASE WHEN v.vote = 'conditional' THEN coalesce(v.weight,1) ELSE 0 END),0)
    INTO v_votes, v_approve, v_reject, v_abstain, v_conditional
  FROM public.fp_committee_votes v
  JOIN public.fp_committee_members m
    ON m.id = v.member_id AND m.committee_id = v_committee.id AND m.is_active
  WHERE v.assessment_id = _assessment_id
    AND NOT EXISTS (SELECT 1 FROM public.fp_committee_recusals rc
                     WHERE rc.member_id = m.id AND rc.assessment_id = _assessment_id);

  -- "Approve with conditions" is a favourable vote. Recused members are outside the count;
  -- the configured minimum quorum itself is never reduced.
  -- Abstentions are recorded but excluded from the approval denominator.
  v_total := v_approve + v_reject + v_conditional;
  v_pct := CASE WHEN v_total > 0 THEN round(((v_approve + v_conditional) / v_total) * 100, 2) ELSE 0 END;
  v_quorum_met := v_votes >= coalesce(v_committee.quorum, 1);

  IF NOT v_quorum_met THEN
    v_outcome := 'insufficient_quorum';
  ELSIF v_total = 0 THEN
    -- quorum reached but every vote was an abstention: no decision can be taken
    v_outcome := 'insufficient_quorum';
    v_quorum_met := false;
  ELSIF v_pct >= coalesce(v_committee.approval_threshold_pct, 50) THEN
    v_outcome := CASE WHEN v_conditional > 0 THEN 'approved_with_conditions' ELSE 'approved' END;
  ELSE
    v_outcome := 'rejected';
  END IF;

  v_tally := jsonb_build_object(
    'votes', v_votes,
    'entitled_members', v_entitled,
    'total_weight', v_total,
    'approve_weight', v_approve,
    'reject_weight', v_reject,
    'abstain_weight', v_abstain,
    'conditional_weight', v_conditional,
    'favourable_weight', v_approve + v_conditional,
    'recused_members', v_recused,
    'proposed_conditions', v_proposals,
    'approval_pct', v_pct
  );

  INSERT INTO public.fp_committee_decision_snapshots (
    assessment_id, committee_id, regulator_id, quorum, approval_threshold_pct,
    member_roster, tally, outcome, quorum_met, taken_by
  ) VALUES (
    _assessment_id, v_committee.id, coalesce(v_assessment.regulator_id, v_committee.regulator_id),
    coalesce(v_committee.quorum, 1), coalesce(v_committee.approval_threshold_pct, 50),
    v_roster, v_tally, v_outcome, v_quorum_met, auth.uid()
  ) RETURNING id INTO v_id;

  RETURN v_id;
END;
$function$;
