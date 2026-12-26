from lib import *
from api import rest,rpc,sql
from peek import settle
A3="e48f41ab-11c7-43d7-a7cb-2299a2378c6b"; L3="b9a1d226-7e20-4d04-904a-221d3b399d3a"; TXT="Submit the audited statement of buyers' deposits within 90 days of each year end"
async def main(b):
    _,p=await login(b,"A"); await p.goto(BASE+f"/applications/{A3}?tab=conditions"); await settle(p)
    if not await p.get_by_text(TXT).count():
        await p.get_by_role("button",name="Add condition").click(); d=p.get_by_role("dialog"); add=d.get_by_role("button",name="Add",exact=True)
        print("empty description: Add enabled =",await add.is_enabled()); 
        if await add.is_enabled(): await add.click(); await p.wait_for_timeout(500); print("empty refused:",await toasts(p),"dialog still open",await d.count())
        await d.get_by_placeholder(re.compile("audited financials")).fill(TXT); await d.locator("input[type=date], input[placeholder*='yyyy']").first.fill("2027-03-31") if await d.locator("input[type=date], input[placeholder*='yyyy']").count() else None
        await add.click(); await expect(d).to_have_count(0); await p.reload()
    await expect(p.get_by_text(TXT)).to_be_visible(); await shot(p,"T04-05-A-condition"); print("condition kept after reload")
    await p.goto(BASE+"/licenses/"+L3); await expect(p.get_by_text(TXT).first).to_be_visible(); print("staff licence page shows it")
    _,q=await login(b,"c.destang@qa.olras.invalid",True); await q.goto(BASE+"/licenses/"+L3); await settle(q); print("portal shows it:",await q.get_by_text(TXT).count()); await shot(q,"T04-05-A-condition-portal")
    for w in("ro","other","C","c.destang@qa.olras.invalid",None):
        if w: await login(b,w)
        print("direct condition by",w,(lambda r:(r[0],str(r[1])[:110]))(rpc(w,"license_condition_create",{"_license_id":L3,"_category":"general","_description":"Refused condition","_application_id":None,"_due_date":None,"_monitoring_owner":None,"_notes":None})))
    print(sql(f"select count(*),string_agg(description,';') from license_conditions where license_id='{L3}'"))
run(main)
