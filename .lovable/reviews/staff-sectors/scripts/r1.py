from lib import *
async def main(b):
    ctx,page=await login(b,"admin")
    await page.goto(BASE+"/admin/operating-structure",wait_until="domcontentloaded")
    await page.get_by_role("tab",name="Sector Coverage",exact=True).click()
    card=page.locator("div.rounded-lg.border").filter(has=page.get_by_role("heading",name="Pension Administration",exact=True))
    await card.get_by_role("button",name="Manage",exact=True).click()
    await page.get_by_role("button",name="+ Add supporting staff").click()
    d=page.get_by_role("dialog",name="Add supporting staff")
    await d.get_by_role("combobox").first.click(); await page.get_by_role("option",name="Avery Laurent",exact=True).click()
    await d.get_by_role("checkbox",name="Licensing & Authorisation").click()
    await d.get_by_role("button",name="Add",exact=True).click()
    t=page.locator("[data-sonner-toast]"); await expect(t.first).to_be_visible(); print("RESULT:", await t.all_inner_texts()); await shot(page,"unassigned-before")
run(main)
