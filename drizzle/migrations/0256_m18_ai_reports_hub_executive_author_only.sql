-- Executive briefings are private to their author in the AI reports hub as well (review finding).
-- Rollback: .lovable/reviews/reports/module18/0256_rollback.sql
CREATE OR REPLACE FUNCTION public.supervisory_ai_report_detail(_id uuid)
 RETURNS TABLE(id uuid, module text, analysis_type text, title text, scope text, scope_id uuid, entity_id uuid, object_type text, object_id uuid, source_modules text[], source_records jsonb, citations jsonb, period_key text, provider_state text, model text, input_fingerprint text, feedback text, generated_at timestamp with time zone, generated_by uuid, explanation text, recommendation text, payload jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select
    i.id, i.module, i.analysis_type, i.title, i.scope, i.scope_id, i.entity_id,
    i.object_type, i.object_id, i.source_modules, i.source_records, i.citations,
    i.period_key, i.provider_state, i.model, i.input_fingerprint, i.feedback,
    i.generated_at, i.generated_by, i.explanation, i.recommendation,
    coalesce(i.payload, '{}'::jsonb)
  from public.ai_insights i
  where i.id = _id
    and public.can_view_advisory_ai(i.module, i.source_modules)
      and (i.module is distinct from 'executive' or i.generated_by = auth.uid() or public.is_super_admin(auth.uid()))
  limit 1;
$function$;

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
        and public.can_read_application(auth.uid(), aa.application_id)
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

