from v_lib import *
import subprocess
def q(sql): return subprocess.run(["psql","-Atc",sql],capture_output=True,text=True).stdout.strip()
QC=q("select id from supervisory_methodology_question where methodology_id='34df6c54-49c8-4cfa-b4e4-91eb6fe73eb3' and question_code='AML-TC-IR-03'")
def ans(): return q(f"select response||' / '||left(observation,40)||' / '||updated_at::time(0) from supervisory_assessment_question_response where assessment_id='{A}' and methodology_question_id='{QC}'")
async def calc(page):
    await page.get_by_role("tab",name="Calculation").click(); tp=page.get_by_role("tabpanel")
    async with page.expect_response(lambda r: "supervisory_assessment_calculat" in r.url and r.request.method=="POST") as ri:
        await tp.get_by_role("button",name="Recalculate").click()
    r=await ri.value; t=await r.text(); import json
    try:
        j=json.loads(t); res=j.get("result",j); print("CALC status:",res.get("status"),"| reason:",str(res.get("reason"))[:160])
    except Exception: print("CALC raw",t[:300])
    await expect(tp.get_by_text(re.compile(r"Run #\d+ recorded")).first).to_be_visible()
    rows=await tp.get_by_role("row").all_inner_texts(); print("CALC ROWS:",[x.replace("\n"," ").replace("\t"," | ")[:150] for x in rows if re.search("INHERENT_C|Residual|Calculated rating",x)][:6])
    await page.get_by_role("tab",name="Working file").click()
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        tp=await open_wf(page,A)
        for label in ("TEST ONLY control dimension","AML_TECH_CERT_INHERENT","AML_TECH_CERT_INHERENT_B","AML_TECH_CERT_INHERENT_C"):
            await do_dim(page,tp,label,1,1)
        print("ANSWER IR-03 at 8%:",ans())
        print("SCOPE 8%:",await scope(page))
        tp=page.get_by_role("tabpanel")
        s=await rec(page,tp,"3","30","1000",REF+", 2027-Q4","2027-Q4 version 2",True); assert s<400
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,A)
        print("SCOPE 3% after reload:",await scope(page))
        print("ANSWER IR-03 kept at 3%:",ans())
        show("answer excluded question (direct)",rpc("amloff","supervisory_assessment_question_upsert",{"_assessment_id":A,"_question_id":QC,"_response":"YES","_observation":"Attempt to answer a question that is not applicable."}))
        print("READY 3%:",await ready(page))
        await calc(page)
        tp=page.get_by_role("tabpanel")
        s=await rec(page,tp,"8","80","1000",REF+", 2027-Q4","2027-Q4 version 3",True); assert s<400
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,A)
        print("SCOPE back at 8%:",await scope(page)); print("ANSWER IR-03 at 8% again:",ans())
        tp=page.get_by_role("tabpanel")
        s=await rec(page,tp,"3","30","1000",REF+", 2027-Q4","2027-Q4 version 2",True); assert s<400
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,A)
        await calc(page)
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,A)
        print("SCOPE final 3%:",await scope(page)); print("READY final:",await ready(page))
        await page.screenshot(path=str(SHOTS/"v2_scope.png"))
    except Exception: await fail(page,"v2"); raise
asyncio.run(run(main))
