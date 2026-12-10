from lib import *
import re
async def main(b):
    ctx,page=await login(b, 'superadmin')
    try:
        await page.goto(BASE+"/workflows", wait_until="domcontentloaded")
        m=page.locator("main")
        hb=m.get_by_role("button", name=re.compile("^Co-operative Licence Approval"))
        await expect(hb).to_be_visible()
        if await hb.get_attribute("aria-expanded")!="true": await hb.click()
        await m.get_by_role("button", name="Edit Steps").click()
        reg=m.get_by_role("region")
        await expect(reg.get_by_role("textbox", name="Step 2 name")).to_be_visible()
        s_=await reg.aria_snapshot(); i=s_.index("Step 2"); print(s_[i-200:i+3500])
        await reg.get_by_role("button", name="Add Action").nth(1).click()
        s_=await reg.aria_snapshot(); i=s_.rindex("Step Actions"); print("=====AFTER ADD\n", s_[i:i+2500])
        for c in await reg.get_by_role("combobox").all():
            t=(await c.inner_text()).strip()
            print("combobox:", t[:60])
    except Exception:
        print("FAILED at", page.url); await snap(page, 5000); raise
asyncio.run(run(main))
