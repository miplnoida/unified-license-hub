from lib import *
async def pick(page,cb,idx=None,name=None):
    await cb.click()
    lb=page.get_by_role("listbox"); await expect(lb).to_be_visible()
    opts=await lb.get_by_role("option").all_inner_texts()
    if name is not None: await lb.get_by_role("option",name=name,exact=True).click()
    else: await lb.get_by_role("option").nth(idx).click()
    await expect(lb).to_be_hidden()
    return opts
async def open_wf(page,A):
    await page.goto(BASE+"/supervision/aml/assessments/"+A,wait_until="domcontentloaded")
    tp=page.get_by_role("tabpanel")
    await expect(tp.get_by_text("Loading the methodology working file")).to_have_count(0,timeout=40000)
    await expect(tp.get_by_text("Loading platform decision")).to_have_count(0,timeout=40000)
    return tp
async def do_dim(page,tp,label,resp_idx,judg_idx,answer=True):
    await tp.get_by_role("button",name=re.compile(label+r" weight")).click()
    rg=tp.get_by_role("region",name=re.compile(label+r" weight"))
    if answer:
        o=await pick(page,rg.get_by_role("combobox",name="Response"),resp_idx); print(label,"response options",o)
        await rg.get_by_role("textbox",name="Supervisory observation").fill("Reviewed against the institution's records for the review period; the answer reflects the supervisor's assessment.")
        async with page.expect_response(lambda r: "supervisory_assessment_question_upsert" in r.url) as ri:
            await rg.get_by_role("button",name="Save response").click()
        r=await ri.value; print(label,"response save",r.status, (await r.text())[:200] if r.status>=400 else "")
    j=rg.get_by_role("combobox",name=re.compile("Supervisory judgment"))
    o=await pick(page,j,judg_idx); print(label,"judgment options",o)
    o=await pick(page,rg.get_by_role("combobox",name="Residual rating"),judg_idx); print(label,"residual options",o)
    await rg.get_by_role("textbox",name="Source facts tested").fill("Transaction monitoring reports and customer risk register for the review period.")
    await rg.get_by_role("textbox",name="Supervisory rationale *").fill("Judgment based on the answers recorded and the institution's records for the review period.")
    async with page.expect_response(lambda r: "supervisory_assessment_dimension_upsert" in r.url) as ri:
        await rg.get_by_role("button",name="Save dimension").click()
    r=await ri.value; print(label,"dimension save",r.status, (await r.text())[:300] if r.status>=400 else "")
    await tp.get_by_role("button",name=re.compile(label+r" weight")).click()
