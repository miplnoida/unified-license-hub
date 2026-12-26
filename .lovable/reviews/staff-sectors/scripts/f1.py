from o1 import *
async def main(b):
    c,p=await login(b,"fin",fresh=True); m=p.locator("main"); print([ (await x.inner_text()) for x in await p.locator("nav a").all()][:30])
    for u in ("/payments","/finance/payments"):
        await p.goto(BASE+u,wait_until="domcontentloaded"); await ready(p); await p.wait_for_timeout(2500); print("==",p.url); print(clean(await m.aria_snapshot())[:3500])
run(main)
