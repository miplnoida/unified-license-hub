from o1 import *
async def main(b):
    c,p=await login(b,"A"); m=p.locator("main"); await opena(p,4)
    for t in ("Submitted Forms","Decision","Consolidated Case"):
        await m.get_by_role("tab",name=t).click(); await p.wait_for_timeout(2000); s=clean(await m.get_by_role("tabpanel").last.aria_snapshot()) if await m.get_by_role("tabpanel").count() else clean(await m.aria_snapshot()).split("Consolidated Case")[-1]; print("=====",t); print(s[:2600])
run(main)
