import asyncio, re
from pathlib import Path
from playwright.async_api import async_playwright, expect
from lovable_playwright_defaults import signed_in_context
D=Path(__file__).parent; S=D/"screenshots"; S.mkdir(exist_ok=True); A=D/"aria"; A.mkdir(exist_ok=True)
expect.set_options(timeout=30_000)
BASE="http://localhost:8080"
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
            await page.goto(BASE+"/admin/audit-logs", wait_until="domcontentloaded"); await settle(page)
            box = page.get_by_placeholder(re.compile("Search", re.I)).first
            await box.fill("profile_updated"); await settle(page)
            rows = await page.get_by_role("main").get_by_role("row").all_inner_texts()
            print("G1 activity log, search 'profile_updated':", len(rows)-1, "rows"); [print("   ", re.sub(r"\s+"," ",r)[:230]) for r in rows[:5]]
            await page.screenshot(path=str(S/"1b_activity_log_profile_updated.png")); (A/"activity_log_b.txt").write_text(await page.get_by_role("main").aria_snapshot())
        except Exception:
            print("FAILED at", page.url); print((await page.locator("body").aria_snapshot())[:3000]); await page.screenshot(path=str(S/"failure.png")); raise
        await b.close()
asyncio.run(main())
