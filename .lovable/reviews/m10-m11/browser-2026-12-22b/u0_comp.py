from lib import *
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-policy-components",wait_until="domcontentloaded")
        await expect(page.get_by_role("heading",level=1)).to_be_visible()
        m=page.locator("main"); print((await m.aria_snapshot())[:2500])
        nb=m.get_by_role("button",name=re.compile("New|Create|Add",re.I)).first; await nb.click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible(); print("DIALOG\n",(await d.aria_snapshot())[:3500])
        for cb in await d.get_by_role("combobox").all():
            await cb.click(); lb=page.get_by_role("listbox"); await expect(lb).to_be_visible(); print("OPTS",await lb.get_by_role("option").all_inner_texts()); await page.keyboard.press("Escape")
    except Exception: await fail(page,"u0"); raise
asyncio.run(run(main))
