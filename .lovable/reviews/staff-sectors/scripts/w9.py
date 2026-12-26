from cfg4 import *
from peek import settle
import o1
async def main(b):
    _,p=await login(b,"admin",True); m=p.locator("main"); reg=await openwf(p,"Banking Licence Approval"); await settle(p); await m.get_by_role("button",name=re.compile("^History")).first.click(); await p.wait_for_timeout(1500); d=p.get_by_role("dialog"); print("history after a new sign-in:",(await d.inner_text()).replace("\n"," | ")[:600]); await shot(p,"T01-05-C-history")
    _,a=await login(b,"A"); await o1.act(a,6,"Approve","Application complete; articles and registered name checked. Recommended for decision.","T04-04-A-recommended")
    _,f=await login(b,"app"); await o1.opena(f,6); n=f.locator("main"); t=(await n.inner_text()).replace("\n"," | "); i=t.find("Fit"); print("approver sees:",t[max(0,i-300):i+600]); await shot(f,"T04-04-A-gate")
    try: await o1.act(f,6,"Approve","Approved for the bank licence.","T04-04-A-final-refused")
    except Exception as e: print("approve not possible:",str(e)[:200])
    print(sql("select status from applications where application_number='APP-2026-000006'"))
run(main)
