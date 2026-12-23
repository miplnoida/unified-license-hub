import sys,asyncio,re,os,time; sys.path.insert(0,'/tmp/browser/m19live/lib')
from h import *
from pathlib import Path
LABEL=sys.argv[1]; S=Path(__file__).parent/"screenshots"; S.mkdir(exist_ok=True)
async def settle(page):
    await expect(page.locator("main h1, main h2").first).to_be_visible(timeout=30000)
    await page.wait_for_function("()=>!document.querySelector('main .animate-spin, main .animate-pulse')",timeout=30000)
async def main(b):
    ctx,page=await login(b,"licensing_supervisor",quiet=True)
    calls=set(); page.on("request",lambda r: "/rest/v1/" in r.url and calls.add(r.url.split("/rest/v1/")[-1].split("?")[0]))
    errs=[]; page.on("response",lambda r: r.status>=500 and errs.append((r.status,r.url[-80:])))
    try:
        html=await (await ctx.request.get(BASE+"/")).text()
        print(LABEL,"bundle:",re.findall(r"assets/index-[\w-]+\.js",html)[:1])
        for p in ["/dashboard","/my-work","/applications/queue","/admin/licensees","/documents"]:
            t=time.time(); await page.goto(BASE+p,wait_until="domcontentloaded"); await settle(page); print(f"  {p} opened in {time.time()-t:.2f}s")
        print("  dashboard uses single Fit & Proper summary:", "rpc/fp_dashboard_metrics" in calls, "| old list reads:", "fp_individuals" in calls)
        await page.goto(BASE+"/.lovable/oauth/consent",wait_until="domcontentloaded")
        await expect(page.locator("body")).to_contain_text(re.compile(r"\w"))
        txt=(await page.locator("body").inner_text())[:160].replace("\n"," | ")
        print("  agent sign-in approval page shows:",txt)
        await page.goto(BASE+"/applications/eae4078f-9b47-4c4c-80f2-2c5064262c10",wait_until="domcontentloaded")
        await expect(page.get_by_text("APP-2026-002072").first).to_be_visible(); print("  application record opens")
        await page.screenshot(path=str(S/f"{LABEL}.png")); print("  server errors:",errs)
    except Exception:
        await fail(page,S,LABEL+"_failure"); raise
asyncio.run(run(main))
