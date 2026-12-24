from flow import *
async def go(b):
    ctx,page=await login(b,OFF,quiet=True)
    try:
        await open_lic(page)
        await step(page,"Begin suspension review",{"Source / trigger":"condition breach","Legal basis":LB},"QA breach: the company asks for the planned suspension to start today instead of 2026-12-29.")
        N={"subject":"Notice","body":"Notice of proposed suspension","legal_basis":LB,"delivery_channel":"email"}
        for d in ("2026-12-01","2026-12-24"): await tryapi(page,"ISSUE_NOTICE",{**N,"representation_deadline":d},R)
        F={"Notice subject":"Notice of proposed suspension from 2026-12-24","Notice body":"The authority proposes to start the suspension on 2026-12-24.","Legal basis":LB,"Delivery channel":"email","Representation deadline":"2026-12-24"}
        await step(page,"Issue notice of proposed suspension",F,"QA breach: notice of the earlier date.",submit=False)
        await page.get_by_test_id("license-current-step-actions").get_by_role("button",name="Issue notice of proposed suspension").click()
        await expect(page.get_by_text("The representation deadline must be after today",exact=False).first).to_be_visible(); await page.screenshot(path=str(S/"a3_deadline_refused.png")); print("past deadline refused on screen in words")
        F["Representation deadline"]="2027-01-07"
        await step(page,"Issue notice of proposed suspension",F,"QA breach: notice of the earlier date.")
        await step(page,"Record waiver of representation period",{"Waiver reason":"The company confirmed in writing that it has nothing to add."},"The company confirmed in writing that it has nothing to add.")
        await step(page,"Conclude evidence review",{"Legal basis":LB},"The position is unchanged and the company agreed to the earlier date.")
    except Exception: await fail(page,S,"a3"); raise
    ctx,page=await login(b,SUP,quiet=True)
    try:
        await open_lic(page)
        await step(page,"Suspend licence",{"Legal basis":LB,"Effective date":"2026-12-24"},"QA breach: the suspension starts today at the company's request.")
        await expect(page.get_by_text("This license is currently suspended.")).to_be_visible(); print("suspended banner shown without reload")
        await expect(page.get_by_test_id("license-planned-suspension")).to_have_count(0)
        await page.screenshot(path=str(S/"a3_suspended.png"))
        await tryapi(page,"SUSPEND",{"legal_basis":LB,"effective_date":"2026-12-24"},R); await tryapi(page,"BEGIN_SUSPENSION",{"source_kind":"condition_breach"},R)
        print((await api(page,"GET",f"/rest/v1/licenses?id=eq.{L}&select=status,pending_status"))[1])
    except Exception: await fail(page,S,"a3s"); raise
asyncio.run(run(go))
