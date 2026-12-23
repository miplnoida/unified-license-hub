import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from pathlib import Path
S=Path(__file__).parent/"shots"; S.mkdir(exist_ok=True)
PH=sys.argv[1]
TABLES=["fp_individuals","fp_assessments","fp_findings","fp_determinations","fp_committees"]
async def counts(page):
    out={}
    for t in TABLES:
        st,body=await api(page,"GET",f"/rest/v1/{t}?select=id&limit=1000"); out[t]=(st,len(json.loads(body)) if st==200 else body[:120])
    return out
async def fn(page,name):
    tok=await page.evaluate("()=>{const k=Object.keys(localStorage).find(x=>x.endsWith('-auth-token'));return JSON.parse(localStorage.getItem(k)).access_token}")
    r=await page.context.request.post("https://sndfttzqmbkmkcnrvpfn.supabase.co/functions/v1/"+name,headers={"apikey":"sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg","Authorization":"Bearer "+tok,"Content-Type":"application/json"},data="{}")
    return r.status,(await r.text())[:160]
async def uid(page): return json.loads((await api(page,"GET","/auth/v1/user"))[1])["id"]
async def probes(page,who):
    u=await uid(page)
    print(who,"module status:",await rpc(page,"package_module_status",{"_module":"fit_and_proper"}))
    print(who,"has view:",await rpc(page,"has_permission",{"_user_id":u,"_module":"fit_and_proper","_action":"view"}))
    print(who,"record counts:",await counts(page))
    perms=json.loads((await rpc(page,"sec_user_permissions",{"p_user_id":u}))[1])
    print(who,"permission list: fit & proper entries =",sum(1 for p in perms if isinstance(p,dict) and p["module_key"].startswith("fit_and_proper")),"other =",sum(1 for p in perms if isinstance(p,dict) and not p["module_key"].startswith("fit_and_proper")))
    if PH!="before":
        print(who,"create individual:",await rpc(page,"fp_individual_create",{}))
        print(who,"insert individual row:",(await api(page,"POST","/rest/v1/fp_individuals",{"full_name":"Switch-off check"}))[0:2])
        print(who,"committee create:",await rpc(page,"fp_committee_create",{}))
        print(who,"run monitoring job:",await fn(page,"fp-monitoring-sweep"))
        print(who,"run cycle job:",await fn(page,"fp-cycle-scheduler"))
        st,b=await api(page,"GET","/rest/v1/applications?select=id&limit=3"); print(who,"other module (applications) still readable:",st,len(json.loads(b)) if st==200 else b[:100])
async def screens(page,who,expect_on):
    await page.goto(BASE+"/dashboard",wait_until="domcontentloaded")
    nav=page.get_by_role("navigation").first
    await expect(page.locator("main h1, main h2").first).to_be_visible(timeout=30000)
    link=page.locator("aside, nav").get_by_text("Fit & Proper",exact=True)
    if expect_on: await expect(link.first).to_be_visible()
    else: await expect(link).to_have_count(0)
    print(who,"menu shows Fit & Proper:",expect_on)
    await page.goto(BASE+"/fpa",wait_until="domcontentloaded")
    await expect(page.locator("main h1, main h2, main h3").first).to_be_visible(timeout=30000)
    txt=(await page.locator("main").inner_text())[:300].replace("\n"," | ")
    print(who,"/fpa shows:",txt)
    await page.screenshot(path=str(S/f"{PH}_{who}_fpa.png"))
    await page.goto(BASE+"/fpa/individuals",wait_until="domcontentloaded")
    await expect(page.locator("main h1, main h2, main h3").first).to_be_visible(timeout=30000)
    print(who,"/fpa/individuals shows:",(await page.locator("main").inner_text())[:160].replace("\n"," | "))
async def switch(page,turn_on,reason):
    await page.goto(BASE+"/settings/package",wait_until="domcontentloaded")
    sw=page.get_by_role("switch",name="Fit & Proper")
    await expect(sw).to_be_visible(timeout=30000)
    await expect(sw).to_have_attribute("aria-checked","false" if turn_on else "true")
    await sw.click()
    await page.locator("#pkg-reason").fill(reason)
    await page.get_by_role("button",name="Apply package").click()
    await page.get_by_role("button",name="Apply",exact=True).click()
    await expect(page.get_by_text("Package updated").first).to_be_visible()
    await page.reload(wait_until="domcontentloaded")
    await expect(page.get_by_role("switch",name="Fit & Proper")).to_have_attribute("aria-checked","true" if turn_on else "false",timeout=30000)
    await page.screenshot(path=str(S/f"{PH}_settings.png"))
    print("SWITCHED Fit & Proper","ON" if turn_on else "OFF","and it persisted after reload")
async def main(b):
    if PH in("off","on"):
        ctx,page=await login(b,"super_admin",quiet=True)
        try: await switch(page,PH=="on","Certification T19-03 live switch-off check" if PH=="off" else "Certification T19-03 check finished - restoring")
        except Exception: await fail(page,S,PH); raise
        await ctx.close(); return
    on = PH in("before","after")
    for who in ["fit_proper_officer","super_admin"]:
        ctx,page=await login(b,who,quiet=True)
        try:
            await probes(page,who); await screens(page,who,on)
        except Exception: await fail(page,S,f"{PH}_{who}"); raise
        await ctx.close()
    if PH=="during":
        ctx,page=await login(b,"licensing_supervisor",quiet=True)
        await page.goto(BASE+"/applications/queue",wait_until="domcontentloaded")
        await expect(page.locator("main h1, main h2").first).to_be_visible(timeout=30000)
        print("licensing supervisor: applications queue opens normally:",(await page.locator("main h1, main h2").first.inner_text()))
        await ctx.close()
asyncio.run(run(main))
