CREATE OR REPLACE FUNCTION public.can_view_communications(_object_type text, _object_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_licensee uuid;
  v_ok boolean := false;
  v_staff boolean := false;
BEGIN
  IF _object_id IS NULL OR v_uid IS NULL THEN
    RETURN false;
  END IF;

  IF public.is_super_admin(v_uid) THEN
    RETURN true;
  END IF;

  IF lower(COALESCE(_object_type, '')) = 'application' AND NOT public.application_within_responsibility(v_uid,_object_id) THEN
    RETURN false;
  END IF;

  -- Message history of any other record follows the record: another regulator's case stays closed.
  IF lower(COALESCE(_object_type, '')) <> 'application' AND public.is_internal_staff(v_uid)
     AND NOT public.staff_record_in_scope(v_uid, lower(_object_type), _object_id::text) THEN
    RETURN false;
  END IF;

  v_licensee := public.user_licensee_id(v_uid);
  -- Only staff rights open other people's records; institution users and applicants keep their own.
  v_staff := public.is_internal_staff(v_uid);

  CASE lower(COALESCE(_object_type, ''))
    WHEN 'application' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.applications a
         WHERE a.id = _object_id
           AND (
             a.applicant_id = v_uid
             OR (v_licensee IS NOT NULL
                 AND a.id IN (SELECT public.application_ids_for_licensee(v_licensee)))
             OR v_staff AND public.has_permission(v_uid, 'licensing', 'view')
           )
      ) INTO v_ok;

    WHEN 'complaint' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.complaints c
         WHERE c.id = _object_id
           AND (
             c.internal_created_by = v_uid
             OR (v_licensee IS NOT NULL AND c.licensee_id = v_licensee)
             OR v_staff AND public.has_complaint_perm(v_uid, 'view_all')
             OR v_staff AND public.has_complaint_perm(v_uid, 'triage')
           )
      ) INTO v_ok;

    WHEN 'fp_assessment' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.fp_assessments f
         WHERE f.id = _object_id
           AND (v_staff AND public.has_permission(v_uid, 'fit_and_proper', 'view')
                OR v_staff AND public.has_permission(v_uid, 'licensing', 'view')
                OR (v_licensee IS NOT NULL AND f.licensee_id = v_licensee))
      ) INTO v_ok;

    WHEN 'prudential_action' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.prudential_actions p
         WHERE p.id = _object_id
           AND v_staff AND public.has_permission(v_uid, 'prudential_supervision', 'view')
      ) INTO v_ok;

    WHEN 'conduct_investigation' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.conduct_investigations i
         WHERE i.id = _object_id
           AND v_staff AND public.has_permission(v_uid, 'market_conduct', 'view')
      ) INTO v_ok;

    WHEN 'enforcement_action' THEN
      SELECT EXISTS (
        SELECT 1 FROM public.enforcement_actions e
         WHERE e.id = _object_id
           AND v_staff AND public.has_permission(v_uid, 'market_conduct', 'view')
      ) INTO v_ok;

    ELSE
      v_ok := false;
  END CASE;

  RETURN COALESCE(v_ok, false);
END $function$;

