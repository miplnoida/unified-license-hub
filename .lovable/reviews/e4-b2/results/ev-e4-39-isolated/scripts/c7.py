from lib import *
import re
async def main(b):
    ctx,page=await login(b, 'superadmin'); page.set_default_timeout(12000); m=page.locator("main")
    await page.goto(BASE+"/admin/forms?tab=post_license", wait_until="domcontentloaded")
    await m.get_by_role("button", name="Add Post-License Form").click(); await page.wait_for_timeout(2500)
    print("url:", page.url.replace(BASE,""))
    s=await m.aria_snapshot(); s="\n".join(l for l in s.splitlines() if "/url:" not in l and "- img" not in l and "listitem" not in l and "link" not in l)
    print(s[:1400])
    for cb in await m.get_by_role("combobox").all():
        t=(await cb.inner_text()).strip()
        if await cb.is_disabled(): print("combobox", t, "(disabled)"); continue
        await cb.click(); await page.wait_for_timeout(600)
        print("combobox", repr(t), "->", [o.strip()[:50] for o in await page.get_by_role("option").all_inner_texts()][:8]); await page.keyboard.press("Escape"); await page.wait_for_timeout(300)
asyncio.run(run(main))
