from lib import *
import re
async def main(b):
    ctx,page=await login(b, os.environ.get("WHO","regA")); page.set_default_timeout(12000)
    await page.goto(BASE+"/post-license/new", wait_until="domcontentloaded"); await page.wait_for_timeout(5000)
    print("url:", page.url.replace(BASE,"")); print(" ".join((await page.locator("body").inner_text()).split())[:900])
    print("nav:", [x.strip() for x in await page.locator("aside, nav").first.get_by_role("link").all_inner_texts()][:30])
    await page.screenshot(path="shots/c1_postlicence_new.png")
asyncio.run(run(main))
