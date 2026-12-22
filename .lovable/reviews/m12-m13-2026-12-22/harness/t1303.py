from ex import *
async def add_member(page,p,name,role,days=None,conflict=None):
    await p.get_by_role("button",name="Add team member").first.click()
    await p.locator("#member_user").click(); opts=await page.get_by_role("option").all_inner_texts(); print("  staff offered:",opts)
    await page.get_by_role("option",name=name,exact=True).click()
    await p.locator("#team_role").click(); await page.get_by_role("option",name=role,exact=True).click()
    if days or conflict:
        if not await p.locator("#allocated_days").is_visible(): await p.get_by_role("button",name=re.compile("More|Optional|details",re.I)).first.click()
        await expect(p.locator("#allocated_days")).to_be_visible()
        if days: await p.locator("#allocated_days").fill(days)
        if conflict:
            await p.locator("#conflict").click(); await p.get_by_placeholder("Conflict details").fill(conflict)
    await p.get_by_role("button",name=re.compile("^(Add|Save)( to team| member)?$")).last.click()
    return await tst(page)
async def main(b):
    cur=None
    try:
        _,ex1=await login(b,"ex1"); cur=ex1
        if "team" in sys.argv:
            p=await show(ex1,EW,"Team",300)
            print("add examiner with declared conflict"); await add_member(ex1,p,"Examiner Two","Examiner","15","Close relative works in the institution's treasury department.")
            p=await show(ex1,EW,"Team",900)
            _,oos=await login(b,"oos")
            eid=EW.split("/")[-1]; me=json.loads((await api(oos,"GET","/rest/v1/profiles?select=id&email=eq.m1213-oos@qa.olras.invalid"))[1])[0]["id"]
            print("oos adds self to team:",await api(oos,"POST","/rest/v1/rpc/examination_team_member_add",{"_examination_id":eid,"_user_id":me,"_team_role":"examiner","_allocated_days":None,"_specialisation":None,"_conflict_declared":False,"_conflict_notes":None}))
            print("oos reads exam:",(await api(oos,"GET",f"/rest/v1/examinations?select=reference&id=eq.{eid}"))[1][:100])
        if "scope" in sys.argv:
            p=await show(ex1,EW,"Current step",200)
            if await p.get_by_role("button",name="Start scoping").count():
                await p.get_by_role("button",name="Start scoping").click(); await tst(ex1)
            p=await show(ex1,EW,"Current step",1200)
    except Exception:
        await fail(cur,"t1303"); raise
if __name__=="__main__": asyncio.run(run(main))
