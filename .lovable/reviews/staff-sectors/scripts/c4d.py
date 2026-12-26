from o1 import *
from reg import mail
async def main(b):
    c,p=await login(b,mail("r1")); await p.goto(BASE+"/dashboard",wait_until="domcontentloaded"); await ready(p)
    await p.get_by_role("link",name="Resume").first.click(); await p.wait_for_function("()=>/applications/.test(location.pathname)"); await ready(p); await p.wait_for_timeout(2500); print(p.url); await shot(p,"T04-03-A-correct-open"); print(clean(await p.locator("main").aria_snapshot())[:5000])
run(main)
