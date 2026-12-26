from lib import *
LIC="Licensing & Authorisation"
async def cov(page):
    await page.goto(BASE+"/admin/operating-structure",wait_until="domcontentloaded"); await page.get_by_role("tab",name="Sector Coverage",exact=True).click()
async def manage(page,sector):
    await cov(page)
    card=page.locator("div.rounded-lg.border").filter(has=page.get_by_role("heading",name=sector,exact=True)); await card.get_by_role("button",name="Manage",exact=True).click()
    sh=page.get_by_role("dialog",name=sector); await expect(sh).to_be_visible(); return sh
async def toast(page,txt):
    await expect(page.locator("[data-sonner-toast]").filter(has_text=re.compile(txt)).first).to_be_visible()
async def add(page,sector,person,area=LIC,expect_toast="Supporting staff added",frm=None,to=None):
    sh=await manage(page,sector); await sh.get_by_role("button",name="+ Add supporting staff").click()
    d=page.get_by_role("dialog",name="Add supporting staff"); await d.get_by_role("combobox").first.click(); await page.get_by_role("option",name=person,exact=True).click()
    await d.get_by_role("checkbox",name=area).click()
    if frm or to:
        await d.get_by_role("button",name=re.compile("Advanced")).click()
        if frm: await d.locator("input[type=date]").nth(0).fill(frm)
        if to: await d.locator("input[type=date]").nth(1).fill(to)
    await d.get_by_role("button",name="Add",exact=True).click()
    await toast(page,expect_toast)
def db(n): return sql(f"select s.name||case when ss.ended_at is null then '' else ' ENDED' end from staff_portfolio_scopes ss join staff_portfolios p on p.id=ss.portfolio_id join sectors s on s.id=ss.sector_id join regulatory_functions f on f.id=p.regulatory_function_id where p.user_id='{uid(n)}' and f.key='licensing' order by ss.created_at").split("\n")
async def main(b):
    ctx,page=await login(b,"struct")
    # 1
    sh=await manage(page,"Banking"); await sh.get_by_role("button",name="Set lead").click()
    d=page.get_by_role("dialog",name="Set sector lead"); await d.get_by_role("combobox").first.click(); await page.get_by_role("option",name="Avery Laurent",exact=True).click()
    await d.get_by_role("button",name="Assign lead").click(); await toast(page,"Sector lead assigned"); await expect(sh.get_by_text("Avery Laurent",exact=True)).to_be_visible()
    await shot(page,"S01"); print("S1 A assigned to Banking:",db(101))
    # 2, 3
    await add(page,"Insurance","Avery Laurent"); await shot(page,"S02"); print("S2:",db(101))
    await add(page,"Real Estate","Avery Laurent"); await shot(page,"S03"); print("S3:",db(101))
    # 4, 5
    await add(page,"Banking","Brianna Joseph"); print("S4:",db(102))
    await add(page,"Banking","Caleb Augustin"); print("S5:",db(103))
    # 6
    sh=await manage(page,"Banking")
    for n in ["Avery Laurent","Brianna Joseph","Caleb Augustin"]: await expect(sh.get_by_text(n,exact=True)).to_be_visible()
    await shot(page,"S06"); print("S6 all three under Banking after a fresh load")
    # 7
    sh=await manage(page,"Insurance"); await sh.get_by_role("button",name="Remove",exact=True).click(); a=page.get_by_role("alertdialog"); await expect(a.get_by_text("No open work is affected.")).to_be_visible(); await shot(page,"S07-confirm")
    await a.get_by_role("button",name="End responsibility").click(); await toast(page,"Sector responsibilities ended"); await expect(sh.get_by_text("Avery Laurent",exact=True)).to_have_count(0); print("S7:",db(101))
    # 8
    sh=await manage(page,"Banking"); row=sh.locator("div.rounded-md.border").filter(has_text="Brianna Joseph"); await row.get_by_role("button",name="Remove",exact=True).click(); a=page.get_by_role("alertdialog"); await a.get_by_role("button",name="End responsibility").click(); await toast(page,"Sector responsibilities ended")
    await expect(sh.get_by_text("Brianna Joseph",exact=True)).to_have_count(0); await expect(sh.get_by_text("Avery Laurent",exact=True)).to_be_visible(); await expect(sh.get_by_text("Caleb Augustin",exact=True)).to_be_visible(); await shot(page,"S08"); print("S8 A",db(101),"B",db(102),"C",db(103))
    # 9
    await add(page,"Banking","Caleb Augustin"); print("S9 after adding again:",db(103), "open rows:",sql(f"select count(*) from staff_portfolio_scopes ss join staff_portfolios p on p.id=ss.portfolio_id where p.user_id='{uid(103)}' and ss.ended_at is null"))
    # unassigned sector
    await add(page,"Pension Administration","Avery Laurent"); await shot(page,"S-unassigned-after"); print("Unassigned sector:",db(101),"| sector regulator:",sql("select coalesce(regulator_id::text,'none') from sectors where name='Pension Administration'"))
if __name__=="__main__": run(main)
