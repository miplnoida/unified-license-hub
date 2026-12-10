from lib import *
import re
NAME="Co-operative Registration Review"
async def main(b):
    ctx,page=await login(b, 'superadmin')
    try:
        await page.goto(BASE+"/workflows", wait_until="domcontentloaded")
        m=page.locator("main")
        nb=m.get_by_role("button", name="New Workflow")
        await expect(nb).to_be_enabled()
        await expect(m.get_by_text("Co-operative Licence Approval").first).to_be_visible()
        if not await m.get_by_text(NAME).count():
            await nb.click()
            d=page.get_by_role("dialog", name="New Workflow")
            await d.get_by_placeholder("e.g., New License Approval").fill(NAME)
            cb=d.get_by_text("Used For").locator("xpath=following::button[@role='combobox'][1]")
            await cb.click(); await page.get_by_role("option", name="Registration", exact=True).click()
            cb=d.get_by_text("Sector", exact=True).locator("xpath=following::button[@role='combobox'][1]")
            await cb.click(); await page.get_by_role("option", name="Co-operative Financial Institutions", exact=True).click()
            await d.get_by_role("button", name="Create Workflow").click()
            await expect(d).to_have_count(0)
        hb=m.get_by_role("button", name=re.compile("^"+NAME))
        await expect(hb).to_be_visible()
        if await hb.get_attribute("aria-expanded")!="true": await hb.click()
        reg=m.get_by_role("region", name=re.compile("^"+NAME))
        await reg.get_by_role("button", name="Edit Steps").click()
        async def tog(name, want):
            cb=reg.get_by_role("checkbox", name="Toggle role "+name, exact=True).first
            if (await cb.get_attribute("aria-checked")=="true")!=want: await cb.click()
            await expect(cb).to_have_attribute("aria-checked", "true" if want else "false")
        nm=reg.get_by_role("textbox", name="Step 1 name")
        await nm.fill("Registration Review"); await nm.blur()
        await tog("Licensing Officer", True); await tog("Super Admin", False)
        await reg.get_by_role("button", name="Add Action").click()
        await reg.get_by_role("button", name="Save Action").click()
        await expect(reg.get_by_role("button", name="Save Action")).to_have_count(0)
        await reg.get_by_role("button", name=re.compile("^Done")).first.click()
        await reg.get_by_role("button", name="Publish New Version").click()
        d=page.get_by_role("dialog").or_(page.get_by_role("alertdialog"))
        await d.get_by_role("button", name="Publish", exact=True).click()
        await expect(reg.get_by_text(re.compile("Current: v1"))).to_be_visible()
        await page.reload(wait_until="domcontentloaded")
        await page.screenshot(path="shots/s9_regwf.png")
        print("registration workflow published")
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
