from cfg4 import *
from peek import settle
AS=sql("select id from fp_assessments limit 1")
async def main(b):
    _,p=await login(b,"fp"); m=p.locator("main"); await p.goto(BASE+f"/fpa/assessments/{AS}"); await settle(p)
    await m.get_by_role("tab",name="Screening",exact=True).click(); await p.wait_for_timeout(2000); await ctl(p); print((await m.inner_text()).replace("\n"," | ")[750:2600])
run(main)
