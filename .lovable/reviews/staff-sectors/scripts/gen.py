import subprocess,re
def q(s): 
    r=subprocess.run(["psql","-At","-v","ON_ERROR_STOP=1","-c",s],capture_output=True,text=True); assert r.returncode==0,r.stderr; return r.stdout.rstrip("\n")
def fdef(sig): return q(f"select pg_get_functiondef('public.{sig}'::regprocedure)").strip()
out=[];before=[]
out.append(open("/tmp/ss/m/head.sql").read())
def patch(sig,*subs):
    d=fdef(sig); before.append(d+";"); n=d
    for a,b,c in subs:
        assert n.count(a)==c,(sig,a,n.count(a)); n=n.replace(a,b)
    out.append(n+";")
def va(u,m,e): # explicit "all institutions" right, inside the person's own regulators
    a=f"public.has_permission({u}, '{m}', 'view_all_entities')"; return a,f"({a} AND ({e} IS NULL OR public.module_entity_in_scope({u}, {e}, ARRAY['{m}'])))"
a,b=va("_user_id","inspection_management","_entity_id"); patch("can_read_inspection(uuid,uuid)",(a,b,1))
a,b=va("_user_id","enforcement_management","_entity_id"); patch("can_read_enforcement(uuid,uuid)",(a,b,1))
a="public.has_permission(_user,'prudential_supervision','view_all_entities')"; b=f"({a} AND (_entity_id IS NULL OR public.module_entity_in_scope(_user,_entity_id,ARRAY['prudential_supervision'])))"
patch("can_read_prudential_entity(uuid,uuid)",(a,b,1)); patch("prudential_risk_of_record_can_read(uuid,uuid)",(a,b,1))
patch("prudential_visible_entities(uuid)",("""        public.is_super_admin(_user)
        OR public.has_permission(_user, 'prudential_supervision', 'view_all_entities')
      ) AS view_all,""","""        public.is_super_admin(_user)
      ) AS view_all,
      CASE WHEN _user IS NOT NULL AND public.has_permission(_user, 'prudential_supervision', 'view_all_entities')
           THEN public.module_entity_ids(_user, ARRAY['prudential_supervision']) END AS all_ids,""",1),("       f.view_all\n","       f.view_all\n       OR l.id = ANY (f.all_ids)\n",1))
patch("prudential_dashboard_metrics()",("SELECT l.id FROM public.licensees l WHERE public.can_read_prudential_entity(_uid, l.id)","""SELECT l.id FROM public.licensees l
       WHERE CASE WHEN public.is_super_admin(_uid) THEN true
                  WHEN public.has_permission(_uid, 'prudential_supervision', 'view_all_entities')
                    THEN l.id = ANY ((SELECT public.module_entity_ids(_uid, ARRAY['prudential_supervision']))::uuid[])
                  ELSE public.can_read_prudential_entity(_uid, l.id) END""",1))
a="public.has_permission(_user, 'prudential_supervision', 'view_all_entities')"
patch("can_read_financial_group(uuid,uuid)",(f"      OR {a}\n",f"""      OR ({a}
          AND NOT EXISTS (SELECT 1 FROM public.financial_group_members x WHERE x.group_id = _group_id)
          AND NOT EXISTS (SELECT 1 FROM public.financial_groups h WHERE h.id = _group_id AND h.holding_entity_id IS NOT NULL))
""",1))
a="public.has_permission(_user_id, 'returns_management', 'view_all_entities')"
patch("can_read_return_filed_row(uuid,uuid,uuid,uuid,uuid)",(f"IF {a} THEN RETURN true; END IF;",f"IF {a} AND (lic IS NULL OR public.module_entity_in_scope(_user_id,lic,ARRAY['returns_management'])) THEN RETURN true; END IF;",1),
 ("IF public.has_scoped_permission(_user_id, 'returns_management', 'view', lic, s_id, _created_by) THEN","IF public.has_scoped_permission(_user_id, 'returns_management', 'view', lic, s_id, _created_by) AND public.module_entity_in_scope(_user_id,lic,ARRAY['returns_management']) THEN",1))
