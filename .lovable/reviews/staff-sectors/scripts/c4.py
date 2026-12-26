from o1 import *
from reg import mail
async def main(b):
    c,p=await login(b,mail("r1"),fresh=True); await opena(p,4); await shot(p,"T04-03-A-applicant-sees"); s=await p.locator("main").aria_snapshot(); print(clean(s)[:3500])
run(main)
