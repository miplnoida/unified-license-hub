import asyncio,sys,re,json
sys.path.insert(0,'/tmp/browser/m1213')
from lib import *
import t1204
from t1205 import sched
from t1204 import change,tst,closedlg
U2=open('/tmp/browser/m1213/plan2_url.txt').read().strip(); P2=U2.split('/')[-1]
async def main(b):
    cur=None
    try:
        _,pa1=await login(b,"pa1"); cur=pa1
        await sched(pa1,"pa1"); await sched(pa1,"pa1","OVERDUE"); await sched(pa1,"pa1","ALL",True)
        await pa1.screenshot(path=str(SHOTS/"t1205_calendar.png"))
        if await pa1.get_by_test_id("plan-notices").count(): print("pa1 notices:\n"+await pa1.get_by_test_id("plan-notices").inner_text())
        else: print("pa1 notices: NONE")
        _,ps2=await login(b,"ps2"); cur=ps2
        await sched(ps2,"ps2","ALL",True)
        print("ps2 notices:\n"+(await ps2.get_by_test_id("plan-notices").inner_text() if await ps2.get_by_test_id("plan-notices").count() else "NONE"))
        await ps2.get_by_role("button",name="Notifications").click(); 
        try:
            await expect(ps2.get_by_text("Supervisory activity").first).to_be_visible(); print("ps2 bell shows plan notice: yes")
        except AssertionError: print("ps2 bell: no plan notice text visible")
        for who in ("pa2","oos","ro"):
            _,p=await login(b,who); cur=p
            await p.goto(BASE+"/supervision/plans/schedule",wait_until="domcontentloaded")
            await expect(p.locator("main")).to_contain_text(re.compile("Total|Access Denied"))
            if await p.get_by_text("Access Denied").count(): print(who,"calendar: Access Denied")
            else: await sched(p,who,"ALL")
            print(" ",who,"api schedule:",(await api(p,"GET","/rest/v1/supervisory_plan_schedule?select=item_id"))[1][:80])
            it=json.loads((await api(pa1,"GET",f"/rest/v1/supervisory_plan_schedule?select=item_id&plan_id=eq.{P2}"))[1])[0]["item_id"]
            print(" ",who,"api complete:",await api(p,"POST","/rest/v1/rpc/supervisory_plan_activity_set_status",{"_item_id":it,"_status":"COMPLETED","_note":"Completed by an officer outside the plan."}))
        cur=pa1; t1204.U=U2
        async def nop(d): pass
        print("pa1 complete without outcome (expect refusal)"); await change(pa1,"Complete Meridian Commercial Bank Limited",nop,"")
        await sched(pa1,"pa1 still","OVERDUE")
        print("pa1 complete with outcome"); await change(pa1,"Complete Meridian Commercial Bank Limited",nop,"Offsite review of the Q3 2026 returns completed; no new concerns, monitoring continues in 2027.")
        await pa1.goto(BASE+U2,wait_until="domcontentloaded"); await expect(pa1.get_by_test_id("plan-activities")).to_be_visible()
        print("activities after:\n"+await pa1.get_by_test_id("plan-activities").inner_text())
        _,ps1=await login(b,"ps1"); cur=ps1
        await sched(ps1,"ps1","OVERDUE"); await sched(ps1,"ps1","COMPLETED"); await sched(ps1,"ps1","ALL")
        await ps1.screenshot(path=str(SHOTS/"t1205_all.png"))
    except Exception:
        await fail(cur,"t1205c"); raise
asyncio.run(run(main))
