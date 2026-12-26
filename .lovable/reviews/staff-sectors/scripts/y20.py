from cfg4 import *
from peek import settle
import api
async def main(b):
    _,p=await login(b,"m-examiner"); m=p.locator("main")
    if sql("select count(*) from prudential_assessments where status='draft'")=="0":
        await p.goto(BASE+"/prudential/assessments"); await settle(p); await m.get_by_role("button",name="New assessment").click(); d=p.get_by_role("dialog"); await expect(d).to_be_visible(); c=d.get_by_role("button",name="Create"); print("empty form allowed:",await c.is_enabled())
        await d.get_by_role("combobox",name="Entity").click(); await p.get_by_role("option",name=re.compile("Gros")).click(); await d.locator("input[type=date]").nth(0).fill("2027-01-01"); await d.locator("input[type=date]").nth(1).fill("2026-06-30"); print("end before start allowed:",await c.is_enabled(),await d.get_by_role("alert").inner_text()); await shot(p,"T10-02-B-period")
        await d.locator("input[type=date]").nth(1).fill("2027-06-30"); await c.click(); await p.wait_for_timeout(3000); print(await toasts(p),p.url)
    A=sql("select id from prudential_assessments where status='draft' limit 1"); await p.goto(BASE+f"/prudential/assessments/{A}"); await settle(p); print((await m.inner_text()).replace("\n"," | ")[600:1500]); await ctl(p); await shot(p,"T10-02-B-draft")
    await m.get_by_role("tab",name="Risk assessment").click(); await settle(p); await ctl(p); print((await m.inner_text()).replace("\n"," | ")[600:2500])
run(main)
