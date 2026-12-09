DROP TRIGGER IF EXISTS trg_form_version_start_date ON public.form_versions;
DROP FUNCTION IF EXISTS public.form_version_start_date_guard();

CREATE OR REPLACE FUNCTION public.resolve_applicable_form_package(_ctx jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_rule record; v_items jsonb;
BEGIN
  SELECT r.*,
         ((CASE WHEN r.regulator_id IS NOT NULL THEN 16 ELSE 0 END)
        + (CASE WHEN r.category_id IS NOT NULL THEN 32 ELSE 0 END)
        + (CASE WHEN r.sub_sector_id IS NOT NULL THEN 16 ELSE 0 END)
        + (CASE WHEN r.sector_id IS NOT NULL THEN 8 ELSE 0 END)
        + (CASE WHEN r.license_type IS NOT NULL THEN 4 ELSE 0 END)
        + (CASE WHEN r.request_type_key IS NOT NULL THEN 4 ELSE 0 END)
        + (CASE WHEN r.lifecycle_key IS NOT NULL THEN 2 ELSE 0 END)
        + (CASE WHEN r.application_type IS NOT NULL THEN 1 ELSE 0 END)) AS specificity
    INTO v_rule
    FROM public.form_applicability_rules r
    JOIN public.form_packages p ON p.id = r.package_id
   WHERE r.is_active AND p.status = 'published' AND p.is_active
     AND r.effective_from <= now() AND (r.effective_to IS NULL OR r.effective_to > now())
     AND (r.regulator_id IS NULL OR r.regulator_id = NULLIF(_ctx->>'regulator_id','')::uuid)
     AND (r.sector_id IS NULL OR r.sector_id = NULLIF(_ctx->>'sector_id','')::uuid)
     AND (r.sub_sector_id IS NULL OR r.sub_sector_id = NULLIF(_ctx->>'sub_sector_id','')::uuid)
     AND (r.category_id IS NULL OR r.category_id = NULLIF(_ctx->>'category_id','')::uuid)
     AND (r.service_id IS NULL OR r.service_id = NULLIF(_ctx->>'service_id','')::uuid)
     AND (r.license_type IS NULL OR r.license_type = NULLIF(_ctx->>'license_type',''))
     AND (r.lifecycle_key IS NULL OR r.lifecycle_key = NULLIF(_ctx->>'lifecycle_key',''))
     AND (r.request_type_key IS NULL OR r.request_type_key = NULLIF(_ctx->>'request_type_key',''))
     AND (r.application_type IS NULL OR r.application_type = NULLIF(_ctx->>'application_type',''))
     AND (r.jurisdiction IS NULL OR r.jurisdiction = NULLIF(_ctx->>'jurisdiction',''))
   ORDER BY specificity DESC, r.priority DESC, r.effective_from DESC, r.id
   LIMIT 1;

  IF v_rule.id IS NULL THEN
    RETURN jsonb_build_object('resolved', false, 'reason','NO_APPLICABLE_PACKAGE');
  END IF;

  SELECT jsonb_agg(jsonb_build_object(
           'template_id', i.template_id,
           'template_name', t.name,
           'is_required', i.is_required,
           'sequence', i.sequence,
           'form_version_id', pv.id,
           'form_version', pv.version)
         ORDER BY i.sequence, t.name)
    INTO v_items
    FROM public.form_package_items i
    JOIN public.form_templates t ON t.id = i.template_id
    LEFT JOIN LATERAL (
      SELECT v.id, v.version FROM public.form_versions v
       WHERE v.template_id = i.template_id AND v.status = 'published'
       ORDER BY v.version DESC LIMIT 1) pv ON true
   WHERE i.package_id = v_rule.package_id;

  RETURN jsonb_build_object('resolved', true,
    'package_id', v_rule.package_id,
    'applicability_rule_id', v_rule.id,
    'specificity', v_rule.specificity,
    'items', COALESCE(v_items,'[]'::jsonb));
END $function$

;

CREATE OR REPLACE FUNCTION public.application_resolve_form_set(_regulator_id uuid, _sector_id uuid, _sub_sector_id uuid, _category_id uuid, _license_type text DEFAULT NULL::text, _application_type text DEFAULT 'pre_license'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_pkg jsonb;
  v_items jsonb;
  v_scope text;
  v_types text[];
begin
  if _sector_id is null and _sub_sector_id is null and _category_id is null then
    return jsonb_build_object('resolved', false, 'reason', 'INCOMPLETE_TAXONOMY',
                              'source', 'none', 'items', '[]'::jsonb);
  end if;

  v_types := case when coalesce(_application_type, 'pre_license') = 'post_license'
                  then array['post_license','application']
                  else array['pre_license','application'] end;

  if _sector_id is not null and _sub_sector_id is not null and _category_id is not null then
    v_pkg := public.resolve_applicable_form_package(jsonb_build_object(
      'regulator_id', _regulator_id,
      'sector_id', _sector_id,
      'sub_sector_id', _sub_sector_id,
      'category_id', _category_id,
      'license_type', _license_type,
      'lifecycle_key', case when coalesce(_application_type,'pre_license')='post_license' then 'licensee' else 'applicant' end,
      'application_type', coalesce(_application_type, 'pre_license')));

    if coalesce((v_pkg->>'resolved')::boolean, false) then
      return v_pkg || jsonb_build_object('source', 'package', 'scope', 'package');
    end if;
  end if;

  for v_scope in select unnest(array['category','sub_sector','sector']) loop
    if (v_scope = 'category' and _category_id is null)
       or (v_scope = 'sub_sector' and _sub_sector_id is null)
       or (v_scope = 'sector' and _sector_id is null) then
      continue;
    end if;

    select jsonb_agg(x order by x->>'template_name')
      into v_items
      from (
        select jsonb_build_object(
                 'template_id', t.id,
                 'template_name', t.name,
                 'is_required', true,
                 'sequence', coalesce(t.form_order, 0),
                 'form_version_id', pv.id,
                 'form_version', pv.version) as x
          from public.form_templates t
          left join lateral (
            select v.id, v.version
              from public.form_versions v
             where v.template_id = t.id
               and v.status = 'published'
               and (v.effective_from is null or v.effective_from <= now())
               and (v.effective_until is null or v.effective_until >= now())
             order by v.version desc
             limit 1) pv on true
         where t.status = 'published'
           and t.form_type = any(v_types)
           and (t.regulator_id is null or _regulator_id is null or t.regulator_id = _regulator_id)
           and case v_scope
                 when 'category'   then t.category_id = _category_id
                 when 'sub_sector' then t.sub_sector_id = _sub_sector_id and t.category_id is null
                 else t.sector_id = _sector_id and t.sub_sector_id is null and t.category_id is null
               end
      ) s;

    if v_items is not null and jsonb_array_length(v_items) > 0 then
      return jsonb_build_object('resolved', true, 'source', 'template_taxonomy', 'scope', v_scope,
                                'package_id', null, 'applicability_rule_id', null, 'items', v_items);
    end if;
  end loop;

  return jsonb_build_object('resolved', false, 'reason', 'NO_APPLICABLE_FORMS',
                            'source', 'none', 'items', '[]'::jsonb);
end $function$

;

DROP FUNCTION IF EXISTS public.form_template_awaiting_start(uuid);
DROP FUNCTION IF EXISTS public.business_today();
DROP FUNCTION IF EXISTS public.business_utc_offset();
