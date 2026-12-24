-- Owner decision 2026-12-24 (07:40 UTC): final approval of post-licence requests is on by
-- default for every service and form. Replaces the QA-B1-only limit of 0324.
DROP TRIGGER IF EXISTS trg_post_license_final_approval_limit ON public.applications;

-- What an approved variation puts on the licence. Tagged answers win; otherwise the request's
-- own answers are used, so any post-licence form can be approved without extra set-up:
--   type      = the service name
--   rationale = the first answered question whose field name says reason/rationale/justification
--   items     = each current_x + proposed_x (or new_x) pair, else every answered question.
CREATE OR REPLACE FUNCTION public.post_license_variation_record(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record; v_in jsonb; v_ans jsonb; v_items jsonb; v_reason text;
BEGIN
  SELECT a.id, a.application_number, s.name AS service_name INTO v_app
    FROM public.applications a
    LEFT JOIN public.services s ON s.id::text = a.data->>'service_id'
   WHERE a.id = _application_id;
  IF v_app.id IS NULL THEN RETURN '{}'::jsonb; END IF;
  v_in := COALESCE(public.post_license_lifecycle_input(_application_id), '{}'::jsonb);

  SELECT COALESCE(jsonb_agg(jsonb_build_object('key', q.key, 'label', q.label, 'value', q.value) ORDER BY q.ro, q.so, q.fo), '[]'::jsonb)
    INTO v_ans
    FROM (
      SELECT f.value->>'fieldName' AS key,
             COALESCE(NULLIF(btrim(f.value->>'label'),''), f.value->>'fieldName') AS label,
             btrim(CASE jsonb_typeof(r.response_data->(f.value->>'fieldName'))
                     WHEN 'array' THEN (SELECT string_agg(e.value #>> '{}', ', ')
                                          FROM jsonb_array_elements(r.response_data->(f.value->>'fieldName')) e
                                         WHERE jsonb_typeof(e.value) IN ('string','number'))
                     WHEN 'object' THEN NULL
                     ELSE r.response_data->>(f.value->>'fieldName') END) AS value,
             r.ro, sec.ordinality AS so, f.ordinality AS fo
        FROM (SELECT DISTINCT ON (x.template_id) x.template_id, x.version_id, x.response_data,
                     row_number() OVER (ORDER BY x.created_at, x.id) AS ro
                FROM public.form_responses x
               WHERE x.entity_type = 'application' AND x.entity_id = _application_id
               ORDER BY x.template_id, x.created_at DESC, x.id) r
        CROSS JOIN LATERAL jsonb_array_elements(COALESCE(public.form_version_sections(r.version_id),'[]'::jsonb)) WITH ORDINALITY sec
        CROSS JOIN LATERAL jsonb_array_elements(COALESCE(sec.value->'fields','[]'::jsonb)) WITH ORDINALITY f
       WHERE COALESCE(f.value->>'type','') NOT IN ('file','paragraph','heading','checkbox','signature','table')
    ) q
   WHERE COALESCE(q.value,'') <> '';

  SELECT a.value->>'value' INTO v_reason FROM jsonb_array_elements(v_ans) WITH ORDINALITY a
   WHERE a.value->>'key' ~* '(reason|rationale|justification)' ORDER BY a.ordinality LIMIT 1;

  SELECT jsonb_agg(jsonb_build_object('field_key', p.value->>'key', 'label', p.value->>'label',
           'current_value', c.value->>'value', 'requested_value', p.value->>'value') ORDER BY p.ordinality)
    INTO v_items
    FROM jsonb_array_elements(v_ans) WITH ORDINALITY p
    JOIN jsonb_array_elements(v_ans) c
      ON c.value->>'key' = 'current_' || regexp_replace(p.value->>'key', '^(proposed|new)_', '')
   WHERE p.value->>'key' ~ '^(proposed|new)_';

  IF v_items IS NULL THEN
    SELECT jsonb_agg(jsonb_build_object('field_key', a.value->>'key', 'label', a.value->>'label',
             'requested_value', a.value->>'value') ORDER BY a.ordinality)
      INTO v_items FROM jsonb_array_elements(v_ans) WITH ORDINALITY a;
  END IF;

  RETURN v_in || jsonb_build_object(
    'variation_type', COALESCE(v_in->>'variation_type',
        (SELECT a.value->>'value' FROM jsonb_array_elements(v_ans) a WHERE a.value->>'key' = 'variation_type' LIMIT 1),
        v_app.service_name, 'Requested change'),
    'variation_rationale', COALESCE(v_in->>'variation_rationale', v_reason,
        'As set out in application ' || COALESCE(v_app.application_number, _application_id::text)),
    'items', COALESCE(v_items, '[]'::jsonb));
END $function$;
REVOKE ALL ON FUNCTION public.post_license_variation_record(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.post_license_variation_record(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.perform_final_workflow_approval(_application_id uuid, _instance_id uuid, _step_id uuid, _comments text, _actor_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app record; v_instance record; v_step record;
  v_steps_total int; v_current_idx int;
  v_auth jsonb;
  v_allowed_actions text[];
  v_now timestamptz := now();
  v_provision jsonb;
  v_license_id uuid; v_license_number text; v_licensee_id uuid;
  v_readiness jsonb;
  v_plan jsonb;
  v_is_f5 boolean := false;
  v_effect jsonb;
  v_effect_rows int;
BEGIN
  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);

  BEGIN
    _actor_id := public.workflow_resolve_actor(_actor_id);
  EXCEPTION WHEN insufficient_privilege THEN
    RETURN jsonb_build_object('error', SQLERRM, 'code', SQLERRM,
                              'http', CASE WHEN SQLERRM = 'UNAUTHORIZED' THEN 401 ELSE 403 END);
  END;

  IF _actor_id IS NULL THEN
    RETURN jsonb_build_object('error','UNAUTHORIZED','code','UNAUTHORIZED','http',401);
  END IF;
  PERFORM set_config('app.workflow_actor_id', _actor_id::text, true);

  IF _comments IS NULL OR length(trim(_comments)) = 0 THEN
    RETURN jsonb_build_object('error','Remarks are mandatory for approval','code','REMARKS_REQUIRED','http',422);
  END IF;

  SELECT id, applicant_id, application_number, status, license_type,
         regulator_id, workflow_id, data, approved_at
    INTO v_app FROM public.applications WHERE id=_application_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Application not found','code','NOT_FOUND','http',404);
  END IF;

  -- Canonical F4 / F5 classification: licence + service binding only.
  v_plan := public.post_license_effect_plan(_application_id);
  v_is_f5 := COALESCE((v_plan->>'is_post_license')::boolean, false);

  IF v_app.status = 'approved' THEN
    IF v_is_f5 THEN
      v_effect := public.apply_post_license_effect(_application_id);
      RETURN jsonb_build_object('success',true,'http',200,'already_processed',true,
        'post_license', true,
        'application_id',_application_id,
        'applicant_id',v_app.applicant_id,
        'effect', v_effect,
        'effect_plan', v_plan);
    END IF;
    v_provision := public.provision_application_entity(_application_id);
    PERFORM public.assert_license_term_integrity(NULLIF(v_provision->>'license_id','')::uuid, _actor_id);
    RETURN jsonb_build_object('success',true,'http',200,'already_processed',true,
      'application_id',_application_id,
      'applicant_id',v_app.applicant_id,
      'provision', v_provision);
  END IF;

  IF v_app.status NOT IN ('submitted','in_progress') THEN
    RETURN jsonb_build_object('error',format('Cannot approve application in ''%s'' status', v_app.status),
                              'code','INVALID_STATUS','http',409);
  END IF;

  SELECT id, workflow_id, current_step_id, status INTO v_instance
    FROM public.workflow_instances
   WHERE entity_id=_application_id AND entity_type='application' AND status='active'
   ORDER BY created_at DESC LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','No active workflow instance','code','NO_ACTIVE_INSTANCE','http',409);
  END IF;
  IF _instance_id IS NOT NULL AND _instance_id<>v_instance.id THEN
    RETURN jsonb_build_object('error','Stale workflow instance','code','STALE_INSTANCE','http',409);
  END IF;
  IF _step_id IS NOT NULL AND _step_id<>v_instance.current_step_id THEN
    RETURN jsonb_build_object('error','Stale step','code','STALE_STEP','http',409);
  END IF;

  SELECT id, step_order, approver_role, approver_role_id, allowed_actions
    INTO v_step FROM public.approval_steps WHERE id=v_instance.current_step_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Current step not found','code','STEP_NOT_FOUND','http',409);
  END IF;

  SELECT count(*),
         (SELECT count(*) FROM public.approval_steps s2
          WHERE s2.workflow_id=v_instance.workflow_id AND s2.step_order<v_step.step_order)
    INTO v_steps_total, v_current_idx
    FROM public.approval_steps WHERE workflow_id=v_instance.workflow_id;

  IF v_current_idx <> v_steps_total - 1 THEN
    RETURN jsonb_build_object('error','Final approval requires last workflow step','code','NOT_LAST_STEP','http',422);
  END IF;

  v_auth := public.user_can_act_on_workflow_step(_actor_id, v_step.id);
  IF NOT (v_auth->>'can_act')::boolean THEN
    PERFORM public.log_workflow_authz_denial(_actor_id, v_step.id, 'approve', COALESCE(v_auth->>'reason','WRONG_APPROVER'), v_auth);
    RETURN jsonb_build_object('error',
      format('Only %s can act on this step', COALESCE(v_auth->>'required_role_name', v_step.approver_role::text)),
      'code','WRONG_APPROVER','http',403,
      'diagnostic', v_auth);
  END IF;

  v_allowed_actions := ARRAY(SELECT jsonb_array_elements_text(COALESCE(v_step.allowed_actions, '[]'::jsonb)));
  IF NOT ('approve' = ANY(v_allowed_actions)) THEN
    RETURN jsonb_build_object('error','Approve is not allowed on this step','code','ACTION_NOT_ALLOWED','http',422);
  END IF;

  -- ============ F4-B: server-authoritative licensing readiness ============
  -- Readiness itself stays read-only; reconcile filed responses first, in this transaction.
  PERFORM public.application_reconcile_form_requirements(_application_id);
  v_readiness := public.application_licensing_readiness(_application_id);
  IF COALESCE(v_readiness->>'state','') <> 'PASS' THEN
    PERFORM public.create_audit_log(_actor_id, 'application_final_approval_blocked', 'application',
      _application_id::text, NULL, jsonb_build_object('readiness', v_readiness), NULL);
    RETURN jsonb_build_object(
      'error','Licensing prerequisites are not satisfied for this application',
      'code', CASE WHEN v_readiness->>'state' = 'BUSINESS_CONFIGURATION_REQUIRED'
                   THEN 'BUSINESS_CONFIGURATION_REQUIRED' ELSE 'LICENSING_READINESS_BLOCKED' END,
      'http',422,
      'readiness', v_readiness);
  END IF;

  -- ================== F5-B3: governed post-approval effect ==================
  IF v_is_f5 THEN
    -- F5-B3 fail-closed: a NEW post-licensing decision may only be approved when
    -- the canonical effect plan is READY. Every other state is refused with a
    -- governed, machine-readable blocked result (never a generic success).
    IF COALESCE(v_plan->>'state','') <> 'READY' THEN
      PERFORM public.create_audit_log(_actor_id, 'post_license.effect.blocked', 'application',
        _application_id::text, NULL, jsonb_build_object('effect_plan', v_plan), NULL);
      RETURN jsonb_build_object(
        'success', false,
        'blocked', true,
        'error','The governed post-licensing effect cannot be applied for this request',
        'code', COALESCE(v_plan->>'code','POST_LICENSE_EFFECT_BLOCKED'),
        'http',422,
        'application_id', _application_id,
        'plan_state', v_plan->>'state',
        'plan_code', v_plan->>'code',
        'blockers', COALESCE(v_plan->'blockers','[]'::jsonb),
        'effect_plan', v_plan,
        'readiness', v_readiness);
    END IF;

    UPDATE public.applications SET status='approved', approved_at=v_now, updated_at=v_now WHERE id=_application_id;
    UPDATE public.workflow_instances SET status='completed', completed_at=v_now, updated_at=v_now WHERE id=v_instance.id;

    -- Same transaction as the approval. Any failure aborts the whole decision.
    v_effect := public.apply_post_license_effect(_application_id);
    IF NOT COALESCE((v_effect->>'success')::boolean,false) THEN
      RAISE EXCEPTION 'POST_LICENSE_EFFECT_FAILED' USING ERRCODE='22023';
    END IF;

    SELECT count(*) INTO v_effect_rows FROM public.post_license_effects
     WHERE application_id = _application_id AND state = 'APPLIED';
    IF v_effect_rows <> 1 THEN
      RAISE EXCEPTION 'POST_LICENSE_EFFECT_LEDGER_INVALID' USING ERRCODE='22023';
    END IF;

    INSERT INTO public.approval_actions (application_id, step_id, workflow_instance_id, actor_id,
      action, action_type, comments, responded_at)
    VALUES (_application_id, v_step.id, v_instance.id, _actor_id,
      'approve_final', 'approve', NULLIF(trim(_comments),''), v_now)
    ON CONFLICT (application_id) WHERE action='approve_final' DO NOTHING;

    PERFORM public.create_audit_log(_actor_id, 'post_license.application_final_approved', 'application',
      _application_id::text, NULL,
      jsonb_build_object('effect', v_effect, 'effect_plan', v_plan,
                         'auth', v_auth, 'readiness', v_readiness), NULL);

    PERFORM public.create_notification(v_app.applicant_id,
      'Request Approved: ' || v_app.application_number,
      'Your post-licensing request has been approved and the regulatory record has been updated.',
      'success', 'application', _application_id::text);

    RETURN jsonb_build_object('success',true,'http',200,
      'post_license', true,
      'application_id',_application_id,
      'applicant_id',v_app.applicant_id,
      'effect', v_effect,
      'effect_plan', v_plan,
      'readiness', v_readiness);
  END IF;

  -- ===================== F4 initial licensing (frozen path) =================
  UPDATE public.applications SET status='approved', approved_at=v_now, updated_at=v_now WHERE id=_application_id;
  UPDATE public.workflow_instances SET status='completed', completed_at=v_now, updated_at=v_now WHERE id=v_instance.id;

  v_provision := public.provision_application_entity(_application_id);
  v_license_id    := NULLIF(v_provision->>'license_id','')::uuid;
  v_license_number := v_provision->>'license_number';
  v_licensee_id   := NULLIF(v_provision->>'licensee_id','')::uuid;

  -- ===== F4-B5 / DEF-F4-C-04: issuance is invalid without an opening term =====
  PERFORM public.assert_license_term_integrity(v_license_id, _actor_id);

  INSERT INTO public.approval_actions (application_id, step_id, workflow_instance_id, actor_id,
    action, action_type, comments, responded_at)
  VALUES (_application_id, v_step.id, v_instance.id, _actor_id,
    'approve_final', 'approve', NULLIF(trim(_comments),''), v_now)
  ON CONFLICT (application_id) WHERE action='approve_final' DO NOTHING;

  PERFORM public.create_audit_log(_actor_id, 'application_final_approved', 'application',
    _application_id::text, NULL,
    jsonb_build_object('license_id',v_license_id,'license_number',v_license_number,
                       'licensee_id',v_licensee_id, 'auth', v_auth,
                       'provision', v_provision, 'readiness', v_readiness), NULL);

  PERFORM public.create_notification(v_app.applicant_id,
    'Application Approved: ' || v_app.application_number,
    CASE WHEN v_license_number IS NOT NULL
         THEN 'Your application has been approved. License Number: ' || v_license_number
         ELSE 'Your application has been approved. Your license will be issued once payment is verified.' END,
    'success', 'application', _application_id::text);

  RETURN jsonb_build_object('success',true,'http',200,
    'application_id',_application_id,
    'license_id',v_license_id,
    'license_number',v_license_number,
    'licensee_id',v_licensee_id,
    'applicant_id',v_app.applicant_id,
    'readiness', v_readiness,
    'provision', v_provision);
END;
$function$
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
  -- must be bound to that register's effect in post_license_effect_service_bindings; one that
  -- ends the licence is never treated as a variation.
  IF v_map.id IS NULL AND NOT (COALESCE(v_svc.name,'') ~* '(surrender|deregist|cancel|revo)') THEN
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

CREATE OR REPLACE FUNCTION public.apply_post_license_effect(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app       public.applications;
  v_plan      jsonb;
  v_existing  public.post_license_effects;
  v_lic       public.licenses;
  v_kind      text;
  v_before    jsonb := '{}'::jsonb;
  v_after     jsonb := '{}'::jsonb;
  v_result    uuid;
  v_items     jsonb;
  v_cs        jsonb;
  v_cs_id     uuid;
  v_step      jsonb;
  v_actor     uuid := public.workflow_effect_actor();
  v_ack_ref   text;
  v_row       public.post_license_effects;
  v_est_in    jsonb;
  v_est       public.regulated_establishments;
  v_est_ref   text;
  v_event_id  uuid;
  v_lc_in     jsonb;
  v_matter_id uuid;
  v_variation_id uuid;
  v_matter    public.license_lifecycle_matters;
BEGIN
  IF COALESCE(current_setting('app.workflow_mutation_context', true), '') <> 'trusted' THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'apply_post_license_effect is only callable from a governed final-decision context';
  END IF;

  SELECT * INTO v_app FROM public.applications WHERE id = _application_id FOR UPDATE;
  IF v_app.id IS NULL THEN
    RAISE EXCEPTION 'APPLICATION_NOT_FOUND' USING ERRCODE = '22023';
  END IF;
  IF v_app.status <> 'approved' THEN
    RAISE EXCEPTION 'EFFECT_REQUIRES_APPROVED_APPLICATION' USING ERRCODE = '22023',
      DETAIL = 'status=' || COALESCE(v_app.status,'null');
  END IF;

  SELECT * INTO v_existing FROM public.post_license_effects WHERE application_id = _application_id;
  IF v_existing.id IS NOT NULL THEN
    RETURN jsonb_build_object('success', true, 'idempotent', true,
      'effect_id', v_existing.id, 'effect_kind', v_existing.effect_kind,
      'state', v_existing.state, 'result_ref', v_existing.result_ref);
  END IF;

  v_plan := public.post_license_effect_plan(_application_id);

  IF NOT COALESCE((v_plan->>'is_post_license')::boolean, false) THEN
    RAISE EXCEPTION 'NOT_POST_LICENSE_APPLICATION' USING ERRCODE = '22023',
      DETAIL = COALESCE(v_plan->>'code','');
  END IF;

  IF v_plan->>'state' <> 'READY' THEN
    RAISE EXCEPTION 'POST_LICENSE_EFFECT_BLOCKED' USING ERRCODE = '22023',
      DETAIL = COALESCE(v_plan->>'code', v_plan->>'state');
  END IF;

  SELECT * INTO v_lic FROM public.licenses
   WHERE id = (v_plan->>'license_id')::uuid FOR UPDATE;

  v_kind := v_plan->>'effect_kind';

  PERFORM public.assert_post_license_fp_effect_alignment(_application_id);

  IF v_kind = 'RENEWAL' THEN
    v_before := jsonb_build_object(
      'valid_until', v_lic.valid_until,
      'current_term', (SELECT jsonb_build_object('id',t.id,'term_number',t.term_number,
                                                 'term_kind',t.term_kind,'effective_until',t.effective_until)
                         FROM public.license_terms t
                        WHERE t.license_id = v_lic.id AND t.is_current LIMIT 1));

    IF NOT EXISTS (SELECT 1 FROM public.license_renewals x
                    WHERE x.license_id = v_lic.id
                      AND x.status NOT IN ('approved','refused','withdrawn')) THEN
      PERFORM public.license_lifecycle_step(v_lic.id, 'START_RENEWAL', '{}'::jsonb,
        'Renewal opened by governed post-licensing application ' || v_app.application_number);
    END IF;

    v_step := public.license_lifecycle_step(v_lic.id, 'APPROVE_RENEWAL', '{}'::jsonb,
      'Renewal approved by governed post-licensing application ' || v_app.application_number);

    SELECT t.id INTO v_result FROM public.license_terms t
     WHERE t.license_id = v_lic.id AND t.is_current LIMIT 1;

    v_after := jsonb_build_object(
      'lifecycle_result', v_step,
      'valid_until', (SELECT l2.valid_until FROM public.licenses l2 WHERE l2.id = v_lic.id),
      'current_term', (SELECT jsonb_build_object('id',t.id,'term_number',t.term_number,
                                                 'term_kind',t.term_kind,'effective_until',t.effective_until,
                                                 'renewal_id',t.renewal_id)
                         FROM public.license_terms t
                        WHERE t.license_id = v_lic.id AND t.is_current LIMIT 1));

    IF (v_after->'current_term'->>'term_kind') IS DISTINCT FROM 'renewal' THEN
      RAISE EXCEPTION 'RENEWAL_EFFECT_INCOMPLETE' USING ERRCODE = '22023',
        DETAIL = 'no current renewal term exists after APPROVE_RENEWAL';
    END IF;

  ELSIF v_kind = 'LICENCE_VARIATION' THEN
    v_lc_in := public.post_license_variation_record(_application_id);
    v_before := jsonb_build_object(
      'license_status', v_lic.status,
      'open_matters', (SELECT count(*) FROM public.license_lifecycle_matters m
                        WHERE m.license_id = v_lic.id AND m.status = 'open'),
      'input', v_lc_in);

    PERFORM public.license_lifecycle_step(v_lic.id, 'APPLY_VARIATION',
      jsonb_build_object(
        'title', 'Variation — ' || COALESCE(v_lc_in->>'variation_type','requested change'),
        'source_kind','entity_request',
        'source_id', _application_id::text,
        'source_reference', v_app.application_number),
      'Variation requested by governed post-licensing application ' || v_app.application_number);

    SELECT * INTO v_matter FROM public.license_lifecycle_matters m
     WHERE m.license_id = v_lic.id AND m.matter_kind = 'variation' AND m.status = 'open'
     ORDER BY m.opened_at DESC LIMIT 1;
    IF v_matter.id IS NULL THEN
      RAISE EXCEPTION 'VARIATION_EFFECT_INCOMPLETE' USING ERRCODE = '22023',
        DETAIL = 'no variation matter was opened';
    END IF;
    v_matter_id := v_matter.id;

    v_step := public.license_lifecycle_step(v_lic.id, 'APPROVE_VARIATION',
      jsonb_build_object('matter_id', v_matter_id::text),
      'Variation approved by governed post-licensing application ' || v_app.application_number);

    SELECT * INTO v_matter FROM public.license_lifecycle_matters WHERE id = v_matter_id;
    IF v_matter.status <> 'closed' OR COALESCE(v_matter.decision,'') <> 'APPROVED' THEN
      RAISE EXCEPTION 'VARIATION_EFFECT_INCOMPLETE' USING ERRCODE = '22023',
        DETAIL = 'variation matter was not closed as approved';
    END IF;

    -- The approved change itself, shown under Variations on the licence.
    INSERT INTO public.license_variations(license_id, matter_id, application_id, variation_reference,
      variation_type, status, rationale, requested_by, requested_at, decision, decided_by, decided_at,
      effective_date, metadata)
    VALUES (v_lic.id, v_matter_id, _application_id,
      'VAR-' || to_char(now(),'YYYY') || '-' || lpad((
        (SELECT count(*) + 1 FROM public.license_variations
          WHERE requested_at >= date_trunc('year', now())))::text, 5, '0'),
      v_lc_in->>'variation_type', 'approved', v_lc_in->>'variation_rationale', v_app.applicant_id,
      COALESCE(v_app.submitted_at, now()), 'approved', v_actor, now(), current_date,
      jsonb_build_object('source','post_license_application','application_number', v_app.application_number))
    RETURNING id INTO v_variation_id;

    INSERT INTO public.license_variation_items(variation_id, field_key, label, current_value,
      requested_value, approved_value, requires_assessment)
    SELECT v_variation_id, it->>'field_key', it->>'label', it->>'current_value',
           it->>'requested_value', it->>'requested_value', false
      FROM jsonb_array_elements(COALESCE(v_lc_in->'items','[]'::jsonb)) it;

    v_result := v_matter_id;
    v_after := jsonb_build_object(
      'matter_id', v_matter_id,
      'variation_id', v_variation_id,
      'matter_status', v_matter.status,
      'matter_decision', v_matter.decision,
      'lifecycle_result', v_step,
      'license_status', (SELECT l2.status FROM public.licenses l2 WHERE l2.id = v_lic.id));

  ELSIF v_kind = 'LICENCE_SURRENDER' THEN
    v_lc_in := public.post_license_lifecycle_input(_application_id);
    v_before := jsonb_build_object(
      'license_status', v_lic.status,
      'valid_until', v_lic.valid_until,
      'input', v_lc_in);

    PERFORM public.license_lifecycle_step(v_lic.id, 'BEGIN_SURRENDER',
      jsonb_build_object(
        'title','Voluntary surrender',
        'source_kind','entity_request',
        'source_reference', v_app.application_number,
        'source_id', _application_id::text,
        'effective_date', v_lc_in->>'surrender_effective_date',
        'legal_basis', v_lc_in->>'surrender_legal_basis'),
      COALESCE(v_lc_in->>'surrender_reason',
               'Voluntary surrender requested by application ' || v_app.application_number));

    SELECT * INTO v_matter FROM public.license_lifecycle_matters m
     WHERE m.license_id = v_lic.id AND m.matter_kind = 'surrender' AND m.status = 'open'
     ORDER BY m.opened_at DESC LIMIT 1;
    IF v_matter.id IS NULL THEN
      RAISE EXCEPTION 'SURRENDER_EFFECT_INCOMPLETE' USING ERRCODE = '22023',
        DETAIL = 'no surrender matter was opened';
    END IF;
    v_matter_id := v_matter.id;

    PERFORM public.license_lifecycle_step(v_lic.id, 'COMPLETE_SURRENDER_REVIEW',
      jsonb_build_object('matter_id', v_matter_id::text,
                         'legal_basis', v_lc_in->>'surrender_legal_basis'),
      'Surrender review concluded through governed post-licensing application ' || v_app.application_number);

    v_step := public.license_lifecycle_step(v_lic.id, 'ACCEPT_SURRENDER',
      jsonb_build_object('matter_id', v_matter_id::text,
                         'legal_basis', v_lc_in->>'surrender_legal_basis',
                         'effective_date', v_lc_in->>'surrender_effective_date'),
      COALESCE(v_lc_in->>'surrender_reason',
               'Surrender accepted through application ' || v_app.application_number));

    SELECT * INTO v_lic FROM public.licenses WHERE id = v_lic.id;
    IF v_lic.status <> 'surrendered' THEN
      RAISE EXCEPTION 'SURRENDER_EFFECT_INCOMPLETE' USING ERRCODE = '22023',
        DETAIL = 'licence status is ' || COALESCE(v_lic.status,'null') || ' after ACCEPT_SURRENDER';
    END IF;

    v_result := v_matter_id;
    v_after := jsonb_build_object(
      'matter_id', v_matter_id,
      'license_status', v_lic.status,
      'lifecycle_result', v_step,
      'decision_id', (SELECT d.id FROM public.license_decisions d
                       WHERE d.matter_id = v_matter_id ORDER BY d.created_at DESC LIMIT 1));

  ELSIF v_kind = 'ENTITY_CHANGE' THEN
    v_items := public.post_license_change_items(_application_id);
    v_before := jsonb_build_object(
      'structure_version', (SELECT structure_version FROM public.licensees
                             WHERE id = (v_plan->>'entity_id')::uuid),
      'items', v_items);

    v_cs := public.entity_change_set_create(
      (v_plan->>'entity_id')::uuid,
      v_items,
      'APPLICATION',
      'Post-licensing application ' || v_app.application_number || ' — ' || COALESCE(v_plan->>'service_name',''),
      current_date,
      (SELECT r.id FROM public.form_responses r
        WHERE r.entity_type = 'application' AND r.entity_id = _application_id
        ORDER BY r.created_at DESC LIMIT 1),
      v_app.form_version_id,
      _application_id,
      NULL);
    v_cs_id := (v_cs->>'change_set_id')::uuid;

    PERFORM public.entity_change_set_transition(v_cs_id, 'submit', NULL);
    PERFORM public.entity_change_set_transition(v_cs_id, 'review',
      'Reviewed through the governed post-licensing decision');
    PERFORM public.entity_change_set_transition(v_cs_id, 'approve',
      'Approved through the governed post-licensing decision');
    PERFORM public.apply_entity_change_set(v_cs_id);

    IF (SELECT status FROM public.entity_change_sets WHERE id = v_cs_id) <> 'APPLIED' THEN
      RAISE EXCEPTION 'ENTITY_CHANGE_EFFECT_INCOMPLETE' USING ERRCODE = '22023';
    END IF;
    IF EXISTS (SELECT 1 FROM public.entity_change_items
                WHERE change_set_id = v_cs_id AND COALESCE(apply_status,'') <> 'APPLIED') THEN
      RAISE EXCEPTION 'ENTITY_CHANGE_EFFECT_INCOMPLETE' USING ERRCODE = '22023',
        DETAIL = 'one or more change items did not apply';
    END IF;

    v_result := v_cs_id;
    v_after := jsonb_build_object(
      'change_set_id', v_cs_id,
      'structure_version', (SELECT structure_version FROM public.licensees
                             WHERE id = (v_plan->>'entity_id')::uuid),
      'applied_items', (SELECT count(*) FROM public.entity_change_items WHERE change_set_id = v_cs_id));

  ELSIF v_kind = 'ESTABLISHMENT_OPEN' THEN
    v_est_in := public.post_license_establishment_input(_application_id);
    v_before := jsonb_build_object(
      'active_establishments', (SELECT count(*) FROM public.regulated_establishments e
                                 WHERE e.entity_id = v_lic.holder_id AND e.status = 'ACTIVE'),
      'input', v_est_in);

    v_est_ref := public.next_establishment_reference();

    INSERT INTO public.regulated_establishments
      (entity_id, license_id, establishment_type, establishment_reference, name, status,
       address_text, address, opened_on, source_application_id, created_by, updated_by)
    VALUES (v_lic.holder_id, v_lic.id, 'BRANCH', v_est_ref,
            v_est_in->>'name', 'ACTIVE',
            v_est_in->>'address_text',
            COALESCE(v_est_in->'address','{}'::jsonb),
            COALESCE((v_est_in->>'opening_date')::date, current_date),
            _application_id, v_actor, v_actor)
    RETURNING * INTO v_est;

    INSERT INTO public.regulated_establishment_events
      (establishment_id, event_type, effective_date, application_id, service_code, actor_id, payload)
    VALUES (v_est.id, 'OPENED', v_est.opened_on, _application_id, v_plan->>'service_code', v_actor,
            jsonb_build_object('application_number', v_app.application_number,
                               'establishment_reference', v_est_ref,
                               'name', v_est.name,
                               'address_text', v_est.address_text,
                               'address', v_est.address))
    RETURNING id INTO v_event_id;

    v_result := v_est.id;
    v_after := jsonb_build_object(
      'establishment_id', v_est.id,
      'establishment_reference', v_est_ref,
      'status', v_est.status,
      'opened_on', v_est.opened_on,
      'opening_event_id', v_event_id,
      'active_establishments', (SELECT count(*) FROM public.regulated_establishments e
                                 WHERE e.entity_id = v_lic.holder_id AND e.status = 'ACTIVE'));

  ELSIF v_kind = 'ESTABLISHMENT_CLOSE' THEN
    v_est_in := public.post_license_establishment_input(_application_id);

    SELECT * INTO v_est FROM public.regulated_establishments
     WHERE id = (v_est_in->>'target_establishment_id')::uuid FOR UPDATE;

    IF v_est.id IS NULL
       OR v_est.entity_id IS DISTINCT FROM v_lic.holder_id
       OR (v_est.license_id IS NOT NULL AND v_est.license_id <> v_lic.id) THEN
      RAISE EXCEPTION 'ESTABLISHMENT_NOT_APPLICABLE' USING ERRCODE = '22023';
    END IF;
    IF v_est.status <> 'ACTIVE' THEN
      RAISE EXCEPTION 'ESTABLISHMENT_ALREADY_CLOSED' USING ERRCODE = '22023';
    END IF;

    v_before := jsonb_build_object(
      'establishment_id', v_est.id,
      'establishment_reference', v_est.establishment_reference,
      'status', v_est.status,
      'opened_on', v_est.opened_on,
      'name', v_est.name);

    UPDATE public.regulated_establishments
       SET status = 'CLOSED',
           closed_on = COALESCE((v_est_in->>'closure_date')::date, current_date),
           closure_application_id = _application_id,
           updated_by = v_actor
     WHERE id = v_est.id
    RETURNING * INTO v_est;

    INSERT INTO public.regulated_establishment_events
      (establishment_id, event_type, effective_date, application_id, service_code, actor_id, payload)
    VALUES (v_est.id, 'CLOSED', v_est.closed_on, _application_id, v_plan->>'service_code', v_actor,
            jsonb_build_object('application_number', v_app.application_number,
                               'establishment_reference', v_est.establishment_reference))
    RETURNING id INTO v_event_id;

    v_result := v_est.id;
    v_after := jsonb_build_object(
      'establishment_id', v_est.id,
      'establishment_reference', v_est.establishment_reference,
      'status', v_est.status,
      'closed_on', v_est.closed_on,
      'opened_on', v_est.opened_on,
      'closure_event_id', v_event_id);

  ELSIF v_kind = 'NOTIFICATION_ACK' THEN
    v_before := jsonb_build_object(
      'valid_until', v_lic.valid_until,
      'license_status', v_lic.status,
      'structure_version', (SELECT structure_version FROM public.licensees
                             WHERE id = (v_plan->>'entity_id')::uuid));

    v_ack_ref := 'ACK-' || to_char(now(),'YYYY') || '-' || COALESCE(v_app.application_number, _application_id::text);

    INSERT INTO public.post_license_acknowledgements
      (application_id, license_id, entity_id, service_id, service_code,
       acknowledgement_reference, notification_kind, received_at, acknowledged_by, payload)
    VALUES (_application_id, v_lic.id, (v_plan->>'entity_id')::uuid,
            (v_plan->>'service_id')::uuid, v_plan->>'service_code',
            v_ack_ref, v_plan->>'service_code', v_app.submitted_at, v_actor,
            jsonb_build_object('application_number', v_app.application_number,
                               'service_name', v_plan->>'service_name'))
    RETURNING id INTO v_result;

    v_after := jsonb_build_object(
      'acknowledgement_id', v_result,
      'acknowledgement_reference', v_ack_ref,
      'valid_until', (SELECT l2.valid_until FROM public.licenses l2 WHERE l2.id = v_lic.id),
      'license_status', (SELECT l2.status FROM public.licenses l2 WHERE l2.id = v_lic.id),
      'structure_version', (SELECT structure_version FROM public.licensees
                             WHERE id = (v_plan->>'entity_id')::uuid));

    IF v_after->>'valid_until' IS DISTINCT FROM v_before->>'valid_until'
       OR v_after->>'license_status' IS DISTINCT FROM v_before->>'license_status'
       OR v_after->>'structure_version' IS DISTINCT FROM v_before->>'structure_version' THEN
      RAISE EXCEPTION 'NOTIFICATION_EFFECT_MUTATED_STATE' USING ERRCODE = '22023';
    END IF;

  ELSE
    RAISE EXCEPTION 'EFFECT_HANDLER_MISSING' USING ERRCODE = '22023',
      DETAIL = COALESCE(v_kind,'null');
  END IF;

  INSERT INTO public.post_license_effects
    (application_id, license_id, entity_id, service_id, service_code, effect_kind,
     canonical_target, handler, state, fp_required, result_ref,
     evidence_before, evidence_after, provenance, applied_by)
  VALUES (_application_id, v_lic.id, (v_plan->>'entity_id')::uuid,
          (v_plan->>'service_id')::uuid, v_plan->>'service_code', v_kind,
          v_plan->>'canonical_target', v_plan->>'handler', 'APPLIED',
          COALESCE((v_plan->>'fp_required')::boolean,false), v_result,
          v_before, v_after,
          jsonb_build_object('plan', v_plan,
                             'application_number', v_app.application_number,
                             'approved_at', v_app.approved_at),
          v_actor)
  RETURNING * INTO v_row;

  IF v_kind = 'ESTABLISHMENT_OPEN' THEN
    UPDATE public.regulated_establishments SET source_effect_id = v_row.id WHERE id = v_result;
    UPDATE public.regulated_establishment_events SET effect_id = v_row.id
     WHERE establishment_id = v_result AND event_type = 'OPENED' AND effect_id IS NULL;
  ELSIF v_kind = 'ESTABLISHMENT_CLOSE' THEN
    UPDATE public.regulated_establishments SET closure_effect_id = v_row.id WHERE id = v_result;
    UPDATE public.regulated_establishment_events SET effect_id = v_row.id
     WHERE establishment_id = v_result AND event_type = 'CLOSED' AND effect_id IS NULL;
  END IF;

  PERFORM public.create_audit_log(v_actor, 'post_license.effect.applied', 'application',
    _application_id::text, v_before, v_after,
    jsonb_build_object('effect_id', v_row.id, 'effect_kind', v_kind,
                       'service_code', v_plan->>'service_code',
                       'canonical_target', v_plan->>'canonical_target',
                       'result_ref', v_result));

  RETURN jsonb_build_object('success', true, 'idempotent', false,
    'effect_id', v_row.id, 'effect_kind', v_kind, 'state','APPLIED',
    'canonical_target', v_plan->>'canonical_target',
    'result_ref', v_result, 'plan', v_plan);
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
  ELSIF NOT v_is_initial AND (
          SELECT p.r->>'state' = 'OK' AND NOT COALESCE((p.r->>'requires_payment')::boolean, true)
            FROM (SELECT public.post_license_fee_assessment(_application_id) AS r) p) THEN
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

  -- A post-licence service says itself whether fit & proper applies.
  IF EXISTS (SELECT 1 FROM public.applications a JOIN public.services s ON s.id::text = a.data->>'service_id'
              WHERE a.id = _application_id AND a.request_kind = 'POST_LICENSE'
                AND NOT COALESCE(s.requires_fit_and_proper, false)) THEN
    RETURN jsonb_build_object('gate','fit_and_proper','state','NOT_APPLICABLE',
      'basis','post_license_service','entity_id', v_entity);
  END IF;

  RETURN jsonb_build_object('gate','fit_and_proper','state','BUSINESS_CONFIGURATION_REQUIRED',
    'basis','licensing_gate_configs','entity_id', v_entity,
    'reason','Regulator has not declared whether fit & proper applies to this licence type');
END $function$
;

DROP FUNCTION IF EXISTS public.tg_post_license_final_approval_limit();
DROP FUNCTION IF EXISTS public.post_license_final_approval_limited(text, jsonb);
