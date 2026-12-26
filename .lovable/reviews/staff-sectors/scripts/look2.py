from o1 import *
from reg import mail
async def main(b):
    who=sys.argv[1]; n=int(sys.argv[2])
    c,p=await login(b,who if who not in("r1","r2","r3","r4") else mail(who))
    for u in sys.argv[3:]:
        await p.goto(BASE+u,wait_until="domcontentloaded")
        try: await ready(p)
        except Exception: pass
        await p.wait_for_timeout(2500); print("=====",u,"->",p.url.replace(BASE,"")); print(clean(await p.locator("main").first.aria_snapshot())[:n] if await p.locator("main").count() else await p.locator("body").inner_text()); await shot(p,"look-"+re.sub("[^a-z0-9]","_",u)[-40:])
run(main)
