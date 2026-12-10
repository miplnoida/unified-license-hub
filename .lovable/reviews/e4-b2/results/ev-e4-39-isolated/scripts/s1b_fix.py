from lib import *
import re
async def main(b):
    ctx,page=await login(b, 'superadmin')
    try:
        await page.goto(BASE+"/admin/masters/sectors", wait_until="domcontentloaded")
        m=page.locator("main")
        await m.get_by_placeholder("Search sectors...").fill("Co-operative Financial")
        row=m.get_by_role("row").filter(has_text="Co-operative Financial Institutions")
        await row.get_by_role("button", name="Edit").click()
        d=page.get_by_role("dialog")
        await d.get_by_role("combobox").first.click()
        await page.get_by_role("option", name="Co-operatives Supervision Division", exact=True).click()
        await d.screenshot(path="shots/s1b_sector_edit.png")
        await d.get_by_role("button", name="Update").click()
        await expect(d).to_have_count(0)
        await expect(row.get_by_role("cell", name="Co-operatives Supervision Division")).to_be_visible()
        await page.reload(wait_until="domcontentloaded")
        print("sector regulator corrected")
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
