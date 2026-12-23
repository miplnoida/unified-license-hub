import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from pathlib import Path
S=Path(__file__).parent/"shots"; S.mkdir(exist_ok=True)
EMAILS=["licensing_supervisor@mishainfotech.com","licensing_officer@mishainfotech.com","qa-e4-officer@qa.olras.invalid"]
async def main(b):
    ctx,page=await login(b,"super_admin",quiet=True)
    try:
        for em in EMAILS:
            await page.goto(BASE+"/admin/users",wait_until="domcontentloaded")
            sb=page.get_by_placeholder(re.compile("Search",re.I)).first; await expect(sb).to_be_visible(timeout=30000)
            await sb.fill(em)
            row=page.get_by_role("row").filter(has_text=em); await expect(row).to_have_count(1)
            await row.get_by_role("button").last.click()
            await page.get_by_role("menuitem",name="Edit roles").click()
            d=page.get_by_role("dialog").filter(has_text="Manage User Roles"); await expect(d).to_be_visible()
            cb=d.locator("label").filter(has_text=re.compile(r"^Super Admin$")).locator("input[type=checkbox]")
            await expect(cb).to_be_checked(); await cb.uncheck()
            await d.get_by_role("button",name="Save Roles").click()
            await expect(page.get_by_text("role(s) assigned").first).to_be_visible()
            await expect(d).to_have_count(0)
            print("removed Super Admin from",em)
    except Exception: await fail(page,S); raise
    await ctx.close()
    for k in ["licensing_supervisor","licensing_officer"]:
        ctx,page=await login(b,k,quiet=True)
        u=json.loads((await api(page,"GET","/auth/v1/user"))[1])["id"]
        print(k,"super admin now:",(await rpc(page,"is_super_admin",{"_user_id":u}))[1],"| change package:",(await rpc(page,"system_subscription_package_set",{"_package":"PACKAGE_C","_overrides":{},"_reason":"refusal check"}))[0])
        await page.goto(BASE+"/applications/queue",wait_until="domcontentloaded"); await expect(page.get_by_role("heading",name="Licensing Work Queue")).to_be_visible(timeout=40000)
        st,body=await api(page,"GET","/rest/v1/applications?select=id&limit=1000"); print(k,"work queue opens; applications readable:",len(json.loads(body)))
        await ctx.close()
asyncio.run(run(main))