patch("can_read_return_filed(uuid,uuid)",(f"  IF {a} THEN RETURN true; END IF;\n","",1))
patch("can_view_entity_returns(uuid,uuid)",(a,f"({a} AND public.module_entity_in_scope(_user_id,_licensee_id,ARRAY['returns_management']))",1))
patch("can_view_entity_returns(uuid,uuid,text,text)",(a,f"({a} AND public.module_entity_in_scope(_user_id,_licensee_id,ARRAY['returns_management']))",1))
patch("can_read_examination_in_domain(uuid,uuid,text)",("""     AND (
       public.is_super_admin(_user_id)""","""     AND (_entity_id IS NULL OR public.supervision_entity_in_scope(_user_id, _entity_id, _domain_code))
     AND (
       public.is_super_admin(_user_id)""",1))
patch("examination_child_read_allowed(uuid,uuid)",("""  SELECT NOT public.examination_is_prudential(_examination_id)
      OR""","""  SELECT (NOT public.examination_is_prudential(_examination_id)
          AND EXISTS (SELECT 1 FROM public.examinations x WHERE x.id = _examination_id AND public.supervision_entity_in_scope(_uid, x.entity_id, x.domain_code)))
      OR""",1))
patch("examination_child_write_allowed(uuid,uuid)",("""  SELECT NOT public.examination_is_prudential(_examination_id)
      OR (""","""  SELECT (NOT public.examination_is_prudential(_examination_id)
          AND EXISTS (SELECT 1 FROM public.examinations x WHERE x.id = _examination_id AND public.supervision_entity_in_scope(_uid, x.entity_id, x.domain_code)))
      OR (""",1),("AND public.can_read_examination(_uid, e.entity_id)","AND public.can_read_examination_in_domain(_uid, e.entity_id, e.domain_code)",1))
patch("can_read_examination_linked_action(uuid,text,uuid)",("public.can_read_examination(_user, e.entity_id)","public.can_read_examination(_user, e.entity_id) AND public.supervision_entity_in_scope(_user, e.entity_id, e.domain_code)",1))
patch("supervisory_finding_entity_scope_allows(uuid,uuid,text)",("""  SELECT upper(coalesce(_domain_code, 'PRUDENTIAL')) IN ('AML_CFT','AML','MARKET_CONDUCT','CONDUCT')
""","""  SELECT upper(coalesce(_domain_code, 'PRUDENTIAL')) IN ('AML_CFT','AML')
      OR (upper(coalesce(_domain_code, 'PRUDENTIAL')) IN ('MARKET_CONDUCT','CONDUCT') AND public.supervision_entity_in_scope(_uid, _entity_id, _domain_code))
""",1),("OR public.can_read_examination(_uid, _entity_id)","OR (public.can_read_examination(_uid, _entity_id) AND public.supervision_entity_in_scope(_uid, _entity_id, _domain_code))",1))
patch("supervisory_plan_scope_permits(uuid,uuid[],uuid)",("""      OR public.has_permission(_uid, 'supervisory_spine', 'view_all_entities')
      OR public.has_permission(_uid, 'prudential_supervision', 'view_all_entities')
""","""      OR ((public.has_permission(_uid, 'supervisory_spine', 'view_all_entities')
           OR public.has_permission(_uid, 'prudential_supervision', 'view_all_entities'))
          AND public.supervision_record_in_scope(_uid, _entity_ids, _regulator_id, NULL, 'PRUDENTIAL'))
""",1))
d=fdef("e360_section_in_scope(uuid,uuid,text)"); before.append(d+";"); n=d.replace("public.has_permission(_user,CASE","public.module_entity_in_scope(_user,_entity,ARRAY[CASE").replace("ELSE 'none' END,'view_all_entities')","ELSE 'none' END])"); assert n!=d and "view_all_entities" not in n; out.append(n+";")
d=fdef("regulatory_scope_allows(uuid,text,text,uuid,uuid,uuid,uuid,uuid,uuid)"); out.append("-- AML/CFT examinations keep the earlier rule (certification freeze).\n"+d.replace("public.regulatory_scope_allows(","public.regulatory_scope_allows_unbounded(",1)+";\nREVOKE ALL ON FUNCTION public.regulatory_scope_allows_unbounded(uuid,text,text,uuid,uuid,uuid,uuid,uuid,uuid) FROM PUBLIC,anon,authenticated;")
patch("examination_action_allowed(uuid,uuid,text,boolean)",("DECLARE v_entity uuid;","DECLARE v_entity uuid; v_aml boolean;",1),("SELECT entity_id INTO v_entity","SELECT entity_id, upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') INTO v_entity, v_aml",1),("""     AND NOT public.regulatory_scope_allows(_user_id,'inspection_management',_action,
                                            NULL,NULL,NULL,v_entity,NULL) THEN""","""     AND NOT (CASE WHEN v_aml
           THEN public.regulatory_scope_allows_unbounded(_user_id,'inspection_management',_action,NULL,NULL,NULL,v_entity,NULL,NULL)
           ELSE public.regulatory_scope_allows(_user_id,'inspection_management',_action,NULL,NULL,NULL,v_entity,NULL) END) THEN""",1))
