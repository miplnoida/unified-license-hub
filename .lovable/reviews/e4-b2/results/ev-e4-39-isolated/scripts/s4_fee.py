from lib import *
import re
STOP=os.environ.get("STOP","")
async def main(b):
    ctx,page=await login(b, 'superadmin')
    try:
        await page.goto(BASE+"/admin/fees", wait_until="domcontentloaded")
        await page.locator("main").get_by_role("button", name="Add Fee").click()
        d=page.get_by_role("dialog", name="New Fee Configuration")
        await expect(d).to_be_visible()
        async def sel(label, opt, exact=True):
            cb=d.get_by_text(label, exact=True).locator("xpath=following::button[@role='combobox'][1]")
            await cb.click()
            o=page.get_by_role("option", name=opt, exact=exact)
            await o.first.click()
        await sel("Sector","Co-operative Financial Institutions")
        await sel("Sub-Sector","Community Co-operatives")
        await sel("Category *","Savings and Credit Co-operative")
        if not await d.get_by_placeholder("e.g. Application Fee").count():
            await d.get_by_role("switch").first.click()
        await d.get_by_placeholder("e.g. Application Fee").fill("Co-operative Licence Application Fee")
        await d.get_by_text("Select fee types...").click()
        await page.get_by_role("option", name="Application Fee (APPLICATION_FEE)", exact=True).click()
        await d.get_by_text("Fee Name *").click()
        cur=d.get_by_text("Currency", exact=True).locator("xpath=following::button[@role='combobox'][1]")
        print("currency default:", await cur.inner_text())
        await cur.click()
        await page.get_by_role("option", name=re.compile("^XCD")).click()
        await d.get_by_placeholder("0.00").first.fill("750")
        await d.screenshot(path="shots/s4_fee_dialog.png")
        if STOP=="1":
            print((await d.aria_snapshot())[:3000]); return
        await d.get_by_role("button", name="Create Fee").click()
        await expect(d).to_have_count(0)
        await page.reload(wait_until="domcontentloaded")
        await page.screenshot(path="shots/s4_fee_saved.png")
        print("fee saved")
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
