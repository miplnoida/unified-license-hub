-- Sector responsibilities decide supervisory plans, matters, interventions, examinations and their findings. Other case
-- records stop at the regulator only, so an officer keeps the supervision, conduct, enforcement and return access held today.

CREATE OR REPLACE FUNCTION public.module_entity_ids(_user uuid, _modules text[], _only uuid DEFAULT NULL::uuid)
 RETURNS uuid[]
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE regs uuid[]; fns uuid[]; narrowed boolean; ids uuid[];
BEGIN
 IF _user IS NULL THEN RETURN '{}'; END IF;
 SELECT COALESCE(array_agg(id),'{}') INTO fns FROM public.regulatory_functions WHERE module_key=ANY(_modules);
 narrowed:='by_sector'=ANY(_modules) AND EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=ANY(fns)) AND public.staff_portfolio_started(p));
 IF narrowed THEN
  SELECT COALESCE(array_agg(DISTINCT p.regulator_id),'{}') INTO regs FROM public.staff_portfolios p WHERE p.user_id=_user AND p.status='active' AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now())
     AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=ANY(fns));
 ELSE regs:=public.module_staff_regulators(_user,_modules); END IF;
 SELECT COALESCE(array_agg(DISTINCT z.id),'{}') INTO ids FROM (
  SELECT e.id FROM (
    SELECT l.id,s.regulator_id r FROM public.licensees l JOIN public.sectors s ON s.id=l.sector_id WHERE (_only IS NULL OR l.id=_only)
    UNION SELECT a.entity_id,a.regulator_id FROM public.entity_supervision_assignments a WHERE (_only IS NULL OR a.entity_id=_only) AND lower(COALESCE(a.status,'active')) IN ('active','current','primary')
       AND (a.effective_from IS NULL OR a.effective_from::date<=CURRENT_DATE) AND (a.effective_to IS NULL OR a.effective_to::date>=CURRENT_DATE)
    UNION SELECT o.entity_id,d.regulator_id FROM public.entity_reporting_obligations o JOIN public.return_definitions d ON d.id=o.return_definition_id WHERE (_only IS NULL OR o.entity_id=_only)
    UNION SELECT x.entity_id,COALESCE(l.regulator_id,ap.regulator_id,CASE WHEN l.application_id IS NOT NULL THEN (public.application_responsibility_scope(l.application_id)).regulator_id END)
       FROM (SELECT el.entity_id,el.license_id FROM public.entity_licenses el UNION SELECT q.id,q.license_id FROM public.licensees q WHERE q.license_id IS NOT NULL) x
       JOIN public.licenses l ON l.id=x.license_id LEFT JOIN public.applications ap ON ap.id=l.application_id WHERE (_only IS NULL OR x.entity_id=_only)
   ) e JOIN public.licensees n ON n.id=e.id
   WHERE e.r=ANY(regs) AND (NOT narrowed OR EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND p.status='active' AND p.regulator_id=e.r AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now())
       AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=ANY(fns))
       AND (p.coverage_mode='all' OR EXISTS(SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id=p.id AND s.ended_at IS NULL AND COALESCE(s.effective_from,p.effective_from)<=now() AND (COALESCE(s.effective_to,p.effective_to) IS NULL OR COALESCE(s.effective_to,p.effective_to)>now())
             AND ((s.scope_kind='sector' AND s.sector_id=n.sector_id) OR (s.scope_kind='sub_sector' AND s.sub_sector_id=n.sub_sector_id) OR (s.scope_kind='entity' AND s.entity_id=n.id))))))
  UNION SELECT a.entity_id FROM public.entity_supervision_assignments a WHERE (_only IS NULL OR a.entity_id=_only) AND a.status='active' AND a.effective_from<=now() AND (a.effective_to IS NULL OR a.effective_to>now())
     AND _user IN (a.lead_supervisor_user_id,a.alternate_supervisor_user_id,a.supervisor_id) AND (a.regulatory_function_id IS NULL OR a.regulatory_function_id=ANY(fns))
  UNION SELECT l.id FROM public.licensees l WHERE (_only IS NULL OR l.id=_only) AND _user IN (l.lead_regulator_id,l.regulator_officer_id,l.alternate_regulator_id)
  UNION SELECT p.licensee_id FROM public.profiles p WHERE p.id=_user
  UNION SELECT m.licensee_id FROM public.ppoc_entity_mappings m WHERE m.ppoc_user_id=_user AND m.is_active
  UNION SELECT m.entity_id FROM public.entity_user_memberships m WHERE m.user_id=_user AND public.entity_membership_current(m.status,m.effective_from,m.effective_to)
  UNION SELECT u.entity_id FROM public.entity_user_access u WHERE u.user_id=_user AND public.entity_link_current(u.is_active,u.start_date,u.end_date)
 ) z WHERE z.id IS NOT NULL AND (_only IS NULL OR z.id=_only);
 RETURN ids;
