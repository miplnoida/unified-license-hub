from s1 import *
async def m(b):
    ctx,page=await login(b,"struct")
    sh=await manage(page,"Insurance"); await sh.locator("div.rounded-md.border").filter(has_text="Avery Laurent").get_by_role("button",name="Remove",exact=True).click(); a=page.get_by_role("alertdialog"); await expect(a.get_by_text("No open work is affected.")).to_be_visible(); await a.get_by_role("button",name="End responsibility").click()
    for i in range(12):
        await page.wait_for_timeout(500); print(i, await toasts(page), await page.get_by_role("dialog").count(), await page.get_by_role("alertdialog").count())
run(m)
