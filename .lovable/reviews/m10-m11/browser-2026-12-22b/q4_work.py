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
    await expect(tp.get_by_text(re.compile(r"Run #\d+ recorded")).first).to_be_visible()
    rows=await tp.get_by_role("row").all_inner_texts(); print("CALC ROWS:",[x.replace("\n"," ").replace("\t"," | ")[:170] for x in rows if re.search("Inherent risk|Control eff|Residual|Calculated rating|hash|INHERENT_C|Methodology version|policy version",x)])
    await page.screenshot(path=str(SHOTS/"q3_calc.png"))
    await page.get_by_role("tab",name="Working file").click()
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        tp=await open_wf(page,A)
        print("READY (fact 8, no source ref):",await ready(page))
        await tp.get_by_role("button",name="Update",exact=True).click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible(); print("UPDATE DIALOG:",(await d.inner_text()).replace("\n"," | ")[:700]); await d.get_by_role("button",name="Close").click()
        await rec(page,tp,"Update","3","30","1000","RETURN","Sandy Point Merchant Bank AML/CFT return 2026-Q4, schedule 3 (transfers), version 1","2026-12-31","Value taken from the institution's quarterly AML/CFT return.")
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,A)
        print("FACTS at 3%:\n",(await sect(tp))[:1900])
        print("READY (fact 3, with source):",await ready(page))
        await calc(page)
        await page.get_by_role("tab",name="Question scope").click()
        tp=page.get_by_role("tabpanel"); await expect(tp.get_by_text(re.compile("AML-TC-IR-01")).first).to_be_visible()
        print("SCOPE at 3%:",(await tp.inner_text()).replace("\n"," | ")[:1800])
        print("READY after calc:",await ready(page))
    except Exception: await fail(page,"q4"); raise
asyncio.run(run(main))
