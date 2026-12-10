from lib import *
import re
async def main(b):
    ctx,page=await login(b, 'superadmin'); page.set_default_timeout(12000)
    await page.goto(BASE+"/admin/masters/services", wait_until="domcontentloaded"); await page.wait_for_timeout(2000)
    await page.get_by_role("tab", name="Services", exact=True).click(); await page.wait_for_timeout(1000)
    print("buttons:", [x.strip() for x in await page.locator("main").get_by_role("button").all_inner_texts() if x.strip()][:8])
    await page.locator("main").get_by_role("button", name=re.compile("^Add")).click()
    d=page.get_by_role("dialog"); await expect(d).to_be_visible(); await page.wait_for_timeout(800)
    print((await d.aria_snapshot())[:2200])
asyncio.run(run(main))
