-- A post-licence request with no fee can be submitted and approved (one rule for both), and a
-- service whose name points to a register or to ending the licence is never a default variation.
CREATE OR REPLACE FUNCTION public.payment_nothing_payable(_application_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record;
  v_data jsonb;
  v_assessed numeric;
  v_has_assessment boolean := false;
  v_res jsonb;
  v_total numeric;
BEGIN
  SELECT id, data, request_kind INTO v_app FROM public.applications WHERE id = _application_id;
  IF v_app.id IS NULL THEN RETURN false; END IF;

  -- A fee record of this application decides: only a zero total means nothing is payable.
  -- (A paid-down balance is not "nothing payable"; that is decided by the payment rules.)
  SELECT true, fa.assessed_total INTO v_has_assessment, v_assessed
    FROM public.fee_assessments fa
   WHERE fa.application_id = _application_id AND fa.status <> 'VOID'
   ORDER BY fa.assessed_at DESC LIMIT 1;
  IF COALESCE(v_has_assessment, false) THEN
    RETURN COALESCE(v_assessed, 1) <= 0;
  END IF;

  -- No fee record: a post-licence request is free when no fee is set up for its service (the
  -- same answer submit_application gives); a renewal always needs its fee set up first.
  v_data := COALESCE(v_app.data, '{}'::jsonb);
  IF COALESCE(v_app.request_kind, 'INITIAL') = 'POST_LICENSE' THEN
    IF NOT EXISTS (SELECT 1 FROM public.services s
                    WHERE s.id::text = v_data->>'service_id'
                      AND lower(COALESCE(s.lifecycle_stage,'')) <> 'renewal') THEN
      RETURN false;
    END IF;
    v_res := public.post_license_fee_assessment(_application_id);
    RETURN COALESCE(v_res->>'state' = 'OK' AND v_res->>'basis' = 'NO_FEE_RESOLVED'
                    AND NOT (v_res->>'requires_payment')::boolean, false);
  END IF;
  IF COALESCE(v_data->>'is_renewal','') = 'true'
     OR COALESCE(v_data->>'service_name','') = 'Renew'
     OR COALESCE(v_data->>'service','') = 'Renew' THEN
    RETURN false;
  END IF;
  IF NULLIF(btrim(COALESCE(v_data->>'sector_id','')),'') IS NULL THEN RETURN false; END IF;

  v_res := public.fee_assessment_resolve_lines(_application_id);
  IF COALESCE((v_res->>'found')::boolean, false) IS NOT TRUE THEN RETURN false; END IF;

  SELECT COALESCE(sum((x->>'amount')::numeric), 0) INTO v_total
    FROM jsonb_array_elements(COALESCE(v_res->'lines','[]'::jsonb)) x
   WHERE COALESCE((x->>'blocking')::boolean, true);
  RETURN v_total <= 0;
END $function$
;

CREATE OR REPLACE FUNCTION public.application_licensing_readiness(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record;
  v_is_initial boolean;
  v_dims jsonb := '[]'::jsonb;
  v_overall text := 'PASS';
  v_dim jsonb;
  v_req_total int; v_req_open int;
  v_paid numeric;
  v_conditions int;
  v_wf jsonb;
  v_gate text;
  v_blockers jsonb;
  v_live record;
BEGIN
  SELECT a.* INTO v_app FROM public.applications a WHERE a.id = _application_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('state','NOT_FOUND','application_id',_application_id);
  END IF;

  v_is_initial := public.application_is_initial_licence(_application_id);

  -- (1) F3 registration handoff (initial licence only; never F5 renewals/variations)
  IF v_is_initial THEN
    IF EXISTS (
      SELECT 1 FROM public.registration_licensing_handoffs h
       JOIN public.registrations r ON r.id = h.registration_id
      WHERE h.application_id = _application_id AND lower(r.status) = 'approved'
    ) THEN
      v_dim := jsonb_build_object('gate','registration_handoff','state','PASS');
    ELSE
      v_dim := jsonb_build_object('gate','registration_handoff','state','REQUIRED_AND_INCOMPLETE',
        'reason','No approved F3 registration handoff is bound to this application');
    END IF;
  ELSE
    v_dim := jsonb_build_object('gate','registration_handoff','state','NOT_APPLICABLE',
      'reason','Post-licensing service request (F5 scope)');
  END IF;
  v_dims := v_dims || v_dim;

  -- (2) Workflow authority: a live instance with steps is authoritative,
  --     configuration re-resolution is the fallback when none exists.
  SELECT wi.id AS instance_id, wi.workflow_id, w.name AS workflow_name
    INTO v_live
    FROM public.workflow_instances wi
    JOIN public.approval_workflows w ON w.id = wi.workflow_id
   WHERE wi.entity_id = _application_id
     AND lower(COALESCE(wi.status,'')) IN ('active','in_progress','pending')
     AND EXISTS (SELECT 1 FROM public.approval_steps s WHERE s.workflow_id = w.id)
   ORDER BY wi.created_at DESC NULLS LAST
   LIMIT 1;

  IF v_live.instance_id IS NOT NULL THEN
    v_dims := v_dims || jsonb_build_object('gate','workflow','state','PASS',
      'detail', jsonb_build_object(
        'state','LIVE_INSTANCE',
        'workflow_id', v_live.workflow_id,
        'workflow_name', v_live.workflow_name,
        'instance_id', v_live.instance_id));
  ELSE
    v_wf := public.application_workflow_resolve(_application_id);
    v_dims := v_dims || jsonb_build_object('gate','workflow',
      'state', CASE WHEN v_wf->>'state' = 'RESOLVED' THEN 'PASS' ELSE 'BUSINESS_CONFIGURATION_REQUIRED' END,
      'detail', v_wf);
  END IF;

  -- (3) Forms / documents requirements
  SELECT count(*), count(*) FILTER (
           WHERE lower(COALESCE(status,'pending')) NOT IN ('complete','completed','submitted','approved','waived'))
    INTO v_req_total, v_req_open
    FROM public.application_form_requirements
   WHERE application_id = _application_id AND COALESCE(is_required, true);

  IF v_req_total > 0 THEN
    v_dims := v_dims || jsonb_build_object('gate','forms_documents',
      'state', CASE WHEN v_req_open = 0 THEN 'PASS' ELSE 'REQUIRED_AND_INCOMPLETE' END,
      'required_count', v_req_total, 'outstanding_count', v_req_open);
  ELSE
    v_gate := public.licensing_gate_applicability(_application_id, 'forms_documents');
    v_dims := v_dims || jsonb_build_object('gate','forms_documents',
      'state', CASE v_gate WHEN 'NOT_APPLICABLE' THEN 'NOT_APPLICABLE'
                           WHEN 'REQUIRED' THEN 'REQUIRED_AND_INCOMPLETE'
                           ELSE 'BUSINESS_CONFIGURATION_REQUIRED' END,
      'required_count', 0,
      'reason','No form/document requirements are bound to this application');
  END IF;

  -- (4) Fees
  SELECT COALESCE(sum(amount) FILTER (
           WHERE lower(COALESCE(status,'')) IN ('success','succeeded','paid','completed','verified')
             AND lower(COALESCE(verification_status,'verified')) IN ('verified','approved','not_required')), 0)
    INTO v_paid FROM public.payments WHERE application_id = _application_id;

  v_gate := public.licensing_gate_applicability(_application_id, 'fees');
  IF v_gate = 'NOT_APPLICABLE' THEN
    v_dims := v_dims || jsonb_build_object('gate','fees','state','NOT_APPLICABLE');
  ELSIF v_paid > 0 THEN
    v_dims := v_dims || jsonb_build_object('gate','fees','state','PASS','verified_amount', v_paid);
  ELSIF v_gate = 'REQUIRED' OR EXISTS (
          -- A current fee assessment above zero is itself the regulator's statement that a
          -- fee is payable: the gate then waits for Finance verification instead of asking
          -- for a separate declaration.
          SELECT 1 FROM public.fee_assessments fa
           WHERE fa.application_id = _application_id
             AND fa.superseded_at IS NULL
             AND COALESCE(fa.assessed_total, 0) > 0
        ) THEN
    v_dims := v_dims || jsonb_build_object('gate','fees','state','REQUIRED_AND_INCOMPLETE',
      'reason', CASE WHEN EXISTS (SELECT 1 FROM public.payments p WHERE p.application_id = _application_id)
                     THEN 'The fee payment has not been verified by Finance yet'
                     ELSE 'No verified application payment exists' END);
  ELSIF NOT v_is_initial AND public.payment_nothing_payable(_application_id) THEN
    -- A post-licence service with no fee set up is free by default.
    v_dims := v_dims || jsonb_build_object('gate','fees','state','NOT_APPLICABLE',
      'reason','No fee is set up for this post-licence service');
  ELSE
    v_dims := v_dims || jsonb_build_object('gate','fees','state','BUSINESS_CONFIGURATION_REQUIRED',
      'reason','Regulator has not declared whether a fee is payable for this licence type');
  END IF;

  -- (5) Fit & Proper
  v_dims := v_dims || public.application_fp_readiness(_application_id);

  -- (6) Licence conditions (prerequisite only where explicitly configured)
  v_gate := public.licensing_gate_applicability(_application_id, 'conditions');
  SELECT count(*) INTO v_conditions FROM public.license_conditions WHERE application_id = _application_id;
  IF v_gate = 'REQUIRED' THEN
    v_dims := v_dims || jsonb_build_object('gate','conditions',
      'state', CASE WHEN v_conditions > 0 THEN 'PASS' ELSE 'REQUIRED_AND_INCOMPLETE' END,
      'condition_count', v_conditions);
  ELSE
    v_dims := v_dims || jsonb_build_object('gate','conditions','state','NOT_APPLICABLE',
      'condition_count', v_conditions,
      'reason','Conditions are an output of the decision unless configured as a prerequisite');
  END IF;

  -- (7) Coordination blockers and existing decision gates
  v_blockers := public.check_decision_gates(_application_id, NULL);
  v_dims := v_dims || jsonb_build_object('gate','coordination',
    'state', CASE WHEN jsonb_array_length(COALESCE(v_blockers,'[]'::jsonb)) = 0
                  THEN 'PASS' ELSE 'REQUIRED_AND_INCOMPLETE' END,
    'blockers', COALESCE(v_blockers,'[]'::jsonb));

  -- Overall = worst state (fail closed)
  SELECT CASE
    WHEN bool_or(d->>'state' = 'REQUIRED_AND_INCOMPLETE') THEN 'REQUIRED_AND_INCOMPLETE'
    WHEN bool_or(d->>'state' = 'BUSINESS_CONFIGURATION_REQUIRED') THEN 'BUSINESS_CONFIGURATION_REQUIRED'
    ELSE 'PASS' END
    INTO v_overall
    FROM jsonb_array_elements(v_dims) d;

  RETURN jsonb_build_object(
    'application_id', _application_id,
    'is_initial_licence', v_is_initial,
    'state', v_overall,
    'can_decide', v_overall = 'PASS',
    'gates', v_dims,
    'evaluated_at', now());
END $function$
;

CREATE OR REPLACE FUNCTION public.post_license_effect_plan(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app        public.applications;
  v_license_id uuid;
  v_service_id uuid;
  v_applicability text;
  v_svc        public.services;
  v_lic        public.licenses;
  v_key        text;
  v_map        public.post_license_effect_map;
  v_items      jsonb := '[]'::jsonb;
  v_blockers   jsonb := '[]'::jsonb;
  v_state      text;
  v_fp_req     boolean := false;
  v_fp_ok      boolean := false;
  v_existing   public.post_license_effects;
  v_actor      uuid := public.workflow_effect_actor();
  v_est_in     jsonb := '{}'::jsonb;
  v_est        public.regulated_establishments;
  v_est_code   text;
  v_fp         jsonb;
  v_fp_code    text;
  v_lc_in      jsonb := '{}'::jsonb;
  v_lc_cfg     jsonb;
  v_open_matters int := 0;
  v_uid        uuid := auth.uid();
BEGIN
  SELECT * INTO v_app FROM public.applications WHERE id = _application_id;
  IF v_app.id IS NULL THEN
    RETURN jsonb_build_object('state','FAIL_CLOSED','code','APPLICATION_NOT_FOUND',
                              'is_post_license', false, 'blockers',
                              jsonb_build_array(jsonb_build_object('code','APPLICATION_NOT_FOUND')));
  END IF;

  v_license_id := NULLIF(v_app.data->>'license_id','')::uuid;
  v_service_id := NULLIF(v_app.data->>'service_id','')::uuid;

  v_applicability := public.post_license_service_applicability(v_service_id, v_license_id);
  IF v_applicability <> 'OK' THEN
    RETURN jsonb_build_object(
      'application_id', _application_id,
      'is_post_license', false,
      'state','NOT_POST_LICENSE',
      'code', v_applicability,
      'blockers','[]'::jsonb);
  END IF;

  SELECT * INTO v_svc FROM public.services  WHERE id = v_service_id;
  SELECT * INTO v_lic FROM public.licenses  WHERE id = v_license_id;
  v_fp_req := COALESCE(v_svc.requires_fit_and_proper, false);

  v_key := public.post_license_effect_key(v_service_id);
  IF v_key IS NOT NULL THEN
    SELECT * INTO v_map FROM public.post_license_effect_map WHERE service_code = v_key;
  END IF;

  SELECT * INTO v_existing FROM public.post_license_effects WHERE application_id = _application_id;

  -- A service without its own mapping is a renewal, or by default a licence variation, so its
  -- request can be approved without extra set-up. A service that changes an official register
  -- must be bound to that register's effect in post_license_effect_service_bindings; until then
  -- it, and any service that ends or suspends the licence, is refused, never a plain variation.
  IF v_map.id IS NULL AND (lower(COALESCE(v_svc.lifecycle_stage,'')) = 'renewal'
     OR NOT (COALESCE(v_svc.name,'') ~* '(surrender|deregist|cancel|revo|terminat|withdraw|clos|cessation|winding|wind.?up|wind.?down|suspen|reinstat|director|shareh|owner|control|address|relocat|\mname\M|branch|establishment|auditor|appoint|resign|officer|key person|key function|management|merger|amalgam|restructur|transfer)')) THEN
    v_key := CASE WHEN lower(COALESCE(v_svc.lifecycle_stage,'')) = 'renewal' THEN 'RENEWAL' ELSE 'PLS_LICENCE_VARIATION' END;
    SELECT * INTO v_map FROM public.post_license_effect_map WHERE service_code = v_key;
  END IF;

  IF v_key IS NULL OR v_map.id IS NULL THEN
    RETURN jsonb_build_object(
      'application_id', _application_id,
      'license_id', v_license_id,
      'service_id', v_service_id,
      'service_code', v_key,
      'entity_id', v_lic.holder_id,
      'is_post_license', true,
      'effect_kind','UNKNOWN',
      'canonical_target', NULL,
      'handler', NULL,
      'fp_required', v_fp_req,
      'state','FAIL_CLOSED',
      'code','EFFECT_MAPPING_MISSING',
      'blockers', jsonb_build_array(jsonb_build_object(
        'code','EFFECT_MAPPING_MISSING',
        'label','No governed post-approval effect is mapped for this service',
        'detail', COALESCE(v_key, 'service has no canonical code, no explicit binding and is not a renewal service'))));
  END IF;

  IF NOT v_map.is_supported THEN
    RETURN jsonb_build_object(
      'application_id', _application_id,
      'license_id', v_license_id,
      'service_id', v_service_id,
      'service_code', v_key,
      'entity_id', v_lic.holder_id,
      'is_post_license', true,
      'effect_kind', v_map.effect_kind,
      'canonical_target', v_map.canonical_target,
      'handler', v_map.handler,
      'fp_required', v_fp_req,
      'blocker_class', COALESCE(v_map.blocker_class,'BUSINESS_CONFIGURATION_REQUIRED'),
      'state', COALESCE(v_map.blocker_class,'BUSINESS_CONFIGURATION_REQUIRED'),
      'code', COALESCE(v_map.blocker_class,'BUSINESS_CONFIGURATION_REQUIRED'),
      'blockers', jsonb_build_array(jsonb_build_object(
        'code', COALESCE(v_map.blocker_class,'BUSINESS_CONFIGURATION_REQUIRED'),
        'label', CASE WHEN v_map.blocker_class = 'PRODUCT_GAP'
                      THEN 'The canonical regulatory register required by this service does not exist'
                      ELSE 'No authoritative regulatory target is configured for this service' END,
        'detail', v_map.bcr_reason)));
  END IF;

  IF v_lic.holder_id IS NULL THEN
    v_blockers := v_blockers || jsonb_build_object(
      'code','ENTITY_NOT_RESOLVED','label','The licence has no canonical holder entity');
  END IF;

  IF v_fp_req THEN
    v_fp := public.post_license_fp_readiness(_application_id);
    v_fp_ok := COALESCE((v_fp->>'satisfied')::boolean, false);
    IF NOT v_fp_ok THEN
      v_fp_code := COALESCE(v_fp->>'state','FP_DETERMINATION_REQUIRED');
      v_blockers := v_blockers || jsonb_build_object(
        'code', v_fp_code,
        'label', CASE v_fp_code
                   WHEN 'FP_SUBJECT_REQUIRED' THEN
                     'No canonical fit-and-proper subject was identified on this filing'
                   WHEN 'FP_SUBJECT_NOT_CANONICAL' THEN
                     'The person named on this filing is not a canonically identified fit-and-proper individual'
                   WHEN 'FP_LINK_REQUIRED' THEN
                     'One or more proposed subjects have no explicit fit-and-proper assessment linked to this filing'
                   ELSE
                     'A current positive fit-and-proper determination is required before this effect may apply'
                 END,
        'subject_count', v_fp->'subject_count',
        'linked_subjects', v_fp->'linked_subjects',
        'positive_count', v_fp->'positive_count',
        'phase','F5-B4');
    END IF;
  END IF;

  IF v_map.effect_kind = 'ENTITY_CHANGE' THEN
    v_items := public.post_license_change_items(_application_id);
    IF jsonb_array_length(v_items) = 0 THEN
      v_blockers := v_blockers || jsonb_build_object(
        'code','ENTITY_CHANGE_INPUT_MISSING',
        'label','No normalized data-concept values were submitted, so no governed change set can be derived');
    END IF;
    IF NOT public.has_permission(v_actor,'entity_structure','review') OR NOT public.has_permission(v_actor,'entity_structure','propose') OR NOT public.has_permission(v_actor,'entity_structure','apply')
       OR NOT public.has_permission(v_actor,'entity_structure','approve') THEN
      v_blockers := v_blockers || jsonb_build_object(
        'code','ENTITY_STRUCTURE_AUTHORITY_MISSING',
        'label','The deciding officer needs entity_structure propose, review, approve and apply authority');
    END IF;
  END IF;

  IF v_map.effect_kind IN ('ESTABLISHMENT_OPEN','ESTABLISHMENT_CLOSE') THEN
    v_est_in := public.post_license_establishment_input(_application_id);
  END IF;

  IF v_map.effect_kind = 'ESTABLISHMENT_OPEN' THEN
    IF COALESCE(v_est_in->>'name','') = ''
       OR (COALESCE(v_est_in->>'address_text','') = '' AND (v_est_in->'address') IS NULL) THEN
      v_est_code := 'ESTABLISHMENT_DATA_REQUIRED';
      v_blockers := v_blockers || jsonb_build_object(
        'code', v_est_code,
        'label','Mandatory establishment data (name and location) was not captured by the configured form',
        'detail','required canonical concepts: ESTABLISHMENT.NAME, ESTABLISHMENT.ADDRESS');
    END IF;
  ELSIF v_map.effect_kind = 'ESTABLISHMENT_CLOSE' THEN
    IF (v_est_in->>'target_establishment_id') IS NULL THEN
      v_est_code := 'ESTABLISHMENT_TARGET_REQUIRED';
      v_blockers := v_blockers || jsonb_build_object(
        'code', v_est_code,
        'label','No canonical establishment was bound to this closure request');
    ELSE
      SELECT * INTO v_est FROM public.regulated_establishments
       WHERE id = (v_est_in->>'target_establishment_id')::uuid;
      IF v_est.id IS NULL
         OR v_est.entity_id IS DISTINCT FROM v_lic.holder_id
         OR (v_est.license_id IS NOT NULL AND v_est.license_id <> v_lic.id) THEN
        v_est_code := 'ESTABLISHMENT_NOT_APPLICABLE';
        v_blockers := v_blockers || jsonb_build_object(
          'code', v_est_code,
          'label','The selected establishment does not belong to this licence holder');
      ELSIF v_est.status <> 'ACTIVE' THEN
        v_est_code := 'ESTABLISHMENT_ALREADY_CLOSED';
        v_blockers := v_blockers || jsonb_build_object(
          'code', v_est_code,
          'label','The selected establishment is already closed');
      END IF;
    END IF;
  END IF;

  -- F5-B5X: governed licence lifecycle journeys (variation / voluntary
  -- surrender) executed through the certified lifecycle engine.
  IF v_map.effect_kind IN ('LICENCE_VARIATION','LICENCE_SURRENDER') THEN
    v_lc_in := CASE WHEN v_map.effect_kind = 'LICENCE_VARIATION'
                    THEN public.post_license_variation_record(_application_id)
                    ELSE public.post_license_lifecycle_input(_application_id) END;
    v_lc_cfg := public.license_lifecycle_config_resolve(
                  v_lic.id,
                  CASE WHEN v_map.effect_kind = 'LICENCE_VARIATION' THEN 'variation' ELSE 'surrender' END);

    SELECT count(*) INTO v_open_matters FROM public.license_lifecycle_matters m
     WHERE m.license_id = v_lic.id AND m.status = 'open';

    IF v_lic.status <> 'active' THEN
      v_est_code := 'LICENCE_NOT_ACTIVE';
      v_blockers := v_blockers || jsonb_build_object(
        'code','LICENCE_NOT_ACTIVE',
        'label','Only an active licence can be varied or surrendered',
        'detail','licence status = ' || COALESCE(v_lic.status,'null'));
    END IF;

    IF v_open_matters > 0 THEN
      v_est_code := COALESCE(v_est_code,'LICENCE_MATTER_IN_PROGRESS');
      v_blockers := v_blockers || jsonb_build_object(
        'code','LICENCE_MATTER_IN_PROGRESS',
        'label','Another licence lifecycle matter is already open for this licence',
        'open_matters', v_open_matters);
    END IF;

    IF jsonb_array_length(public.license_lifecycle_gates(v_lic.id, NULL)) > 0 THEN
      v_est_code := COALESCE(v_est_code,'LICENCE_LIFECYCLE_GATE_OPEN');
      v_blockers := v_blockers || jsonb_build_object(
        'code','LICENCE_LIFECYCLE_GATE_OPEN',
        'label','Outstanding blocking fees or incomplete verification prevent a lifecycle decision');
    END IF;

    IF v_map.effect_kind = 'LICENCE_VARIATION' THEN
      IF NOT (public.has_permission(v_actor,'license_management','workflow_action')
              AND public.has_permission(v_actor,'license_management','approve')
              AND (v_uid IS NULL OR (public.has_permission(v_uid,'license_management','workflow_action')
                                     AND public.has_permission(v_uid,'license_management','approve')))) THEN
        v_est_code := COALESCE(v_est_code,'LICENCE_LIFECYCLE_AUTHORITY_MISSING');
        v_blockers := v_blockers || jsonb_build_object(
          'code','LICENCE_LIFECYCLE_AUTHORITY_MISSING',
          'label','The deciding officer lacks licence_management workflow/approve authority');
      END IF;
      IF COALESCE(v_lc_in->>'variation_type','') = ''
         OR COALESCE(v_lc_in->>'variation_rationale','') = '' THEN
        v_est_code := COALESCE(v_est_code,'VARIATION_INPUT_REQUIRED');
        v_blockers := v_blockers || jsonb_build_object(
          'code','VARIATION_INPUT_REQUIRED',
          'label','The variation type and rationale were not captured by the configured form',
          'detail','required canonical concepts: LICENCE.VARIATION_TYPE, LICENCE.VARIATION_RATIONALE');
      END IF;
    ELSE
      IF NOT (public.has_permission(v_actor,'license_management','workflow_action')
              AND public.has_permission(v_actor,'license_management','manage_license_actions')
              AND (v_uid IS NULL OR (public.has_permission(v_uid,'license_management','workflow_action')
                                     AND public.has_permission(v_uid,'license_management','manage_license_actions')))) THEN
        v_est_code := COALESCE(v_est_code,'LICENCE_LIFECYCLE_AUTHORITY_MISSING');
        v_blockers := v_blockers || jsonb_build_object(
          'code','LICENCE_LIFECYCLE_AUTHORITY_MISSING',
          'label','The deciding officer lacks licence_management workflow/licence-action authority');
      END IF;
      IF COALESCE(v_lc_in->>'surrender_reason','') = ''
         OR (v_lc_in->>'surrender_effective_date') IS NULL THEN
        v_est_code := COALESCE(v_est_code,'SURRENDER_INPUT_REQUIRED');
        v_blockers := v_blockers || jsonb_build_object(
          'code','SURRENDER_INPUT_REQUIRED',
          'label','The surrender reason and effective date were not captured by the configured form',
          'detail','required canonical concepts: LICENCE.SURRENDER_REASON, LICENCE.SURRENDER_EFFECTIVE_DATE');
      END IF;
      IF COALESCE((v_lc_cfg->>'legal_basis_required')::boolean, true)
         AND COALESCE(v_lc_in->>'surrender_legal_basis','') = '' THEN
        v_est_code := COALESCE(v_est_code,'SURRENDER_LEGAL_BASIS_REQUIRED');
        v_blockers := v_blockers || jsonb_build_object(
          'code','SURRENDER_LEGAL_BASIS_REQUIRED',
          'label','Regulator policy requires a legal basis for accepting a surrender, and none was captured',
          'detail','required canonical concept: LICENCE.SURRENDER_LEGAL_BASIS');
      END IF;
    END IF;
  END IF;

  IF v_existing.id IS NOT NULL THEN
    v_state := 'APPLIED';
  ELSIF jsonb_array_length(v_blockers) > 0 THEN
    v_state := COALESCE(v_est_code, 'BLOCKED');
  ELSE
    v_state := 'READY';
  END IF;

  RETURN jsonb_build_object(
    'application_id', _application_id,
    'license_id', v_license_id,
    'service_id', v_service_id,
    'service_code', v_key,
    'service_name', v_svc.name,
    'entity_id', v_lic.holder_id,
    'is_post_license', true,
    'effect_kind', v_map.effect_kind,
    'canonical_target', v_map.canonical_target,
    'handler', v_map.handler,
    'fp_required', v_fp_req,
    'fp_satisfied', CASE WHEN v_fp_req THEN v_fp_ok ELSE NULL END,
    'fp_state', CASE WHEN v_fp_req THEN v_fp->>'state' ELSE NULL END,
    'fp_subject_count', CASE WHEN v_fp_req THEN v_fp->'subject_count' ELSE NULL END,
    'fp_link_count', CASE WHEN v_fp_req THEN v_fp->'link_count' ELSE NULL END,
    'change_items', jsonb_array_length(v_items),
    'establishment_input', CASE WHEN v_map.effect_kind IN ('ESTABLISHMENT_OPEN','ESTABLISHMENT_CLOSE')
                                THEN v_est_in ELSE NULL END,
    'lifecycle_input', CASE WHEN v_map.effect_kind IN ('LICENCE_VARIATION','LICENCE_SURRENDER')
                            THEN v_lc_in ELSE NULL END,
    'state', v_state,
    'code', CASE WHEN v_state NOT IN ('READY','APPLIED') THEN COALESCE(v_est_code, v_fp_code, v_blockers->0->>'code')
                 ELSE v_state END,
    'blockers', v_blockers);
END $function$
;
