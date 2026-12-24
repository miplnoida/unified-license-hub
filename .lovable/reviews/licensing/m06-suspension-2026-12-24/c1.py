from flow import *
async def go(b):
    tag=sys.argv[1] if len(sys.argv)>1 else "c1"
    ctx,page=await login(b,PRI,quiet=True)
    try:
        await open_lic(page); await expect(page.get_by_text("Action History")).to_be_visible()
        await page.screenshot(path=str(S/f"{tag}_company.png"))
        print((await page.locator("main").aria_snapshot())[:14000])
        print("-- company api"); await tryapi(page,"SUSPEND",{},R); await tryapi(page,"RECORD_REPRESENTATION",{"summary":"x","received_via":"portal","submitter_name":"x"},R); await tryapi(page,"REINSTATE",{},R)
        for t in ("license_lifecycle_matters","license_matter_notices","license_matter_representations","license_decisions"):
            r=await api(page,"GET",f"/rest/v1/{t}?license_id=eq.{L}&select=id"); print(t,r[0],r[1][:120])
        print("status edit",(await api(page,"PATCH",f"/rest/v1/licenses?id=eq.{L}",{"status":"active"}))[:2])
        r=await rpc(page,"license_adverse_matter_case",{"_license_id":L}); print("case",r[0],r[1][:150])
    except Exception: await fail(page,S,tag); raise
    ctx2,q=await login(b,"qa-m04-primary@qa.olras.invalid",quiet=True)
    for u in (f"/rest/v1/licenses?id=eq.{L}&select=id,status",f"/rest/v1/license_actions?license_id=eq.{L}&select=id"): print("other company",(await api(q,"GET",u))[:2])
    await tryapi(q,"SUSPEND",{},R)
    ctx3,z=await login(b,"read_only",quiet=True); await open_lic(z)
    await expect(z.get_by_text("No lifecycle actions are available to you for this licence.")).to_be_visible(timeout=30000); print("read only: no actions offered"); await tryapi(z,"SUSPEND",{},R); await tryapi(z,"CLOSE_REPRESENTATION_WINDOW",{},R)
asyncio.run(run(go))
