-- 0073: submitted form answers can never silently disappear from the reviewer's view.
-- (a) application_classification_update: restore archived answers when their form applies again.
--     Authorization, editability check, taxonomy validation and requirement pinning are unchanged.
-- (b) application_submitted_form_answers: read-only, same read rule as the application itself.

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

-- Read-only: the answers a reviewer should see for each form listed on an application.
-- Working copy first; where it is empty, the applicant's own submitted record (or the one
-- the requirement is linked to) on the pinned form version. Never writes anything.
CREATE OR REPLACE FUNCTION public.application_submitted_form_answers(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_app record;
  v_tid text;
  v_working jsonb;
  v_req record;
  v_pinned text;
  v_resp record;
  v_out jsonb := '{}'::jsonb;
begin
  if v_uid is null or not public.can_read_application(v_uid, _application_id) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  select id, applicant_id, data into v_app from public.applications where id = _application_id;
  if not found then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  for v_tid in
    select jsonb_array_elements_text(
             case when jsonb_typeof(v_app.data->'form_template_ids') = 'array'
                  then v_app.data->'form_template_ids' else '[]'::jsonb end)
  loop
    v_working := v_app.data->'forms_data'->v_tid;
    if jsonb_typeof(v_working) = 'object' and v_working <> '{}'::jsonb then
      v_out := v_out || jsonb_build_object(v_tid, jsonb_build_object('source','application','data',v_working));
      continue;
    end if;

    select r.form_version_id, r.response_id into v_req
      from public.application_form_requirements r
     where r.application_id = _application_id and r.template_id::text = v_tid
     limit 1;
    v_pinned := coalesce(v_req.form_version_id::text, nullif(v_app.data->'form_version_ids'->>v_tid, ''));

    select fr.id, fr.version_id, fr.submitted_at, fr.response_data into v_resp
      from public.form_responses fr
     where fr.entity_type = 'application'
       and fr.entity_id = _application_id
       and fr.template_id::text = v_tid
       and fr.status = 'submitted'
       and (fr.user_id = v_app.applicant_id or fr.id = v_req.response_id)
       and (v_pinned is null or fr.version_id::text = v_pinned)
       and jsonb_typeof(fr.response_data) = 'object'
       and fr.response_data <> '{}'::jsonb
     order by (fr.id = v_req.response_id) desc nulls last, fr.submitted_at desc nulls last, fr.updated_at desc
     limit 1;

    if found then
      v_out := v_out || jsonb_build_object(v_tid, jsonb_build_object(
                 'source','submitted_response','data',v_resp.response_data,
                 'response_id',v_resp.id,'version_id',v_resp.version_id,'submitted_at',v_resp.submitted_at));
    else
      v_out := v_out || jsonb_build_object(v_tid, jsonb_build_object('source','none','data','{}'::jsonb));
    end if;
  end loop;

  return jsonb_build_object('application_id', _application_id, 'forms', v_out);
end $function$;

REVOKE ALL ON FUNCTION public.application_submitted_form_answers(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.application_submitted_form_answers(uuid) TO authenticated, service_role;