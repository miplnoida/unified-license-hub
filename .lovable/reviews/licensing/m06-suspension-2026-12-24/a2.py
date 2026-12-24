from flow import *
async def attach(page,path):
    await page.get_by_label("Supporting document",exact=True).set_input_files(path)
async def go(b):
    ctx,page=await login(b,OFF,quiet=True)
    try:
        await open_lic(page)
        r=await fn(page,"perform-license-action",{"license_id":L,"action_type":"suspension","new_status":"suspended","reason":R}); print("older route:",r)
        r=await rpc(page,"license_lifecycle_action",{"_license_id":L,"_action_key":"SUSPEND","_payload":{},"_reason":R}); print("direct command:",r[0],r[1][:120])
        await tryapi(page,"RECORD_REPRESENTATION",{"summary":"x","received_via":"email","submitter_name":"x","received_at":"2026-12-30"},R)
        await tryapi(page,"RECORD_REPRESENTATION",{"summary":"x","received_via":"email","submitter_name":"x","documents":[{"file_upload_id":"00000000-0000-0000-0000-000000000001","file_path":"any/other/file.pdf"}]},R)
        await step(page,"Record representation received",{"Representation summary":"The company says the delay followed a change of auditor and asks for this to be taken into account.","Received via":"email","Submitted by (name)":"Company secretary"},reason="",submit=False)
        await attach(page,"QA-response.pdf"); await page.screenshot(path=str(S/"a2_response.png"))
        btn=page.get_by_test_id("license-current-step-actions").get_by_role("button",name="Record representation received")
        async with page.expect_response(lambda r:"rpc/license_lifecycle_step" in r.url and r.request.method=="POST",timeout=40000) as ri: await btn.click()
        r=await ri.value; print("STEP representation",r.status)
        await expect(page.get_by_role("button",name="QA-response.pdf")).to_be_visible()
        print("file shown on the review")
        await step(page,"Close representation period",None,"The company has responded; the period is closed.")
        await tryapi(page,"SUSPEND",{"legal_basis":LB,"effective_date":"2026-12-29"},R)
        await step(page,"Conclude evidence review",{"Legal basis":LB},"The response was considered. The statements are still outstanding, so suspension is recommended.")
        await tryapi(page,"SUSPEND",{"legal_basis":LB},R)
        await tryapi(page,"SUSPEND",{"legal_basis":LB,"effective_date":"2026-12-29"},"short")
    except Exception: await fail(page,S,"a2"); raise
    ctx,page=await login(b,SUP,quiet=True)
    try:
        await open_lic(page)
        await step(page,"Suspend licence",{"Legal basis":LB,"Effective date":"2026-12-29"},"QA breach: the statements remain outstanding after the company's response was considered.",shot="a2_decide")
        await expect(page.get_by_test_id("license-planned-suspension")).to_contain_text("2026-12-29"); print("planned:",await page.get_by_test_id("license-planned-suspension").inner_text())
        await page.screenshot(path=str(S/"a2_planned.png"))
        await tryapi(page,"REINSTATE",{"legal_basis":LB,"effective_date":"2026-12-24"},R)
        r=await api(page,"GET",f"/rest/v1/licenses?id=eq.{L}&select=status,pending_status,pending_status_effective_date"); print(r)
    except Exception: await fail(page,S,"a2s"); raise
asyncio.run(run(go))
