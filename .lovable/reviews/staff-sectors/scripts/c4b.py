from o1 import *
from reg import mail
async def main(b):
    c,p=await login(b,mail("r1")); await p.goto(BASE+"/applications",wait_until="domcontentloaded"); await ready(p); await p.wait_for_timeout(1500); await shot(p,"T04-03-A-applicant-list"); await ctl(p)
run(main)
