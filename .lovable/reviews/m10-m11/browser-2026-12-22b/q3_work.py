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
        for label in ("TEST ONLY control dimension","AML_TECH_CERT_INHERENT","AML_TECH_CERT_INHERENT_B"):
            await do_dim(page,tp,label,1,1)
        await do_dim(page,tp,"AML_TECH_CERT_INHERENT_C",1,1)
        print("READY (fact 8, no source ref):",await ready(page))
        await calc(page)
        await page.get_by_role("tab",name="Question scope").click()
        print("SCOPE at 8%:",(await page.get_by_role("tabpanel").inner_text()).replace("\n"," | ")[:1500])
        await page.get_by_role("tab",name="Working file").click(); tp=page.get_by_role("tabpanel")
        await tp.get_by_role("button",name=re.compile("TEST ONLY control dimension weight")).click()
        await tp.get_by_role("region",name=re.compile("TEST ONLY control dimension weight")).get_by_role("button",name="Link evidence").click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible(); print("LINK EVIDENCE DIALOG:\n",(await d.aria_snapshot())[:2500])
    except Exception: await fail(page,"q3"); raise
asyncio.run(run(main))
