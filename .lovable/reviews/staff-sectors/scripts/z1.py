import sys; sys.argv=['x']
from q1 import *
import o1, f3
snap=lambda n: sql(f"select a.applicant_id,a.entity_id,a.regulator_id,a.workflow_id,a.data->>'sector_id',a.data->>'category_id',a.form_version_id,(select count(*) from payments where application_id=a.id),(select max(assessed_total) from fee_assessments where application_id=a.id),(select string_agg(version_id::text,',') from application_form_versions where application_id=a.id) from applications a where application_number='{APP[n]}'")
async def main(b):
    for w in ("sup","A","C","B","ro","other","struct"):
        c,p=await login(b,w); await openq(p); print(w,"queue:",sorted(set(await seen(p))),"| ended msg:", await p.get_by_text(re.compile("responsibility for this area of work has ended")).count(),"| denied:",await p.get_by_text("Access Denied").count()); await shot(p,"queue2-"+w); await c.close()
    c,p=await login(b,"sup"); s0=snap(5); await assign(p,5,"Avery","-first"); await assign(p,5,"Caleb","-reassigned"); print("only the officer changed:",s0==snap(5))
    c,p=await login(b,"C"); await o1.act(p,5,"Approve","Application complete; articles and registered name checked. Recommended for decision.","S15-C-approves-5")
    c,p=await login(b,"A"); await o1.act(p,3,"Approve","Development application checked against the filed articles. Recommended for decision.","S16-A-approves-3")
run(main)
