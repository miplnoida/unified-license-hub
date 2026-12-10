from lib import *
import re
async def main(b):
    ctx,page=await login(b, 'primaryA'); page.set_default_timeout(15000); m=page.locator("main")
    await page.goto(BASE+"/post-license/new", wait_until="domcontentloaded"); await page.wait_for_timeout(4000)
    cbs=m.get_by_role("combobox"); print("comboboxes:", [(await c.inner_text()).strip()[:60] for c in await cbs.all()])
    await cbs.last.click(); await page.wait_for_timeout(600)
    print("services offered:", [o.strip() for o in await page.get_by_role("option").all_inner_texts()])
    await page.get_by_role("option", name="Change of Registered Office").click(); await page.wait_for_timeout(2500)
    print(" ".join((await m.inner_text()).split())[-700:]); await page.screenshot(path="shots/c10_service_selected.png")
    btn=m.get_by_role("button", name="Proceed to Application"); print("proceed enabled:", await btn.is_enabled())
    if await btn.is_enabled() and os.environ.get("GO")=="1":
        await btn.click(); await page.wait_for_timeout(9000)
        print("now:", page.url.replace(BASE,"")); print(" ".join((await m.inner_text()).split())[:900])
        print("messages:", [t.strip()[:200] for t in await page.locator("[role=status], [data-sonner-toast]").all_inner_texts() if t.strip()][:3])
asyncio.run(run(main))
