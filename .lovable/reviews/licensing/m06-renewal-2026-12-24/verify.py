import sys,re
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from h import *
S=Path(__file__).parent/"screenshots"; M=json.loads((Path(__file__).parent/"created.json").read_text())
L171="fbf99bf8-f6b1-46da-9611-4c4f3a63194c"
async def pick(page,tag):
    await page.locator("#service").click(); await expect(page.get_by_role("option").first).to_be_visible()
    print(tag,"services:",await page.get_by_role("option").all_inner_texts())
    await page.get_by_role("option",name="Property Developer Licence Renewal",exact=True).click()
    r=page.get_by_text(re.compile(r"form\(s\) found|No form configured")); await expect(r.first).to_be_visible()
    try: await expect(page.get_by_text("form(s) found")).to_be_visible(timeout=8000)
    except AssertionError: pass
    print(tag,await r.first.inner_text(),"| proceed:",await page.get_by_role("button",name="Proceed to Application").is_enabled()); await page.screenshot(path=str(S/f"v_{tag}.png"))
async def go(b):
    ctx,page=await login(b,"super_admin",quiet=True)
    print("form set",(await rpc(page,"post_license_service_form_set",{"_service_id":M["service"],"_license_id":L171})))
    print("fee",(await rpc(page,"license_fee_resolve",{"_license_id":L171,"_matter_kind":"renewal"})))
    l172=json.loads((await api(page,"GET","/rest/v1/licenses?license_number=eq.LIC-2026-000172&select=id"))[1])[0]["id"]
    print("emerald",(await rpc(page,"post_license_service_form_set",{"_service_id":M["service"],"_license_id":l172})))
    await page.goto(BASE+"/admin/forms?tab=post_license",wait_until="domcontentloaded")
    await expect(page.locator("main").get_by_role("textbox").first).to_be_visible(timeout=40000); await page.locator("main").get_by_role("textbox").first.fill("Property Developer")
    await expect(page.get_by_text("Property Developer Licence Renewal Form").first).to_be_visible(timeout=30000); await page.screenshot(path=str(S/"v_forms.png")); print("form listed")
    await page.goto(BASE+"/admin/master-configuration",wait_until="domcontentloaded"); await page.screenshot(path=str(S/"v_mc.png"))
    await page.goto(BASE+"/admin/workflows",wait_until="domcontentloaded")
    c,p=await login(b,"qa-m04-primary@qa.olras.invalid",quiet=True)
    async def fake(route):
        resp=await route.fetch(); j=await resp.json(); row=dict(j[0]); row.update(license_id=L171,license_number="LIC-2026-000171",sector_id="7cdfbbba-ee15-4da1-a88a-41845255dcc2",sector_name="Real Estate",sub_sector_id="c1595a5b-83ab-4342-b844-ba505732f8d5",sub_sector_name="Property Developers",category_id="0446439e-daae-4034-99ea-4b4a89acdece",category_name="Residential",regulator_id="074dbd46-12dd-43da-9076-8a335d88b9cf",valid_until="2027-12-17T00:00:00+00:00")
        await route.fulfill(response=resp,json=[row])
    await p.route("**/rpc/entity_license_entitlements*",fake)
    await p.goto(BASE+"/post-license/new",wait_until="domcontentloaded"); await expect(p.get_by_text("Select Licence & Service",exact=True)).to_be_visible(timeout=40000)
    await expect(p.get_by_text("LIC-2026-000171").first).to_be_visible(); await pick(p,"lic171")
    try:
        c2,q=await login(b,"janelle.osborne@qa.olras.invalid",quiet=True)
        await q.goto(BASE+"/post-license/new",wait_until="domcontentloaded"); await expect(q.get_by_text("LIC-2026-000172").first).to_be_visible(timeout=40000); await pick(q,"emerald")
    except AssertionError as e: print("janelle:",str(e)[:200])
asyncio.run(run(go))
