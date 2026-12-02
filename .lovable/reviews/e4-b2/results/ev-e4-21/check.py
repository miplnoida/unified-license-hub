import asyncio
from pathlib import Path
from playwright.async_api import async_playwright, expect
from lovable_playwright_defaults import signed_in_context

S = Path(__file__).parent / "screenshots"; S.mkdir(parents=True, exist_ok=True)
expect.set_options(timeout=20_000)
B = "http://localhost:8080"

async def main():
    async with async_playwright() as pw:
        browser = await pw.chromium.launch(headless=True)
        context = await signed_in_context(browser, viewport={"width": 1280, "height": 1800})
        page = await context.new_page()
        page.on("pageerror", lambda e: print("PAGEERROR:", e))
        try:
            await page.goto(B + "/profile", wait_until="domcontentloaded")
            await expect(page.get_by_text("QA-E4 Administrator").first).to_be_visible()
            print("check 0 ok: signed in as qa-e4-admin")

            for i, path in enumerate(["/applications", "/payments"], 1):
                await page.goto(B + path, wait_until="domcontentloaded")
                await expect(page.get_by_role("heading", name="Access Denied", exact=True)).to_be_visible()
                await page.screenshot(path=str(S / f"{i}_denied{path.replace('/','_')}.png"))
                print(f"check {i} ok: {path} shows the access notice")

            await page.goto(B + "/settings/branding", wait_until="domcontentloaded")
            await expect(page.get_by_role("button", name="Back", exact=True)).to_be_visible()
            await expect(page.get_by_text("Primary Logo")).to_be_visible()
            for name in ["Save Changes", "Upload", "Add Link", "Add Social"]:
                await expect(page.get_by_role("button", name=name)).to_have_count(0)
            await page.screenshot(path=str(S / "3_branding.png"))
            print("check 3 ok: Branding opens read-only, no change buttons")

            await page.goto(B + "/settings/security", wait_until="domcontentloaded")
            await expect(page.get_by_text("Password Policy")).to_be_visible()
            await expect(page.get_by_role("button", name="Save Changes")).to_have_count(0)
            await page.screenshot(path=str(S / "4_security.png"))
            print("check 4 ok: Security Settings has no Save Changes")

            await page.goto(B + "/admin/master-data", wait_until="domcontentloaded")
            await expect(page.get_by_role("tab", name="Data Types", exact=True)).to_be_visible()
            await expect(page.get_by_role("button", name="Add Type")).to_have_count(0)
            await page.get_by_role("tab", name="Data Items", exact=True).click()
            await expect(page.get_by_role("tab", name="Data Items", exact=True)).to_have_attribute("data-state", "active")
            for name in ["Add Item", "Import"]:
                await expect(page.get_by_role("button", name=name)).to_have_count(0)
            await page.screenshot(path=str(S / "5_master_data.png"))
            print("check 5 ok: Master Data has no add/import buttons")
        except Exception:
            print("FAILED at", page.url)
            snap = await page.locator("body").aria_snapshot(); print(snap[-2500:])
            await page.screenshot(path=str(S / "failure.png"))
            raise
        await browser.close()
asyncio.run(main())
