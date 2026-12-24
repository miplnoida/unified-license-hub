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
    v_lc_in := public.post_license_lifecycle_input(_application_id);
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

    v_result := v_matter_id;
    v_after := jsonb_build_object(
      'matter_id', v_matter_id,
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
