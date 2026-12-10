from lib import *
import re
async def main(b):
    ctx=await b.new_context(viewport={"width":1280,"height":1800}); page=await ctx.new_page(); listeners(page,"public")
    for path in sys.argv[1:]:
        await page.goto(BASE+path, wait_until="domcontentloaded")
        await expect(page.locator("h1, h2").first).to_be_visible()
        try: await page.wait_for_function("() => !document.body.innerText.includes('Loading')", timeout=8000)
        except Exception: pass
        print("=====", path, "->", page.url)
        s=await page.locator("body").aria_snapshot()
        s="\n".join(l for l in s.splitlines() if "/url:" not in l and l.strip()!="- img")
        i=s.find("heading"); print(s[max(0,i-100):][:3500])
        await page.screenshot(path=f"shots/r1_{path.strip('/').replace('/','_')}.png")
asyncio.run(run(main))
