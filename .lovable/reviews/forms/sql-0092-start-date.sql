
-- Business timezone: Settings > General > Timezone, stored as 'utc-5', 'utc+0' ...
CREATE OR REPLACE FUNCTION public.business_utc_offset()
 RETURNS interval
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(
    (SELECT make_interval(hours => (m)[1]::int, mins => sign((m)[1]::int)::int * COALESCE(NULLIF((m)[2],'')::int, 0))
       FROM (SELECT regexp_match(lower(s.value->>'timezone'), '^utc([+-]\d{1,2})(?::?(\d{2}))?$') AS m
               FROM public.site_settings s WHERE s.key = 'general' LIMIT 1) x
      WHERE m IS NOT NULL),
    interval '-5 hours');
$function$;

-- Today's calendar date in the business timezone.
CREATE OR REPLACE FUNCTION public.business_today()
 RETURNS date
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  SELECT ((now() AT TIME ZONE 'UTC') + public.business_utc_offset())::date;
$function$;

-- A published form whose every published version still waits for its start date.
CREATE OR REPLACE FUNCTION public.form_template_awaiting_start(_template_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (SELECT 1 FROM public.form_versions v
                  WHERE v.template_id = _template_id AND v.status = 'published')
     AND NOT EXISTS (SELECT 1 FROM public.form_versions v
                      WHERE v.template_id = _template_id AND v.status = 'published'
                        AND (v.effective_from IS NULL OR v.effective_from <= now()));
$function$;

-- Start date entered by an administrator must be today or later (business calendar date).
-- Applies only to signed-in save / publish / schedule actions that set or change the date;
-- a date carried over unchanged from another version of the same form is not a new entry.
CREATE OR REPLACE FUNCTION public.form_version_start_date_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_today date;
  v_floor timestamptz;
BEGIN
  IF auth.uid() IS NULL OR NEW.effective_from IS NULL
     OR NEW.status NOT IN ('draft','published') THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'UPDATE' AND NEW.effective_from IS NOT DISTINCT FROM OLD.effective_from THEN
    RETURN NEW;
  END IF;
  v_today := public.business_today();
  -- midnight of today's business date; dates saved before this rule were written at 00:00 UTC
  v_floor := LEAST((v_today::timestamp AT TIME ZONE 'UTC') - public.business_utc_offset(),
                   v_today::timestamp AT TIME ZONE 'UTC');
  IF NEW.effective_from >= v_floor THEN
    RETURN NEW;
  END IF;
  IF EXISTS (SELECT 1 FROM public.form_versions x
              WHERE x.template_id = NEW.template_id AND x.effective_from = NEW.effective_from) THEN
    RETURN NEW;
  END IF;
  RAISE EXCEPTION 'Start date must be today or later.'
    USING ERRCODE = '22008', COLUMN = 'effective_from', DETAIL = 'field:start_date';
END $function$;

DROP TRIGGER IF EXISTS trg_form_version_start_date ON public.form_versions;
CREATE TRIGGER trg_form_version_start_date
  BEFORE INSERT OR UPDATE OF effective_from ON public.form_versions
  FOR EACH ROW EXECUTE FUNCTION public.form_version_start_date_guard();

REVOKE EXECUTE ON FUNCTION public.form_version_start_date_guard() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.business_utc_offset() FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.form_template_awaiting_start(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.business_utc_offset() TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.business_today() TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.form_template_awaiting_start(uuid) TO authenticated, service_role;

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
         AND (v.effective_from IS NULL OR v.effective_from <= now())
       ORDER BY (v.effective_until IS NULL OR v.effective_until >= now()) DESC, v.version DESC LIMIT 1) pv ON true
   WHERE i.package_id = v_rule.package_id
     AND NOT public.form_template_awaiting_start(i.template_id);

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
           and not public.form_template_awaiting_start(t.id)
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
