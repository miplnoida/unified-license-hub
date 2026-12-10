from lib import *
import re
NAME="Change of Registered Office Notice"
async def main(b):
    ctx,page=await login(b, 'superadmin')
    try:
        await page.goto(BASE+"/admin/forms?tab=post_license", wait_until="domcontentloaded")
        m=page.locator("main")
        await m.get_by_placeholder(re.compile("Search")).first.fill(NAME)
        row=m.get_by_role("row").filter(has_text=NAME)
        await expect(row).to_have_count(1)
        print("ROW:", (await row.aria_snapshot())[:1500])
        await row.get_by_role("combobox").click()
        await page.get_by_role("option", name="Published", exact=True).click()
        for _ in range(3):
            await page.wait_for_function("() => document.querySelector('.swal2-popup,[role=dialog],[role=alertdialog]') || /published/i.test(document.body.innerText)", timeout=10000)
            sw=page.locator(".swal2-popup")
            dl=page.locator("[role=dialog],[role=alertdialog]")
            if await sw.count():
                print("SWAL:", (await sw.inner_text())[:400]); await page.locator(".swal2-confirm").click(); await expect(sw).to_have_count(0); continue
            if await dl.count():
                print("DLG:", (await dl.first.aria_snapshot())[:1500])
                await page.screenshot(path="shots/c9_dialog.png")
                btn=dl.first.get_by_role("button").filter(has_text=re.compile("Publish|Confirm|Yes"))
                await btn.last.click(); await expect(dl).to_have_count(0); continue
            break
        await expect(row.get_by_role("combobox")).to_have_text(re.compile("published", re.I))
        print("published")
        await page.reload(wait_until="domcontentloaded")
        await page.screenshot(path="shots/c9_published.png")
    except Exception:
        print("FAILED at", page.url); await snap(page, 6000); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
