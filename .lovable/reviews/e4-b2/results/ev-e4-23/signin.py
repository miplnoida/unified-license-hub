import asyncio, os, secrets, re
from pathlib import Path
from playwright.async_api import async_playwright, expect
S = Path(__file__).parent / "screenshots"; S.mkdir(exist_ok=True)
expect.set_options(timeout=40_000)
BASE = "http://localhost:8080"
TMP = Path("/tmp/qa-secrets/qa-e3-primary.tmp")
NEW = Path("/tmp/qa-secrets/qa-e3-primary.pw")
STATE = Path("/tmp/qa-secrets/qa-e3-primary.state.json")
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(headless=True)
        c = await b.new_context(viewport={"width":1280,"height":1800})
        page = await c.new_page()
        page.on("pageerror", lambda e: print("PAGEERROR:", e))
        try:
            await page.goto(BASE + "/login", wait_until="domcontentloaded")
            await expect(page.locator("#login-email")).to_be_visible()
            await page.locator("#login-email").fill("qa-e3-primary@qa.olras.invalid")
            await page.locator("#login-password").fill(TMP.read_text())
            await page.locator("form button[type=submit]").click()
            await expect(page).to_have_url(re.compile(r"/change-password"))
            await expect(page.get_by_label("New Password", exact=True)).to_be_visible()
            print("1 signed in with temporary password; forced password change shown")
            await page.screenshot(path=str(S/"1_forced_change.png"))
            new = secrets.token_urlsafe(14) + "aA1!"
            NEW.write_text(new); os.chmod(NEW, 0o600)
            await page.get_by_label("New Password", exact=True).fill(new)
            await page.get_by_label("Confirm New Password", exact=True).fill(new)
            await page.locator("form button[type=submit]").click()
            await expect(page).to_have_url(re.compile(r"/dashboard"))
            await expect(page.get_by_role("navigation").first).to_be_visible()
            print("2 password changed; landed on", page.url)
            await page.screenshot(path=str(S/"2_dashboard.png"))
            await c.storage_state(path=str(STATE)); os.chmod(STATE, 0o600)
            links = await page.get_by_role("navigation").get_by_role("link").all_inner_texts()
            print("3 menu:", " | ".join(re.sub(r"\s+"," ",l).strip() for l in links))
        except Exception:
            print("FAILED at", page.url)
            print((await page.locator("body").aria_snapshot())[:5000])
            await page.screenshot(path=str(S/"failure.png"))
            raise
        await b.close()
asyncio.run(main())
