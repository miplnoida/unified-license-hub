from q1_fact import sect, rec
from n_lib import *
A=open('r_a3.txt').read().strip()
async def ready(page):
    x=await page.locator("main").aria_snapshot(); i=x.find("Submission readiness"); j=x.find("tablist")
    sb=page.get_by_role("button",name="Submit for supervisory review"); return ("submit enabled: %s | "%(await sb.is_enabled()))+" ".join(l.strip() for l in x[i:j].split("\n") if "text:" in l)
async def calc(page):
    await page.get_by_role("tab",name="Calculation").click(); tp=page.get_by_role("tabpanel")
    async with page.expect_response(lambda r: "supervisory_assessment_calculat" in r.url and r.request.method=="POST") as ri:
        await tp.get_by_role("button",name="Recalculate").click()
    r=await ri.value; t=await r.text(); import json
    try:
        j=json.loads(t); res=j.get("result",j); print("CALC status:",res.get("status"),"| reason:",str(res.get("reason"))[:200],"| keys:",list(res.keys())[:25])
    except Exception: print("CALC raw",t[:400])
    await expect(tp.get_by_role("row",name=re.compile("Result hash")).first).to_be_visible()
    print("CALC HEAD:",(await tp.inner_text())[:500].replace("\n"," | "))
    rows=await tp.get_by_role("row").all_inner_texts(); print("CALC ROWS:",[x.replace("\n"," ").replace("\t"," | ")[:170] for x in rows if re.search("Inherent risk|Control eff|Residual|Calculated rating|hash|INHERENT_C|Methodology version|policy version",x)])
    await page.screenshot(path=str(SHOTS/"q3_calc.png"))
    await page.get_by_role("tab",name="Working file").click()
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        tp=await open_wf(page,A)
        await calc(page)
        await page.get_by_role("tab",name="Question scope").click()
        tp=page.get_by_role("tabpanel"); await expect(tp.get_by_text(re.compile("AML-TC-IR-01")).first).to_be_visible()
        print("SCOPE at 3%:",(await tp.inner_text()).replace("\n"," | ")[:2200])
        print("READY after calc:",await ready(page))
        await page.get_by_role("button",name="Submit for supervisory review").click()
        d=page.get_by_role("dialog"); await d.get_by_role("textbox",name=re.compile("Submission note")).fill("Working file complete: three mandatory questions answered, fact recorded from the quarterly return, calculation run recorded.")
        async with page.expect_response(lambda r: "supervisory_assessment_submit_for_review" in r.url or "supervisory_assessment_transition" in r.url) as ri:
            await d.get_by_role("button",name="Submit",exact=True).click()
        r=await ri.value; print("SUBMIT",r.url.split("/")[-1],r.status,(await r.text())[:500])
        await page.reload(wait_until="domcontentloaded"); await open_wf(page,A)
        await page.get_by_role("tab",name="Review & decision").click()
        print("REVIEW TAB (maker):\n",(await page.get_by_role("tabpanel").aria_snapshot())[:3500])
        x=await page.locator("main").aria_snapshot(); i=x.find("Supervisory actions"); print("HEADER:",x[i:i+1500])
    except Exception: await fail(page,"q5"); raise
asyncio.run(run(main))
