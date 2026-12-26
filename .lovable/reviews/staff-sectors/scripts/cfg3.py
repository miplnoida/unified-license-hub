from lib import *
async def wf(ctx,page,sec):
    name=f"{sec} Licence Approval"; m=page.locator("main")
    await page.goto(BASE+"/workflows",wait_until="domcontentloaded"); nb=m.get_by_role("button",name="New Workflow"); await expect(nb).to_be_enabled()
    hb=m.get_by_role("button",name=re.compile("^"+name))
    if sql(f"select count(*) from approval_workflows where name='{name}'")=="0":
        await nb.click(); d=page.get_by_role("dialog",name="New Workflow")
        if await d.get_by_text("Regulator",exact=False).count():
            cb=d.get_by_text(re.compile("^Regulator")).first.locator("xpath=following::button[@role='combobox'][1]"); await cb.click(); await page.get_by_role("option",name="QA-B1 Regulator",exact=True).click()
        await d.get_by_placeholder("e.g., New License Approval").fill(name)
        await d.get_by_text("Used For").locator("xpath=following::button[@role='combobox'][1]").click(); await page.get_by_role("option",name=re.compile("Pre.?(Licen[cs]e|Application)",re.I)).first.click()
        await d.get_by_text("Sector",exact=True).locator("xpath=following::button[@role='combobox'][1]").click(); await page.get_by_role("option",name=sec,exact=True).click()
        await d.get_by_role("button",name="Create Workflow").click(); await expect(d).to_have_count(0); print("created",name)
    await expect(hb).to_be_visible()
    if await hb.get_attribute("aria-expanded")!="true": await hb.click()
    await m.get_by_role("button",name="Edit Steps").click(); reg=m.get_by_role("region")
    async def tog(n,want,nth=0):
        cb=reg.get_by_role("checkbox",name="Toggle role "+n,exact=True).nth(nth)
        if (await cb.get_attribute("aria-checked")=="true")!=want: await cb.click()
        await expect(cb).to_have_attribute("aria-checked","true" if want else "false")
    nm=reg.get_by_role("textbox",name="Step 1 name")
    if not await nm.count(): await snap(page,3000)
    # refusal: blank step name
    old=await nm.input_value(); await nm.fill(""); await nm.blur(); await page.wait_for_timeout(500); print("blank step name:",[t for t in await reg.locator(".text-destructive,[role=alert]").all_inner_texts() if t.strip()][:2], await toasts(page))
    await nm.fill("Licensing Officer Review"); await nm.blur(); await tog("Licensing Officer",True); await tog("Super Admin",False)
    await reg.get_by_role("button",name="Add Action").click(); await reg.get_by_role("button",name="Save Action").click(); await expect(reg.get_by_role("button",name="Save Action")).to_have_count(0)
    await reg.get_by_role("button",name="Add another step").click(); nm=reg.get_by_role("textbox",name="Step 2 name"); await expect(nm).to_be_visible(); await nm.fill("Final Decision"); await nm.blur()
    pre=[await c.get_attribute("aria-label") for c in await reg.get_by_role("checkbox",checked=True).all()]
    await tog("Approver/Decision-Maker",True,1)
    for lab in pre[1:]:
        n=lab.replace("Toggle role ","")
        if n!="Approver/Decision-Maker" and lab.startswith("Toggle role"): await tog(n,False,1)
    await reg.get_by_role("button",name="Add Action").nth(1).click(); await reg.get_by_role("button",name="Save Action").click(); await expect(reg.get_by_role("button",name="Save Action")).to_have_count(0)
    await shot(page,"T01-05-"+sec.replace(" ",""))
    await reg.get_by_role("button",name=re.compile("^Done")).first.click(); await reg.get_by_role("button",name="Publish New Version").click()
    d=page.get_by_role("dialog").or_(page.get_by_role("alertdialog")); await d.get_by_role("button",name="Publish",exact=True).click(); await expect(reg.get_by_text(re.compile("Current: v1"))).to_be_visible(); print("published",name)
async def main(b):
    ctx,page=await login(b,"admin")
    for s in sys.argv[1:] or ["Banking","Real Estate"]: await wf(ctx,page,s)
if __name__=="__main__": run(main)
