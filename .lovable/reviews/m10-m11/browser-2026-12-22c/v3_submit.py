from v_lib import *
import subprocess
def q(sql): return subprocess.run(["psql","-Atc",sql],capture_output=True,text=True).stdout.strip()
QC=q("select id from supervisory_methodology_question where methodology_id='34df6c54-49c8-4cfa-b4e4-91eb6fe73eb3' and question_code='AML-TC-IR-03'")
def ans(): return q(f"select response||' / '||updated_at::time(0) from supervisory_assessment_question_response where assessment_id='{A}' and methodology_question_id='{QC}'")
async def calc(page):
    await page.get_by_role("tab",name="Calculation").click(); tp=page.get_by_role("tabpanel")
    async with page.expect_response(lambda r: "supervisory_assessment_calculat" in r.url and r.request.method=="POST") as ri:
        await tp.get_by_role("button",name="Recalculate").click()
    r=await ri.value; t=await r.text(); import json
    j=json.loads(t); res=j.get("result",j); print("CALC status:",res.get("status"),"| reason:",str(res.get("reason"))[:160])
    await expect(tp.get_by_role("row",name=re.compile("AML_TECH_CERT_INHERENT_C")).first).to_be_visible()
    rows=await tp.get_by_role("row").all_inner_texts(); print("CALC ROWS:",[x.replace("\n"," ").replace("\t"," | ")[:150] for x in rows if re.search("INHERENT_C INHERENT|Calculated rating|^#",x)][:6])
    await page.get_by_role("tab",name="Working file").click()
async def rtab(page):
    await open_wf(page,A); await page.get_by_role("tab",name="Review & decision").click()
    tp=page.get_by_role("tabpanel"); await expect(tp.get_by_text("Loading the governed review record")).to_have_count(0,timeout=30000); return tp
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        tp=await open_wf(page,A)
        s=await rec(page,tp,"8","80","1000",REF+", 2027-Q4","2027-Q4 version 3",True); assert s<400
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,A)
        print("SCOPE back at 8%:",[r[-110:] for r in (await scope(page))[1]][3]); print("ANSWER IR-03 at 8% again:",ans())
        tp=page.get_by_role("tabpanel")
        s=await rec(page,tp,"3","30","1000",REF+", 2027-Q4","2027-Q4 version 2",True); assert s<400
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,A)
        await calc(page)
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,A)
        print("SCOPE final 3%:",[r[-150:] for r in (await scope(page))[1]][3]); print("ANSWER kept:",ans()); print("READY final:",(await ready(page))[:200])
        # header submit
        await page.get_by_role("button",name="Submit for supervisory review").click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        await d.locator("textarea").fill("Working file complete; the fact is sourced from the quarterly return with evidence and the calculation run is recorded.")
        async with page.expect_response(lambda r: "/rpc/supervisory_assessment_" in r.url and r.request.method=="POST") as ri:
            await d.get_by_role("button",name="Submit",exact=True).click()
        r=await ri.value; print("HEADER SUBMIT ->",r.url.split("/")[-1],r.status,(await r.text())[:400])
        await expect(d).to_be_hidden(timeout=20000)
        print("DB after submit:",q(f"select status from supervisory_assessment where id='{A}'"),"| review rounds:",q(f"select count(*) from supervisory_assessment_review_round where assessment_id='{A}'"))
        show("maker approves own (direct)",rpc("amloff","supervisory_assessment_approve",{"_assessment_id":A,"_rationale":"Attempt by the preparer to approve the assessment."}))
    except Exception: await fail(page,"v3a"); raise
    await ctx.close()
    ctx,page=await login(b,"amlsup")
    try:
        tp=await open_wf(page,A)
        print("REVIEWER FACTS:"," ".join(l.strip() for l in (await sect(tp)).split("\n") if "Source:" in l)[:400])
        print("REVIEWER SCOPE:",[r[-150:] for r in (await scope(page))[1]][3])
        tp=await rtab(page)
        await tp.get_by_role("textbox",name=re.compile("^Decision rationale")).fill("Approved: answers, the sourced fact with its evidence and the bound calculation run were reviewed independently of the preparer.")
        async with page.expect_response(lambda r: "supervisory_assessment_approve" in r.url) as ri:
            await tp.get_by_role("button",name="Approve assessment").click()
        r=await ri.value; print("APPROVE",r.status,(await r.text())[:500])
        await page.reload(wait_until="domcontentloaded"); tp=await rtab(page)
        x=await tp.aria_snapshot(); i=x.find("End-to-end lineage"); print("LINEAGE:"," ".join(l.strip() for l in x[i:i+1500].split("\n") if "row " in l)[:700])
        print("DB final:",q(f"select status from supervisory_assessment where id='{A}'"))
        await page.screenshot(path=str(SHOTS/"v3_approved.png"))
    except Exception: await fail(page,"v3b"); raise
asyncio.run(run(main))
