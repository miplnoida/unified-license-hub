from cfg4 import *
from peek import settle
import o1,api
AS=sql("select id from fp_assessments order by created_at desc limit 1"); AP=o1.APP[6]
async def main(b):
    if sql(f"select status from fp_assessments where id='{AS}'")=="awaiting_committee":
        _,p=await login(b,"fp-sup"); m=p.locator("main"); await p.goto(BASE+"/fpa/determinations"); await settle(p); await m.get_by_role("button",name="New Determination").click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible()
        for l,o in (("Individual *","Helena"),("Assessment *","waiting|Initial"),("Outcome *","^Approved|^Fit")):
            await d.get_by_role("combobox",name=l).click(); print(l,await p.get_by_role("option").all_inner_texts()); await p.get_by_role("option",name=re.compile(o,re.I)).first.click(); await p.wait_for_timeout(900)
        await d.get_by_placeholder(re.compile("basis for this")).fill("ok"); print("short reason allowed:",await d.get_by_role("button",name="Record Determination").is_enabled())
        await d.get_by_placeholder(re.compile("basis for this")).fill("Committee approved; searches and qualifications reviewed."); await shot(p,"T04-04-A-determination"); await d.get_by_role("button",name="Record Determination").click(); await p.wait_for_timeout(3000); print(await toasts(p))
    print(sql(f"select a.status,d.outcome,p.email from fp_assessments a join fp_determinations d on d.assessment_id=a.id join profiles p on p.id=d.determined_by where a.id='{AS}'")); print("changing the recorded determination:",api.rest("fp-sup","PATCH",f"/rest/v1/fp_determinations?assessment_id=eq.{AS}",{"outcome":"rejected"},"return=representation")[:2])
    _,f=await login(b,"app"); await o1.opena(f,6); n=f.locator("main"); t=(await n.inner_text()).replace("\n"," | "); [print("..",t[max(0,x.start()-80):x.start()+260]) for x in list(re.finditer("Fit & Proper|Fit and Proper",t))[:3]]; await shot(f,"T04-04-A-gate-clear")
    _,o=await login(b,"A"); 
    print("officer tries the final decision:",api.rest("A","POST","/functions/v1/perform-workflow-action",{"application_id":AP,"instance_id":sql(f"select id from workflow_instances where entity_id='{AP}' order by created_at desc limit 1"),"step_id":sql(f"select current_step_id from workflow_instances where entity_id='{AP}' order by created_at desc limit 1"),"action_type":"approve","comments":"Attempt"})[0:2])
    await o1.act(f,6,"Approve","Fit and proper check passed and officer recommendation accepted.","T04-04-A-final-approved")
    print(sql(f"select a.status,l.license_number,l.status from applications a left join licenses l on l.application_id=a.id where a.id='{AP}'"))
run(main)
