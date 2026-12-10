from lib import *
import re
async def main(b):
    ctx,page=await login(b, 'superadmin'); page.set_default_timeout(12000); m=page.locator("main")
    await page.goto(BASE+"/admin/web-users", wait_until="domcontentloaded")
    await m.get_by_role("button", name="Add Web User").click()
    d=page.get_by_role("dialog"); await expect(d).to_be_visible(); await page.wait_for_timeout(1500)
    print((await d.aria_snapshot())[:2500])
    for cb in await d.get_by_role("combobox").all():
        await cb.click(); await page.wait_for_timeout(700)
        print("options:", [o.strip()[:70] for o in await page.get_by_role("option").all_inner_texts()][:12]); await page.keyboard.press("Escape"); await page.wait_for_timeout(300)
asyncio.run(run(main))
