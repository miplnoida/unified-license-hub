import asyncio, re
from pathlib import Path
from playwright.async_api import async_playwright, expect
from lovable_playwright_defaults import signed_in_context
S = Path(__file__).parent/"screenshots"; S.mkdir(exist_ok=True)
expect.set_options(timeout=30_000)
BASE="http://localhost:8080"; ENT="c25f633d-2b01-4e80-9b7d-0aa5a48c6402"
async def settle(page):
    await expect(page.locator('main [aria-label="breadcrumb"], main h1, main h2, h1').first).to_be_visible()
    await page.wait_for_function("""() => { const t=(document.querySelector('main')||document.body).innerText; const w=window; const now=Date.now();
      if (w.__lt!==t){ w.__lt=t; w.__ls=now; return false } return now-w.__ls>1800 && !document.querySelector('.animate-spin,.animate-pulse') }""", timeout=40000)
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(headless=True)
        c=await signed_in_context(b, viewport={"width":1280,"height":1800})
        page=await c.new_page()
        page.on("pageerror", lambda e: print("PAGEERROR:", e))
        try:
            await page.goto(BASE+"/dashboard", wait_until="domcontentloaded"); await settle(page)
            print("signed in as:", re.sub(r"\s+"," ",await page.get_by_role("banner").inner_text())[-120:])
            await page.goto(BASE+f"/admin/licensees/{ENT}", wait_until="domcontentloaded"); await settle(page)
            t = re.sub(r"\s+"," ",await page.locator("main").inner_text())
            print("W1 institution record page:", t[:300]); await page.screenshot(path=str(S/"1_institution_record.png"))
            await page.goto(BASE+"/admin/web-users", wait_until="domcontentloaded"); await settle(page)
            box = page.get_by_placeholder(re.compile("Search", re.I)).first
            await box.fill("qa-e3-primary"); await settle(page)
            rows = await page.get_by_role("main").get_by_role("row").all_inner_texts()
            print("W2 Licensee Web Users page, search 'qa-e3-primary':", [re.sub(r"\s+"," ",r)[:200] for r in rows]); await page.screenshot(path=str(S/"2_web_users_page.png"))
        except Exception:
            print("FAILED at", page.url); print((await page.locator("body").aria_snapshot())[:3000]); await page.screenshot(path=str(S/"failure.png")); raise
        await b.close()
asyncio.run(main())
