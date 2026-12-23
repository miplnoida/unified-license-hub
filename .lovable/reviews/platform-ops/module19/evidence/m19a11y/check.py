import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from pathlib import Path
S=Path(__file__).parent/"shots"; S.mkdir(exist_ok=True)
AXE=open(Path(__file__).parent/"axe.min.js").read()
SCREENS=["/dashboard","/my-work","/applications/queue","/complaints","/admin/licensees","/admin/audit-logs","/admin/users","/settings/integrations","/conduct","/admin/registration-review"]
async def axe(page,label):
    await page.evaluate(AXE)
    res=await page.evaluate("""async()=>{const r=await axe.run(document,{runOnly:{type:'tag',values:['wcag2a','wcag2aa','wcag21a','wcag21aa']}});
      return r.violations.map(v=>({id:v.id,impact:v.impact,n:v.nodes.length,help:v.help,sample:v.nodes.slice(0,2).map(n=>n.html.slice(0,160))}))}""")
    crit=[v for v in res if v["impact"] in("critical","serious")]
    print(label,"| critical/serious:",[(v["id"],v["impact"],v["n"]) for v in crit],"| other:",[(v["id"],v["n"]) for v in res if v not in crit])
    for v in crit: print("    ",v["id"],"->",v["sample"])
    return res
async def main(b):
    # keyboard-only sign-in
    ctx=await b.new_context(viewport={"width":1280,"height":1800}); page=await ctx.new_page()
    await page.goto(BASE+"/login",wait_until="domcontentloaded"); await expect(page.locator("#login-email")).to_be_visible()
    await axe(page,"/login")
    await page.locator("#login-email").focus()
    await page.keyboard.type("auditor@mishainfotech.com"); await page.keyboard.press("Tab")
    foc=await page.evaluate("document.activeElement.id"); print("K1 tab from email lands on:",foc)
    await page.keyboard.type(os.environ["CERT_V2_DEFAULT_PASSWORD"]); await page.keyboard.press("Enter")
    await expect(page).not_to_have_url(re.compile("/login"),timeout=40000); print("K2 ok: keyboard-only sign-in (Enter submits)")
    await page.goto(BASE+"/my-work",wait_until="domcontentloaded")
    await expect(page.get_by_role("button",name=re.compile("^Unassigned"))).to_be_visible()
    await page.get_by_role("button",name=re.compile("^Unassigned")).focus(); await page.keyboard.press("Enter")
    btn=page.get_by_role("button",name="Assign item").first; await expect(btn).to_be_visible(); await btn.focus(); await page.keyboard.press("Enter")
    d=page.get_by_role("dialog"); await expect(d).to_be_visible()
    inside=[]
    for i in range(12):
        await page.keyboard.press("Tab"); inside.append(await page.evaluate("!!document.activeElement.closest('[role=dialog]')"))
    print("K3 focus stays inside dialog over 12 tabs:",all(inside))
    await axe(page,"assign dialog")
    await page.keyboard.press("Escape"); await expect(d).to_be_hidden()
    back=await page.evaluate("document.activeElement.getAttribute('aria-label')"); print("K4 Escape closes dialog; focus returns to:",back)
    await ctx.close()
    ctx,page=await login(b,"licensing_supervisor",quiet=True)
    for p in SCREENS:
        await page.goto(BASE+p,wait_until="domcontentloaded")
        await expect(page.locator("main h1, main h2").first).to_be_visible(timeout=30000)
        await page.wait_for_function("()=>!document.querySelector('main .animate-spin, main .animate-pulse')",timeout=30000)
        await axe(page,p)
    await ctx.close()
asyncio.run(run(main))
