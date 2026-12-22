from pkg import *
from asmt import create
from api2 import *
from n_lib import open_wf, do_dim
from q1_fact import rec, sect
import k1_calc_lib as K, k2_author as KA
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-calculation",wait_until="domcontentloaded")
        await page.locator("main").get_by_role("combobox").first.click()
        await page.get_by_role("listbox").get_by_role("option",name=re.compile(r"CERT.*v15\b")).first.click()
        await page.get_by_role("row").filter(has_text="DRAFT").get_by_role("button",name="Open").click()
        await page.get_by_role("tab",name="Fact transformation").click()
        tp=page.get_by_role("tabpanel")
        addb=tp.get_by_role("button",name=re.compile("band",re.I)).first
        for i,(band,lo,hi,sc) in enumerate([("LOW","0","5","10"),("HIGH","5","100","80")],1):
            await addb.click()
            await tp.get_by_role("combobox").last.click()
            await page.get_by_role("listbox").get_by_role("option",name=band,exact=True).click()
            await page.get_by_label(f"Band {i} lower bound for CROSS_BORDER_TRANSFER_SHARE").fill(lo)
            await page.get_by_label(f"Band {i} upper bound for CROSS_BORDER_TRANSFER_SHARE").fill(hi)
            await page.get_by_label(f"Band {i} score for CROSS_BORDER_TRANSFER_SHARE").fill(sc)
        await page.get_by_role("button",name="Save fact transformation policy").click()
        await expect(page.get_by_text("Fact transformation policy saved.")).to_be_visible()
        await K.finish(page,"15",False)
    except Exception: await fail(page,"t1a"); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try: await K.approve(page,"15")
    except Exception: await fail(page,"t1b"); raise
    await ctx.close()
    ctx,page=await login(b,"amlcfg")
    try:
        pid=await new_version(page,open('r_pkg14.txt').read().strip(),"1.5","Version 1.5 binds methodology version 15 and its scoring set-up.")
        open("r_pkg15.txt","w").write(pid); print("PKG15",pid)
        await bind(page,"Methodology",re.compile(r"AML_TECH_CERT_METHOD 15 "),"Bind methodology version 15, the version in force for merchant banks.")
        await bind(page,"Calculation policy",re.compile(r"AML_TECH_CERT_METHOD 15 calculation"),"Bind the approved scoring set-up of methodology version 15.")
        await submit(page)
    except Exception: await fail(page,"t1c"); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try: await approve_activate(page,pid); print("package 1.5 activated")
    except Exception: await fail(page,"t1d"); raise
    await ctx.close()
    ctx,page=await login(b,"amloff")
    try:
        aid=await create(page,pfrom="2027-01-01",pto="2027-06-30",note="AML/CFT risk assessment under methodology version 15."); open("r_a4.txt","w").write(aid); print("A4",aid)
        tp=await open_wf(page,aid)
        await rec(page,tp,"Record","8","80","1000","RETURN","","2027-06-30","Recorded without a source reference to test the submission check.")
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,aid)
        for label in ("TEST ONLY control dimension","AML_TECH_CERT_INHERENT","AML_TECH_CERT_INHERENT_B","AML_TECH_CERT_INHERENT_C"):
            await do_dim(page,tp,label,1,1)
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,aid)
        x=await tp.aria_snapshot(); i=x.find("Fact provenance"); print("READINESS:",x[i:i+200].replace("\n"," "))
        await page.get_by_role("tab",name="Review & decision").click()
        tp=page.get_by_role("tabpanel"); await expect(tp.get_by_text("Loading the governed review record")).to_have_count(0,timeout=30000)
        x=await tp.aria_snapshot(); i=x.find("Blocking conditions"); print("BLOCKING:",x[i:i+600].replace("\n"," "))
        await tp.get_by_role("textbox",name=re.compile("^Submission rationale")).fill("Submission attempt while a recorded fact has no source reference.")
        sb=tp.get_by_role("button",name=re.compile("ubmit for review")).first
        if await sb.is_enabled():
            async with page.expect_response(lambda r: "supervisory_assessment_submit_for_review" in r.url) as ri: await sb.click()
            r=await ri.value; print("SUBMIT WITHOUT SOURCE:",r.status,(await r.text())[:500])
        else: print("SUBMIT WITHOUT SOURCE: button disabled on screen")
        await page.screenshot(path=str(SHOTS/"t1_nosource.png"))
    except Exception: await fail(page,"t1e"); raise
asyncio.run(run(main))
