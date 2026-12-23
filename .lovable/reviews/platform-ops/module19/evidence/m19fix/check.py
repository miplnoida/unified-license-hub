import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from pathlib import Path
S=Path(__file__).parent/"shots"; S.mkdir(exist_ok=True)
AXE=open("/tmp/browser/m19a11y/axe.min.js").read()
async def contrast(page):
    await page.wait_for_function("()=>{const m=document.querySelector('main');let e=m&&m.querySelector('h1,h2');while(e&&e!==document.body){if(parseFloat(getComputedStyle(e).opacity)<1)return false;e=e.parentElement}return !!m&&!document.querySelector('main .animate-spin, main .animate-pulse')}",timeout=30000)
    await page.evaluate(AXE)
    return await page.evaluate("""async()=>{const r=await axe.run(document,{runOnly:{type:'rule',values:['color-contrast']}});return r.violations.flatMap(v=>v.nodes.map(n=>[n.target[0].slice(-60),(n.any[0]||{}).data&&n.any[0].data.contrastRatio]))}""")
async def main(b):
    ctx,page=await login(b,"inspection_supervisor",quiet=True)
    try:
        await page.goto(BASE+"/my-work",wait_until="domcontentloaded")
        btn=page.get_by_role("button",name="Assign item").first
        await expect(btn).to_be_visible(timeout=30000)
        await btn.focus(); await page.keyboard.press("Enter")
        d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        await page.keyboard.press("Escape"); await expect(d).to_have_count(0)
        await expect(btn).to_be_focused()
        print("focus ok: after Escape, focus is back on the row's Assign item button")
        await btn.click(); await expect(d).to_be_visible()
        await d.get_by_role("button",name="Cancel").click(); await expect(d).to_have_count(0)
        await expect(btn).to_be_focused(); print("focus ok: same after Cancel")
    except Exception: await fail(page,S); raise
    await ctx.close()
    ctx,page=await login(b,"licensing_supervisor",quiet=True)
    for p in ["/dashboard","/my-work","/applications/queue","/complaints","/admin/licensees","/admin/audit-logs","/admin/users","/settings/integrations","/conduct","/admin/registration-review"]:
        await page.goto(BASE+p,wait_until="domcontentloaded")
        await expect(page.locator("main h1, main h2").first).to_be_visible(timeout=30000)
        r=await contrast(page); print("contrast",p,len(r),r[:4])
    await page.goto(BASE+"/settings/integrations",wait_until="domcontentloaded")
    hb=page.get_by_text("Healthy",exact=True).first; await expect(hb).to_be_visible(timeout=30000); await hb.screenshot(path=str(S/"healthy.png"))
    await ctx.close()
asyncio.run(run(main))