END $function$;

CREATE OR REPLACE FUNCTION public.supervision_modules(_domain text)
 RETURNS text[]
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
 SELECT CASE WHEN upper(COALESCE(_domain,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') THEN ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations','by_sector']
             ELSE ARRAY['prudential_supervision','inspection_management','by_sector'] END $function$;

CREATE OR REPLACE FUNCTION public.supervision_write_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE u uuid:=auth.uid(); r jsonb; p public.supervisory_plan; ok boolean; dom text; ent uuid; mods text[];
BEGIN
 r:=to_jsonb(CASE WHEN TG_OP='INSERT' THEN NEW ELSE OLD END);
 IF u IS NOT NULL AND NOT public.case_scope_open(u) THEN
  IF TG_TABLE_NAME IN ('supervisory_plan_item','supervisory_plan_change','supervisory_plan_assessment') THEN
   SELECT * INTO p FROM public.supervisory_plan WHERE id=(r->>'plan_id')::uuid; r:=to_jsonb(p);
  ELSIF TG_TABLE_NAME='supervisory_intervention' THEN r:=r||jsonb_build_object('entity_ids',CASE WHEN r->>'licensee_id' IS NULL THEN '[]'::jsonb ELSE jsonb_build_array(r->>'licensee_id') END,'created_by',r->>'proposed_by'); END IF;
  dom:=COALESCE(r->>'domain_code','PRUDENTIAL'); ent:=(r->>'entity_id')::uuid;
  IF r ? 'entity_ids' THEN
   -- A new record naming no institution, sector or regulator takes the author's regulator when there is exactly one.
   IF TG_OP='INSERT' AND TG_TABLE_NAME IN ('supervisory_plan','supervisory_attention','supervisory_intervention') THEN
    IF NEW.regulator_id IS NULL AND NEW.sector_id IS NULL AND COALESCE(jsonb_array_length(NULLIF(r->'entity_ids','null'::jsonb)),0)=0 AND upper(dom) NOT IN ('AML_CFT','AML')
       AND cardinality(public.module_staff_regulators(u,public.supervision_modules(dom)))=1 THEN
     NEW.regulator_id:=(public.module_staff_regulators(u,public.supervision_modules(dom)))[1]; r:=r||jsonb_build_object('regulator_id',NEW.regulator_id);
    END IF;
   END IF;
   ok:=public.supervision_record_in_scope(u,ARRAY(SELECT x::uuid FROM jsonb_array_elements_text(COALESCE(NULLIF(r->'entity_ids','null'::jsonb),'[]'::jsonb)) x),(r->>'regulator_id')::uuid,(r->>'sector_id')::uuid,dom)
     OR (r->>'regulator_id' IS NULL AND COALESCE(jsonb_array_length(NULLIF(r->'entity_ids','null'::jsonb)),0)=0 AND u::text IN (r->>'created_by',r->>'lead_officer_id',r->>'owner_id'));
  ELSIF ent IS NULL THEN ok:=true;
  ELSE
   mods:=CASE WHEN TG_TABLE_NAME='examinations' THEN public.supervision_modules(dom) ELSE ARRAY['prudential_supervision','inspection_management','enforcement_management','returns_management','market_conduct','complaint_management'] END;
   ok:=(r ? 'domain_code' AND upper(dom) IN ('AML_CFT','AML')) OR public.module_entity_in_scope(u,ent,mods) OR public.supervision_entity_in_scope(u,ent,CASE WHEN upper(dom) IN ('AML_CFT','AML') THEN 'PRUDENTIAL' ELSE dom END)
     OR (TG_TABLE_NAME='enforcement_actions' AND (public.module_entity_in_scope(u,ent,ARRAY['enforcement_management']) OR u::text IN (r->>'referred_by',r->>'opened_by',r->>'assigned_to')));
  END IF;
  IF NOT COALESCE(ok,false) THEN RAISE EXCEPTION 'not_authorized: this record is outside your regulator or responsibilities' USING ERRCODE='42501'; END IF;
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END $function$;

DROP POLICY case_regulator_boundary ON public.examinations;
CREATE POLICY case_regulator_boundary ON public.examinations AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR entity_id IS NULL
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),public.supervision_modules('CONDUCT')))::uuid[]))
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),public.supervision_modules('PRUDENTIAL')))::uuid[])));