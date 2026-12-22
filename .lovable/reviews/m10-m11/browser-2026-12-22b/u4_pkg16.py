from pkg import *
from asmt import create
from n_lib import open_wf
from q1_fact import rec, sect
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        pid=await new_version(page,open('r_pkg15.txt').read().strip(),"1.6","Version 1.6 adds the approved source binding for structured facts.")
        open("r_pkg16.txt","w").write(pid); print("PKG16",pid)
        await bind(page,re.compile("Source binding"),"FSRA-AML-FACT-SOURCES","Bind the approved source binding so each fact is recorded with its governed source.")
        await submit(page)
    except Exception: await fail(page,"u4a"); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try: await approve_activate(page,pid); print("package 1.6 activated")
    except Exception: await fail(page,"u4b"); raise
    await ctx.close()
    ctx,page=await login(b,"amloff")
    try:
        aid=await create(page,pfrom="2027-07-01",pto="2027-12-31",note="AML/CFT risk assessment with governed fact sources."); open("r_a5.txt","w").write(aid); print("A5",aid)
        tp=await open_wf(page,aid)
        x=await tp.aria_snapshot(); i=x.find("Governing configuration"); j=x.find('heading "Evidence policy"'); print("GOVERNING:",x[i:j].replace("\n"," ")[:1400])
        await rec(page,tp,"Record","8","80","1000","MANUAL","Officer estimate","2027-12-31","Attempt with a source kind that is not bound to this fact.")
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,aid)
        btn="Update" if await tp.get_by_role("button",name="Update",exact=True).count() else "Record"; print("after MANUAL attempt button:",btn)
        await rec(page,tp,btn,"8","80","1000","RETURN","","2027-12-31","Attempt with the bound source kind but no source reference.")
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,aid)
        btn="Update" if await tp.get_by_role("button",name="Update",exact=True).count() else "Record"; print("after no-reference attempt button:",btn)
        await rec(page,tp,btn,"8","80","1000","RETURN","Quarterly AML/CFT return, schedule 3 (transfers), 2027-Q4 version 1","2027-12-31","Value taken from the institution's quarterly AML/CFT return.")
        await page.reload(wait_until="domcontentloaded"); tp=await open_wf(page,aid)
        print("FACTS:",(await sect(tp))[:900].replace("\n"," "))
        x=await tp.aria_snapshot(); i=x.find("Fact provenance"); print("READINESS:",x[i:i+170].replace("\n"," "))
        await page.screenshot(path=str(SHOTS/"u4_a5.png"))
    except Exception: await fail(page,"u4c"); raise
asyncio.run(run(main))
