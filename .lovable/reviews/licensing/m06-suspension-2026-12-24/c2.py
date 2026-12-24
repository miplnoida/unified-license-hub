from flow import *
async def go(b):
    tag=sys.argv[1]
    ctx,page=await login(b,PRI,quiet=True)
    try:
        r=await api(page,"GET",f"/rest/v1/license_actions?license_id=eq.{L}&select=action_type,new_status,created_at&order=created_at.desc&limit=6"); print(r)
        lic=json.loads((await api(page,"GET",f"/rest/v1/licenses?id=eq.{L}&select=*"))[1])[0]; print("status",lic["status"])
        await page.goto(BASE+f"/licenses/{L}",wait_until="domcontentloaded"); await expect(page.get_by_text("Action History")).to_be_visible(timeout=40000)
        await expect(page.get_by_text("complete evidence review")).to_have_count(0); print("internal notes not shown"); await page.screenshot(path=str(S/f"{tag}_licence.png"))
        await page.goto(BASE+"/post-license/new",wait_until="domcontentloaded")
        await expect(page.locator("main")).to_contain_text(re.compile("Service"),timeout=40000)
        cb=page.locator("main").get_by_role("combobox").first
        if lic["status"]=="active":
            await expect(cb).to_be_enabled(); await cb.click(); await expect(page.get_by_role("option",name=re.compile("LIC-2026-000168"))).to_be_visible(); print("licence can be chosen again")
        else: await expect(page.locator("main")).to_contain_text(re.compile("suspended",re.I))
        await page.screenshot(path=str(S/f"{tag}_new_request.png")); print(re.sub(r"\s+"," ",await page.locator("main").inner_text())[:700])
        await page.goto(BASE+"/entity/returns",wait_until="domcontentloaded"); await expect(page.get_by_role("button",name=re.compile("New Return",re.I)).first).to_be_visible(timeout=40000)
        if lic["status"]=="suspended": await expect(page.get_by_text("New return activity unavailable")).to_be_visible()
        r=await rpc(page,"returns_new_return_options",{"_entity_id":lic["holder_id"]}); print("return options",r[0],r[1][:300])
        print(re.sub(r"\s+"," ",await page.locator("main").inner_text())[:600]); await page.screenshot(path=str(S/f"{tag}_returns.png"))
        if lic["status"]=="suspended":
            r=await rpc(page,"create_application_draft",{"_license_type":"QA-B1 Licence Renewal","_data":{"licensee_id":lic["holder_id"],"type":"post_license","license_id":L,"service_id":"bea10835-d0ad-4540-aa3c-ae3c4acd0bf3","license_number":lic["license_number"],"sector_id":lic["sector_id"],"sub_sector_id":lic["sub_sector_id"],"category_id":lic["category_id"]},"_regulator_id":lic["regulator_id"]}); print("new request by server:",r[0],r[1][:300])
        r=await rpc(page,"entity_license_entitlements",{"_entity_id":lic["holder_id"]}); print("entitlement",r[0],[ (x.get("license_number"),x.get("effective_status"),x.get("is_eligible_for_new_activity")) for x in json.loads(r[1])] if r[0]==200 else r[1][:200])
        r=await api(page,"GET","/rest/v1/notifications?select=title,message,created_at&order=created_at.desc&limit=5"); print(r[0],r[1][:900])
    except Exception: await fail(page,S,tag); raise
    c,q=await login(b,OFF,quiet=True)
    r=await api(q,"GET",f"/rest/v1/license_actions?license_id=eq.{L}&action_type=eq.complete_evidence_review&select=id"); print("staff still see review steps:",len(json.loads(r[1])))
    r=await api(q,"POST","/rest/v1/license_actions",{"license_id":"00000000-0000-0000-0000-000000000001","action_type":"suspend","actor_id":"f557d3f4-1cad-4050-872b-5fd9353739cb"}); print("direct history entry:",r)
asyncio.run(run(go))
