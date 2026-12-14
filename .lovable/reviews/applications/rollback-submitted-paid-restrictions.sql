-- NOT EXECUTED. Requires owner approval and a new migration. Restore original functions
-- from restrictions-original-functions.sql before removing these additive objects.
CREATE OR REPLACE FUNCTION public.application_draft_save(_application_id uuid, _data jsonb, _license_type text DEFAULT NULL::text, _regulator_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app public.applications;
  v_key text;
  v_classified boolean := false;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED: You must be signed in to save an application.'
      USING ERRCODE = '42501';
  END IF;

  -- Row lock: two saves of the same application (two tabs, autosave) are applied one after the other.
  SELECT * INTO v_app FROM public.applications WHERE id = _application_id FOR UPDATE;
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

  IF _data IS NOT NULL AND jsonb_typeof(_data) = 'object'
     AND v_app.data IS NOT NULL AND jsonb_typeof(v_app.data) = 'object' THEN
    -- Server-owned keys survive a browser save: the pinned form list (initial
    -- licensing only, once the server has resolved it) and the pre-RFI status.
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

    -- Classification of an already classified application is changed only by
    -- application_classification_update (validates the choice, archives answers).
    -- A save therefore keeps the stored sector / sub-sector / category.
    v_classified := NULLIF(v_app.data->>'sector_id','') IS NOT NULL;
    IF v_classified THEN
      FOREACH v_key IN ARRAY ARRAY['sector_id','sub_sector_id','category_id',
                                   'sector_name','sub_sector_name','category_name'] LOOP
        IF v_app.data ? v_key THEN
          _data := _data || jsonb_build_object(v_key, v_app.data->v_key);
        ELSE
          _data := _data - v_key;
        END IF;
      END LOOP;
    END IF;

    -- Answers are merged per form: a save can add or replace a form's answers but
    -- can never remove another form's answers, pinned versions or archived answers.
    FOREACH v_key IN ARRAY ARRAY['forms_data','form_version_ids','retired_forms_data'] LOOP
      IF jsonb_typeof(v_app.data->v_key) = 'object' THEN
        IF jsonb_typeof(_data->v_key) = 'object' THEN
          _data := _data || jsonb_build_object(v_key, (v_app.data->v_key) || (_data->v_key));
        ELSE
          _data := _data || jsonb_build_object(v_key, v_app.data->v_key);
        END IF;
      END IF;
    END LOOP;

    -- Everything else the save does not mention stays as stored.
    _data := v_app.data || _data;
  END IF;

  UPDATE public.applications
     SET data = COALESCE(_data, data),
         license_type = COALESCE(NULLIF(trim(COALESCE(_license_type, '')), ''), license_type),
         regulator_id = CASE
                          WHEN v_classified AND regulator_id IS NOT NULL THEN regulator_id
                          ELSE COALESCE(_regulator_id, regulator_id)
                        END,
         updated_at = now()
   WHERE id = _application_id;

  RETURN jsonb_build_object('success', true, 'application_id', _application_id);
END;
$function$;

CREATE OR REPLACE FUNCTION public.application_applicant_can_edit(_application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
$function$;

CREATE OR REPLACE FUNCTION public.cancel_application(_application_id uuid, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app record;
  v_now timestamptz := now();
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED','http',401);
  END IF;

  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);

  SELECT id, applicant_id, status, application_number
    INTO v_app
    FROM public.applications
   WHERE id = _application_id
   FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Application not found','code','NOT_FOUND','http',404);
  END IF;

  IF v_app.applicant_id <> v_uid THEN
    RETURN jsonb_build_object('error','You cannot cancel this application','code','FORBIDDEN','http',403);
  END IF;

  IF v_app.status NOT IN ('draft','in_progress','resubmission_requested','query_raised','submitted') THEN
    RETURN jsonb_build_object('error',format('Cannot cancel application in ''%s'' status', v_app.status),
                              'code','INVALID_STATUS','http',409);
  END IF;

  UPDATE public.applications
     SET status = 'cancelled', cancelled_at = v_now, updated_at = v_now
   WHERE id = _application_id;

  UPDATE public.workflow_instances
     SET status = 'cancelled', completed_at = v_now, updated_at = v_now
   WHERE entity_id = _application_id
     AND entity_type = 'application'
     AND status = 'active';

  INSERT INTO public.approval_actions (
    application_id, actor_id, action, action_type, comments, responded_at
  ) VALUES (
    _application_id, v_uid, 'cancelled', 'cancel',
    COALESCE(NULLIF(trim(_reason),''),'Application cancelled by applicant'), v_now
  );

  PERFORM public.create_audit_log(
    v_uid, 'application_cancelled', 'application', _application_id::text, NULL,
    jsonb_build_object('reason', _reason), NULL
  );

  RETURN jsonb_build_object('success', true, 'http', 200, 'application_id', _application_id);
END;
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
  v_restored int := 0;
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

  -- Answers archived by an earlier change come back when their form applies again
  -- and the working copy holds nothing for it (current answers are never overwritten).
  if jsonb_typeof(v_retired) = 'object' then
    for v_key in select jsonb_object_keys(v_retired) loop
      if v_key = any (select unnest(v_tids)::text)
         and coalesce(v_kept->v_key, '{}'::jsonb) = '{}'::jsonb
         and jsonb_typeof(v_retired->v_key) = 'object'
         and v_retired->v_key <> '{}'::jsonb then
        v_kept := v_kept || jsonb_build_object(v_key, v_retired->v_key);
        v_retired := v_retired - v_key;
        v_restored := v_restored + 1;
      end if;
    end loop;
  end if;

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
                       'archived_form_answers', v_pruned,
                       'restored_form_answers', v_restored), null);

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
    'archived_form_answers', v_pruned,
    'restored_form_answers', v_restored);
end $function$;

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

CREATE OR REPLACE FUNCTION public.application_delete_draft(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app record;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '42501';
  END IF;
  SELECT id, applicant_id, status, application_number
    INTO v_app FROM public.applications WHERE id = _application_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Application not found' USING ERRCODE = 'P0002';
  END IF;
  IF v_app.applicant_id <> v_uid THEN
    RAISE EXCEPTION 'You cannot delete this application' USING ERRCODE = '42501';
  END IF;
  IF v_app.status <> 'draft' THEN
    RAISE EXCEPTION 'Only a draft application can be deleted' USING ERRCODE = '22023';
  END IF;

  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);
  DELETE FROM public.applications WHERE id = _application_id;

  PERFORM public.create_audit_log(
    v_uid, 'application_draft_deleted', 'application', _application_id::text,
    jsonb_build_object('application_number', v_app.application_number), NULL, NULL);

  RETURN jsonb_build_object('success', true);
END; $function$;

CREATE OR REPLACE FUNCTION public.tg_form_responses_application_lock()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
END $function$;

DROP TRIGGER IF EXISTS trg_application_attachment_lifecycle_lock ON public.documents;
DROP TRIGGER IF EXISTS trg_application_attachment_lifecycle_lock ON public.file_uploads;
DROP FUNCTION IF EXISTS public.tg_application_attachment_lifecycle_lock();
DROP FUNCTION IF EXISTS public.application_applicant_action_states(uuid[]);
DROP FUNCTION IF EXISTS public.application_applicant_action_state_internal(uuid);
DROP FUNCTION IF EXISTS public.application_applicant_action_policy(text,timestamptz,boolean);
