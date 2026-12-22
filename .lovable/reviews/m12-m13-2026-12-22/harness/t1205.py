import asyncio,sys,re,json
sys.path.insert(0,'/tmp/browser/m1213')
from lib import *
import t1201b
from t1204 import change,decide,dump,openplan,tst,closedlg
from t1201b import step,U,PID
async def sched(page,who,view=None,mine=False):
    q=[]; 
    if view: q.append("view="+view)
    if mine: q.append("mine=1")
    await page.goto(BASE+"/supervision/plans/schedule"+("?"+"&".join(q) if q else ""),wait_until="domcontentloaded")
    await expect(page.get_by_test_id("count-ALL")).to_be_visible()
    await expect(page.get_by_text("Loading…")).to_be_hidden()
    c=(await page.get_by_test_id("schedule-counts").inner_text()).replace("\n"," ")
    rows=await page.locator("[data-testid^='schedule-']").filter(has=page.locator("td")).all_inner_texts()
    print(f"--- {who} calendar view={view} mine={mine}: {c}"); [print("   ",r.replace("\t"," | ").replace("\n"," ")) for r in rows]
    return rows
async def main(b):
    cur=None
    try:
        _,pa1=await login(b,"pa1"); _,ps1=await login(b,"ps1"); _,ps2=await login(b,"ps2"); cur=pa1
        if "a" in sys.argv:
            async def re2(d):
                await d.get_by_role("combobox",name="New officer").click(); print("  officers offered:",await pa1.get_by_role("option").all_inner_texts()); await pa1.get_by_role("option",name="Planning Supervisor Two",exact=True).click()
            print("pa1 reassign Windward -> Planning Supervisor Two"); await change(pa1,"Reassign Windward Trust Bank Limited",re2,"The examiner cannot open supervisory plans; the supervisor takes the planning responsibility.")
            cur=ps1; print("ps1 approve"); await decide(ps1,"Lead Examiner One → Planning Supervisor Two","Approve change")
            cur=ps2; await dump(ps2,"ps2 (new officer)")
            print("--- history:\n"+(await ps2.locator("main").inner_text()).split("History")[-1][-1500:])
            await ps2.get_by_test_id("plan-changes").screenshot(path=str(SHOTS/"t1204_changes.png"))
        if "b" in sys.argv:
            cur=pa1
            await pa1.goto(BASE+"/supervision/plans/new",wait_until="domcontentloaded")
            await expect(pa1.get_by_role("checkbox",name="Include Meridian Commercial Bank Limited")).to_be_visible()
            await pa1.locator("#ap-year").fill("2026"); await pa1.locator("#ap-title").fill("Annual supervisory plan 2026"); await pa1.locator("#ap-start").fill("2026-01-01"); await pa1.locator("#ap-end").fill("2026-12-31")
            await pa1.locator("#ap-objective").fill("Close the 2026 supervisory cycle for the monitored bank with an offsite review of its latest returns.")
            await pa1.get_by_role("checkbox",name="Include Meridian Commercial Bank Limited").click()
            n="Meridian Commercial Bank Limited"
            await pa1.get_by_role("combobox",name=f"Officer for {n}").click(); await pa1.get_by_role("option",name="Planning Analyst One",exact=True).click()
            await pa1.get_by_label(f"Planned days for {n}").fill("4"); await pa1.get_by_label(f"Due date for {n}").fill("2026-12-15")
            await pa1.get_by_role("button",name="Create annual plan").click()
            await expect(pa1).to_have_url(re.compile(r"/supervision/plans/[0-9a-f-]{36}$"),timeout=30000)
            u2=pa1.url.replace(BASE,""); open('/tmp/browser/m1213/plan2_url.txt','w').write(u2); print("PLAN 2026:",u2)
            t1201b.U=u2
            import t1204; t1204.U=u2
            print("pa1 submit 2026"); await t1201b.step(pa1,"Submit for review")
            cur=ps2; print("ps2 approve + start"); await t1201b.step(ps2,"Approve plan"); await t1201b.step(ps2,"Start plan")
            # duplicate year refused
            cur=pa1; await pa1.goto(BASE+"/supervision/plans/new",wait_until="domcontentloaded"); await expect(pa1.get_by_role("checkbox",name="Include Meridian Commercial Bank Limited")).to_be_visible()
            await pa1.locator("#ap-objective").fill("Second plan for the same year should be refused by the server.")
            await pa1.get_by_role("checkbox",name=f"Include {n}").click()
            await pa1.get_by_role("combobox",name=f"Officer for {n}").click(); await pa1.get_by_role("option",name="Planning Analyst One",exact=True).click()
            await pa1.get_by_label(f"Planned days for {n}").fill("4"); await pa1.get_by_label(f"Due date for {n}").fill("2027-05-15")
            await pa1.get_by_role("button",name="Create annual plan").click()
            al=pa1.locator("main").get_by_role("alert").filter(has=pa1.get_by_role("listitem")); await expect(al).to_be_visible(); print("NEG duplicate year:",await al.inner_text())
    except Exception:
        await fail(cur,"t1205"); raise
if __name__=="__main__": asyncio.run(run(main))
