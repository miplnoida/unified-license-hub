-- 0071 Licensing lifecycle: server-authoritative form requirements, RFI response
-- rights, one editability rule, duplicate-submission guard, dormant payment rules.

CREATE OR REPLACE FUNCTION public.application_applicant_can_edit(_application_id uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
  SELECT COALESCE((
    SELECT CASE
      WHEN lower(COALESCE(a.status,'draft')) IN ('draft','in_progress','pending_payment')
        THEN a.submitted_at IS NULL
      WHEN lower(a.status) IN ('info_requested','query_raised','returned','returned_for_correction',
                               'resubmission_requested','resubmission_required')
        THEN true
      ELSE false
    END
    FROM public.applications a WHERE a.id = _application_id), false)
$fn$;
REVOKE ALL ON FUNCTION public.application_applicant_can_edit(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_applicant_can_edit(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.application_can_respond_rfi(_user uuid, _application_id uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
  SELECT _user IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.applications a
     WHERE a.id = _application_id
       AND (a.applicant_id = _user
            OR public.external_can_access_application(_user, a.id, 'can_respond_rfi'::text)))
$fn$;
REVOKE ALL ON FUNCTION public.application_can_respond_rfi(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_can_respond_rfi(uuid, uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.can_mutate_application(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user IS NULL OR _application_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'application_management','edit') THEN true
    WHEN public.has_permission(_user, 'application_management','workflow_action') THEN true
    ELSE EXISTS (
      SELECT 1 FROM public.applications a
       WHERE a.id = _application_id
         -- Applicant side: only while unsubmitted or a correction is outstanding.
         AND public.application_applicant_can_edit(a.id)
         AND (
           a.applicant_id = _user
           OR public.external_can_access_application(_user, a.id, 'can_submit'::text)
           OR public.external_can_access_application(_user, a.id, 'can_respond_rfi'::text)
         )
    )
  END
$function$;


CREATE OR REPLACE FUNCTION public.application_classification_update(_application_id uuid, _sector_id uuid DEFAULT NULL::uuid, _sub_sector_id uuid DEFAULT NULL::uuid, _category_id uuid DEFAULT NULL::uuid, _license_type text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_app record;
  v_editable boolean;
  v_sec record; v_sub record; v_cat record;
  v_set jsonb;
  v_item jsonb;
  v_tids uuid[] := '{}';
  v_versions jsonb := '{}'::jsonb;
  v_data jsonb;
  v_prev_forms jsonb;
  v_kept jsonb := '{}'::jsonb;
  v_retired jsonb := '{}'::jsonb;
  v_key text;
  v_pruned int := 0;
  v_reg uuid;
begin
  if v_uid is null then
    return jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED');
  end if;

  select * into v_app from public.applications where id = _application_id for update;
  if not found then
    return jsonb_build_object('error','Application not found','code','NOT_FOUND');
  end if;

  if not (v_app.applicant_id = v_uid
          or public.has_permission(v_uid,'application_management','edit')
          or public.wb_entity_member(v_app.entity_id)) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  -- One server rule for every caller: unsubmitted, or a correction is outstanding.
  v_editable := public.application_applicant_can_edit(_application_id);
  if not v_editable then
    return jsonb_build_object('error','Application is not in an editable state',
                              'code','APPLICATION_NOT_EDITABLE','status',v_app.status);
  end if;

  -- Taxonomy relationship validation (server authority).
  if _sector_id is not null then
    select * into v_sec from public.sectors where id = _sector_id and status = 'active';
    if not found then return jsonb_build_object('error','Unknown or inactive sector','code','INVALID_SECTOR'); end if;
  end if;
  if _sub_sector_id is not null then
    select * into v_sub from public.sub_sectors where id = _sub_sector_id and status = 'active';
    if not found then return jsonb_build_object('error','Unknown or inactive sub-sector','code','INVALID_SUB_SECTOR'); end if;
    if v_sub.sector_id is distinct from _sector_id then
      return jsonb_build_object('error','Sub-sector does not belong to the selected sector','code','TAXONOMY_MISMATCH');
    end if;
  end if;
  if _category_id is not null then
    select * into v_cat from public.categories where id = _category_id and status = 'active';
    if not found then return jsonb_build_object('error','Unknown or inactive category','code','INVALID_CATEGORY'); end if;
    if v_cat.sub_sector_id is distinct from _sub_sector_id then
      return jsonb_build_object('error','Category does not belong to the selected sub-sector','code','TAXONOMY_MISMATCH');
    end if;
  end if;
  if _category_id is not null and _sub_sector_id is null then
    return jsonb_build_object('error','Category requires a sub-sector','code','TAXONOMY_MISMATCH');
  end if;
  if _sub_sector_id is not null and _sector_id is null then
    return jsonb_build_object('error','Sub-sector requires a sector','code','TAXONOMY_MISMATCH');
  end if;

  -- Forms belong to the regulator that owns the selected sector/category
  -- (same rule as submission), not to whatever regulator the draft started under.
  v_reg := public._resolve_effective_regulator(v_app.regulator_id, _sector_id, _category_id);

  v_set := public.application_resolve_form_set(
             v_reg, _sector_id, _sub_sector_id, _category_id,
             coalesce(nullif(_license_type,''), v_app.license_type),
             coalesce(v_app.data->>'application_type','pre_license'));

  for v_item in select * from jsonb_array_elements(coalesce(v_set->'items','[]'::jsonb)) loop
    v_tids := v_tids || (v_item->>'template_id')::uuid;
    if nullif(v_item->>'form_version_id','') is not null then
      v_versions := v_versions || jsonb_build_object(v_item->>'template_id', v_item->>'form_version_id');
    end if;
  end loop;

  -- Draft answers: keep applicable, ARCHIVE (never destroy) the rest.
  v_data := coalesce(v_app.data, '{}'::jsonb);
  v_prev_forms := coalesce(v_data->'forms_data', '{}'::jsonb);
  v_retired := coalesce(v_data->'retired_forms_data', '{}'::jsonb);
  for v_key in select jsonb_object_keys(v_prev_forms) loop
    if v_key = any (select unnest(v_tids)::text) then
      v_kept := v_kept || jsonb_build_object(v_key, v_prev_forms->v_key);
    else
      v_retired := v_retired || jsonb_build_object(v_key, v_prev_forms->v_key);
      v_pruned := v_pruned + 1;
    end if;
  end loop;

  v_data := v_data
    || jsonb_build_object(
         'sector_id', coalesce(_sector_id::text, ''),
         'sub_sector_id', coalesce(_sub_sector_id::text, ''),
         'category_id', coalesce(_category_id::text, ''),
         'sector_name', coalesce(v_sec.name, ''),
         'sub_sector_name', coalesce(v_sub.name, ''),
         'category_name', coalesce(v_cat.name, ''),
         'form_template_ids', to_jsonb(coalesce(array(select unnest(v_tids)::text), '{}'::text[])),
         'form_version_ids', v_versions,
         'forms_data', v_kept,
         'retired_forms_data', v_retired,
         'form_applicability', jsonb_build_object(
            'source', v_set->>'source',
            'scope', v_set->>'scope',
            'package_id', v_set->>'package_id',
            'applicability_rule_id', v_set->>'applicability_rule_id',
            'resolved_at', now()));

  update public.applications
     set data = v_data,
         license_type = coalesce(nullif(_license_type,''), license_type),
         regulator_id = coalesce(v_reg, regulator_id),
         updated_at = now()
   where id = _application_id;

  -- Server-owned requirement pin for this application.
  delete from public.application_form_requirements
   where application_id = _application_id
     and (array_length(v_tids,1) is null or template_id <> all (v_tids));

  for v_item in select * from jsonb_array_elements(coalesce(v_set->'items','[]'::jsonb)) loop
    if nullif(v_item->>'form_version_id','') is null then continue; end if;
    insert into public.application_form_requirements
      (application_id, template_id, form_version_id, package_id, applicability_rule_id, is_required, sequence)
    values (_application_id, (v_item->>'template_id')::uuid, (v_item->>'form_version_id')::uuid,
            nullif(v_set->>'package_id','')::uuid, nullif(v_set->>'applicability_rule_id','')::uuid,
            coalesce((v_item->>'is_required')::boolean, true), coalesce((v_item->>'sequence')::int, 0))
    on conflict (application_id, template_id)
      do update set form_version_id = excluded.form_version_id,
                    is_required = excluded.is_required,
                    sequence = excluded.sequence,
                    updated_at = now();
  end loop;

  perform public.create_audit_log(
    v_uid, 'application.classification.updated', 'application', _application_id::text, null,
    jsonb_build_object('sector_id',_sector_id,'sub_sector_id',_sub_sector_id,'category_id',_category_id,
                       'license_type', coalesce(nullif(_license_type,''), v_app.license_type),
                       'source', v_set->>'source', 'scope', v_set->>'scope',
                       'templates', to_jsonb(coalesce(array(select unnest(v_tids)::text),'{}'::text[])),
                       'archived_form_answers', v_pruned), null);

  return jsonb_build_object(
    'success', true,
    'application_id', _application_id,
    'resolved', coalesce((v_set->>'resolved')::boolean, false),
    'source', v_set->>'source',
    'scope', v_set->>'scope',
    'package_id', v_set->>'package_id',
    'items', coalesce(v_set->'items','[]'::jsonb),
    'form_template_ids', to_jsonb(coalesce(array(select unnest(v_tids)::text),'{}'::text[])),
    'form_version_ids', v_versions,
    'archived_form_answers', v_pruned);
end $function$;

CREATE OR REPLACE FUNCTION public.application_draft_save(_application_id uuid, _data jsonb, _license_type text DEFAULT NULL::text, _regulator_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app public.applications;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED: You must be signed in to save an application.'
      USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_app FROM public.applications WHERE id = _application_id;
  IF v_app.id IS NULL THEN
    RAISE EXCEPTION 'APPLICATION_NOT_FOUND: Application % does not exist.', _application_id
      USING ERRCODE = 'P0002';
  END IF;

  IF NOT (
    public.is_super_admin(v_uid)
    OR v_app.applicant_id = v_uid
    OR public.has_permission(v_uid, 'application_management', 'edit')
    OR EXISTS (
      SELECT 1 FROM public.entity_user_memberships m
       WHERE (m.user_id = v_uid AND m.status = 'APPROVED'
         AND m.entity_id = v_app.entity_id) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
    )
  ) THEN
    RAISE EXCEPTION 'APPLICATION_EDIT_FORBIDDEN: You do not have permission to edit this application.'
      USING ERRCODE = '42501';
  END IF;

  IF NOT public.is_super_admin(v_uid)
     AND NOT public.has_permission(v_uid, 'application_management', 'edit')
     AND NOT public.application_applicant_can_edit(_application_id) THEN
    IF v_app.status IN ('in_progress','submitted') AND v_app.submitted_at IS NOT NULL THEN
      RAISE EXCEPTION 'APPLICATION_UNDER_REVIEW: This application is under regulator review and cannot be edited.'
        USING ERRCODE = '42501';
    END IF;
    RAISE EXCEPTION 'APPLICATION_NOT_EDITABLE: This application is not currently open for editing.'
      USING ERRCODE = '42501';
  END IF;

  -- Server-owned keys survive a browser save: the pinned form list (initial
  -- licensing only, once the server has resolved it) and the pre-RFI status.
  IF _data IS NOT NULL AND v_app.data IS NOT NULL THEN
    IF v_app.data ? 'pre_rfi_status' THEN
      _data := _data || jsonb_build_object('pre_rfi_status', v_app.data->'pre_rfi_status');
    END IF;
    IF v_app.data ? 'form_applicability' AND v_app.data ? 'form_template_ids'
       AND NULLIF(v_app.data->>'service_id','') IS NULL
       AND NULLIF(v_app.data->>'license_id','') IS NULL THEN
      _data := _data || jsonb_build_object(
        'form_template_ids', v_app.data->'form_template_ids',
        'form_applicability', v_app.data->'form_applicability');
    END IF;
  END IF;

  UPDATE public.applications
     SET data = COALESCE(_data, data),
         license_type = COALESCE(NULLIF(trim(COALESCE(_license_type, '')), ''), license_type),
         regulator_id = COALESCE(_regulator_id, regulator_id),
         updated_at = now()
   WHERE id = _application_id;

  RETURN jsonb_build_object('success', true, 'application_id', _application_id);
END;
$function$;

CREATE OR REPLACE FUNCTION public.submit_application(_application_id uuid, _ack_text text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app record;
  v_now timestamptz := now();
  v_is_resub boolean;
  v_payment_count int;
  v_sector_id uuid;
  v_sub_sector_id uuid;
  v_service_id uuid;
  v_category_id uuid;
  v_license_id uuid;
  v_workflow_id uuid;
  v_first_step_id uuid;
  v_existing_instance record;
  v_new_instance_id uuid;
  v_action_label text;
  v_audit_action text;
  v_app_status_target text;
  v_effective_regulator uuid;
  v_is_post_license boolean;
  v_post_claim boolean;
  v_applicability text;
  v_ctx record;
  v_authority text;
  v_canonical jsonb;
  v_fp jsonb;
  v_fp_link jsonb;
  v_fee jsonb;
  v_set jsonb;
  v_item jsonb;
  v_missing text;
BEGIN
  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);

  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED','http',401);
  END IF;

  SELECT id, applicant_id, entity_id, application_number, status, license_type,
         regulator_id, data, submitted_at
    INTO v_app
    FROM public.applications
   WHERE id = _application_id
   FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Application not found','code','NOT_FOUND','http',404);
  END IF;

  v_sector_id := NULLIF(v_app.data->>'sector_id','')::uuid;
  v_sub_sector_id := NULLIF(v_app.data->>'sub_sector_id','')::uuid;
  v_service_id := NULLIF(v_app.data->>'service_id','')::uuid;
  v_category_id := NULLIF(v_app.data->>'category_id','')::uuid;
  v_license_id := NULLIF(v_app.data->>'license_id','')::uuid;

  v_post_claim := v_license_id IS NOT NULL
                  OR v_service_id IS NOT NULL
                  OR lower(COALESCE(v_app.data->>'type','')) = 'post_license';

  IF v_post_claim THEN
    v_applicability := public.post_license_service_applicability(v_service_id, v_license_id);
    v_is_post_license := v_applicability = 'OK';
    IF NOT v_is_post_license THEN
      RETURN jsonb_build_object(
        'error', public.post_license_applicability_message(v_applicability),
        'code', v_applicability, 'http', 409);
    END IF;
  ELSE
    v_is_post_license := false;
  END IF;

  IF v_app.applicant_id = v_uid THEN
    v_authority := 'applicant';
  ELSIF v_is_post_license AND public.can_submit_application(_application_id) THEN
    v_authority := 'entity_delegate';
  ELSE
    RETURN jsonb_build_object(
      'error','You are not authorised to submit this filing for this entity',
      'code','FORBIDDEN','http',403);
  END IF;

  v_is_resub := v_app.status IN (
    'resubmission_requested','resubmission_required',
    'returned_for_correction','info_requested',
    'query_raised'
  );
  -- Already submitted and under review: never submit twice (direct calls included).
  IF v_app.status IN ('in_progress','submitted') AND v_app.submitted_at IS NOT NULL THEN
    RETURN jsonb_build_object(
      'error','This application has already been submitted and is under regulator review',
      'code','ALREADY_SUBMITTED','http',409);
  END IF;

  IF v_app.status NOT IN ('draft', 'in_progress') AND NOT v_is_resub THEN
    RETURN jsonb_build_object(
      'error', format('Application is in ''%s'' status — cannot submit', v_app.status),
      'code','INVALID_STATUS','http',409
    );
  END IF;

  SELECT count(*) INTO v_payment_count
    FROM public.payments
   WHERE application_id = _application_id
     AND status IN ('completed','success','paid');

  -- F4 initial licensing keeps its frozen payment contract.
  IF NOT v_is_post_license AND v_payment_count = 0 THEN
    RETURN jsonb_build_object(
      'error','No completed payment found — please complete payment first',
      'code','PAYMENT_REQUIRED','http',402
    );
  END IF;

  IF v_is_post_license THEN
    SELECT * INTO v_ctx
      FROM public.resolve_post_license_intake_context(v_license_id, v_service_id);
    IF v_ctx.entity_id IS NULL THEN
      RETURN jsonb_build_object(
        'error','The licence for this filing could not be found','code','LICENSE_NOT_FOUND','http',409);
    END IF;

    IF NOT public.can_act_on_specific_license(v_license_id, v_ctx.entity_id, NULL, NULL, NULL) THEN
      RETURN jsonb_build_object(
        'error','This service is unavailable because the related licence is not currently approved, issued and in good standing.',
        'code','LICENSE_ENTITLEMENT_REQUIRED','http',409);
    END IF;

    v_sector_id := v_ctx.sector_id;
    v_sub_sector_id := v_ctx.sub_sector_id;
    v_category_id := v_ctx.category_id;

    v_canonical := jsonb_build_object(
      'licensee_id', v_ctx.entity_id,
      'sector_id', v_ctx.sector_id,
      'sub_sector_id', v_ctx.sub_sector_id,
      'category_id', v_ctx.category_id
    );

    UPDATE public.applications
       SET data = COALESCE(data,'{}'::jsonb) || v_canonical,
           entity_id = COALESCE(entity_id, v_ctx.entity_id),
           updated_at = v_now
     WHERE id = _application_id;

    -- F5-B5X GAP-F5-17: payment is required only when a real assessed amount
    -- is due after the canonical fee resolution (waivers, zero-rating and
    -- absent configuration do not block submission). F6 owns fee schedules.
    v_fee := public.post_license_fee_assessment(_application_id);
    IF COALESCE((v_fee->>'requires_payment')::boolean, false) AND v_payment_count = 0 THEN
      RETURN jsonb_build_object(
        'error', format('A fee of %s %s is payable before this filing can be submitted',
                        COALESCE(v_fee->>'currency',public.monetary_base_currency()), COALESCE(v_fee->>'amount_due','0')),
        'code','PAYMENT_REQUIRED','http',402,
        'fee_assessment', v_fee);
    END IF;
  END IF;

  IF v_is_post_license THEN
    v_fp := public.post_license_fp_subjects(_application_id);

    IF COALESCE((v_fp->>'fp_required')::boolean, false) THEN
      IF v_fp->>'state' <> 'OK' THEN
        RETURN jsonb_build_object(
          'error', CASE v_fp->>'state'
                     WHEN 'FP_SUBJECT_REQUIRED' THEN
                       'This service requires a fit-and-proper assessment, but no canonical individual was identified on the filing.'
                     WHEN 'FP_SUBJECT_NOT_CANONICAL' THEN
                       'This service requires a fit-and-proper assessment of a registered individual. The person named on the filing is not canonically identified.'
                     ELSE 'The fit-and-proper subject of this filing could not be resolved.' END,
          'code', v_fp->>'state',
          'http', 409,
          'fp_required', true,
          'indicators', v_fp->'indicators');
      END IF;

      PERFORM set_config('app.workflow_mutation_context', 'trusted', true);
      PERFORM set_config('app.workflow_actor_id', v_uid::text, true);

      v_fp_link := public.ensure_post_license_fp_links(_application_id);

      IF NOT COALESCE((v_fp_link->>'success')::boolean, false) THEN
        RAISE EXCEPTION 'FP_LINKAGE_FAILED' USING ERRCODE = '22023',
          DETAIL = COALESCE(v_fp_link->>'code', v_fp_link->>'state', 'FP_LINK_REQUIRED');
      END IF;

      IF public.post_license_fp_readiness(_application_id)->>'state'
         IN ('FP_SUBJECT_REQUIRED','FP_SUBJECT_NOT_CANONICAL','FP_LINK_REQUIRED') THEN
        RAISE EXCEPTION 'FP_LINKAGE_FAILED' USING ERRCODE = '22023',
          DETAIL = public.post_license_fp_readiness(_application_id)->>'state';
      END IF;
    END IF;
  END IF;

  v_effective_regulator := public._resolve_effective_regulator(
    v_app.regulator_id, v_sector_id, v_category_id
  );

  -- Initial licensing: the server owns the form requirement set. Pin it now if
  -- no classification change has pinned it yet (post-licensing is untouched).
  IF NOT v_is_post_license AND NOT EXISTS (
       SELECT 1 FROM public.application_form_requirements WHERE application_id = _application_id) THEN
    v_set := public.application_resolve_form_set(
               v_effective_regulator, v_sector_id, v_sub_sector_id, v_category_id,
               v_app.license_type, COALESCE(v_app.data->>'application_type','pre_license'));
    FOR v_item IN SELECT * FROM jsonb_array_elements(COALESCE(v_set->'items','[]'::jsonb)) LOOP
      CONTINUE WHEN NULLIF(v_item->>'form_version_id','') IS NULL;
      INSERT INTO public.application_form_requirements
        (application_id, template_id, form_version_id, package_id, applicability_rule_id, is_required, sequence)
      VALUES (_application_id, (v_item->>'template_id')::uuid, (v_item->>'form_version_id')::uuid,
              NULLIF(v_set->>'package_id','')::uuid, NULLIF(v_set->>'applicability_rule_id','')::uuid,
              COALESCE((v_item->>'is_required')::boolean, true), COALESCE((v_item->>'sequence')::int, 0))
      ON CONFLICT (application_id, template_id) DO NOTHING;
    END LOOP;
  END IF;

  SELECT id, workflow_id, current_step_id, status
    INTO v_existing_instance
    FROM public.workflow_instances
   WHERE entity_id = _application_id
     AND entity_type = 'application'
     AND status IN ('active','paused')
   ORDER BY created_at DESC
   LIMIT 1
   FOR UPDATE;

  IF FOUND THEN
    v_workflow_id := v_existing_instance.workflow_id;
    v_first_step_id := v_existing_instance.current_step_id;
    IF v_existing_instance.status = 'paused' THEN
      UPDATE public.workflow_instances
         SET status = 'active', updated_at = v_now
       WHERE id = v_existing_instance.id;
    END IF;
  ELSE
    SELECT r.workflow_id, r.first_step_id INTO v_workflow_id, v_first_step_id
      FROM public._resolve_application_workflow(
             v_app.license_type, v_effective_regulator, v_sector_id, v_category_id,
             v_is_post_license, v_service_id, v_sub_sector_id) r;

    IF v_workflow_id IS NOT NULL THEN
      INSERT INTO public.workflow_instances (
        workflow_id, entity_type, entity_id, current_step_id, status
      ) VALUES (
        v_workflow_id, 'application', _application_id, v_first_step_id, 'active'
      )
      RETURNING id INTO v_new_instance_id;
    END IF;
  END IF;

  v_app_status_target := 'submitted';

  UPDATE public.applications
     SET status = v_app_status_target,
         submitted_at = COALESCE(submitted_at, v_now),
         workflow_id = COALESCE(workflow_id, v_workflow_id),
         current_step_id = v_first_step_id,
         regulator_id = COALESCE(v_effective_regulator, regulator_id),
         ack_by = CASE WHEN _ack_text IS NOT NULL THEN v_uid ELSE ack_by END,
         ack_at = CASE WHEN _ack_text IS NOT NULL THEN v_now ELSE ack_at END,
         ack_text = CASE WHEN _ack_text IS NOT NULL
                         THEN substring(_ack_text from 1 for 4000)
                         ELSE ack_text END,
         updated_at = v_now
   WHERE id = _application_id;

  UPDATE public.form_responses
     SET status = 'submitted', submitted_at = v_now
   WHERE entity_id = _application_id
     AND entity_type = 'application';

  -- Same transaction: link requirements to what was filed and refuse the whole
  -- submission if a required form is still unanswered (readiness uses these rows).
  IF NOT v_is_post_license THEN
    PERFORM public.application_reconcile_form_requirements(_application_id);
    SELECT string_agg(COALESCE(t.name, r.template_id::text), ', ' ORDER BY r.sequence)
      INTO v_missing
      FROM public.application_form_requirements r
      LEFT JOIN public.form_templates t ON t.id = r.template_id
     WHERE r.application_id = _application_id
       AND COALESCE(r.is_required, true)
       AND lower(COALESCE(r.status,'pending')) NOT IN ('complete','completed','submitted','approved','waived');
    IF v_missing IS NOT NULL THEN
      RAISE EXCEPTION 'REQUIRED_FORMS_INCOMPLETE: complete and save the current version of: %', v_missing
        USING ERRCODE = 'P0001';
    END IF;
  END IF;

  v_action_label := CASE WHEN v_is_resub THEN 'resubmitted' ELSE 'submitted' END;
  v_audit_action := CASE WHEN v_is_resub THEN 'resubmitted' ELSE 'submitted' END;

  INSERT INTO public.audit_logs (
    entity_type, entity_id, action, user_id, new_value, metadata
  ) VALUES (
    'application',
    _application_id::text,
    'application.' || v_audit_action,
    v_uid,
    jsonb_build_object('status', v_app_status_target),
    jsonb_build_object(
      'source', 'submit_application_rpc',
      'application_id', _application_id,
      'application_number', v_app.application_number,
      'workflow_id', v_workflow_id,
      'first_step_id', v_first_step_id,
      'is_resubmission', v_is_resub,
      'previous_status', v_app.status,
      'resumed', v_is_resub,
      'submission_authority', v_authority,
      'is_post_license', v_is_post_license,
      'submitted_by', v_uid,
      'applicant_id', v_app.applicant_id,
      'fee_assessment', v_fee
    )
  );

  RETURN jsonb_build_object(
    'success', true,
    'application_id', _application_id,
    'application_number', v_app.application_number,
    'status', v_app_status_target,
    'workflow_id', v_workflow_id,
    'first_step_id', v_first_step_id,
    'is_resubmission', v_is_resub,
    'resumed', v_is_resub,
    'workflow_attached', v_workflow_id IS NOT NULL,
    'submission_authority', v_authority,
    'is_post_license', v_is_post_license,
    'previous_status', v_app.status,
    'fp_required', COALESCE((v_fp->>'fp_required')::boolean, false),
    'fp_linkage', v_fp_link,
    'fee_assessment', v_fee
  );
END;
$function$;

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
$function$;

CREATE OR REPLACE FUNCTION public.application_rfi_submit_response(p_rfi_item_id uuid, p_response_text text DEFAULT NULL::text, p_file_upload_ids uuid[] DEFAULT '{}'::uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_item public.application_rfi_items;
  v_rfi public.application_rfis;
  v_all_done boolean;
  v_response_id uuid;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  SELECT * INTO v_item FROM public.application_rfi_items WHERE id = p_rfi_item_id;
  IF v_item.id IS NULL THEN
    RAISE EXCEPTION 'Information request question not found';
  END IF;

  SELECT * INTO v_rfi FROM public.application_rfis WHERE id = v_item.rfi_id;
  IF v_rfi.id IS NULL THEN
    RAISE EXCEPTION 'Information request not found';
  END IF;

  IF NOT (
    public.is_super_admin(v_uid)
    OR public.has_permission(v_uid, 'application_management', 'edit')
    OR public.has_permission(v_uid, 'application_management', 'workflow_action')
    OR public.application_can_respond_rfi(v_uid, v_rfi.application_id)
  ) THEN
    RAISE EXCEPTION 'Not authorised to respond to this information request';
  END IF;

  IF v_rfi.status NOT IN ('open', 'responded') THEN
    RAISE EXCEPTION 'This information request is closed to further responses';
  END IF;

  IF v_item.response_status = 'responded'
     OR EXISTS (SELECT 1 FROM public.application_rfi_responses WHERE rfi_item_id = p_rfi_item_id) THEN
    RAISE EXCEPTION 'This question has already been answered';
  END IF;

  INSERT INTO public.application_rfi_responses (rfi_item_id, response_text, file_upload_ids, submitted_by)
  VALUES (p_rfi_item_id, NULLIF(btrim(coalesce(p_response_text, '')), ''), coalesce(p_file_upload_ids, '{}'::uuid[]), v_uid)
  RETURNING id INTO v_response_id;

  UPDATE public.application_rfi_items
  SET response_status = 'responded'
  WHERE id = p_rfi_item_id;

  SELECT NOT EXISTS (
    SELECT 1 FROM public.application_rfi_items
    WHERE rfi_id = v_rfi.id AND response_status <> 'responded'
  ) INTO v_all_done;

  IF v_all_done THEN
    UPDATE public.application_rfis SET status = 'responded' WHERE id = v_rfi.id;
    IF v_rfi.approval_step_action_id IS NOT NULL THEN
      UPDATE public.approval_step_actions
      SET resumed_at = now()
      WHERE id = v_rfi.approval_step_action_id AND resumed_at IS NULL;
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'response_id', v_response_id,
    'rfi_id', v_rfi.id,
    'application_id', v_rfi.application_id,
    'all_items_done', v_all_done
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.application_rfi_close(_rfi_id uuid, _closure_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_rfi public.application_rfis;
  v_status text;
  v_reverted text := NULL;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED: You must be signed in to close an information request.'
      USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_rfi FROM public.application_rfis WHERE id = _rfi_id;
  IF v_rfi.id IS NULL THEN
    RAISE EXCEPTION 'RFI_NOT_FOUND: Information request % does not exist.', _rfi_id
      USING ERRCODE = 'P0002';
  END IF;

  IF NOT (
    public.is_super_admin(v_uid)
    OR public.has_permission(v_uid, 'application_management', 'edit')
    OR public.has_permission(v_uid, 'application_management', 'review')
  ) THEN
    RAISE EXCEPTION 'RFI_CLOSE_FORBIDDEN: You do not have permission to close information requests.'
      USING ERRCODE = '42501';
  END IF;

  IF v_rfi.status = 'closed' THEN
    RETURN jsonb_build_object('success', true, 'already_closed', true);
  END IF;

  UPDATE public.application_rfis
     SET status = 'closed',
         closed_by = v_uid,
         closed_at = now(),
         closure_notes = NULLIF(trim(COALESCE(_closure_notes, '')), '')
   WHERE id = _rfi_id;

  -- Status restoration is owned by trg_application_rfi_closed_restores_status,
  -- which respects other open requests.

  INSERT INTO public.compliance_audit_logs (
    user_id, action_type, object_type, object_id, after_value, justification
  ) VALUES (
    v_uid, 'UPDATE'::public.compliance_audit_action, 'application_rfis', _rfi_id::text,
    jsonb_build_object('status', 'closed', 'status_reverted_from', v_reverted),
    NULLIF(trim(COALESCE(_closure_notes, '')), '')
  );

  RETURN jsonb_build_object('success', true, 'status_reverted_from', v_reverted);
END;
$function$;

CREATE OR REPLACE FUNCTION public.trg_application_rfi_open_sets_info_requested()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_status text;
  v_submitted timestamptz;
BEGIN
  IF NEW.status IS DISTINCT FROM 'open' THEN
    RETURN NEW;
  END IF;

  SELECT a.status, a.submitted_at INTO v_status, v_submitted FROM public.applications a WHERE a.id = NEW.application_id;
  IF v_status IS NULL THEN
    RETURN NEW;
  END IF;

  -- 'in_progress' with a submission time is an application under review at a
  -- later workflow step; it must reopen for the applicant just like 'submitted'.
  IF v_status = ANY (ARRAY['submitted','under_review','clarification_requested'])
     OR (v_status = 'in_progress' AND v_submitted IS NOT NULL) THEN
    PERFORM set_config('app.workflow_mutation_context', 'trusted', true);

    UPDATE public.applications a
       SET status = 'info_requested',
           data = coalesce(a.data, '{}'::jsonb) || jsonb_build_object('pre_rfi_status', v_status),
           updated_at = now()
     WHERE a.id = NEW.application_id;

    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value, metadata)
    VALUES (NEW.raised_by, 'application.info_requested', 'application', NEW.application_id::text,
            jsonb_build_object('status', v_status),
            jsonb_build_object('status', 'info_requested'),
            jsonb_build_object('rfi_id', NEW.id, 'summary', NEW.summary));
  END IF;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.resolve_application_form_version(_application_id uuid, _template_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app record;
  v_is_internal boolean;
  v_assignment record;
  v_legacy_id uuid;
  v_chosen record;
  v_now timestamptz := now();
  v_existing_map jsonb := '{}'::jsonb;
  v_updated_data jsonb := '{}'::jsonb;
  v_pinned_is_usable boolean;
  v_is_editable boolean;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED','http',401);
  END IF;

  IF _application_id IS NULL OR _template_id IS NULL THEN
    RETURN jsonb_build_object('error','application_id and template_id are required','code','BAD_REQUEST','http',400);
  END IF;

  v_is_internal := public.has_role(v_uid, 'super_admin'::app_role)
                OR public.has_role(v_uid, 'admin'::app_role)
                OR public.has_role(v_uid, 'supervisor'::app_role)
                OR public.has_role(v_uid, 'licensing_officer'::app_role)
                OR public.has_role(v_uid, 'analyst'::app_role);

  SELECT id, applicant_id, data, status
    INTO v_app
    FROM public.applications
   WHERE id = _application_id
   FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Application not found','code','NOT_FOUND','http',404);
  END IF;

  IF NOT v_is_internal AND v_app.applicant_id <> v_uid THEN
    RETURN jsonb_build_object('error','You do not have access to this application','code','FORBIDDEN','http',403);
  END IF;

  v_is_editable := public.application_applicant_can_edit(_application_id);

  SELECT afv.id,
         afv.version_id,
         afv.assigned_reason,
         fv.id AS form_version_id,
         fv.template_id AS form_version_template_id,
         fv.version,
         fv.semantic_version,
         fv.status AS fv_status,
         fv.effective_from AS fv_effective_from,
         fv.effective_until AS fv_effective_until
    INTO v_assignment
    FROM public.application_form_versions afv
    LEFT JOIN public.form_versions fv ON fv.id = afv.version_id
   WHERE afv.application_id = _application_id
     AND afv.template_id = _template_id
     AND afv.status = 'active'
   ORDER BY afv.created_at DESC
   LIMIT 1;

  IF FOUND THEN
    IF v_assignment.form_version_id IS NULL OR v_assignment.form_version_template_id IS DISTINCT FROM _template_id THEN
      RETURN jsonb_build_object(
        'error','The assigned form version could not be found. Please contact support.',
        'code','PINNED_VERSION_MISSING','http',404,
        'application_id', _application_id,
        'template_id', _template_id,
        'version_id', v_assignment.version_id
      );
    END IF;

    v_pinned_is_usable := v_assignment.fv_status IN ('published','archived')
      AND (v_assignment.fv_effective_from IS NULL OR v_assignment.fv_effective_from <= v_now)
      AND (
        v_assignment.fv_effective_until IS NULL
        OR (date_trunc('day', v_assignment.fv_effective_until) + interval '1 day' - interval '1 microsecond') >= v_now
      );

    IF v_is_editable AND NOT v_pinned_is_usable THEN
      SELECT fv.id, fv.version, fv.semantic_version
        INTO v_chosen
        FROM public.form_versions fv
       WHERE fv.template_id = _template_id
         AND fv.status = 'published'
         AND (fv.effective_from IS NULL OR fv.effective_from <= v_now)
         AND (
           fv.effective_until IS NULL
           OR (date_trunc('day', fv.effective_until) + interval '1 day' - interval '1 microsecond') >= v_now
         )
       ORDER BY fv.version DESC, COALESCE(fv.published_at, fv.created_at) DESC, fv.id DESC
       LIMIT 1;

      IF FOUND AND v_chosen.id IS DISTINCT FROM v_assignment.version_id THEN
        UPDATE public.application_form_versions
           SET status = 'superseded'
         WHERE id = v_assignment.id;

        INSERT INTO public.application_form_versions (
          application_id, template_id, version_id, assigned_reason, assigned_by, locked_at, status
        ) VALUES (
          _application_id, _template_id, v_chosen.id, 'repinned_after_archive', v_uid, v_now, 'active'
        )
        ON CONFLICT DO NOTHING;

        v_updated_data := jsonb_set(
          COALESCE(v_app.data, '{}'::jsonb),
          '{form_version_ids}',
          COALESCE(v_app.data->'form_version_ids', '{}'::jsonb) || jsonb_build_object(_template_id::text, v_chosen.id::text),
          true
        );
        UPDATE public.applications SET data = v_updated_data WHERE id = _application_id;

        RETURN jsonb_build_object(
          'success', true,
          'http', 200,
          'application_id', _application_id,
          'template_id', _template_id,
          'version_id', v_chosen.id,
          'version_number', v_chosen.version,
          'semantic_version', v_chosen.semantic_version,
          'assigned_reason', 'repinned_after_archive',
          'was_existing_assignment', false
        );
      END IF;
    END IF;

    RETURN jsonb_build_object(
      'success', true,
      'http', 200,
      'application_id', _application_id,
      'template_id', _template_id,
      'version_id', v_assignment.version_id,
      'version_number', v_assignment.version,
      'semantic_version', v_assignment.semantic_version,
      'assigned_reason', 'resumed_existing',
      'was_existing_assignment', true
    );
  END IF;

  v_existing_map := COALESCE(v_app.data->'form_version_ids', '{}'::jsonb);
  v_legacy_id := NULLIF(v_existing_map->>(_template_id::text), '')::uuid;

  IF v_legacy_id IS NOT NULL THEN
    SELECT id, template_id, version, semantic_version, status, effective_from, effective_until
      INTO v_chosen
      FROM public.form_versions
     WHERE id = v_legacy_id;

    IF NOT FOUND OR v_chosen.template_id IS DISTINCT FROM _template_id THEN
      RETURN jsonb_build_object(
        'error','The assigned form version could not be found. Please contact support.',
        'code','PINNED_VERSION_MISSING','http',404,
        'application_id', _application_id,
        'template_id', _template_id,
        'version_id', v_legacy_id
      );
    END IF;

    v_pinned_is_usable := v_chosen.status IN ('published','archived')
      AND (v_chosen.effective_from IS NULL OR v_chosen.effective_from <= v_now)
      AND (
        v_chosen.effective_until IS NULL
        OR (date_trunc('day', v_chosen.effective_until) + interval '1 day' - interval '1 microsecond') >= v_now
      );

    IF v_is_editable AND NOT v_pinned_is_usable THEN
      SELECT fv.id, fv.version, fv.semantic_version
        INTO v_chosen
        FROM public.form_versions fv
       WHERE fv.template_id = _template_id
         AND fv.status = 'published'
         AND (fv.effective_from IS NULL OR fv.effective_from <= v_now)
         AND (
           fv.effective_until IS NULL
           OR (date_trunc('day', fv.effective_until) + interval '1 day' - interval '1 microsecond') >= v_now
         )
       ORDER BY fv.version DESC, COALESCE(fv.published_at, fv.created_at) DESC, fv.id DESC
       LIMIT 1;

      IF NOT FOUND THEN
        RETURN jsonb_build_object(
          'error','No active form version is available for this form. Please contact support.',
          'code','NO_ACTIVE_VERSION','http',409,
          'application_id', _application_id,
          'template_id', _template_id
        );
      END IF;

      INSERT INTO public.application_form_versions (
        application_id, template_id, version_id, assigned_reason, assigned_by, locked_at, status
      ) VALUES (
        _application_id, _template_id, v_chosen.id, 'repinned_after_archive', v_uid, v_now, 'active'
      )
      ON CONFLICT DO NOTHING;

      v_updated_data := jsonb_set(
        COALESCE(v_app.data, '{}'::jsonb),
        '{form_version_ids}',
        COALESCE(v_app.data->'form_version_ids', '{}'::jsonb) || jsonb_build_object(_template_id::text, v_chosen.id::text),
        true
      );
      UPDATE public.applications SET data = v_updated_data WHERE id = _application_id;

      RETURN jsonb_build_object(
        'success', true,
        'http', 200,
        'application_id', _application_id,
        'template_id', _template_id,
        'version_id', v_chosen.id,
        'version_number', v_chosen.version,
        'semantic_version', v_chosen.semantic_version,
        'assigned_reason', 'repinned_after_archive',
        'was_existing_assignment', false
      );
    END IF;

    INSERT INTO public.application_form_versions (
      application_id, template_id, version_id, assigned_reason, assigned_by, locked_at, status
    ) VALUES (
      _application_id, _template_id, v_chosen.id, 'migrated_from_json', v_uid, v_now, 'active'
    )
    ON CONFLICT DO NOTHING;

    RETURN jsonb_build_object(
      'success', true,
      'http', 200,
      'application_id', _application_id,
      'template_id', _template_id,
      'version_id', v_chosen.id,
      'version_number', v_chosen.version,
      'semantic_version', v_chosen.semantic_version,
      'assigned_reason', 'resumed_existing',
      'was_existing_assignment', true
    );
  END IF;

  SELECT fv.id, fv.version, fv.semantic_version
    INTO v_chosen
    FROM public.form_versions fv
   WHERE fv.template_id = _template_id
     AND fv.status = 'published'
     AND (fv.effective_from IS NULL OR fv.effective_from <= v_now)
     AND (
       fv.effective_until IS NULL
       OR (date_trunc('day', fv.effective_until) + interval '1 day' - interval '1 microsecond') >= v_now
     )
   ORDER BY fv.version DESC, COALESCE(fv.published_at, fv.created_at) DESC, fv.id DESC
   LIMIT 1;

  IF NOT FOUND THEN
    RETURN jsonb_build_object(
      'error','No active form version is available for this form. Please contact support.',
      'code','NO_ACTIVE_VERSION','http',409,
      'application_id', _application_id,
      'template_id', _template_id
    );
  END IF;

  INSERT INTO public.application_form_versions (
    application_id, template_id, version_id, assigned_reason, assigned_by, locked_at, status
  ) VALUES (
    _application_id, _template_id, v_chosen.id, 'latest_at_start', v_uid, v_now, 'active'
  )
  ON CONFLICT DO NOTHING;

  v_updated_data := jsonb_set(
    COALESCE(v_app.data, '{}'::jsonb),
    '{form_version_ids}',
    COALESCE(v_app.data->'form_version_ids', '{}'::jsonb) || jsonb_build_object(_template_id::text, v_chosen.id::text),
    true
  );
  UPDATE public.applications SET data = v_updated_data WHERE id = _application_id;

  RETURN jsonb_build_object(
    'success', true,
    'http', 200,
    'application_id', _application_id,
    'template_id', _template_id,
    'version_id', v_chosen.id,
    'version_number', v_chosen.version,
    'semantic_version', v_chosen.semantic_version,
    'assigned_reason', 'latest_at_start',
    'was_existing_assignment', false
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.set_application_fp_subject(_application_id uuid, _individual_id uuid, _proposed_role text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app public.applications;
  v_lic public.licenses;
  v_svc public.services;
  v_ind public.fp_individuals;
  v_uid uuid := auth.uid();
  v_staff boolean;
  v_license_id uuid;
  v_service_id uuid;
  v_existing jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_app FROM public.applications WHERE id = _application_id;
  IF v_app.id IS NULL THEN
    RAISE EXCEPTION 'APPLICATION_NOT_FOUND' USING ERRCODE = '22023';
  END IF;

  v_license_id := NULLIF(v_app.data->>'license_id','')::uuid;
  v_service_id := NULLIF(v_app.data->>'service_id','')::uuid;

  IF public.post_license_service_applicability(v_service_id, v_license_id) <> 'OK' THEN
    RAISE EXCEPTION 'NOT_POST_LICENSE' USING ERRCODE = '22023',
      DETAIL = 'fit-and-proper subject nomination applies only to post-licensing filings';
  END IF;

  SELECT * INTO v_svc FROM public.services  WHERE id = v_service_id;
  SELECT * INTO v_lic FROM public.licenses  WHERE id = v_license_id;

  IF v_lic.id IS NULL THEN
    RAISE EXCEPTION 'LICENSE_CONTEXT_REQUIRED' USING ERRCODE = '22023';
  END IF;
  IF NOT COALESCE(v_svc.requires_fit_and_proper, false) THEN
    RAISE EXCEPTION 'FP_NOT_REQUIRED' USING ERRCODE = '22023',
      DETAIL = 'this service does not require a fit-and-proper assessment';
  END IF;

  IF v_app.entity_id IS NOT NULL AND v_lic.holder_id IS DISTINCT FROM v_app.entity_id THEN
    RAISE EXCEPTION 'CROSS_ENTITY_DENIED' USING ERRCODE = '42501',
      DETAIL = 'the licence does not belong to the application entity';
  END IF;

  v_staff := public.is_fp_staff(v_uid)
             OR public.has_permission(v_uid,'application_management','edit');

  IF NOT (v_staff
          OR v_app.applicant_id = v_uid
          OR public.can_submit_application(_application_id)) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501',
      DETAIL = 'you do not hold the canonical capability to edit or submit this filing';
  END IF;

  IF NOT v_staff AND NOT public.application_applicant_can_edit(_application_id) THEN
    RAISE EXCEPTION 'FP_SUBJECTS_FROZEN' USING ERRCODE = '42501',
      DETAIL = 'the fit-and-proper subject set was frozen at submission';
  END IF;

  IF EXISTS (SELECT 1 FROM public.post_license_fp_subject_links sl
              WHERE sl.application_id = _application_id) THEN
    RAISE EXCEPTION 'FP_SUBJECTS_FROZEN' USING ERRCODE = '42501',
      DETAIL = 'fit-and-proper linkage already exists for this filing; use a governed correction path';
  END IF;

  SELECT * INTO v_ind FROM public.fp_individuals WHERE id = _individual_id;
  IF v_ind.id IS NULL THEN
    RAISE EXCEPTION 'FP_SUBJECT_NOT_CANONICAL' USING ERRCODE = '22023',
      DETAIL = 'the nominated subject is not a registered fit-and-proper individual';
  END IF;

  v_existing := COALESCE(v_app.data -> 'protected_fp_subjects', '[]'::jsonb);
  IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v_existing) e
                  WHERE e->>'individual_id' = _individual_id::text) THEN
    v_existing := v_existing || jsonb_build_object(
      'individual_id', _individual_id,
      'proposed_role', NULLIF(btrim(COALESCE(_proposed_role,'')),''),
      'bound_by', v_uid, 'bound_at', now());
  END IF;

  PERFORM set_config('app.fp_subject_context_writer','on', true);
  UPDATE public.applications
     SET data = jsonb_set(COALESCE(data,'{}'::jsonb), '{protected_fp_subjects}', v_existing, true),
         updated_at = now()
   WHERE id = _application_id;
  PERFORM set_config('app.fp_subject_context_writer','', true);

  PERFORM public.create_audit_log(v_uid, 'post_license.fp.subject_nominated', 'application',
    _application_id::text, NULL,
    jsonb_build_object('individual_id', _individual_id, 'proposed_role', _proposed_role,
                       'license_id', v_license_id, 'service_id', v_service_id), NULL);

  RETURN jsonb_build_object('success', true, 'application_id', _application_id,
                            'individual_id', _individual_id,
                            'subjects', jsonb_array_length(v_existing));
END $function$;

CREATE OR REPLACE FUNCTION public.set_application_establishment_target(_application_id uuid, _establishment_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app public.applications;
  v_est public.regulated_establishments;
  v_lic public.licenses;
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_app FROM public.applications WHERE id = _application_id;
  IF v_app.id IS NULL THEN
    RAISE EXCEPTION 'APPLICATION_NOT_FOUND' USING ERRCODE = '22023';
  END IF;
  IF NOT (v_app.applicant_id = v_uid
          OR EXISTS (SELECT 1 FROM public.entity_user_memberships m
                      WHERE (m.entity_id = v_app.entity_id AND m.user_id = v_uid AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))
          OR public.has_permission(v_uid,'license_management','edit')) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  IF NOT public.has_permission(v_uid,'license_management','edit')
     AND NOT public.application_applicant_can_edit(_application_id) THEN
    RAISE EXCEPTION 'APPLICATION_NOT_EDITABLE' USING ERRCODE = '42501',
      DETAIL = 'the filing is under review and can no longer be changed';
  END IF;

  SELECT * INTO v_lic FROM public.licenses WHERE id = NULLIF(v_app.data->>'license_id','')::uuid;
  IF v_lic.id IS NULL THEN
    RAISE EXCEPTION 'LICENSE_CONTEXT_REQUIRED' USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_est FROM public.regulated_establishments WHERE id = _establishment_id;
  IF v_est.id IS NULL OR v_est.entity_id IS DISTINCT FROM v_lic.holder_id THEN
    RAISE EXCEPTION 'ESTABLISHMENT_NOT_APPLICABLE' USING ERRCODE = '22023';
  END IF;
  IF v_est.license_id IS NOT NULL AND v_est.license_id <> v_lic.id THEN
    RAISE EXCEPTION 'ESTABLISHMENT_NOT_APPLICABLE' USING ERRCODE = '22023';
  END IF;
  IF v_est.status <> 'ACTIVE' THEN
    RAISE EXCEPTION 'ESTABLISHMENT_ALREADY_CLOSED' USING ERRCODE = '22023';
  END IF;

  PERFORM set_config('app.establishment_context_writer','on', true);
  UPDATE public.applications
     SET data = jsonb_set(COALESCE(data,'{}'::jsonb), '{protected_establishment}',
                jsonb_build_object('establishment_id', v_est.id,
                                   'establishment_reference', v_est.establishment_reference,
                                   'set_by', v_uid, 'set_at', now()), true)
   WHERE id = _application_id;
  PERFORM set_config('app.establishment_context_writer','', true);

  RETURN jsonb_build_object('success', true, 'establishment_id', v_est.id,
                            'establishment_reference', v_est.establishment_reference);
END $function$;

-- RFI responses: applicants answer only through application_rfi_submit_response.
DROP POLICY IF EXISTS application_rfi_responses_write ON public.application_rfi_responses;
CREATE POLICY application_rfi_responses_write ON public.application_rfi_responses
  FOR ALL TO authenticated
  USING (public.is_super_admin(auth.uid())
         OR public.has_permission(auth.uid(), 'application_management', 'edit')
         OR public.has_permission(auth.uid(), 'application_management', 'workflow_action'))
  WITH CHECK (submitted_by = auth.uid()
         AND (public.is_super_admin(auth.uid())
              OR public.has_permission(auth.uid(), 'application_management', 'edit')
              OR public.has_permission(auth.uid(), 'application_management', 'workflow_action')));

-- Form responses of an application follow the application's editability.
CREATE OR REPLACE FUNCTION public.tg_form_responses_application_lock()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
DECLARE
  v_uid uuid := auth.uid();
  v_app uuid;
  v_apps uuid[] := '{}';
BEGIN
  IF COALESCE(current_setting('app.workflow_mutation_context', true), '') = 'trusted' OR v_uid IS NULL THEN
    RETURN COALESCE(NEW, OLD);
  END IF;
  IF TG_OP IN ('UPDATE','DELETE') AND OLD.entity_type = 'application' AND OLD.entity_id IS NOT NULL THEN
    v_apps := v_apps || OLD.entity_id;
  END IF;
  IF TG_OP IN ('INSERT','UPDATE') AND NEW.entity_type = 'application' AND NEW.entity_id IS NOT NULL THEN
    v_apps := v_apps || NEW.entity_id;
  END IF;
  FOREACH v_app IN ARRAY v_apps LOOP
    IF EXISTS (SELECT 1 FROM public.applications a WHERE a.id = v_app)
       AND NOT public.application_applicant_can_edit(v_app)
       AND NOT public.is_super_admin(v_uid)
       AND NOT public.has_permission(v_uid, 'application_management', 'edit') THEN
      RAISE EXCEPTION 'APPLICATION_LOCKED: This application has been submitted and its forms can no longer be changed.'
        USING ERRCODE = '42501';
    END IF;
  END LOOP;
  RETURN COALESCE(NEW, OLD);
END $fn$;
REVOKE ALL ON FUNCTION public.tg_form_responses_application_lock() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_form_responses_application_lock ON public.form_responses;
CREATE TRIGGER trg_form_responses_application_lock
  BEFORE INSERT OR UPDATE OR DELETE ON public.form_responses
  FOR EACH ROW EXECUTE FUNCTION public.tg_form_responses_application_lock();

-- Staff-facing readiness view: same server check the approval uses, read-only.
CREATE OR REPLACE FUNCTION public.application_licensing_readiness_view(_application_id uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL OR NOT (
       public.is_super_admin(v_uid)
       OR (public.has_permission(v_uid, 'application_management', 'view')
           AND NOT public.has_external_role(v_uid)
           AND public.can_read_application(v_uid, _application_id))) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  RETURN public.application_licensing_readiness(_application_id);
END $fn$;
REVOKE ALL ON FUNCTION public.application_licensing_readiness_view(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.application_licensing_readiness_view(uuid) TO authenticated, service_role;

-- Payments: signed-in accounts hold no insert/update right on the table, so these
-- two permissive rules were dormant. Removed so a future grant cannot open them.
DROP POLICY IF EXISTS "Users insert own payments" ON public.payments;
DROP POLICY IF EXISTS "Users update own pending payments" ON public.payments;
DO $chk$
BEGIN
  IF has_table_privilege('authenticated','public.payments','INSERT')
     OR has_table_privilege('authenticated','public.payments','UPDATE') THEN
    RAISE EXCEPTION 'payments is directly writable by signed-in accounts; review before continuing';
  END IF;
END $chk$;

-- ============================ self-test (rolled back) ============================
DO $selftest$
DECLARE
  v_applicant uuid := '3222e52d-572e-4570-ac6c-547a5e4f9655';
  v_staff     uuid := '5f810338-8f97-4a04-9b8e-784e4ae867af';
  v_sector    uuid := '17a9fbec-5377-4f3d-a7b8-e2c357966d23';
  v_sub       uuid := 'fb630e15-a4a6-43d8-b002-ade1039f9edc';
  v_cat       uuid := '35a1df09-d480-4ff5-998a-1a0d91acbe21';
  v_qa_reg    uuid := '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece';
  v_tpl       uuid := '75f8e526-951c-47be-b74a-2cddca8a5a70';
  v_app uuid; v_res jsonb; v_cnt int; v_status text; v_pre text; v_reg uuid; v_ver uuid;
  v_resp uuid; v_rfi uuid; v_rfi2 uuid; v_item uuid; v_hit boolean; v_data jsonb; v_msg text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE id = v_applicant)
     OR NOT EXISTS (SELECT 1 FROM public.form_templates WHERE id = v_tpl AND status = 'published' AND category_id = v_cat)
     OR NOT EXISTS (SELECT 1 FROM public.regulators WHERE id = v_qa_reg)
     OR NOT EXISTS (SELECT 1 FROM public.currencies WHERE code = 'XCD' AND is_active) THEN
    RAISE NOTICE 'SELFTEST skipped: fixtures not present';
    RETURN;
  END IF;

  BEGIN
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_applicant, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_applicant::text, true);

    INSERT INTO public.applications (applicant_id, license_type, regulator_id, status, data)
    VALUES (v_applicant, 'Credit Unions - Credit Union - Credit Union', v_qa_reg, 'draft',
            jsonb_build_object('source','selftest'))
    RETURNING id INTO v_app;

    -- S0/S1: before submission the applicant can classify and save; the server pins
    -- the form of the regulator that owns the sector and stores that regulator.
    v_res := public.application_classification_update(v_app, v_sector, v_sub, v_cat, NULL);
    IF NOT COALESCE((v_res->>'success')::boolean, false) THEN RAISE EXCEPTION 'SELFTEST S0 classification: %', v_res; END IF;
    SELECT count(*), max(form_version_id::text)::uuid INTO v_cnt, v_ver
      FROM public.application_form_requirements WHERE application_id = v_app AND template_id = v_tpl;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'SELFTEST S1: requirement not pinned (%)', v_cnt; END IF;
    SELECT regulator_id INTO v_reg FROM public.applications WHERE id = v_app;
    IF v_reg IS DISTINCT FROM (SELECT regulator_id FROM public.sectors WHERE id = v_sector) THEN
      RAISE EXCEPTION 'SELFTEST S1: regulator not aligned to sector owner';
    END IF;
    PERFORM public.application_draft_save(v_app, jsonb_build_object('sector_id', v_sector, 'sub_sector_id', v_sub, 'category_id', v_cat, 'note', 'edited before payment'), NULL, NULL);
    SELECT data INTO v_data FROM public.applications WHERE id = v_app;
    IF NOT (v_data ? 'form_template_ids') OR v_data->>'note' IS DISTINCT FROM 'edited before payment' THEN
      RAISE EXCEPTION 'SELFTEST S0: draft save lost server form list or did not save';
    END IF;

    INSERT INTO public.payments (application_id, user_id, amount, currency, status, payment_method, paid_at)
    VALUES (v_app, v_applicant, 100, 'XCD', 'completed', 'bank_transfer', now());

    -- S2: required form unanswered -> submission refused, nothing persisted.
    v_hit := false;
    BEGIN
      v_res := public.submit_application(v_app, 'selftest');
      RAISE EXCEPTION 'SELFTEST S2: submission was not refused: %', v_res;
    EXCEPTION WHEN OTHERS THEN
      v_msg := SQLERRM;
      v_hit := v_msg LIKE 'REQUIRED_FORMS_INCOMPLETE%';
      IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S2 unexpected: %', v_msg; END IF;
    END;
    PERFORM set_config('app.workflow_mutation_context', '', true);
    SELECT status INTO v_status FROM public.applications WHERE id = v_app;
    IF v_status NOT IN ('draft','in_progress') THEN RAISE EXCEPTION 'SELFTEST S2: status moved to %', v_status; END IF;

    INSERT INTO public.form_responses (template_id, version_id, user_id, response_data, status, entity_type, entity_id)
    VALUES (v_tpl, v_ver, v_applicant, '{"selftest":true}'::jsonb, 'draft', 'application', v_app)
    RETURNING id INTO v_resp;

    -- S1: submission succeeds, requirement linked.
    v_res := public.submit_application(v_app, 'selftest');
    IF NOT COALESCE((v_res->>'success')::boolean, false) THEN RAISE EXCEPTION 'SELFTEST S1 submit: %', v_res; END IF;
    PERFORM set_config('app.workflow_mutation_context', '', true);
    IF NOT EXISTS (SELECT 1 FROM public.application_form_requirements
                    WHERE application_id = v_app AND template_id = v_tpl AND status = 'SUBMITTED' AND response_id = v_resp) THEN
      RAISE EXCEPTION 'SELFTEST S1: requirement not reconciled';
    END IF;

    -- S5/S7: under review everything is refused, including a second submit.
    v_res := public.application_classification_update(v_app, v_sector, v_sub, v_cat, NULL);
    IF v_res->>'code' IS DISTINCT FROM 'APPLICATION_NOT_EDITABLE' THEN RAISE EXCEPTION 'SELFTEST S5 classification: %', v_res; END IF;
    v_hit := false;
    BEGIN PERFORM public.application_draft_save(v_app, '{"x":1}'::jsonb, NULL, NULL);
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S5: draft save accepted under review'; END IF;
    v_hit := false;
    BEGIN UPDATE public.form_responses SET response_data = '{"tampered":true}'::jsonb WHERE id = v_resp;
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S5: form response update accepted under review'; END IF;
    v_hit := false;
    BEGIN INSERT INTO public.form_responses (template_id, version_id, user_id, status, entity_type, entity_id)
          VALUES (v_tpl, v_ver, v_applicant, 'draft', 'application', v_app);
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S5: form response insert accepted under review'; END IF;
    v_hit := false;
    BEGIN DELETE FROM public.form_responses WHERE id = v_resp;
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S5: form response delete accepted under review'; END IF;
    v_res := public.submit_application(v_app, 'selftest');
    IF v_res->>'code' IS DISTINCT FROM 'ALREADY_SUBMITTED' THEN RAISE EXCEPTION 'SELFTEST S7 duplicate submit: %', v_res; END IF;
    PERFORM set_config('app.workflow_mutation_context', '', true);
    SELECT count(*) INTO v_cnt FROM public.audit_logs
     WHERE entity_id = v_app::text AND action = 'application.submitted' AND metadata->>'source' = 'submit_application_rpc';
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'SELFTEST S7: % submissions recorded', v_cnt; END IF;

    -- S4: RFI raised at a later step (in progress + submitted).
    PERFORM set_config('app.workflow_mutation_context', 'trusted', true);
    UPDATE public.applications SET status = 'in_progress' WHERE id = v_app;
    PERFORM set_config('app.workflow_mutation_context', '', true);

    INSERT INTO public.application_rfis (application_id, raised_by, status, summary)
    VALUES (v_app, v_staff, 'open', 'selftest') RETURNING id INTO v_rfi;
    INSERT INTO public.application_rfi_items (rfi_id, ordinal, prompt) VALUES (v_rfi, 0, 'selftest') RETURNING id INTO v_item;
    PERFORM set_config('app.workflow_mutation_context', '', true);
    SELECT status, data->>'pre_rfi_status' INTO v_status, v_pre FROM public.applications WHERE id = v_app;
    IF v_status <> 'info_requested' OR v_pre <> 'in_progress' THEN
      RAISE EXCEPTION 'SELFTEST S4: RFI did not reopen (% / %)', v_status, v_pre;
    END IF;

    -- S6: correction outstanding -> edits accepted, stash survives a browser save.
    PERFORM public.application_draft_save(v_app, jsonb_build_object('sector_id', v_sector, 'note', 'corrected'), NULL, NULL);
    IF (SELECT data->>'pre_rfi_status' FROM public.applications WHERE id = v_app) IS DISTINCT FROM 'in_progress' THEN
      RAISE EXCEPTION 'SELFTEST S6: pre-RFI status lost by draft save';
    END IF;
    UPDATE public.form_responses SET response_data = '{"corrected":true}'::jsonb WHERE id = v_resp;

    -- S4: an unrelated account is refused; the applicant answers once.
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', gen_random_uuid(), 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', (current_setting('request.jwt.claims', true)::jsonb->>'sub'), true);
    v_hit := false;
    BEGIN PERFORM public.application_rfi_submit_response(v_item, 'not mine', '{}'::uuid[]);
    EXCEPTION WHEN OTHERS THEN v_hit := SQLERRM LIKE 'Not authorised%'; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S4: unrelated account could respond'; END IF;

    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_applicant, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_applicant::text, true);
    v_res := public.application_rfi_submit_response(v_item, 'answer', '{}'::uuid[]);
    IF NOT COALESCE((v_res->>'all_items_done')::boolean, false) THEN RAISE EXCEPTION 'SELFTEST S4 respond: %', v_res; END IF;
    PERFORM set_config('app.workflow_mutation_context', '', true);
    v_hit := false;
    BEGIN PERFORM public.application_rfi_submit_response(v_item, 'again', '{}'::uuid[]);
    EXCEPTION WHEN OTHERS THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S4: repeat answer accepted'; END IF;

    -- Final answer restores the prior status and locks again.
    SELECT status INTO v_status FROM public.applications WHERE id = v_app;
    IF v_status <> 'in_progress' THEN RAISE EXCEPTION 'SELFTEST S6: status after answer is %', v_status; END IF;
    v_hit := false;
    BEGIN PERFORM public.application_draft_save(v_app, '{"x":2}'::jsonb, NULL, NULL);
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S6: editable after RFI answered'; END IF;

    -- S6: two open requests; closing one keeps it open, closing the last locks.
    INSERT INTO public.application_rfis (application_id, raised_by, status, summary)
    VALUES (v_app, v_staff, 'open', 'selftest A') RETURNING id INTO v_rfi;
    INSERT INTO public.application_rfis (application_id, raised_by, status, summary)
    VALUES (v_app, v_staff, 'open', 'selftest B') RETURNING id INTO v_rfi2;
    UPDATE public.application_rfis SET status = 'closed', closed_by = v_staff, closed_at = now() WHERE id = v_rfi;
    SELECT status INTO v_status FROM public.applications WHERE id = v_app;
    IF v_status <> 'info_requested' THEN RAISE EXCEPTION 'SELFTEST S6: locked while a request is still open (%)', v_status; END IF;
    UPDATE public.application_rfis SET status = 'closed', closed_by = v_staff, closed_at = now() WHERE id = v_rfi2;
    SELECT status INTO v_status FROM public.applications WHERE id = v_app;
    IF v_status <> 'in_progress' THEN RAISE EXCEPTION 'SELFTEST S6: not locked after last closure (%)', v_status; END IF;
    PERFORM set_config('app.workflow_mutation_context', '', true);

    -- S6: resubmission while a correction is outstanding, then locked again.
    INSERT INTO public.application_rfis (application_id, raised_by, status, summary)
    VALUES (v_app, v_staff, 'open', 'selftest C');
    PERFORM set_config('app.workflow_mutation_context', '', true);
    v_res := public.submit_application(v_app, 'selftest resubmit');
    IF NOT COALESCE((v_res->>'success')::boolean, false) OR NOT COALESCE((v_res->>'is_resubmission')::boolean, false) THEN
      RAISE EXCEPTION 'SELFTEST S6 resubmit: %', v_res;
    END IF;
    PERFORM set_config('app.workflow_mutation_context', '', true);
    v_res := public.application_classification_update(v_app, v_sector, v_sub, v_cat, NULL);
    IF v_res->>'code' IS DISTINCT FROM 'APPLICATION_NOT_EDITABLE' THEN RAISE EXCEPTION 'SELFTEST S6 after resubmit: %', v_res; END IF;

    RAISE EXCEPTION 'SELFTEST_ROLLBACK';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'SELFTEST_ROLLBACK' THEN RAISE; END IF;
  END;

  PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('request.jwt.claim.sub', '', true);
  PERFORM set_config('app.workflow_mutation_context', '', true);
END
$selftest$;
