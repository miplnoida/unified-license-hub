from lib import *
import re
async def main(b):
    ctx,page=await login(b, 'superadmin')
    try:
        await page.goto(BASE+"/admin/roles", wait_until="domcontentloaded")
        await page.locator("main").get_by_role("button", name="Create Role").click()
        d=page.get_by_role("dialog", name="Create New Role")
        await d.get_by_placeholder("e.g. Licensing Officer").fill("Finance Verification Officer")
        await d.get_by_placeholder("Short description of this role").fill("Verifies declared fee payments against bank records")
        await d.get_by_placeholder("Search e.g. 'approve', 'report'").fill("Fee")
        await d.get_by_role("checkbox", name="View", exact=True).check()
        await d.screenshot(path="shots/s8_role.png")
        await d.get_by_role("button", name="Create Role").click()
        await expect(d).to_have_count(0)
        await page.reload(wait_until="domcontentloaded")
        await page.locator("main").get_by_placeholder("Search roles...").fill("Finance Verification")
        await expect(page.locator("main").get_by_text("Finance Verification Officer").first).to_be_visible()
        print("role created")
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
