from ex import *
import ex
E=ex.setexam("exam_c"); eid=E.split("/")[-1]
F=open("finding_c.txt").read().strip(); fid=F.split("/")[-1]
async def main(b):
    _,ex1=await login(b,"ex1"); _,ps1=await login(b,"ps1"); _,inst2=await login(b,"inst2"); _,oos=await login(b,"oos")
    print("closed: ex1 adds request:",(await api(ex1,"POST","/rest/v1/examination_data_requests",{"examination_id":eid,"title":"Late request after closure","item_no":9}))[1][:120])
    print("closed: ex1 edits exit meeting:",(await api(ex1,"PATCH",f"/rest/v1/examination_exit_meetings?examination_id=eq.{eid}",{"location":"Changed after closure"}))[:2])
    print("closed: ex1 reopens:",(await api(ex1,"POST","/rest/v1/rpc/examination_transition_stage",{"_examination_id":eid,"_to_stage":"remediation"}))[1][:100])
    p=await show(ps1,E,"Overview",400)
    p=await show(ps1,E,"Documents & reports",500)
    await ps1.goto(BASE+F,wait_until="domcontentloaded"); await expect(ps1.locator("main")).to_contain_text("SF-PRU-2026-00001"); print("ps1 finding:",(await ps1.locator("main").inner_text()).replace("\n"," | ")[:330])
    await ps1.goto(BASE+"/supervision/examinations",wait_until="domcontentloaded"); await expect(ps1.locator("main")).to_contain_text("EXM-2026-00003"); 
    row=ps1.locator("tr",has_text="EXM-2026-00003"); print("list row:",(await row.first.inner_text()).replace("\n"," | ") if await row.count() else "no row")
    print("oos exam:",(await api(oos,"GET",f"/rest/v1/examinations?select=reference&id=eq.{eid}"))[1][:50],"| reports:",(await api(oos,"GET",f"/rest/v1/examination_reports?select=id&examination_id=eq.{eid}"))[1][:50])
    print("inst2 issued reports:",(await api(inst2,"GET",f"/rest/v1/examination_reports?select=report_type,status,title&examination_id=eq.{eid}"))[1][:300])
    print("inst2 finding:",(await api(inst2,"GET",f"/rest/v1/supervisory_finding?select=reference&id=eq.{fid}"))[1][:80])
asyncio.run(run(main))
