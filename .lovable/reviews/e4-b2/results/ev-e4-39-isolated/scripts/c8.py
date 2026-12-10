from lib import *
import re
SEC="Co-operative Financial Institutions"
async def main(b):
    ctx,page=await login(b, 'superadmin'); page.set_default_timeout(12000); m=page.locator("main")
    try:
        await page.goto(BASE+"/admin/forms?tab=post_license", wait_until="domcontentloaded")
        await m.get_by_role("button", name="Add Post-License Form").click()
        await m.get_by_role("combobox").filter(has_text="Select sector").click(); await page.get_by_role("option", name=SEC, exact=True).click()
        await m.get_by_placeholder("Enter form name").fill("Change of Registered Office Notice")
        await m.get_by_placeholder("Brief form description").fill("Notice of a change to the registered office of a licensed co-operative")
        await m.get_by_role("button", name=re.compile("Add (First )?Section")).first.click(); await page.wait_for_timeout(800)
        for cb in await m.get_by_role("combobox").all():
            t=(await cb.inner_text()).strip()
            if t.startswith("Select"):
                await cb.click(); await page.wait_for_timeout(500)
                opts=[o.strip() for o in await page.get_by_role("option").all_inner_texts()]; print("select", repr(t), "->", opts[:6])
                pick=[o for o in opts if o in("Community Co-operatives","Savings and Credit Co-operative","Change of Registered Office")]
                if pick: await page.get_by_role("option", name=pick[0], exact=True).click()
                else: await page.keyboard.press("Escape")
                await page.wait_for_timeout(500)
        for cb in await m.get_by_role("combobox").all():
            t=(await cb.inner_text()).strip()
            if t.startswith("Select"):
                await cb.click(); await page.wait_for_timeout(500)
                opts=[o.strip() for o in await page.get_by_role("option").all_inner_texts()]; print("select(2)", repr(t), "->", opts[:6])
                pick=[o for o in opts if o in("Savings and Credit Co-operative","Change of Registered Office")]
                if pick: await page.get_by_role("option", name=pick[0], exact=True).click()
                else: await page.keyboard.press("Escape")
                await page.wait_for_timeout(500)
        await m.get_by_text("Text Input", exact=True).click()
        await m.get_by_text("Label", exact=True).locator("xpath=following::input[1]").fill("New registered office address")
        sw=m.get_by_text("Required", exact=True).locator("xpath=following::button[@role='switch'][1]"); await sw.click()
        await page.screenshot(path="shots/c8_builder.png")
        await m.get_by_role("button", name="Save Form").click()
        await expect(page.get_by_text(re.compile("Form saved as Draft"))).to_be_visible()
        print("saved:", page.url.replace(BASE,""))
    except Exception:
        print("FAILED at", page.url); await page.screenshot(path="shots/failure.png"); import traceback; print("ERR:", traceback.format_exc().splitlines()[-1][:300]); 
        print([t.strip()[:150] for t in await page.locator("[role=status], [data-sonner-toast]").all_inner_texts()]); sys.exit(1)
asyncio.run(run(main))
