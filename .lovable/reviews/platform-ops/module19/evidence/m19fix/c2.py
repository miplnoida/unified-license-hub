import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
AXE=open("/tmp/browser/m19a11y/axe.min.js").read()
async def main(b):
    ctx,page=await login(b,"licensing_supervisor",quiet=True)
    for p in ["/admin/users","/complaints"]:
        await page.goto(BASE+p,wait_until="domcontentloaded")
        await expect(page.get_by_role("row").nth(2)).to_be_visible(timeout=30000)
        await page.evaluate(AXE)
        for i in range(4):
            r=await page.evaluate("""async()=>{const r=await axe.run(document,{runOnly:{type:'rule',values:['color-contrast']}});return r.violations.flatMap(v=>v.nodes.map(n=>{const el=document.querySelector(n.target[0]);let o=[],e=el;while(e&&e!==document.body){const s=getComputedStyle(e);if(parseFloat(s.opacity)<1)o.push(e.tagName+'.'+(e.className||'').toString().slice(0,60)+'='+s.opacity);e=e.parentElement}const d=(n.any[0]||{}).data||{};return [d.contrastRatio,d.fgColor,d.bgColor,(el.innerText||'').slice(0,30),o.join(' > ')]}))}""")
            print(p,"pass",i,len(r),r[:3])
asyncio.run(run(main))
