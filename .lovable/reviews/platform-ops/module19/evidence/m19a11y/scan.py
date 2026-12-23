import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from pathlib import Path
S=Path(__file__).parent/"shots"; S.mkdir(exist_ok=True)
AXE=open(Path(__file__).parent/"axe.min.js").read()
SCREENS=["/dashboard","/my-work","/applications/queue","/complaints","/admin/licensees","/admin/audit-logs","/admin/users","/settings/integrations","/conduct","/admin/registration-review"]
async def axe(page,label):
    await page.evaluate(AXE)
    res=await page.evaluate("""async()=>{const r=await axe.run(document,{runOnly:{type:'tag',values:['wcag2a','wcag2aa','wcag21a','wcag21aa']}});
      return r.violations.map(v=>({id:v.id,impact:v.impact,n:v.nodes.length,help:v.help,sample:v.nodes.map(n=>{const m=n.html.match(/data-tsd-source="([^"]+)"/);return m?m[1]:n.html.slice(0,140)})}))}""")
    crit=[v for v in res if v["impact"] in("critical","serious")]
    print(label,"| critical/serious:",[(v["id"],v["impact"],v["n"]) for v in crit],"| other:",[(v["id"],v["n"]) for v in res if v not in crit])
    from collections import Counter
    for v in crit: print("    ",v["id"],"->",Counter(v["sample"]).most_common(12))
    return res
async def main(b):
    ctx=await b.new_context(viewport={"width":1280,"height":1800}); page=await ctx.new_page()
    await page.goto(BASE+"/login",wait_until="domcontentloaded"); await expect(page.locator("#login-email")).to_be_visible()
    await axe(page,"/login"); await ctx.close()
    ctx,page=await login(b,"licensing_supervisor",quiet=True)
    for p in SCREENS:
        await page.goto(BASE+p,wait_until="domcontentloaded")
        await expect(page.locator("main h1, main h2").first).to_be_visible(timeout=30000)
        await page.wait_for_function("()=>!document.querySelector('main .animate-spin, main .animate-pulse')",timeout=30000)
        await axe(page,p)
    await ctx.close()
asyncio.run(run(main))
