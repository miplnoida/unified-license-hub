import asyncio,sys,re,json
sys.path.insert(0,'/tmp/browser/m1213')
from lib import *
from t1201b import U,PID
from t1204 import tst,closedlg
async def main(b):
    cur=None
    try:
        _,ps1=await login(b,"ps1"); cur=ps1
        # negatives via API (authorization tests only)
        _,oos=await login(b,"oos"); 
        items=json.loads((await api(ps1,"GET",f"/rest/v1/supervisory_plan_schedule?select=item_id,entity_name,entity_id&plan_id=eq.{PID}"))[1]); it={i["entity_name"].split()[0]:i for i in items}
        print("oos open from plan:",await api(oos,"POST","/rest/v1/rpc/examination_create_from_plan",{"_item_id":it["Windward"]["item_id"],"_payload":{"lead_examiner_id":None}}))
        me=json.loads((await api(oos,"GET","/rest/v1/profiles?select=id&email=eq.m1213-oos@qa.olras.invalid"))[1])[0]["id"]
        print("oos ad hoc create on Windward (out of scope):",await api(oos,"POST","/rest/v1/rpc/examination_create",{"_payload":{"entity_id":it["Windward"]["entity_id"],"engagement_type":"TARGETED_ONSITE","lead_examiner_id":me,"title":"Out of scope attempt"}}))
        print("oos direct insert:",await api(oos,"POST","/rest/v1/examinations",{"entity_id":it["Windward"]["entity_id"],"engagement_type":"TARGETED_ONSITE","examination_type":"TARGETED_ONSITE","lead_examiner_id":me,"title":"Direct insert attempt","stage":"fieldwork"}))
        print("ps1 ad hoc with out-of-scope lead:",await api(ps1,"POST","/rest/v1/rpc/examination_create",{"_payload":{"entity_id":it["Windward"]["entity_id"],"engagement_type":"TARGETED_ONSITE","lead_examiner_id":me,"title":"Ineligible lead attempt"}}))
        print("ps1 ad hoc with stage=fieldwork:",await api(ps1,"POST","/rest/v1/rpc/examination_create",{"_payload":{"entity_id":it["Windward"]["entity_id"],"engagement_type":"TARGETED_ONSITE","title":"Stage attempt","stage":"fieldwork"}}))
        for name,lead,fn in (("Windward Trust Bank Limited","Lead Examiner One","exam_w"),("Meridian Commercial Bank Limited","Examiner Two","exam_m")):
            await ps1.goto(BASE+U,wait_until="domcontentloaded"); await expect(ps1.get_by_test_id("plan-activities")).to_be_visible()
            await ps1.get_by_role("button",name=f"Open examination for {name}").click(); d=ps1.get_by_role("dialog"); await expect(d).to_be_visible()
            if name.startswith("Windward"):
                await d.get_by_role("button",name="Confirm").click(); await tst(ps1)   # no lead -> refusal
            await d.get_by_role("combobox",name="Lead examiner").click(); print("  leads offered:",await ps1.get_by_role("option").all_inner_texts()); await ps1.get_by_role("option",name=lead,exact=True).click()
            await d.locator("#ex-ps").fill("2026-01-01"); await d.locator("#ex-pe").fill("2026-12-31"); await d.locator("#ex-fs").fill("2027-02-01"); await d.locator("#ex-fe").fill("2027-02-26")
            await d.get_by_role("button",name="Confirm").click()
            await expect(ps1).to_have_url(re.compile(r"/supervision/examinations/[0-9a-f-]{36}"),timeout=30000)
            open(f'/tmp/browser/m1213/{fn}.txt','w').write(ps1.url.replace(BASE,"")); print("EXAM:",name,ps1.url)
            await expect(ps1.get_by_role("tab",name="Current step")).to_be_visible()
            print((await ps1.locator("main").inner_text())[:900].replace("\n"," | "))
        await ps1.goto(BASE+U,wait_until="domcontentloaded"); await expect(ps1.get_by_test_id("plan-activities")).to_be_visible()
        print("plan activities:\n"+await ps1.get_by_test_id("plan-activities").inner_text())
        print("second open refused:",await api(ps1,"POST","/rest/v1/rpc/examination_create_from_plan",{"_item_id":it["Windward"]["item_id"],"_payload":{"lead_examiner_id":me}}))
    except Exception:
        await fail(cur,"t1301"); raise
asyncio.run(run(main))
