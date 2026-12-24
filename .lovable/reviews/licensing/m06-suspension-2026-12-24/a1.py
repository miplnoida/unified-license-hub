from flow import *
async def go(b):
    ctx,page=await login(b,OFF,quiet=True)
    try:
        await open_lic(page)
        print("-- before any review"); 
        await tryapi(page,"SUSPEND",{"legal_basis":LB,"effective_date":"2026-12-29"},R)
        await tryapi(page,"REINSTATE",{"legal_basis":LB,"effective_date":"2026-12-24"},R)
        await tryapi(page,"BEGIN_REINSTATEMENT",{"source_kind":"licensing_review"},R)
        await tryapi(page,"BEGIN_SUSPENSION",{},R)
        await tryapi(page,"BEGIN_SUSPENSION",{"source_kind":"condition_breach"},"short")
        print("direct status edit",(await api(page,"PATCH",f"/rest/v1/licenses?id=eq.{L}",{"status":"suspended"}))[:2])
        await step(page,"Begin suspension review",{"Source / trigger":"condition breach"},"short",expect_disabled=True)
        m=await step(page,"Begin suspension review",{"Source / trigger":"condition breach","Legal basis":LB},"QA breach: audited financial statements were not submitted by the date set in the licence conditions.",shot="a1_begin")
        await tryapi(page,"SUSPEND",{"legal_basis":LB,"effective_date":"2026-12-29"},R)
        await step(page,"Issue notice of proposed suspension",{"Notice subject":"Notice of proposed suspension","Notice body":"The authority proposes to suspend the licence with effect from 2026-12-29 because of a QA breach. You may make representations before the deadline.","Legal basis":LB,"Delivery channel":"email","Notice reference":"NPS-2026-168-2"},"QA breach: notice of proposed suspension issued to the company.",shot="a1_notice")
        print("-- notice issued, no representations yet")
        await tryapi(page,"CLOSE_REPRESENTATION_WINDOW",{},R)
        await tryapi(page,"COMPLETE_EVIDENCE_REVIEW",{"legal_basis":LB},R)
        await tryapi(page,"SUSPEND",{"legal_basis":LB,"effective_date":"2026-12-29"},R)
        await tryapi(page,"BEGIN_SUSPENSION",{"source_kind":"condition_breach"},R)
        await step(page,"Close representation period",None,"Trying to close before the company has answered.",shot="a1_close_refused",expect_disabled=True)
        await step(page,"Record representation received",{"Representation summary":"x"},submit=False,shot="a1_representation")
        print(await page.get_by_test_id("license-current-step-actions").aria_snapshot())
    except Exception: await fail(page,S,"a1"); raise
asyncio.run(run(go))
