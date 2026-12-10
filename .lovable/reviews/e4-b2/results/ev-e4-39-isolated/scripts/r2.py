from lib import *
import re
async def main(b):
    ctx=await b.new_context(viewport={"width":1280,"height":1800}); page=await ctx.new_page()
    page.on("pageerror", lambda e: print("PAGEERROR:", str(e)[:300]))
    await page.goto(BASE+"/register", wait_until="domcontentloaded")
    await page.get_by_role("button", name="Start New Registration").click()
    await page.wait_for_function("() => location.pathname !== '/register'", timeout=15000)
    await expect(page.locator("h1, h2, h3").first).to_be_visible()
    print("URL", page.url)
    s=await page.locator("body").aria_snapshot()
    s="\n".join(l for l in s.splitlines() if "/url:" not in l and l.strip()!="- img")
    print(s[:4500])
    await page.screenshot(path="shots/r2_account.png")
asyncio.run(run(main))
