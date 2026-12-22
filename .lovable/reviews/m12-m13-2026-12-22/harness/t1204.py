import asyncio,sys,re
sys.path.insert(0,'/tmp/browser/m1213')
from lib import *
from t1201b import step,status,U,PID
async def openplan(page):
    await page.goto(BASE+U,wait_until="domcontentloaded"); await expect(page.get_by_test_id("plan-activities")).to_be_visible()
async def tst(page):
    t=page.locator("[data-sonner-toast]").last; await expect(t).to_be_visible(); s=(await t.inner_text()).replace("\n"," "); print("  toast:",s); return s
async def change(page,btn,fill,reason,keep_open=False):
    await openplan(page)
    await page.get_by_role("button",name=btn,exact=True).click(); d=page.get_by_role("dialog"); await expect(d).to_be_visible()
    await fill(d)
    await d.locator("#plan-change-reason").fill(reason)
    await d.get_by_role("button",name="Confirm").click(); s=await tst(page)
    await closedlg(d)
    return s
async def closedlg(d):
    try: await expect(d).to_be_hidden(timeout=2500)
    except AssertionError: await d.get_by_role("button",name="Cancel").click(); await expect(d).to_be_hidden()
async def decide(page,row_text,label,reason=""):
    await openplan(page)
    row=page.get_by_test_id("plan-changes").get_by_role("row").filter(has_text=row_text).filter(has_text="Waiting for approval")
    b=row.get_by_role("button",name=label)
    if not await b.count(): print("  no",label,"button for this user"); return None
    await b.click(); d=page.get_by_role("dialog"); await expect(d).to_be_visible()
    if reason: await d.locator("#plan-change-reason").fill(reason)
    await d.get_by_role("button",name="Confirm").click(); s=await tst(page)
    await closedlg(d)
    return s
async def dump(page,who):
    await openplan(page)
    print(f"--- {who} activities:\n"+await page.get_by_test_id("plan-activities").inner_text())
    print("--- workload:\n"+await page.get_by_test_id("plan-workload").inner_text())
    if await page.get_by_test_id("plan-changes").count(): print("--- changes:\n"+await page.get_by_test_id("plan-changes").inner_text())
    m=re.search(r"SCOPE\s+(.*?)\s+FACTUAL",await page.locator("main").inner_text(),re.S|re.I); print("--- scope:",m.group(1) if m else "?")
async def main(b):
    cur=None
    try:
        _,ps2=await login(b,"ps2"); _,ps1=await login(b,"ps1"); _,pa1=await login(b,"pa1"); cur=ps2
        if "plan" in sys.argv:
            print("ps2 return to draft"); await step(ps2,"Return to draft","Please confirm the planned days for the offsite review before approval.")
            cur=ps1; print("ps1 submit"); await step(ps1,"Submit for review","Planned days confirmed; resubmitted for approval.")
            print("ps1 approve own submission (expect refusal)"); await step(ps1,"Approve plan","Approving the plan I submitted."); await status(ps1)
            cur=ps2; print("ps2 approve"); await step(ps2,"Approve plan","Priorities follow the published ratings and resources are adequate."); await status(ps2)
            print("ps2 start"); await step(ps2,"Start plan"); await status(ps2)
        cur=pa1
        async def re1(d):
            await d.get_by_role("combobox",name="New officer").click(); await pa1.get_by_role("option",name="Lead Examiner One",exact=True).click()
        if "r" in sys.argv: print("x"); await change(pa1,"Reassign Windward Trust Bank Limited",re1,"short")
        async def nooff(d): pass
        if "r" in sys.argv: await change(pa1,"Reassign Windward Trust Bank Limited",nooff,"No officer chosen for this reassignment.")
        if "r" in sys.argv: await change(pa1,"Reassign Windward Trust Bank Limited",re1,"Planning Analyst One is committed to the Coral Harbour examination in the same quarter.")
        async def d_bad(d): await d.locator("#plan-new-due").fill("2028-03-31")
        async def d_ok(d): await d.locator("#plan-new-due").fill("2027-08-31")
        if "r" in sys.argv: await change(pa1,"Defer Coral Harbour Bank Limited",d_bad,"Deferral beyond the plan year requested.")
        if "r" in sys.argv: await change(pa1,"Defer Coral Harbour Bank Limited",d_ok,"Institution is migrating its core banking system until July 2027.")
        cur=ps1
        async def sc(d): await d.locator("#plan-new-scope").fill("Capital adequacy, asset quality, liquidity and, for Windward, credit concentration.")
        if "r" in sys.argv: await change(ps1,"Amend scope",sc,"Windward's published rating points to credit concentration as a driver.")
        await dump(pa1,"pa1 before decisions")
        cur=pa1; print("pa1 decide own reassign (expect no button / refusal)"); await decide(pa1,"Reassign officer","Approve change")
        ch=await api(pa1,"GET",f"/rest/v1/supervisory_plan_change?select=id,change_type,status&plan_id=eq.{PID}&status=eq.PENDING"); print("  pending:",ch)
        import json; pend={c["change_type"]:c["id"] for c in json.loads(ch[1])}
        print("  api pa1 approve own:",await api(pa1,"POST","/rest/v1/rpc/supervisory_plan_change_decide",{"_change_id":pend["REASSIGN"],"_decision":"approve","_reason":None}))
        cur=ps1; print("ps1 approve own scope change (expect refusal)"); await decide(ps1,"Amend scope","Approve change")
        print("ps1 approve reassign"); await decide(ps1,"Reassign officer","Approve change")
        print("ps1 reject defer without reason (expect refusal)"); await decide(ps1,"Defer activity","Reject change")
        print("ps1 reject defer"); await decide(ps1,"Defer activity","Reject change","The migration does not prevent a targeted examination in June.")
        cur=ps2; print("ps2 approve scope change"); await decide(ps2,"Amend scope","Approve change","Agreed.")
        cur=pa1; print("pa1 defer Coral again -> 2027-07-31"); await change(pa1,"Defer Coral Harbour Bank Limited",lambda d: d.locator("#plan-new-due").fill("2027-07-31"),"One month deferral agreed with the institution for the system cut-over.")
        cur=ps2; print("ps2 approve defer"); await decide(ps2,"Defer activity","Approve change")
        for who in ("oos","pa2"):
            _,p=await login(b,who); cur=p
            print(who,"api change request:",await api(p,"POST","/rest/v1/rpc/supervisory_plan_change_request",{"_plan_id":PID,"_item_id":None,"_change_type":"SCOPE","_new_owner_id":None,"_new_due_date":None,"_new_scope":"Out of scope amendment attempt","_reason":"Attempted by an officer outside the plan."}))
            print(who,"api changes read:",await api(p,"GET",f"/rest/v1/supervisory_plan_change?select=id&plan_id=eq.{PID}"))
        _,ex1=await login(b,"ex1"); cur=ex1
        await dump(ex1,"ex1 (new officer) after reload/sign-in")
        await ex1.get_by_test_id("plan-changes").screenshot(path=str(SHOTS/"t1204_changes.png"))
        print("--- history:\n"+(await ex1.locator("main").get_by_text("History",exact=True).locator("xpath=ancestor::div[contains(@class,'rounded')][1]").inner_text())[-1800:])
    except Exception:
        await fail(cur,"t1204"); raise
if __name__=="__main__": asyncio.run(run(main))