patch("supervisory_intervention_execution_capabilities(uuid)",("""  IF _iv.licensee_id IS NOT NULL THEN
""","""  IF NOT public.supervision_record_in_scope(_uid, CASE WHEN _iv.licensee_id IS NULL THEN '{}'::uuid[] ELSE ARRAY[_iv.licensee_id] END, _iv.regulator_id, _iv.sector_id, _iv.domain_code) THEN
    RAISE EXCEPTION 'not_found: intervention' USING ERRCODE = '22023';
  END IF;
  IF _iv.licensee_id IS NOT NULL THEN
""",1))
patch("supervisory_plan_eligible_officers(uuid)",("   WHERE public.supervisory_entity_scope_permits(auth.uid(), _entity_id)\n","   WHERE public.supervisory_entity_scope_permits(auth.uid(), _entity_id)\n     AND (_entity_id IS NULL OR public.supervision_entity_in_scope(auth.uid(), _entity_id, 'PRUDENTIAL'))\n",1))
# "all" on a role never crosses regulators in the case modules
patch("regulatory_scope_allows(uuid,text,text,uuid,uuid,uuid,uuid,uuid,uuid)",("    COALESCE((g ->> 'all')::boolean, false)\n","""    (COALESCE((g ->> 'all')::boolean, false)
      AND (NOT public.module_follows_regulator(_module, _action)
           OR (_regulator_id IS NULL AND _entity_id IS NULL)
           OR (_entity_id IS NOT NULL AND public.module_entity_in_scope(_user_id, _entity_id, ARRAY[lower(_module)]))
           OR (_entity_id IS NULL AND _regulator_id = ANY (public.module_staff_regulators(_user_id, ARRAY[lower(_module)])))))
""",1))
MC=['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']; PR=['prudential_supervision']; IN=['inspection_management']; EN=['enforcement_management']
def ids(m): return "(SELECT public.module_entity_ids(auth.uid(),ARRAY["+",".join(f"'{x}'" for x in m)+"]))::uuid[]"
def regs(m): return "(SELECT public.module_staff_regulators(auth.uid(),ARRAY["+",".join(f"'{x}'" for x in m)+"]))::uuid[]"
OPEN="(SELECT public.case_scope_open(auth.uid()))"
def pol(t,ex,name="case_regulator_boundary"): out.append(f"CREATE POLICY {name} ON public.{t} AS RESTRICTIVE FOR ALL TO public\n USING ({OPEN} OR {ex});")
def ent(t,col,m,reg=False,own=""):
    null=f"({col} IS NULL AND (regulator_id IS NULL OR regulator_id=ANY({regs(m)})))" if reg else f"{col} IS NULL"
    pol(t,f"{null} OR {col}=ANY({ids(m)}){own}")
