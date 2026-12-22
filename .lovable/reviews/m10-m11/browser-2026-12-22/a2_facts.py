from lib import *
M=open('r_m20.txt').read().strip()
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M,wait_until="domcontentloaded")
        await page.get_by_role("tab",name="Evidence & Facts").click()
        await page.get_by_role("button",name="Add fact definition").click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        for sel in ["#f-type","#f-status","#f-attr"]:
            await d.locator(sel).click()
            lb=page.get_by_role("listbox"); await expect(lb).to_be_visible()
            print(sel,await lb.get_by_role("option").all_inner_texts())
            await lb.get_by_role("option").first.click()
        print((await d.aria_snapshot())[:1500])
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
