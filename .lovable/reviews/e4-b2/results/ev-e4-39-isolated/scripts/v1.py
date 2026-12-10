from lib import *
import re
async def main(b):
    ctx,page=await login(b, 'reviewer', fresh=True)
    try:
        print("landing:", page.url)
        links=await page.locator("aside a, nav a").all_inner_texts(); print("menu:", [l.strip() for l in links if l.strip()])
        await page.goto(BASE+"/admin/registration-review", wait_until="domcontentloaded")
        await expect(page.locator("main h1").first).to_be_visible()
        await page.wait_for_function("() => !document.body.innerText.includes('Loading')", timeout=15000)
        await snap(page, 3500)
        await page.screenshot(path="shots/v1_regreview.png")
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); raise
asyncio.run(run(main))
