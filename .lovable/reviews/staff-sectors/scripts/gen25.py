exec(open("/tmp/ss/m/gen.py").read().split('out.append(open("/tmp/ss/m/head.sql")')[0])
out=["-- Sector responsibilities decide supervisory plans, matters, interventions, examinations and their findings. Other case\n-- records stop at the regulator only, so an officer keeps the supervision, conduct, enforcement and return access held today."];before=[]
def patch(sig,*subs):
    d=fdef(sig); before.append(d+";"); n=d
    for a,b,c in subs: assert n.count(a)==c,(sig,a,n.count(a)); n=n.replace(a,b)
    out.append(n+";")
patch("module_entity_ids(uuid,text[],uuid)",(" narrowed:=EXISTS("," narrowed:='by_sector'=ANY(_modules) AND EXISTS(",1))
patch("supervision_modules(text)",("'conduct_alerts','conduct_investigations']","'conduct_alerts','conduct_investigations','by_sector']",1),("ARRAY['prudential_supervision','inspection_management']","ARRAY['prudential_supervision','inspection_management','by_sector']",1))
patch("supervision_write_guard()",("   mods:=public.supervision_modules(dom)||CASE WHEN TG_TABLE_NAME='examinations' THEN '{}'::text[] ELSE ARRAY['enforcement_management','returns_management','market_conduct','complaint_management'] END;","   mods:=CASE WHEN TG_TABLE_NAME='examinations' THEN public.supervision_modules(dom) ELSE ARRAY['prudential_supervision','inspection_management','enforcement_management','returns_management','market_conduct','complaint_management'] END;",1))
out.append("""DROP POLICY case_regulator_boundary ON public.examinations;
CREATE POLICY case_regulator_boundary ON public.examinations AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR entity_id IS NULL
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),public.supervision_modules('CONDUCT')))::uuid[]))
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) NOT IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),public.supervision_modules('PRUDENTIAL')))::uuid[])));""")
R="/dev-server/.lovable/reviews/staff-sectors/"
open(R+"25-sector-limit-for-plans.sql","w").write("\n\n".join(out)); open(R+"25-before.sql","w").write("\n\n".join(before))
