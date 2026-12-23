import sys,asyncio,json,os,re
sys.path.insert(0,'/tmp/browser/lib')
import h
h.BASE="https://olras.mishainfotech.com"
from h import *
from pathlib import Path
S=Path(__file__).parent/"shots"; S.mkdir(exist_ok=True)
async def main(b):
    ctx=await b.new_context(viewport={"width":1280,"height":1800}); page=await ctx.new_page()
    r=await page.goto(h.BASE+"/",wait_until="domcontentloaded"); print("public home:",r.status, await page.title())
    r=await page.request.get("https://sndfttzqmbkmkcnrvpfn.supabase.co/rest/v1/site_settings?select=key&key=eq.license_expiry",headers={"apikey":"sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg"}); print("signed-out expiry rules:",r.status,await r.text())
    await page.goto(h.BASE+"/my-work",wait_until="domcontentloaded"); await expect(page).to_have_url(re.compile("/login"),timeout=30000); print("signed-out /my-work goes to sign-in"); await ctx.close()
    ctx,page=await login(b,"inspection_supervisor",quiet=True)
    try:
        await page.goto(h.BASE+"/my-work",wait_until="domcontentloaded")
        btn=page.get_by_role("button",name="Assign item").first; await expect(btn).to_be_visible(timeout=40000)
        await btn.focus(); await page.keyboard.press("Enter"); d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        await page.keyboard.press("Escape"); await expect(btn).to_be_focused()
        print("live: My Work has Assign item (this release) and focus returns after Escape")
        await page.screenshot(path=str(S/"mywork.png"))
    except Exception: await fail(page,S,"sup"); raise
    await ctx.close()
    ctx,page=await login(b,"licensing_supervisor",quiet=True)
    try:
        for t,sel in [("applications","applications?select=id"),("licenses","licenses?select=id"),("licensees","licensees?select=id"),("payments","payments?select=id"),("complaints","complaints?select=id"),("return_filings","return_filings?select=id")]:
            st,body=await api(page,"GET","/rest/v1/"+sel+"&limit=1000"); print("live count",t,st,len(json.loads(body)) if st==200 else body[:80])
        await page.goto(h.BASE+"/applications/queue",wait_until="domcontentloaded"); await expect(page.get_by_role("heading",name="Licensing Work Queue")).to_be_visible(timeout=40000)
        await page.reload(wait_until="domcontentloaded"); await expect(page.get_by_role("heading",name="Licensing Work Queue")).to_be_visible(timeout=40000)
        print("live: licensing supervisor work queue opens and survives reload")
        print("live: supervisor changing package:",await rpc(page,"system_subscription_package_set",{"_package":"PACKAGE_A","_overrides":{},"_reason":"refusal check"}))
        print("live: supervisor writing migration log:",(await api(page,"POST","/rest/v1/system_subscription_package_history",{"new_package":"PACKAGE_A","reason":"refusal check"}))[0])
    except Exception: await fail(page,S,"lic"); raise
    await ctx.close()
asyncio.run(run(main))
