from cfg4 import *
from peek import settle
AS=sql("select id from fp_assessments limit 1")
async def main(b):
    _,p=await login(b,"fp"); m=p.locator("main"); await p.goto(BASE+f"/fpa/assessments/{AS}"); await settle(p)
    await m.get_by_role("tab",name="Declaration",exact=True).click(); await p.wait_for_timeout(1500); print((await m.inner_text()).replace("\n"," | ")[850:3000]); await ctl(p)
    await m.get_by_role("tab",name="Current step",exact=True).click(); await m.get_by_role("button",name=re.compile("Record declaration as received")).click(); await p.wait_for_timeout(1500); await snap(p,1500); print(await toasts(p)); print(sql("select status from fp_assessments"))
run(main)
