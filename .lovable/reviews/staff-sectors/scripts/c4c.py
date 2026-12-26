from o1 import *
from reg import mail
async def main(b):
    c,p=await login(b,mail("r1")); await p.goto(BASE+"/applications",wait_until="domcontentloaded"); await ready(p); await p.wait_for_timeout(1500)
    await p.get_by_role("row").filter(has_text="APP-2026-000004").get_by_role("button",name="Row actions").click(); print(await p.get_by_role("menu").aria_snapshot())
    await p.goto(BASE+"/dashboard",wait_until="domcontentloaded"); await ready(p); await p.wait_for_timeout(2500); await shot(p,"T04-03-A-applicant-dash"); print(clean(await p.locator("main").aria_snapshot())[:2500])
run(main)
