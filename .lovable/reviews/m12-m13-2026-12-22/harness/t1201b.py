import asyncio,sys,re
sys.path.insert(0,'/tmp/browser/m1213')
from lib import *
U=open('/tmp/browser/m1213/plan_url.txt').read().strip(); PID=U.split('/')[-1]
async def step(page,label,reason=None,expect_text=None):
    await page.goto(BASE+U,wait_until="domcontentloaded")
    await expect(page.get_by_test_id("plan-activities")).to_be_visible()
    btn=page.get_by_role("button",name=label,exact=True)
    if not await btn.count():
        print("  no button",label,"| buttons:",await page.locator("main").get_by_role("button").all_inner_texts()); return False
    await btn.click(); d=page.get_by_role("dialog"); await expect(d).to_be_visible()
    if reason: await d.locator("#plan-decision-reason").fill(reason)
    await d.get_by_role("button",name="Confirm").click()
    t=page.locator("[data-sonner-toast]").first; await expect(t).to_be_visible(); print("  toast:",(await t.inner_text()).replace("\n"," "))
    return True
async def status(page):
    await page.goto(BASE+U,wait_until="domcontentloaded"); await expect(page.get_by_test_id("plan-activities")).to_be_visible()
    print("  status badges:",await page.locator("main .flex.flex-wrap.gap-2").first.inner_text())
async def main(b):
    cur=None
    try:
        _,pa1=await login(b,"pa1"); cur=pa1
        print("pa1 submit"); await step(pa1,"Submit for review","Plan prepared from the published 2027 risk ratings and ready for review."); await status(pa1)
        print("pa1 approve own plan (must be refused)")
        ok=await step(pa1,"Approve","Approving my own plan.")
        r=await api(pa1,"POST","/rest/v1/rpc/supervisory_plan_decision",{"_plan_id":PID,"_decision":"approve","_reason":"Approving my own plan directly."}); print("  api:",r)
        await status(pa1)
        _,ro=await login(b,"ro"); cur=ro
        print("ro view"); await ro.goto(BASE+U,wait_until="domcontentloaded"); await expect(ro.locator("main")).to_contain_text(re.compile("Annual supervisory plan 2027|not authorised|Access Denied"))
        print("  ro buttons:",await ro.locator("main").get_by_role("button").all_inner_texts())
        r=await api(ro,"POST","/rest/v1/rpc/supervisory_plan_decision",{"_plan_id":PID,"_decision":"approve","_reason":"Read only officer approving."}); print("  ro api approve:",r)
        for who in ("pa2","oos"):
            _,p=await login(b,who); cur=p
            await p.goto(BASE+U,wait_until="domcontentloaded")
            await expect(p.locator("main")).to_contain_text(re.compile("not authorised|Annual supervisory plan 2027|Access Denied"))
            print(who,"record page:", "REFUSED" if await p.get_by_text(re.compile("not authorised|Access Denied")).count() else "VISIBLE (FAIL)")
            r=await api(p,"GET","/rest/v1/supervisory_plan?select=reference,domain_code"); print("  api plans:",r)
            r=await api(p,"GET",f"/rest/v1/supervisory_plan_item?select=id&plan_id=eq.{PID}"); print("  api items:",r)
            r=await api(p,"POST","/rest/v1/rpc/supervisory_plan_decision",{"_plan_id":PID,"_decision":"approve","_reason":"Out of scope approval attempt."}); print("  api approve:",r)
            await p.goto(BASE+"/supervision/plans",wait_until="domcontentloaded"); await expect(p.get_by_role("heading",level=1).first).to_be_visible()
            await p.screenshot(path=str(SHOTS/f"t1201_{who}_list.png"))
            print("  list has plan:", await p.get_by_text("SP-2026-00001").count())
        _,ps2=await login(b,"ps2"); cur=ps2
        print("ps2 approve"); await step(ps2,"Approve","Priorities follow the published ratings and resources are adequate."); await status(ps2)
        print("ps2 next:",await ps2.locator("main").get_by_role("button").all_inner_texts())
        await ps2.screenshot(path=str(SHOTS/"t1201_approved.png"))
        print(await ps2.locator("main").get_by_text("History").locator("xpath=ancestor::div[contains(@class,'rounded')][1]").inner_text())
    except Exception:
        await fail(cur,"t1201b"); raise
if __name__=="__main__": asyncio.run(run(main))
