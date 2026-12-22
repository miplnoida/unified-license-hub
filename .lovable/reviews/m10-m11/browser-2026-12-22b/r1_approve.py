from n_lib import *
from api2 import *
import sys
A=open('r_a3.txt').read().strip(); WHO=sys.argv[1]
async def main(b):
    args={'_assessment_id':A,'_rationale':'Direct call to test the server rule.','_effective_date':None,'_next_review_date':None,'_publish':True}
    for k in ('amloff','ro','amlcfg',None):
        s,d=rj(k,'supervisory_assessment_approve',args); print("NEG approve by",k,":",s,str(d.get('message') if isinstance(d,dict) else d)[:230])
    ctx,page=await login(b,WHO)
    try:
        await open_wf(page,A)
        await page.get_by_role("tab",name="Review & decision").click()
        tp=page.get_by_role("tabpanel"); await expect(tp.get_by_text("Loading the governed review record")).to_have_count(0,timeout=30000)
        await tp.get_by_role("textbox",name=re.compile("^Decision rationale")).fill("Approved: answers, the recorded fact with its source and the calculation run were reviewed independently of the preparer.")
        async with page.expect_response(lambda r: "supervisory_assessment_approve" in r.url) as ri:
            await tp.get_by_role("button",name="Approve assessment").click()
        r=await ri.value; print("APPROVE",r.status,(await r.text())[:700])
        await page.reload(wait_until="domcontentloaded"); await open_wf(page,A)
        await page.get_by_role("tab",name="Review & decision").click()
        tp=page.get_by_role("tabpanel"); await expect(tp.get_by_text("Loading the governed review record")).to_have_count(0,timeout=30000)
        x=await tp.aria_snapshot(); i=x.find("Calculated, approved and published results"); print(x[i:i+1500]); i=x.find("End-to-end lineage"); print(x[i:i+1800])
        await page.screenshot(path=str(SHOTS/"r1_approved.png"))
    except Exception: await fail(page,"r1"); raise
asyncio.run(run(main))
