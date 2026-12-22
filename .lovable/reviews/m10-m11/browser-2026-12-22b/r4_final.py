from r2_cycle import rtab
from n_lib import *
A=open('r_a3.txt').read().strip()
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        tp=await rtab(page)
        await tp.get_by_role("textbox",name=re.compile("^Submission rationale")).fill("Working file complete; calculation run recorded after the fact was sourced from the quarterly return.")
        async with page.expect_response(lambda r: "supervisory_assessment_submit_for_review" in r.url) as ri:
            await tp.get_by_role("button",name="Resubmit for review",exact=True).click()
        r=await ri.value; print("GOVERNED SUBMIT",r.status,(await r.text())[:500])
    except Exception: await fail(page,"r4a"); raise
    await ctx.close()
    ctx,page=await login(b,"amlsup")
    try:
        tp=await rtab(page)
        await tp.get_by_role("textbox",name=re.compile("^Decision rationale")).fill("Approved: answers, the recorded fact with its source and the bound calculation run were reviewed independently of the preparer.")
        async with page.expect_response(lambda r: "supervisory_assessment_approve" in r.url) as ri:
            await tp.get_by_role("button",name="Approve assessment").click()
        r=await ri.value; print("APPROVE",r.status,(await r.text())[:700])
        await page.reload(wait_until="domcontentloaded"); tp=await rtab(page)
        x=await tp.aria_snapshot()
        for h,n in (("Calculated, approved and published results",900),("End-to-end lineage",1500),("AML/CFT risk-of-record history",700)):
            i=x.find(h); print(" ".join(l.strip() for l in x[i:i+n].split("\n") if "row " in l or "heading" in l or "text:" in l))
        await page.screenshot(path=str(SHOTS/"r4_approved.png"))
    except Exception: await fail(page,"r4b"); raise
asyncio.run(run(main))
