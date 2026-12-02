import asyncio, re, sys
from pathlib import Path
from playwright.async_api import async_playwright, expect
from lovable_playwright_defaults import signed_in_context
S = Path(__file__).parent / "screenshots"; S.mkdir(exist_ok=True)
expect.set_options(timeout=40_000)
URL = sys.argv[1]
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(headless=True)
        c = await signed_in_context(b, viewport={"width":1280,"height":1800})
        page = await c.new_page()
        page.on("pageerror", lambda e: print("PAGEERROR:", e))
        try:
            await page.goto(URL, wait_until="domcontentloaded")
            await expect(page.get_by_role("tab", name="Web Users")).to_be_visible()
            print("1 institution page open:", (await page.get_by_role("heading").first.inner_text()))
            await page.get_by_role("tab", name="Web Users").click()
            await expect(page.get_by_text("Web Portal Users")).to_be_visible()
            await expect(page.get_by_text("No web users linked to this entity.")).to_be_visible()
            btn = page.get_by_role("button", name="Create Primary User", exact=True)
            await expect(btn).to_be_visible()
            await page.screenshot(path=str(S/"1_before.png"))
            print("2 no web users; Create Primary User offered")
            await btn.click()
            dlg = page.get_by_role("dialog")
            await expect(dlg).to_be_visible()
            await dlg.get_by_placeholder("First name").fill("Marcia")
            await dlg.get_by_placeholder("Last name").fill("Joseph")
            await dlg.get_by_placeholder("user@example.com").fill("qa-e3-primary@qa.olras.invalid")
            await dlg.get_by_placeholder("Username").fill("qa-e3-primary")
            await dlg.get_by_placeholder("e.g. Compliance Officer").fill("Compliance Manager")
            await dlg.screenshot(path=str(S/"2_form.png"))
            await dlg.get_by_role("button", name="Create Primary User", exact=True).click()
            toast = page.get_by_role("region", name="Notifications alt+T").get_by_role("listitem").first
            await expect(toast).to_be_visible()
            print("3 notice:", re.sub(r"\s+"," ", await toast.inner_text()))
            await page.screenshot(path=str(S/"3_after_submit.png"))
            await expect(page.get_by_role("cell", name="qa-e3-primary@qa.olras.invalid")).to_be_visible()
            print("4 new Primary User listed")
            await page.screenshot(path=str(S/"4_listed.png"))
        except Exception:
            print("FAILED at", page.url)
            print((await page.locator("body").aria_snapshot())[:6000])
            await page.screenshot(path=str(S/"failure.png"))
            raise
        await b.close()
asyncio.run(main())
