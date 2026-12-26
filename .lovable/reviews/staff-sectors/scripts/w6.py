from cfg4 import *
from peek import settle
import api
AP=sql("select id from applications where application_number='APP-2026-000006'")
async def main(b):
    _,p=await login(b,"h.marquis@qa.olras.invalid",True); m=p.locator("main"); await p.goto(BASE+f"/applications/{AP}/continue"); await settle(p); print("after a fresh sign-in:",p.url.replace(BASE,""),(await m.inner_text()).replace("\n"," | ")[:900]); await shot(p,"T04-01-C-fresh-signin")
    await p.goto(BASE+f"/applications/{AP}?mode=complete&tab=fees"); await settle(p); t=(await m.inner_text()).replace("\n"," | "); i=t.find("1,500"); print("fee:",t[max(0,i-200):i+60]); await shot(p,"T04-01-C-fee")
    for w in("A","C","B","other","m-readonly","d.philbert@qa.olras.invalid","m-institution-a","fin","admin"): s,r=api.rest(w,"GET",f"/rest/v1/applications?application_number=eq.APP-2026-000006&select=application_number,status"); print(w,s,r)
    _,o=await login(b,"A"); await o.goto(BASE+"/applications"); await settle(o); t=await o.locator("main").inner_text(); print("officer list shows the unsent draft:","APP-2026-000006" in t); await shot(o,"T04-01-C-officer-list")
    print("form version:",sql(f"select fv.version||' '||fv.status||' of '||t.name from application_form_versions a join form_versions fv on fv.id=a.form_version_id join form_templates t on t.id=fv.template_id where a.application_id='{AP}'"))
run(main)
