import api
from r13 import *
async def tab(p,n): await p.get_by_role("tab",name=re.compile("^"+n)).first.click(); await settle(p)
async def main(b):
    _,s=await login(b,"ret-sup"); m=s.locator("main")
    if "corr" in sys.argv:
        await op(s,R); await m.get_by_role("button",name="Request correction").first.click(); d=s.get_by_role("dialog").or_(s.get_by_role("alertdialog")); await s.wait_for_timeout(1000)
        t=(d if await d.count() else m).get_by_role("textbox").last; bt=(d if await d.count() else m).get_by_role("button",name=re.compile("Confirm|Request correction|Submit|Send")).last
        print("without a reason:",await bt.is_enabled()); await t.fill("Please restate notes and coins for the quarter; the ledger extract shows a different figure."); await shot(s,"T09-04-B-correction"); await bt.click(); await s.wait_for_timeout(3000); print(await toasts(s)); await op(s,R); print((await m.inner_text()).replace("\n"," | ")[150:900])
    if "inst" in sys.argv:
        _,p=await login(b,"m-institution-c"); await op(p,F); n=p.locator("main"); print((await n.inner_text()).replace("\n"," | ")[120:900]); await ctl(p); await shot(p,"T09-04-B-institution-sees")
run(main)
