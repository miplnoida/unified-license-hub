from lib import *
from api import _req, token
A1='a1100000-0000-4000-8000-000000000001'
def get(key,path):
    s,d=_req("/rest/v1/"+path,None,token(key) if key else None,"GET"); return s,(len(d) if isinstance(d,list) else d)
def rv(key): return _req("/rest/v1/rpc/review_prudential_action_response",{"_action_id":A1,"_decision":"accepted","_notes":"Attempted review without authority."},token(key) if key else None)
async def main(b):
    for k in ("ro","amloff","inst1",None): print("NEG review by",k,":",str(rv(k))[:170])
    ctx,page=await login(b,sys.argv[1] if len(sys.argv)>1 else "ps1")
    try:
        await page.goto(BASE+"/prudential/actions",wait_until="domcontentloaded")
        await page.get_by_role("tab",name=re.compile("Awaiting supervisor review")).click()
        row=page.get_by_role("row").filter(has_text="SA-M1011-001"); await expect(row).to_be_visible()
        await row.get_by_role("button",name="Open").click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        await expect(d.get_by_text("Entity response")).to_be_visible(); await expect(d.get_by_text("1 evidence document(s)")).to_be_visible()
        await d.locator("textarea").first.fill("Board-approved contingency funding plan reviewed; stress assumptions are adequate and the action is completed.")
        async with page.expect_response(lambda r: "review_prudential_action_response" in r.url) as ri:
            await d.get_by_role("button",name="Accept").click()
        r=await ri.value; print("REVIEW",r.status,(await r.text())[:300])
        await expect(d.get_by_text(re.compile("Supervisor review"))).to_be_visible()
        print("staff sees:",[x.replace("\n"," ")[:120] for x in await d.locator("div.rounded.border.p-2").all_inner_texts()])
    except Exception: await fail(page,"v4a"); raise
    await ctx.close()
    ctx,page=await login(b,"inst1")
    try:
        await page.goto(BASE+"/entity/supervisory-actions",wait_until="domcontentloaded")
        h=page.get_by_test_id("action-responses-SA-M1011-001"); await expect(h).to_be_visible(timeout=30000)
        await expect(h.get_by_text("Regulator review - Accepted")).to_be_visible()
        await expect(h.get_by_text("1 supporting document(s) attached")).to_be_visible()
        for r in ("SA-M1011-002","SA-M1011-003","SA-M1011-004"): await expect(page.get_by_text(r)).to_have_count(0)
        await expect(page.get_by_text("management commitment")).to_have_count(0)
        print("institution history:",(await h.inner_text()).replace("\n"," | ")[:500])
        print("tabs:",[t for t in await page.get_by_role("tab").all_inner_texts()])
        await page.screenshot(path=str(SHOTS/"v4_inst.png"))
    except Exception: await fail(page,"v4b"); raise
    for i in (1,2,3,4):
        print(f"inst1 direct SA-00{i}: action",get("inst1",f"prudential_actions?id=eq.a1100000-0000-4000-8000-00000000000{i}&select=id,completion_notes"),"responses",get("inst1",f"prudential_action_responses?action_id=eq.a1100000-0000-4000-8000-00000000000{i}&select=id"),"events",get("inst1",f"prudential_action_events?action_id=eq.a1100000-0000-4000-8000-00000000000{i}&select=id"))
    print("inst1 own evidence docs:",get("inst1",f"documents?entity_type=eq.prudential_action&entity_id=eq.{A1}&select=id"),"| signed out:",get(None,"prudential_actions?select=id"))
asyncio.run(run(main))
