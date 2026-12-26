from lib import *
async def main(b):
    ctx,page=await login(b,"admin")
    async def pick(d,ph,opt): await d.get_by_role("combobox").filter(has_text=ph).click(); await page.get_by_role("option",name=opt,exact=True).click()
    async def add(tab,label,parents,name,expect_ok=True):
        await page.goto(BASE+"/admin/masters/sectors",wait_until="domcontentloaded"); await page.get_by_role("tab",name=tab,exact=True).click()
        await page.get_by_role("button",name=f"Add {label}",exact=True).click(); d=page.get_by_role("dialog")
        for ph,o in parents: await pick(d,ph,o)
        await d.get_by_placeholder(f"Enter {label.lower()} name...").fill(name); await d.get_by_role("button",name="Create",exact=True).click()
        if expect_ok:
            await expect(d).to_have_count(0); await page.reload(wait_until="domcontentloaded"); await page.get_by_role("tab",name=tab,exact=True).click(); await page.get_by_placeholder(re.compile("Search")).first.fill(name); await expect(page.get_by_role("cell",name=name,exact=True)).to_be_visible(); print("OK",label,name,"after reload")
        else:
            t=page.locator("[data-sonner-toast],[role=status]").filter(has_text=re.compile("Duplicate|required")); await expect(t.first).to_be_visible(); print("REFUSED",label,repr(name),(await t.first.inner_text()).replace("\n"," "))
    for sec,sub,cat in [("Banking","Commercial Banking","Commercial Bank Licence"),("Real Estate","Property Development","Residential Developer Licence")]:
        await add("Sub-Sectors","Sub-Sector",[("Select sector...",sec)],sub); await add("Categories","Category",[("Select sector...",sec),("Select sub-sector...",sub)],cat)
    n=sql("select (select count(*) from sectors),(select count(*) from sub_sectors),(select count(*) from categories)")
    await add("Sectors","Sector",[],"Banking",False); await add("Sub-Sectors","Sub-Sector",[("Select sector...","Banking")],"Commercial Banking",False); await add("Sectors","Sector",[],"",False)
    print("counts before/after refusals:",n,sql("select (select count(*) from sectors),(select count(*) from sub_sectors),(select count(*) from categories)")); await shot(page,"T01-01-B")
    login_state=[await login(b,w) for w in ("ro","A")]
    for w in ("ro","A",None): print("server create sector as",w,rest(w,"POST","/rest/v1/sectors",{"name":"Unauthorised Sector","status":"active"},"return=minimal"))
    print("server duplicate as admin:",rest("admin","POST","/rest/v1/sectors",{"name":"Banking","status":"active","regulator_id":R1},"return=minimal")[0:2])
run(main)
