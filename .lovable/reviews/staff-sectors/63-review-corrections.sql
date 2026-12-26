-- Corrections from the independent review: a moved supervision record is checked at both ends, AML/CFT plans keep their officer list,
-- and signed-out callers can no longer ask which regulators a member of staff covers.
CREATE OR REPLACE FUNCTION public.supervision_write_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE u uuid:=auth.uid(); r jsonb; p public.supervisory_plan; ok boolean; dom text; ent uuid; mods text[]; vers jsonb[];
BEGIN
 vers:=ARRAY[to_jsonb(CASE WHEN TG_OP='INSERT' THEN NEW ELSE OLD END)];
 -- A change that moves a record must be allowed where it was and where it goes.
 IF TG_OP='UPDATE' AND EXISTS(SELECT 1 FROM unnest(ARRAY['entity_id','entity_ids','licensee_id','regulator_id','sector_id','domain_code','plan_id']) f WHERE to_jsonb(NEW)->f IS DISTINCT FROM to_jsonb(OLD)->f) THEN vers:=vers||to_jsonb(NEW); END IF;
 IF u IS NOT NULL AND NOT public.case_scope_open(u) THEN
 FOREACH r IN ARRAY vers LOOP ok:=NULL;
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
 END LOOP;
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END $function$;

CREATE OR REPLACE FUNCTION public.supervisory_plan_eligible_officers(_entity_id uuid)
 RETURNS TABLE(user_id uuid, full_name text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT p.id, COALESCE(p.full_name, p.email)
    FROM public.profiles p
   WHERE public.supervisory_entity_scope_permits(auth.uid(), _entity_id)
     AND (_entity_id IS NULL OR public.supervision_entity_in_scope(auth.uid(), _entity_id, 'PRUDENTIAL')
          -- AML/CFT plans keep the list they have always had.
          OR EXISTS (SELECT 1 FROM public.supervisory_plan x WHERE upper(x.domain_code) IN ('AML_CFT','AML') AND _entity_id = ANY(x.entity_ids)))
     AND public.has_any_permission(auth.uid(), ARRAY['supervisory_spine.view','prudential_supervision.view'])
     AND NOT public.is_super_admin(p.id)
     AND public.supervisory_plan_officer_eligible(p.id, _entity_id)
   ORDER BY 2;
$function$;

ALTER POLICY case_regulator_boundary ON public.prudential_escalations TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_actions TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_alerts TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_clusters TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_emerging_risk_records TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_findings TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_interviews TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_investigations TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_monitoring_results TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_post_closure_monitoring TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_priority_scores TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_signals TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_supervision_annotations TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_ai_insights TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_evidence TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_intelligence_reports TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_reporting_adopted_narratives TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_cluster_history TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_cluster_members TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_cluster_metrics TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_signal_alert_links TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_signal_events TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_signal_evidence TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_signal_history TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_signal_sources TO authenticated;
ALTER POLICY case_regulator_boundary ON public.conduct_investigation_closures TO authenticated;
ALTER POLICY case_regulator_boundary ON public.prudential_actions TO authenticated;
ALTER POLICY case_regulator_boundary ON public.prudential_assessments TO authenticated;
ALTER POLICY case_regulator_boundary ON public.prudential_ewi_alerts TO authenticated;
ALTER POLICY case_regulator_boundary ON public.prudential_risk_of_record TO authenticated;
ALTER POLICY case_regulator_boundary ON public.prudential_stress_events TO authenticated;
ALTER POLICY case_regulator_boundary ON public.prudential_stress_scenario_runs TO authenticated;
ALTER POLICY case_regulator_boundary ON public.prudential_detection_runs TO authenticated;
ALTER POLICY case_regulator_boundary ON public.return_threshold_breaches TO authenticated;
ALTER POLICY case_regulator_boundary ON public.return_threshold_breach_acknowledgements TO authenticated;
ALTER POLICY case_regulator_boundary ON public.prudential_assessment_component_ratings TO authenticated;
ALTER POLICY case_regulator_boundary ON public.prudential_assessment_contributors TO authenticated;
ALTER POLICY case_regulator_boundary ON public.prudential_action_events TO authenticated;
ALTER POLICY case_regulator_boundary ON public.enforcement_actions TO authenticated;
ALTER POLICY case_regulator_boundary ON public.prudential_action_reminders TO authenticated;
ALTER POLICY case_regulator_boundary ON public.prudential_action_responses TO authenticated;
ALTER POLICY case_regulator_boundary ON public.resilience_arrangements TO authenticated;
ALTER POLICY case_regulator_boundary ON public.resilience_incidents TO authenticated;
ALTER POLICY case_regulator_boundary ON public.inspections TO authenticated;
ALTER POLICY case_regulator_boundary ON public.supervisory_assessment TO authenticated;
ALTER POLICY case_regulator_boundary ON public.supervisory_consequence_decision TO authenticated;
ALTER POLICY case_regulator_boundary ON public.supervisory_finding TO authenticated;
ALTER POLICY case_regulator_boundary ON public.supervisory_outcome_evaluation TO authenticated;
ALTER POLICY case_regulator_boundary ON public.supervisory_reassessment_requirement TO authenticated;
ALTER POLICY case_regulator_boundary ON public.supervisory_remediation_action TO authenticated;
ALTER POLICY case_regulator_boundary ON public.supervisory_signal TO authenticated;
ALTER POLICY case_regulator_boundary ON public.supervisory_signal_review TO authenticated;
ALTER POLICY case_regulator_boundary ON public.entity_risk_state TO authenticated;
ALTER POLICY case_regulator_boundary ON public.entity_risk_state_movement TO authenticated;
ALTER POLICY case_regulator_boundary ON public.supervisory_plan TO authenticated;
ALTER POLICY case_regulator_boundary ON public.supervisory_attention TO authenticated;
ALTER POLICY case_regulator_boundary ON public.supervisory_intervention TO authenticated;
ALTER POLICY case_regulator_boundary ON public.supervisory_plan_assessment TO authenticated;
ALTER POLICY case_regulator_boundary ON public.supervisory_attention_origin TO authenticated;
ALTER POLICY case_regulator_boundary ON public.examinations TO authenticated;
REVOKE EXECUTE ON FUNCTION public.case_scope_open(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.case_scope_open(uuid) TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.module_entity_ids(uuid,text[],uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.module_entity_ids(uuid,text[],uuid) TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.module_entity_in_scope(uuid,uuid,text[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.module_entity_in_scope(uuid,uuid,text[]) TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.module_staff_regulators(uuid,text[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.module_staff_regulators(uuid,text[]) TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.supervision_entity_in_scope(uuid,uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervision_entity_in_scope(uuid,uuid,text) TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.supervision_record_in_scope(uuid,uuid[],uuid,uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.supervision_record_in_scope(uuid,uuid[],uuid,uuid,text) TO authenticated, service_role;
