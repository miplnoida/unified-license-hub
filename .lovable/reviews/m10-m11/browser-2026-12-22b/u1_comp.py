from lib import *
async def pick(page,d,label,name):
    await d.get_by_role("combobox",name=label).click(); lb=page.get_by_role("listbox"); await expect(lb).to_be_visible()
    print(label,"opts",await lb.get_by_role("option").all_inner_texts()); await lb.get_by_role("option",name=name).first.click()
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-policy-components",wait_until="domcontentloaded")
        await page.locator("main").get_by_role("button",name="New component version").click()
        d=page.get_by_role("dialog")
        await pick(page,d,"Policy area","Source bindings"); await pick(page,d,"Supervisory domain",re.compile("AML",re.I)); await pick(page,d,"Regulator","FSRA")
        await d.get_by_role("textbox",name="Code").fill("FSRA-AML-FACT-SOURCES"); await d.get_by_role("textbox",name="Name").fill("FSRA AML/CFT fact sources")
        await d.get_by_role("textbox",name="Purpose (optional)").fill("States which filed return supplies each structured fact.")
        await d.get_by_role("button",name="Create draft").click()
        await expect(page).to_have_url(re.compile(r"policy-components/[0-9a-f-]{36}"),timeout=30000)
        cid=page.url.split("/")[-1].split("?")[0]; open("r_src.txt","w").write(cid); print("SRC",cid)
        m=page.locator("main"); await expect(m.get_by_role("heading",level=1)).to_be_visible()
        x=await m.aria_snapshot(); i=x.find("heading"); print(x[i:i+6000])
    except Exception: await fail(page,"u1"); raise
asyncio.run(run(main))
