import sys,asyncio,time,os; sys.path.insert(0,'/tmp/browser/m19live/lib')
from h import *
async def settle(page):
    await expect(page.locator("main h1, main h2").first).to_be_visible(timeout=30000)
    await page.wait_for_function("()=>!document.querySelector('main .animate-spin, main .animate-pulse')",timeout=30000)
async def main(b):
    ctx,page=await login(b,"licensing_supervisor",quiet=True)
    for path in sys.argv[1:] or ["/dashboard","/applications/queue"]:
      for rnd in range(2):
        st={}; rows=[]
        t0=time.time()
        def rq(r): st[r]=time.time()-t0
        def rf(r):
            if r in st:
                u=r.url
                name=u.split("/rest/v1/")[-1][:80] if "/rest/v1/" in u else ("FN "+u.split("/functions/v1/")[-1][:50] if "/functions/" in u else ("AUTH "+u.split("/auth/v1/")[-1][:30] if "/auth/" in u else "ASSET "+u.split("/")[-1][:40]))
                rows.append((round(st[r],2),round(time.time()-t0,2),name))
        page.on("request",rq); page.on("requestfinished",rf)
        await page.goto(BASE+path,wait_until="domcontentloaded"); t1=time.time()-t0; await settle(page); tot=time.time()-t0
        page.remove_listener("request",rq); page.remove_listener("requestfinished",rf)
        assets=[r for r in rows if r[2].startswith("ASSET")]
        print("==",path,"total",round(tot,2),"domcontentloaded",round(t1,2),"requests",len(rows),"assets",len(assets),"asset phase",min(a[0] for a in assets),"-",max(a[1] for a in assets))
        for s,e,n in sorted([r for r in rows if not r[2].startswith("ASSET")]): print(f"  start {s:5} end {e:5} dur {e-s:5.2f} {n}")
        big=sorted(assets,key=lambda x:-x[1])[:5]
        for s,e,n in big: print(f"  late asset start {s} end {e} {n}")
asyncio.run(run(main))
