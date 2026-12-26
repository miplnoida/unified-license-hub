from lib import *
ITEMS={"Banking":("Commercial Banking","Commercial Bank Licence","Commercial Bank Licence Application","Registered name of the bank","1500"),
"Real Estate":("Property Development","Residential Developer Licence","Residential Developer Licence Application","Registered name of the developer","100")}
async def form(page,sec):
    sub,cat,name,lab,_=ITEMS[sec]
    if sql(f"select count(*) from form_templates where name='{name}'")=="1":
        return None if sql(f"select status from form_templates where name='{name}'")=="published" else await publish(page,name)
    await page.goto(BASE+"/admin/forms/create",wait_until="domcontentloaded"); m=page.locator("main")
    await m.get_by_role("combobox").filter(has_text="Select sector").click(); await page.get_by_role("option",name=sec,exact=True).click()
    await m.get_by_placeholder("Enter form name").fill(name); await m.get_by_placeholder("Brief form description").fill("Application for a "+cat.lower())
    await m.get_by_role("button",name="Add First Section").click()
    await m.get_by_role("combobox").filter(has_text="Select sub-sector").click(); await page.get_by_role("option",name=sub,exact=True).click()
    cb=m.get_by_role("combobox").filter(has_text="Select category")
    if await cb.count(): await cb.click(); await page.get_by_role("option",name=cat,exact=True).click()
    async def lbl(t):
        i=m.get_by_text("Label",exact=True).locator("xpath=following::input[1]"); await i.fill(t); sw=m.get_by_text("Required",exact=True).locator("xpath=following::button[@role='switch'][1]"); await sw.click(); await expect(sw).to_have_attribute("aria-checked","true")
    await m.get_by_text("Text Input",exact=True).click(); await lbl(lab)
    await m.get_by_text("File Upload",exact=True).click(); await expect(m.get_by_text("Editing: File Upload")).to_be_visible(); await lbl("Certified copy of the articles")
    await m.get_by_role("button",name="Save Form").click(); await expect(page.get_by_text(re.compile("Form saved as Draft"))).to_be_visible(); print("form saved",name)
    await publish(page,name)
async def publish(page,name):
    m=page.locator("main")
    await page.goto(BASE+"/admin/forms?tab=pre_license",wait_until="domcontentloaded"); await m.get_by_placeholder(re.compile("Search")).first.fill(name)
    row=m.get_by_role("row").filter(has_text=name); await expect(row).to_have_count(1); await row.get_by_role("combobox").click(); await page.get_by_role("option",name="Published",exact=True).click()
    pop=page.locator(".swal2-popup"); dl=page.locator("[role=dialog],[role=alertdialog]"); await expect(pop.or_(dl).first).to_be_visible()
    if await pop.count(): await page.locator(".swal2-confirm").click()
    else: await dl.first.get_by_role("button").filter(has_text=re.compile("Publish|Confirm|Yes")).last.click()
    await expect(pop).to_have_count(0); await expect(dl).to_have_count(0)
    await expect(row.get_by_role("combobox")).to_have_text(re.compile("published",re.I)); print("form published",name)
async def fee(page,sec):
    sub,cat,_,_,amt=ITEMS[sec]
    await page.goto(BASE+"/admin/fees",wait_until="domcontentloaded"); await page.locator("main").get_by_role("button",name="Add Fee").click(); d=page.get_by_role("dialog",name="New Fee Configuration")
    for l,o in (("Sector",sec),("Sub-Sector",sub),("Category *",cat)):
        await d.get_by_text(l,exact=True).locator("xpath=following::button[@role='combobox'][1]").click(); await page.get_by_role("option",name=o,exact=True).first.click()
    if not await d.get_by_placeholder("e.g. Application Fee").count(): await d.get_by_role("switch").first.click()
    await d.get_by_placeholder("e.g. Application Fee").fill(cat+" Application Fee"); await d.get_by_text("Select fee types...").click(); await page.get_by_role("option",name="Application Fee (APPLICATION_FEE)",exact=True).click(); await d.get_by_text("Fee Name *").click()
    await d.get_by_text("Currency",exact=True).locator("xpath=following::button[@role='combobox'][1]").click(); await page.get_by_role("option",name=re.compile("^XCD")).click()
    if sec=="Banking":
        await d.get_by_placeholder("0.00").first.fill("-5"); await d.get_by_role("button",name="Create Fee").click(); await page.wait_for_timeout(600); print("T08 negative amount: dialog still open:",await d.count(),[t for t in (await d.locator(".text-destructive").all_inner_texts()) if t.strip()][:3], await toasts(page))
    await d.get_by_placeholder("0.00").first.fill(amt); await d.get_by_role("button",name="Create Fee").click(); await expect(d).to_have_count(0); print("fee saved",cat,amt)
async def main(b):
    ctx,page=await login(b,"admin")
    await page.evaluate("id=>localStorage.setItem('active-regulator-id',id)",R1); await ctx.storage_state(path=str(STATE/"admin.json"))
    for s in sys.argv[1:] or ITEMS:
        await form(page,s); await fee(page,s)
    await shot(page,"cfg-fees")
    print(sql("select t.name,v.version_number,v.status from form_versions v join form_templates t on t.id=v.form_template_id where t.name like '%Licence Application' and t.sector_id in (select id from sectors where name in('Banking','Real Estate'))"))
if __name__=="__main__": run(main)
