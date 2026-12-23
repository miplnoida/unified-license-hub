import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from pathlib import Path
S=Path(__file__).parent/"shots"; S.mkdir(exist_ok=True)
async def main(b):
    for who in ["integration_administrator","system_administrator"]:
        ctx,page=await login(b,who)
        try:
            await page.goto(BASE+"/settings/integrations",wait_until="domcontentloaded")
            tab=page.get_by_role("tab",name=re.compile("Retry Queue"))
            await expect(tab).to_be_visible()
            await tab.click()
            await expect(page.get_by_text("Durable retry queue")).to_be_visible()
            await page.screenshot(path=str(S/f"{who}_retry.png"))
            print((await page.locator("main").first.aria_snapshot())[:2500])
            rw=page.get_by_role("button",name=re.compile("worker",re.I))
            print("worker buttons:",await rw.all_inner_texts())
            if await rw.count():
                await rw.first.click()
                await expect(page.get_by_text(re.compile("Worker run requested|Worker invocation failed")).first).to_be_visible()
                print("worker toast:",await page.get_by_text(re.compile("Worker run requested|Worker invocation failed")).first.inner_text())
            for fn,args in [("integration_retry_now",{"_id":"00000000-0000-0000-0000-000000000000","_justification":"probe"}),("integration_retry_metrics",{})]:
                print(who,fn,await rpc(page,fn,args))
            st,body=await api(page,"GET","/rest/v1/integration_logs?select=id&limit=3"); print(who,"logs",st,body[:120])
            st,body=await api(page,"GET","/rest/v1/licensing_provisioning_outbox?select=id&limit=3"); print(who,"outbox",st,body[:120])
            await page.goto(BASE+"/admin/integration-logs",wait_until="domcontentloaded")
            await expect(page.get_by_text(re.compile(r"record\(s\)|Access Denied|not have")).first).to_be_visible()
            print(who,"logs page:",await page.get_by_text(re.compile(r"record\(s\)|Access Denied|not have")).first.inner_text())
        except Exception:
            await fail(page,S,who); raise
        await ctx.close()
asyncio.run(run(main))
