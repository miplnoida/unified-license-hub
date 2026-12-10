from lib import *
import re
CSD="22ac9416-074c-458d-a837-40e26a6c9384"
STEP=os.environ.get("STEP","create")
async def main(b):
    ctx,page=await login(b, 'superadmin')
    try:
        await page.goto(BASE+"/dashboard", wait_until="domcontentloaded")
        await page.evaluate("id => localStorage.setItem('active-regulator-id', id)", CSD)
        await ctx.storage_state(path=str(STATE/"superadmin.json"))
        await page.goto(BASE+"/workflows", wait_until="domcontentloaded")
        m=page.locator("main")
        nb=m.get_by_role("button", name="New Workflow")
        await expect(nb).to_be_enabled()
        if STEP=="create":
            await nb.click()
            d=page.get_by_role("dialog", name="New Workflow")
            await d.get_by_placeholder("e.g., New License Approval").fill("Co-operative Licence Approval")
            cb=d.get_by_text("Used For").locator("xpath=following::button[@role='combobox'][1]")
            await cb.click()
            print("USED FOR options:", await page.get_by_role("option").all_inner_texts())
            await page.get_by_role("option", name=re.compile("Pre.?(Licen[cs]e|Application)", re.I)).first.click()
            cb=d.get_by_text("Sector", exact=True).locator("xpath=following::button[@role='combobox'][1]")
            await cb.click()
            opts=await page.get_by_role("option").all_inner_texts()
            print("SECTOR options:", opts, "stored:", await page.evaluate("localStorage.getItem('active-regulator-id')"))
            await page.get_by_role("option", name="Co-operative Financial Institutions", exact=True).click()
            await d.screenshot(path="shots/s5_new.png")
            await d.get_by_role("button", name="Create Workflow").click()
            await expect(d).to_have_count(0)
        await expect(m.get_by_text("Co-operative Licence Approval").first).to_be_visible()
        await snap(page, 3500)
        await page.screenshot(path="shots/s5_b.png")
    except Exception:
        print("FAILED at", page.url); await snap(page, 5000); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
