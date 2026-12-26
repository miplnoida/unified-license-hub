from cfg4 import *
from peek import settle
AS=sql("select id from fp_assessments limit 1")
R="No live provider is connected. The officer searched the public sources by hand and found no match for this person."
async def main(b):
    _,p=await login(b,"fp"); m=p.locator("main"); await p.goto(BASE+f"/fpa/assessments/{AS}"); await settle(p)
    await m.get_by_role("tab",name="Screening",exact=True).click(); await p.wait_for_timeout(1500)
    for i in range(6):
        g=m.get_by_role("button",name="False positive",exact=True); n=await g.count(); print("open:",n)
        if not n: break
        await g.first.click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible(); c=d.get_by_role("button",name="Confirm")
        await d.get_by_role("textbox").fill(R); await c.click(); await expect(d).to_have_count(0); await p.wait_for_timeout(1500)
    print(sql("select check_type,resolution_status from fp_findings")); await shot(p,"T04-04-A-screening")
    await m.get_by_role("tab",name="Current step",exact=True).click(); await p.wait_for_timeout(1000); print((await m.inner_text()).replace("\n"," | ")[150:1500]); await ctl(p)
run(main)