-- People outside the regulator reach a complaint only when it is their own or their institution's.
CREATE OR REPLACE FUNCTION public.complaint_scope_require(_complaint_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _complaint_id IS NULL OR auth.uid() IS NULL THEN RETURN; END IF;
  IF NOT public.is_internal_staff(auth.uid()) THEN
    IF EXISTS (SELECT 1 FROM public.complaints c WHERE c.id=_complaint_id AND c.complainant_id=auth.uid())
       OR public.external_can_access_complaint(auth.uid(),_complaint_id,'can_view_status')
       OR public.external_can_access_complaint(auth.uid(),_complaint_id,'can_submit_complaints') THEN RETURN; END IF;
    RAISE EXCEPTION 'not_authorized: this complaint is not yours' USING ERRCODE = '42501';
  END IF;
  IF NOT public.complaint_caller_can_read(_complaint_id) THEN
    RAISE EXCEPTION 'not_authorized: outside regulatory scope for this complaint' USING ERRCODE = '42501';
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.application_responsibility_require(_application_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
 IF auth.uid() IS NOT NULL AND (NOT public.application_link_within_responsibility(auth.uid(),_application_id)
   OR (NOT public.is_internal_staff(auth.uid()) AND EXISTS(SELECT 1 FROM public.applications x WHERE x.id=_application_id) AND NOT public.can_read_application(auth.uid(),_application_id))) THEN
  RAISE EXCEPTION 'Application is outside your responsibility.' USING ERRCODE='42501';
 END IF;
END $function$;

-- Internal AI assessments are for staff, as the table's own rule says.
CREATE OR REPLACE FUNCTION public.supervisory_ai_reports_index(_modules text[] DEFAULT NULL::text[], _analysis_types text[] DEFAULT NULL::text[], _entity_id uuid DEFAULT NULL::uuid, _from timestamp with time zone DEFAULT NULL::timestamp with time zone, _to timestamp with time zone DEFAULT NULL::timestamp with time zone, _search text DEFAULT NULL::text, _include_failed boolean DEFAULT false, _confidence text DEFAULT NULL::text, _freshness text DEFAULT NULL::text, _limit integer DEFAULT 25, _offset integer DEFAULT 0)
 RETURNS TABLE(id uuid, source text, module text, analysis_type text, title text, summary text, entity_id uuid, entity_name text, record_id uuid, record_reference text, subject_name text, period_key text, generated_at timestamp with time zone, generated_by uuid, confidence text, report_state text, freshness text, limited_evidence boolean, flagged boolean, feedback text, review_status text, version_key text, total_count bigint, recent_7d bigint, outdated_count bigint, limited_count bigint, module_counts jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  with raw as (
    select
      i.id,
      'ai_insights'::text as source,
      i.module,
      i.analysis_type,
      coalesce(nullif(btrim(i.title), ''), i.analysis_type) as title,
      nullif(btrim(coalesce(i.payload->>'summary', coalesce(i.explanation, ''))), '') as summary,
      coalesce(i.entity_id, case when i.scope = 'entity' then i.scope_id end) as entity_id,
      coalesce(i.scope_id, i.object_id, i.entity_id) as record_id,
      i.period_key,
      i.generated_at,
      i.generated_by,
      case lower(coalesce(i.payload->>'confidence', ''))
        when 'high' then 'high' when 'moderate' then 'moderate' when 'medium' then 'moderate'
        when 'limited' then 'limited' when 'low' then 'limited' else null end as confidence,
      case
        when lower(coalesce(i.provider_state, 'live')) in ('live', 'success') then 'available'
        when lower(coalesce(i.provider_state, '')) = 'insufficient_data' then 'limited'
        when lower(coalesce(i.provider_state, '')) in ('pending', 'processing', 'running') then 'processing'
        else 'failed'
      end as report_state,
      coalesce((i.payload->>'insufficient_evidence')::boolean, false)
        or lower(coalesce(i.payload->>'confidence','')) in ('limited','low')
        or lower(coalesce(i.provider_state,'')) = 'insufficient_data' as limited_evidence,
      (i.feedback = 'flagged') as flagged,
      i.feedback,
      i.review_status,
      i.module || '|' || coalesce(i.analysis_type, '') || '|' ||
        coalesce(
          (coalesce(i.scope_id, i.object_id, i.entity_id))::text,
          'scope:' || coalesce(i.scope, '') || ':' || coalesce(i.period_key, '')
        ) as version_key,
      i.input_fingerprint
    from public.ai_insights i
    where (_modules is null or i.module = any(_modules))
      and public.can_view_advisory_ai(i.module, i.source_modules)
      and (i.module is distinct from 'executive' or i.generated_by = auth.uid() or public.is_super_admin(auth.uid()))

    union all

    select
      x.id,
      'application_assessment'::text,
      'licensing'::text,
      'application_assessment'::text,
      'Licensing application AI assessment'::text,
      nullif(btrim(coalesce(x.summary, '')), ''),
      x.entity_id,
      x.application_id,
      null::text,
      coalesce(x.generated_at, x.created_at),
      null::uuid,
      case
        when x.confidence_score is null then null
        when x.confidence_score >= 0.75 then 'high'
        when x.confidence_score >= 0.5 then 'moderate'
        else 'limited' end,
      case
        when lower(coalesce(x.status,'')) in ('completed', 'ready', 'success') then 'available'
        when lower(coalesce(x.status,'')) in ('pending', 'processing', 'running', 'queued') then 'processing'
        else 'failed' end,
      (x.confidence_score is not null and x.confidence_score < 0.5),
      false,
      null::text,
      null::text,
      'licensing|application_assessment|' || x.application_id::text,
      x.source_payload_hash
    from (
      select aa.id, aa.application_id, aa.status, aa.summary, aa.confidence_score,
             aa.generated_at, aa.created_at, aa.source_payload_hash,
             (select l.holder_id from public.licenses l where l.application_id = aa.application_id
               order by l.created_at desc limit 1) as entity_id
      from public.application_ai_assessments aa
      where (_modules is null or 'licensing' = any(_modules))
        and public.is_internal_staff(auth.uid()) and public.can_read_application(auth.uid(), aa.application_id)
    ) x

    union all

    select
      r.id,
      'fpa'::text,
      'fit_proper'::text,
      'fp_ai_media_screening'::text,
      'Fit & Proper adverse-media screening analysis'::text,
      case when r.total_hits is not null and r.total_checks is not null
        then r.total_hits || ' potential adverse-media match(es) from ' || r.total_checks || ' check(s).'
        else null end,
      fa.licensee_id,
      coalesce(r.assessment_id, r.individual_id),
      null::text,
      coalesce(r.completed_at, r.started_at),
      r.triggered_by,
      null::text,
      case
        when lower(coalesce(r.status,'')) in ('completed','success') then 'available'
        when lower(coalesce(r.status,'')) in ('pending', 'running', 'processing') then 'processing'
        else 'failed' end,
      false,
      false,
      null::text,
      null::text,
      'fit_proper|fp_ai_media_screening|' || coalesce(r.assessment_id, r.individual_id)::text,
      null::text
    from public.fp_screening_runs r
    left join public.fp_assessments fa on fa.id = r.assessment_id
    where r.run_type = 'ai_media'
      and (_modules is null or 'fit_proper' = any(_modules))
      and (
        public.can_read_fp_assessment(auth.uid(), r.assessment_id)
        or public.can_read_fp_individual(auth.uid(), r.individual_id)
      )
  ),
  resolved as (
    select
      b.*,
      coalesce(
        (select l.name from public.licensees l where l.id = b.entity_id),
        case when b.source = 'application_assessment' then (
          select coalesce(a.data->>'organization_name', a.data->>'entity_name',
                          a.data->>'company_name', a.data->>'applicant_name')
          from public.applications a where a.id = b.record_id
        ) end
      ) as entity_name,
      case b.module
        when 'examination' then (select e.reference from public.examinations e where e.id = b.record_id)
        when 'complaints' then (select c.complaint_number from public.complaints c where c.id = b.record_id)
        when 'enforcement' then (select nullif(btrim(a.case_number),'') from public.enforcement_actions a where a.id = b.record_id)
        when 'licensing' then (select a.application_number from public.applications a where a.id = b.record_id)
        when 'fit_proper' then (
          select fi.full_name from public.fp_individuals fi
          where fi.id = coalesce(
            (select fa2.individual_id from public.fp_assessments fa2 where fa2.id = b.record_id),
            b.record_id)
        )
        else null
      end as record_reference,
      case b.module
        when 'examination' then (select e.title from public.examinations e where e.id = b.record_id)
        when 'complaints' then (select c.subject from public.complaints c where c.id = b.record_id)
        else null
      end as subject_name,
      case b.module
        when 'examination' then (select e.entity_id from public.examinations e where e.id = b.record_id)
        when 'complaints' then (select c.licensee_id from public.complaints c where c.id = b.record_id)
        when 'enforcement' then (select a.entity_id from public.enforcement_actions a where a.id = b.record_id)
        else null
      end as resolved_entity_id
    from raw b
  ),
  shaped as (
    select
      r.id, r.source, r.module, r.analysis_type, r.title, r.summary,
      coalesce(r.resolved_entity_id, r.entity_id) as entity_id,
      coalesce(
        (select l.name from public.licensees l where l.id = coalesce(r.resolved_entity_id, r.entity_id)),
        r.entity_name
      ) as entity_name,
      r.record_id, r.record_reference, r.subject_name, r.period_key,
      r.generated_at, r.generated_by, r.confidence, r.report_state,
      case
        when r.generated_at is null then 'unknown'
        when r.source = 'fpa' then 'unknown'
        else case
          when public.supervisory_ai_source_updated_at(
                 r.module, r.record_id, coalesce(r.resolved_entity_id, r.entity_id)) is null then 'unknown'
          when public.supervisory_ai_source_updated_at(
                 r.module, r.record_id, coalesce(r.resolved_entity_id, r.entity_id)) > r.generated_at
            then 'outdated'
          else 'current'
        end
      end as freshness,
      r.limited_evidence, r.flagged, r.feedback, r.review_status, r.version_key
    from resolved r
  ),
  filtered as (
    select s.*
    from shaped s
    where (_analysis_types is null or s.analysis_type = any(_analysis_types))
      and (_entity_id is null or s.entity_id = _entity_id)
      and (_from is null or s.generated_at >= _from)
      and (_to is null or s.generated_at < _to)
      and (_include_failed or s.report_state in ('available', 'limited'))
      and (_confidence is null or s.confidence = _confidence)
      and (_freshness is null or s.freshness = _freshness)
      and (
        _search is null or length(btrim(_search)) = 0
        or concat_ws(' ', s.title, s.analysis_type, s.summary, s.entity_name,
                     s.record_reference, s.subject_name)
           ilike '%' || btrim(_search) || '%'
      )
  ),
  totals as (
    select
      count(*) as total_count,
      count(*) filter (where generated_at >= now() - interval '7 days') as recent_7d,
      count(*) filter (where freshness = 'outdated') as outdated_count,
      count(*) filter (where limited_evidence) as limited_count,
      coalesce(jsonb_object_agg(module, n) filter (where module is not null), '{}'::jsonb) as module_counts
    from (
      select generated_at, freshness, limited_evidence, module,
             count(*) over (partition by module) as n
      from filtered
    ) z
  )
  select
    f.id, f.source, f.module, f.analysis_type, f.title, f.summary,
    f.entity_id, f.entity_name, f.record_id, f.record_reference, f.subject_name,
    f.period_key, f.generated_at, f.generated_by, f.confidence, f.report_state,
    f.freshness, f.limited_evidence, f.flagged, f.feedback, f.review_status, f.version_key,
    t.total_count, t.recent_7d, t.outdated_count, t.limited_count, t.module_counts
  from filtered f cross join totals t
  order by f.generated_at desc nulls last, f.id
  limit greatest(coalesce(_limit, 25), 1)
  offset greatest(coalesce(_offset, 0), 0);
$function$;
-- Applicants see the steps, not the officers' names or internal remarks (owner decision).
CREATE OR REPLACE FUNCTION public.get_application_actions(_application_id uuid)
 RETURNS TABLE(id uuid, application_id uuid, action text, comments text, actor_id uuid, actor_email text, actor_name text, created_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_is_internal boolean;
  v_owner uuid;
BEGIN
 IF NOT public.application_within_responsibility(auth.uid(),_application_id) THEN RAISE EXCEPTION 'Application is outside your responsibility.' USING ERRCODE='42501'; END IF;
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHORIZED' USING ERRCODE = 'insufficient_privilege';
  END IF;

  v_is_internal := public.has_role(v_uid, 'super_admin'::app_role)
                OR public.has_role(v_uid, 'admin'::app_role)
                OR public.has_role(v_uid, 'supervisor'::app_role)
                OR public.has_role(v_uid, 'licensing_officer'::app_role)
                OR public.has_role(v_uid, 'analyst'::app_role);

  SELECT a.applicant_id INTO v_owner
  FROM public.applications a
  WHERE a.id = _application_id;

  IF v_owner IS NULL THEN
    RETURN;
  END IF;
  IF NOT v_is_internal AND v_owner <> v_uid THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = 'insufficient_privilege';
  END IF;

  RETURN QUERY
  SELECT
    aa.id,
    aa.application_id,
    aa.action,
    CASE WHEN v_is_internal OR aa.actor_id=v_uid OR aa.action IN ('return_for_correction','send_back','request_resubmission') THEN aa.comments END,
    CASE WHEN v_is_internal OR aa.actor_id=v_uid THEN aa.actor_id END,
    CASE WHEN v_is_internal OR aa.actor_id=v_uid THEN COALESCE(p.email, pl.email) END AS actor_email,
    CASE WHEN v_is_internal OR aa.actor_id=v_uid THEN COALESCE(p.full_name, pl.full_name) ELSE 'Regulator' END AS actor_name,
    aa.created_at
  FROM public.approval_actions aa
  LEFT JOIN public.profiles          p  ON p.id  = aa.actor_id
  LEFT JOIN public.pre_license_users pl ON pl.id = aa.actor_id
  WHERE aa.application_id = _application_id
  ORDER BY aa.created_at ASC;
END;
$function$;
