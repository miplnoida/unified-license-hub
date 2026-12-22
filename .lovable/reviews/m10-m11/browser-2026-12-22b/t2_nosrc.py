from n_lib import *
from q1_fact import rec, sect
A=open('r_a4.txt').read().strip()
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        tp=await open_wf(page,A)
        await rec(page,tp,"Update","3","30","1000","RETURN","","2027-06-30","Recorded without a source reference to test the submission check.")
        await page.get_by_role("tab",name="Calculation").click(); tp=page.get_by_role("tabpanel")
        async with page.expect_response(lambda r: "supervisory_assessment_calculat" in r.url and r.request.method=="POST") as ri:
            await tp.get_by_role("button",name="Recalculate").click()
        r=await ri.value; import json; j=json.loads(await r.text()); print("CALC:",j.get("result",j).get("status"))
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,A)
        x=await tp.aria_snapshot(); i=x.find("Submission readiness"); print("WORKING FILE CHECK:",x[i:i+160].replace("\n"," ")); i=x.find("Fact provenance"); print(x[i:i+150].replace("\n"," "))
        await page.get_by_role("tab",name="Review & decision").click()
        tp=page.get_by_role("tabpanel"); await expect(tp.get_by_text("Loading the governed review record")).to_have_count(0,timeout=30000)
        x=await tp.aria_snapshot(); i=x.find("Blocking conditions"); print("BLOCKING:",x[i:i+500].replace("\n"," "))
        await tp.get_by_role("textbox",name=re.compile("^Submission rationale")).fill("Submission attempt while a recorded fact has no source reference.")
        sb=tp.get_by_role("button",name=re.compile("ubmit for review")).first
        if await sb.is_enabled():
            async with page.expect_response(lambda r: "supervisory_assessment_submit_for_review" in r.url) as ri: await sb.click()
            r=await ri.value; print("SUBMIT WITHOUT SOURCE:",r.status,(await r.text())[:600])
        else: print("SUBMIT WITHOUT SOURCE: button disabled on screen")
        await page.screenshot(path=str(SHOTS/"t2_nosource.png"))
    except Exception: await fail(page,"t2"); raise
asyncio.run(run(main))
