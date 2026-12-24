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
    v_lc_in := public.post_license_lifecycle_input(_application_id);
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
