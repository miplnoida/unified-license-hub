from cfg4 import *
from peek import settle
L=sql("select id from licenses where license_number='LIC-2026-000002'")
async def main(b):
    for w,tag in(("A","start"),):
        _,p=await login(b,w); m=p.locator("main"); await p.goto(BASE+f"/licenses/{L}"); await settle(p); await m.get_by_role("combobox",name=re.compile("lifecycle action")).or_(m.get_by_role("combobox").filter(has_text="Select a lifecycle action")).first.click(); print("offered:",await p.get_by_role("option").all_inner_texts()); await p.get_by_role("option",name="Start renewal").click(); await p.wait_for_timeout(1200); await ctl(p); await shot(p,"T06-01-B-start")
        g=m.get_by_role("button",name=re.compile("Start renewal|Apply|Confirm|Submit",re.I)); print(await g.all_inner_texts())
        await g.first.click(); await p.wait_for_timeout(1500); await snap(p,1500); print(await toasts(p))
run(main)
