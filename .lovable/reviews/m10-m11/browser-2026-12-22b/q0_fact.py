from n_lib import *
A=open('r_a3.txt').read().strip()
async def main(b):
    ctx,page=await login(b,"amloff")
    try:
        tp=await open_wf(page,A)
        await tp.get_by_role("button",name="Record",exact=True).click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible(); print((await d.aria_snapshot())[:5000])
        for cb in await d.get_by_role("combobox").all():
            await cb.click(); lb=page.get_by_role("listbox"); await expect(lb).to_be_visible(); print("OPTS",await lb.get_by_role("option").all_inner_texts()); await page.keyboard.press("Escape")
    except Exception: await fail(page,"q0"); raise
asyncio.run(run(main))
