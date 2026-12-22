from lib import *
from api import _req, token
ROUTE='/entity/supervisory-actions'
A1='a1100000-0000-4000-8000-000000000001'
def get(key,path): 
    s,d=_req("/rest/v1/"+path,None,token(key) if key else None,"GET"); return s,(len(d) if isinstance(d,list) else d)
def chk(key,label):
    print(f"[{label}] table rows:",get(key,"prudential_actions?select=action_reference,completion_notes,cancellation_reason,assigned_to"))
    for i in (1,2,3,4):
        print(f"[{label}] direct read SA-00{i}:",get(key,f"prudential_actions?id=eq.a1100000-0000-4000-8000-00000000000{i}&select=id,completion_notes"),
              "responses:",get(key,f"prudential_action_responses?action_id=eq.a1100000-0000-4000-8000-00000000000{i}&select=id"),
              "events:",get(key,f"prudential_action_events?action_id=eq.a1100000-0000-4000-8000-00000000000{i}&select=id"))
    s,d=_req("/rest/v1/rpc/my_supervisory_actions",{},token(key) if key else None)
    print(f"[{label}] scoped list:",s,[ (x['action_reference'],sorted(x.keys())) for x in d][:5] if isinstance(d,list) else d)
async def main(b):
    chk("inst1","institution before"); chk("admin","staff"); chk("ro","read-only staff"); chk("amloff","aml officer"); chk(None,"signed out")
    for i in (2,3,4):
        print("NEG inst1 responds to hidden/other action",i,_req("/rest/v1/rpc/submit_prudential_action_response",{"_action_id":f"a1100000-0000-4000-8000-00000000000{i}","_narrative":"Response attempt on an action not issued to us."},token("inst1")))
    ctx,page=await login(b,"inst1")
    try:
        await page.goto(BASE+ROUTE,wait_until="domcontentloaded")
        await expect(page.get_by_text("SA-M1011-001")).to_be_visible()
        for r in ("SA-M1011-002","SA-M1011-003","SA-M1011-004"): await expect(page.get_by_text(r)).to_have_count(0)
        await expect(page.get_by_text("Outstanding (1)")).to_be_visible(); await expect(page.get_by_text("Closed (0)")).to_be_visible()
        await expect(page.get_by_text("management commitment")).to_have_count(0)
        await page.get_by_role("main").get_by_role("button",name="Respond",exact=True).click()
        await page.locator("textarea").fill("The board approved the revised contingency funding plan on 2026-12-18; the plan and stress assumptions are attached.")
        await expect(page.get_by_role("button",name="Submit response")).to_be_disabled()
        await page.locator("input[type=file]").set_input_files("cfp.pdf")
        await page.get_by_role("button",name="Submit response").click()
        h=page.get_by_test_id("action-responses-SA-M1011-001"); await expect(h).to_be_visible(timeout=30000)
        await expect(h.get_by_text("Your response - received")).to_be_visible(); await expect(h.get_by_text("1 supporting document(s) attached")).to_be_visible()
        await page.reload(wait_until="domcontentloaded")
        await expect(page.get_by_test_id("action-responses-SA-M1011-001").get_by_text("Your response - received")).to_be_visible()
        await expect(page.get_by_text("awaiting_review").first).to_be_visible()
        print("institution journey ok: own issued action, response with evidence, history after reload")
        await page.screenshot(path=str(SHOTS/"h1_inst.png"))
    except Exception:
        await fail(page); raise
    chk("inst1","institution after"); chk("admin","staff after")
    print("inst1 own evidence docs:",get("inst1",f"documents?entity_type=eq.prudential_action&entity_id=eq.{A1}&select=id"),"staff:",get("admin",f"documents?entity_type=eq.prudential_action&entity_id=eq.{A1}&select=id"),"other officer:",get("amloff",f"documents?entity_type=eq.prudential_action&entity_id=eq.{A1}&select=id"))
asyncio.run(run(main))
