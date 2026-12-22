from lib import *
C=open('r_src.txt').read().strip()
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-policy-components/"+C,wait_until="domcontentloaded")
        m=page.locator("main"); await m.get_by_role("button",name="Add source binding").click()
        x=await m.aria_snapshot(); i=x.find("recorded"); print(x[i:i+2600])
        for cb in await m.get_by_role("combobox").all():
            await cb.click(); lb=page.get_by_role("listbox"); await expect(lb).to_be_visible(); print("OPTS",(await lb.get_by_role("option").all_inner_texts())[:40]); await page.keyboard.press("Escape")
    except Exception: await fail(page,"u2"); raise
asyncio.run(run(main))
