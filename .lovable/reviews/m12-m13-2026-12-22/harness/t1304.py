from ex import *
async def main(b):
    cur=None
    try:
        _,ex1=await login(b,"ex1"); cur=ex1
        p=await show(ex1,EW,"Current step",100)
        print("ex1 approve empty scope (expect refusal)"); await p.get_by_role("button",name="Approve scope").click(); await tst(ex1)
        p=await show(ex1,EW,"Current step",100)
        await p.locator("#objectives").fill("Assess capital adequacy, asset quality and liquidity following the 4 - Marginal published rating, with emphasis on credit concentration.")
        await p.locator("#legal_basis").fill("Banking Act, section 24 (on-site examination powers)")
        await p.locator("#risk_areas").fill("Credit risk"); await p.locator("#risk_areas").press("Enter")
        await p.locator("#risk_areas").fill("Liquidity risk"); await p.locator("#risk_areas").press("Enter")
        await p.locator("#exclusions").fill("Market conduct and AML/CFT are outside this examination.")
        await p.locator("#methodology").fill("Loan file sampling, large exposure testing, liquidity stress review and interviews with senior management.")
        await p.locator("#budget_days").fill("40")
        await p.get_by_role("button",name="Save",exact=True).click(); await tst(ex1)
        print("ex1 approves own scope (expect refusal)"); await p.get_by_role("button",name="Approve scope").click(); await tst(ex1)
        p=await show(ex1,EW,"Current step",160)
        _,ps3=await login(b,"ps3"); cur=ps3
        eid=EW.split("/")[-1]
        print("ps3 (not responsible for Windward) reads exam:",(await api(ps3,"GET",f"/rest/v1/examinations?select=reference&id=eq.{eid}"))[1][:100])
        sid=json.loads((await api(ex1,"GET",f"/rest/v1/examination_scoping?select=id&examination_id=eq.{eid}"))[1])[0]["id"]
        print("ps3 approve via API:",await api(ps3,"PATCH",f"/rest/v1/examination_scoping?id=eq.{sid}",{"approved_at":"2026-12-22T09:00:00Z"}))
        _,is1=await login(b,"is1"); cur=is1
        p=await show(is1,EW,"Current step",100)
        print("is1 approves scope"); await p.get_by_role("button",name="Approve scope").click(); await tst(is1)
        p=await show(is1,EW,"Current step",200)
        cur=ex1; p=await show(ex1,EW,"Current step",100)
        print("ex1 edits approved scope (expect refusal)"); await p.locator("#objectives").fill("Changed after approval."); await p.get_by_role("button",name="Save",exact=True).click(); await tst(ex1)
        p=await show(ex1,EW,"Current step",100)
        await p.get_by_role("button",name="Finish scoping and continue").click(); await tst(ex1)
        p=await show(ex1,EW,"Current step",1500)
        p=await show(ex1,EW,"History",1500)
    except Exception:
        await fail(cur,"t1304"); raise
asyncio.run(run(main))
