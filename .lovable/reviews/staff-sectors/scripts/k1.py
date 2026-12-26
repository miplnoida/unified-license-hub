from o1 import *
async def main(b):
    c,p=await login(b,"A"); m=p.locator("main"); await opena(p,4); await shot(p,"T04-04-A-officer-open"); s=clean(await m.aria_snapshot()); print(s[:6500])
run(main)