for t,c,r in [("conduct_actions","entity_id",0),("conduct_alerts","licensee_id",1),("conduct_clusters","licensee_id",1),("conduct_emerging_risk_records","licensee_id",0),("conduct_findings","entity_id",0),("conduct_interviews","licensee_id",0),("conduct_investigations","licensee_id",0),("conduct_monitoring_results","entity_id",0),("conduct_post_closure_monitoring","licensee_id",0),("conduct_priority_scores","licensee_id",0),("conduct_signals","licensee_id",1),("conduct_supervision_annotations","licensee_id",0),("conduct_ai_insights","entity_id",1),("conduct_evidence","entity_id",0)]: ent(t,c,MC,r)
out.append(f"CREATE POLICY case_regulator_boundary ON public.conduct_intelligence_reports AS RESTRICTIVE FOR ALL TO public\n USING ({OPEN} OR regulator_id IS NULL OR regulator_id=ANY({regs(MC)}));")
out.append(f"CREATE POLICY case_regulator_boundary ON public.conduct_reporting_adopted_narratives AS RESTRICTIVE FOR ALL TO public\n USING ({OPEN} OR regulator_id IS NULL OR regulator_id=ANY({regs(MC)}));")
def child(t,col,parent): pol(t,f"{col} IS NULL OR EXISTS(SELECT 1 FROM public.{parent} p WHERE p.id={t}.{col})")
for t in ("conduct_cluster_history","conduct_cluster_members","conduct_cluster_metrics"): child(t,"cluster_id","conduct_clusters")
for t in ("conduct_signal_alert_links","conduct_signal_events","conduct_signal_evidence","conduct_signal_history","conduct_signal_sources"): child(t,"signal_id","conduct_signals")
child("conduct_investigation_closures","investigation_id","conduct_investigations")
for t in ("prudential_actions","prudential_assessments","prudential_escalations","prudential_ewi_alerts","prudential_risk_of_record","prudential_stress_events","prudential_stress_scenario_runs","prudential_detection_runs"): ent(t,"entity_id",PR)
for t in ("return_threshold_breaches","return_threshold_breach_acknowledgements"): pol(t,f"entity_id IS NULL OR entity_id=ANY({ids(PR)}) OR entity_id=ANY({ids(['returns_management'])})")
for t in ("prudential_assessment_component_ratings","prudential_assessment_contributors"): child(t,"assessment_id","prudential_assessments")
for t in ("prudential_action_events","prudential_action_reminders","prudential_action_responses"): child(t,"action_id","prudential_actions")
for t in ("resilience_arrangements","resilience_incidents"): ent(t,"entity_id",['operational_resilience','prudential_supervision'])
ent("inspections","entity_id",IN)
ent("enforcement_actions","entity_id",EN,own=" OR auth.uid() IN (referred_by,opened_by,assigned_to)")
D="upper(COALESCE(domain_code,'PRUDENTIAL'))"; AML=f"{D} IN ('AML_CFT','AML')"; CO=f"{D} IN ('CONDUCT','MARKET_CONDUCT')"
SUP=['prudential_supervision','inspection_management']
def dom(t,name="case_regulator_boundary"): pol(t,f"{AML} OR entity_id IS NULL\n   OR ({CO} AND entity_id=ANY({ids(MC)})) OR (NOT {CO} AND entity_id=ANY({ids(SUP)}))",name)
for t in ("examinations","supervisory_assessment","supervisory_consequence_decision","supervisory_finding","supervisory_outcome_evaluation","supervisory_reassessment_requirement","supervisory_remediation_action","supervisory_signal","supervisory_signal_review","entity_risk_state","entity_risk_state_movement"): dom(t)
pol("supervisory_plan","public.supervision_record_in_scope(auth.uid(),entity_ids,regulator_id,sector_id,domain_code) OR (regulator_id IS NULL AND cardinality(entity_ids)=0 AND auth.uid() IN (created_by,lead_officer_id))")
pol("supervisory_attention","public.supervision_record_in_scope(auth.uid(),entity_ids,regulator_id,sector_id,domain_code) OR (regulator_id IS NULL AND cardinality(COALESCE(entity_ids,'{}'))=0 AND auth.uid() IN (created_by,owner_id))")
pol("supervisory_intervention","public.supervision_record_in_scope(auth.uid(),CASE WHEN licensee_id IS NULL THEN '{}'::uuid[] ELSE ARRAY[licensee_id] END,regulator_id,sector_id,domain_code) OR (regulator_id IS NULL AND licensee_id IS NULL AND auth.uid() IN (proposed_by,owner_id))")
child("supervisory_plan_assessment","plan_id","supervisory_plan"); child("supervisory_attention_origin","attention_id","supervisory_attention")
out.append(open("/tmp/ss/m/tail.sql").read())
open("/tmp/ss/m/0345.sql","w").write("\n\n".join(out)); open("/tmp/ss/m/21-before.sql","w").write("-- Definitions before the supervision boundary (rollback)\n"+"\n\n".join(before))
print(len("\n\n".join(out)))
