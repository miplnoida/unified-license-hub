from lib import *
import re
STEP=os.environ.get("STEP","look")
async def main(b):
    ctx,page=await login(b, 'superadmin')
    try:
        await page.goto(BASE+"/workflows", wait_until="domcontentloaded")
        m=page.locator("main")
        hb=m.get_by_role("button", name=re.compile("^Co-operative Licence Approval"))
        await expect(hb).to_be_visible()
        if await hb.get_attribute("aria-expanded")!="true": await hb.click()
        await m.get_by_role("button", name="Edit Steps").click()
        reg=m.get_by_role("region")
        async def tog(name, want, nth=0):
            cb=reg.get_by_role("checkbox", name="Toggle role "+name, exact=True).nth(nth)
            if (await cb.get_attribute("aria-checked")=="true")!=want:
                await cb.click()
            await expect(cb).to_have_attribute("aria-checked", "true" if want else "false")
        if STEP=="s1":
            nm=reg.get_by_role("textbox", name="Step 1 name")
            await nm.fill("Licensing Officer Review"); await nm.blur()
            await tog("Licensing Officer", True)
            await tog("Super Admin", False)
            await reg.get_by_role("button", name="Add Action").click()
            s_=await reg.aria_snapshot(); i=s_.index("Step Actions"); print(s_[i:i+3000])
            await page.screenshot(path="shots/s6_b.png")
        if STEP=="s2":
            await reg.get_by_role("button", name="Add Action").click()
            await reg.get_by_role("button", name="Save Action").click()
            await expect(reg.get_by_role("button", name="Save Action")).to_have_count(0)
            await reg.get_by_role("button", name="Add another step").click()
            nm=reg.get_by_role("textbox", name="Step 2 name")
            await expect(nm).to_be_visible()
            await nm.fill("Final Decision"); await nm.blur()
            pre=[await c.get_attribute("aria-label") for c in await reg.get_by_role("checkbox", checked=True).all()]
            print("checked after add:", pre)
            await tog("Approver/Decision-Maker", True, 1)
            for lab in pre[1:]:
                n=lab.replace("Toggle role ","")
                if n!="Approver/Decision-Maker": await tog(n, False, 1)
            await reg.get_by_role("button", name="Add Action").nth(1).click()
            cb=reg.get_by_text("What happens next?").locator("xpath=following::button[@role='combobox'][1]")
            await cb.click()
            print("NEXT options:", await page.get_by_role("option").all_inner_texts())
            await page.keyboard.press("Escape")
            s_=await reg.aria_snapshot(); i=s_.rindex("Step Actions"); print(s_[i:i+1500])
            await page.screenshot(path="shots/s6_c.png")
        if STEP=="s3":
            await reg.get_by_role("button", name="Add Action").nth(1).click()
            await reg.get_by_role("button", name="Save Action").click()
            await expect(reg.get_by_role("button", name="Save Action")).to_have_count(0)
            await reg.get_by_role("button", name=re.compile("^(Done|Finish|Exit)")).first.click()
            await reg.get_by_role("button", name="Publish New Version").click()
            await page.wait_for_function("() => document.querySelector('.swal2-popup,[role=dialog],[role=alertdialog]')", timeout=10000)
            for sel in [".swal2-popup","[role=dialog],[role=alertdialog]"]:
                l=page.locator(sel)
                if await l.count(): print("POP:", (await l.first.inner_text())[:600])
            await page.screenshot(path="shots/s6_publish.png")
        if STEP=="s4":
            await reg.get_by_role("button", name=re.compile("^Done")).first.click()
            await reg.get_by_role("button", name="Publish New Version").click()
            d=page.get_by_role("dialog").or_(page.get_by_role("alertdialog"))
            await d.get_by_role("button", name="Publish", exact=True).click()
            await expect(reg.get_by_text(re.compile("Current: v1"))).to_be_visible()
            await page.reload(wait_until="domcontentloaded")
            await page.screenshot(path="shots/s6_published.png")
            print("workflow published v1")
    except Exception:
        print("FAILED at", page.url); await snap(page, 5000); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
