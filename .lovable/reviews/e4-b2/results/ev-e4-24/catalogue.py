import asyncio, re
from pathlib import Path
from urllib.parse import quote
from playwright.async_api import async_playwright, expect
S = Path(__file__).parent / "screenshots"; S.mkdir(exist_ok=True)
expect.set_options(timeout=40_000)
BASE = "http://localhost:8080"
PW = Path("/tmp/qa-secrets/qa-e3-primary.pw")
SERVICES = [("new-licence","/applications"),("licence-renewal","/post-license/new"),("licence-variation","/post-license/new"),
 ("licence-surrender","/post-license/new"),("regulatory-returns","/entity/returns"),("regulatory-deadlines","/entity/returns/dashboard"),
 ("fit-and-proper","/entity/correspondence"),("regulatory-requests","/entity/supervisory-actions"),("correspondence","/entity/correspondence"),
 ("conduct-response","/entity/complaint-rfis"),("examinations","/entity/correspondence"),("enforcement-notices","/entity/supervisory-actions"),
 ("portal-access","/profile")]
async def cta(page, route):
    return page.get_by_role("main").get_by_role("button", name=re.compile(r"^Sign In")).first
async def landed(page, route, tag):
    await expect(page).to_have_url(re.compile(re.escape(route) + r"(\?.*)?$"))
    h = page.get_by_role("main").get_by_role("heading").first
    await expect(h).to_be_visible()
    denied = await page.get_by_text(re.compile(r"Access Denied|not available to your account|don't have access", re.I)).count()
    print(f"{tag}: {route} -> heading '{re.sub(chr(10),' ',await h.inner_text())}' refusal_text={denied}")
async def signin(page, slug, route):
    await page.goto(f"{BASE}/licensee-services/{slug}", wait_until="domcontentloaded")
    link = await cta(page, route)
    await expect(link).to_be_visible()
    await link.click()
    await expect(page.locator("#login-email")).to_be_visible()
    await page.locator("#login-email").fill("qa-e3-primary@qa.olras.invalid")
    await page.locator("#login-password").fill(PW.read_text())
    await page.locator("form button[type=submit]").click()
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(headless=True)
        c = await b.new_context(viewport={"width":1280,"height":1800})
        page = await c.new_page()
        page.on("pageerror", lambda e: print("PAGEERROR:", e))
        try:
            await page.goto(BASE + "/licensee-services", wait_until="domcontentloaded")
            cards = page.locator('main a[href^="/licensee-services/"]')
            await expect(cards.first).to_be_visible()
            hrefs = sorted(set([await a.get_attribute("href") for a in await cards.all()]))
            print("A0 catalogue lists", len(hrefs), "services signed out")
            await signin(page, "regulatory-returns", "/entity/returns")
            await landed(page, "/entity/returns", "A1 sign-in from service page")
            await page.screenshot(path=str(S/"1_returns_after_signin.png"))
            for slug, route in SERVICES:
                await page.goto(f"{BASE}/licensee-services/{slug}", wait_until="domcontentloaded")
                link = await cta(page, route)
                await expect(link).to_be_visible()
                await link.click()
                await landed(page, route, f"A2 {slug}")
                await page.screenshot(path=str(S/f"2_{slug}.png"))
            await page.reload(wait_until="domcontentloaded")
            await landed(page, "/profile", "C1 after reload")
            await page.goto(BASE + "/licensee-services", wait_until="domcontentloaded")
            await expect(cards.first).to_be_visible()
            h2 = sorted(set([await a.get_attribute("href") for a in await cards.all()]))
            print("C2 catalogue signed in lists", len(h2), "services; same as signed out:", h2 == hrefs)
            c2 = await b.new_context(viewport={"width":1280,"height":1800})
            p2 = await c2.new_page()
            await signin(p2, "regulatory-deadlines", "/entity/returns/dashboard")
            await landed(p2, "/entity/returns/dashboard", "C3 second session sign-in")
            await p2.goto(BASE + "/licensee-services", wait_until="domcontentloaded")
            cards2 = p2.locator('main a[href^="/licensee-services/"]')
            await expect(cards2.first).to_be_visible()
            h3 = sorted(set([await a.get_attribute("href") for a in await cards2.all()]))
            print("C4 second session catalogue same:", h3 == hrefs)
        except Exception:
            print("FAILED at", page.url)
            print((await page.locator("body").aria_snapshot())[:5000])
            await page.screenshot(path=str(S/"failure.png"))
            raise
        await b.close()
asyncio.run(main())
