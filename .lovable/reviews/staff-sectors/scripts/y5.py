from cfg4 import *
from peek import settle
AS=sql("select id from fp_assessments limit 1")
async def main(b):
    _,p=await login(b,"fp"); m=p.locator("main"); await p.goto(BASE+f"/fpa/assessments/{AS}"); await settle(p)
    await m.get_by_role("tab",name="Screening",exact=True).click(); await p.wait_for_timeout(1500); print(sql("select id,check_type,resolution_status,severity from fp_findings") )
    await m.get_by_role("button",name="False positive",exact=True).first.click(); await p.wait_for_timeout(1500); await snap(p,2500); print(await toasts(p))
    await ctl(p)
run(main)
