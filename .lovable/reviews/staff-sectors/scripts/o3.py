from o1 import *
from reg import mail
from q1 import assign
async def main(b):
    c,p=await login(b,mail("r1")); m=p.locator("main")
    await p.goto(BASE+"/applications",wait_until="domcontentloaded"); await ready(p); await p.wait_for_timeout(1500); await ctl(p)
    await p.goto(BASE+f"/applications/{APP[1]}/forms",wait_until="domcontentloaded"); await ready(p); await p.wait_for_timeout(2000); print(p.url.replace(BASE,"")); await ctl(p); await shot(p,"look")
run(main)
