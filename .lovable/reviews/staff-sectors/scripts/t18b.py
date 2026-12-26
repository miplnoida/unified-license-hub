from cfg4 import *
from peek import settle
async def main(b):
    _,s=await login(b,"sup"); n=s.locator("main")
    for r in ("breached","within"):
        await s.goto(BASE+"/dashboard"); await settle(s); x=await n.inner_text(); i=x.find("Workflow SLA Overview"); print(x[i:i+140].replace("\n","|"))
        await n.get_by_text("Breached" if r=="breached" else "Within SLA",exact=True).first.click(); await s.wait_for_url(re.compile("workflowSla")); await settle(s); print(s.url); y=await n.inner_text(); print("records:",sorted(set(re.findall(r"APP-2026-\d+",y))),re.findall(r"Workflow SLA: [^\n]+",y),re.findall(r"[^\n]*(?:Showing|of \d+)[^\n]*",y)[:3]); await shot(s,"T18-01-C-drill-"+r)
    print(sql("select a.application_number,s.stage_name,s.state,s.due_at from sla_stage_instances s join applications a on a.id=s.entity_id where s.state<>'completed'"))
run(main)
