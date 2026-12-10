from lib import *
import re
WHO=os.environ.get("WHO","regA")
async def main(b):
    ctx,page=await login(b, WHO, fresh=True)
    try:
        print("landing after sign-in:", page.url)
        await expect(page.locator("main").first).to_be_visible()
        await page.wait_for_function("() => !document.body.innerText.includes('Loading')", timeout=15000)
        links=await page.locator("aside a, nav a").all_inner_texts(); print("menu:", [l.strip() for l in links if l.strip()])
        await snap(page, 2500)
        await page.screenshot(path=f"shots/j2_{WHO}_landing.png")
        await page.goto(BASE+"/applications", wait_until="domcontentloaded")
        await expect(page.locator("main h1").first).to_be_visible()
        await page.wait_for_function("() => !document.body.innerText.includes('Loading')", timeout=15000)
        print("==== /applications")
        await expect(page.locator("main").get_by_role("row").nth(1)).to_be_visible()
        s_=await page.locator("main").aria_snapshot(); i=s_.index("Export CSV"); print("\n".join(l for l in s_[i:].splitlines() if "/url:" not in l and l.strip()!="- img")[:3000])
        await page.screenshot(path=f"shots/j2_{WHO}_applications.png")
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); raise
asyncio.run(run(main))
