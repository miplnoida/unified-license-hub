import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from pathlib import Path
S=Path(__file__).parent/"shots"; S.mkdir(exist_ok=True)
KEY="EXAMINATION_STAGE_DECISION:caaa7361-3d68-4385-a5e8-ba33bb1be391"; TITLE="Cert P10 Onsite Examination 95945283"
ANALYST="ef43e80a-e17e-4f26-aa91-bcf0d99e3d89"; INSTUSER="cf2c227e-52fd-46ff-b751-db30ecd20ec1"; ISUP="b597c405-e0c4-421b-9092-820a444f2429"
async def row(page,scope):
    await page.get_by_role("button",name=re.compile("^"+scope)).click()
    r=page.get_by_role("row").filter(has_text=TITLE)
    return r
async def main(b):
    if len(sys.argv)>1 and sys.argv[1]=='full':
        # --- A: supervisor passes own item to analyst
        ctx,page=await login(b,"inspection_supervisor")
        try:
            await page.goto(BASE+"/my-work",wait_until="domcontentloaded")
            r=await row(page,"My work"); await expect(r).to_be_visible()
            await expect(r).to_contain_text("Me"); await expect(r).to_contain_text("2025-12-31")
            print("A1 ok: supervisor sees own item with owner Me and due date:",(await r.inner_text()).replace("\n"," | ")[:200])
            st,body=await rpc(page,"supervisory_work_queue",{"_scope":"ALL","_limit":1000})
            n=sum(1 for i in json.loads(body)["items"] if i["work_key"]==KEY); assert n==1,n
            print("A2 ok: exactly one work item for the record in All work")
            # negatives as manager
            print("B no note:",await rpc(page,"supervisory_work_item_assign",{"_work_key":KEY,"_assigned_to":ANALYST}))
            print("B institution user:",await rpc(page,"supervisory_work_item_assign",{"_work_key":KEY,"_assigned_to":INSTUSER,"_note":"pass on check"}))
            print("B unknown key:",await rpc(page,"supervisory_work_item_assign",{"_work_key":"EXAMINATION_STAGE_DECISION:00000000-0000-0000-0000-000000000001","_assigned_to":ANALYST,"_note":"pass on check"}))
            print("B nobody:",await rpc(page,"supervisory_work_item_assign",{"_work_key":KEY}))
            print("B bad team:",await rpc(page,"supervisory_work_item_assign",{"_work_key":KEY,"_assigned_team":"00000000-0000-0000-0000-000000000009","_note":"team check"}))
            print("B direct writer:",await rpc(page,"supervisory_work_item_assign_apply",{"_work_key":KEY,"_assigned_to":ANALYST,"_assigned_team":None,"_note":"direct"}))
            await r.get_by_role("button",name="Assign item").click()
            d=page.get_by_role("dialog"); await expect(d).to_be_visible()
            await d.get_by_label("Find a colleague").fill("Prudential Analyst")
            await d.get_by_role("combobox",name="Assign to").click()
            await page.get_by_role("option",name="Certification - Prudential Analyst",exact=True).click()
            await d.get_by_label("Note").fill("abc")
            await expect(d.get_by_text("Add a note of at least 5 characters.")).to_be_visible()
            await expect(d.get_by_role("button",name="Assign",exact=True)).to_be_disabled()
            print("B ok: short note blocks the Assign button with a message")
            await d.get_by_label("Note").fill("Analyst to prepare the stage decision papers")
            await page.screenshot(path=str(S/"a_dialog.png"))
            await d.get_by_role("button",name="Assign",exact=True).click()
            await expect(page.get_by_text("Item assigned").first).to_be_visible()
            await expect(page.get_by_role("row").filter(has_text=TITLE)).to_have_count(0)
            print("A3 ok: item assigned and left the supervisor's My work")
            r=await row(page,"All work"); await expect(r).to_contain_text("Certification - Prudential Analyst")
            print("A4 ok: All work shows the new owner by name")
        except Exception:
            await fail(page,S,"a"); raise
        await ctx.close()
    if len(sys.argv)>1 and sys.argv[1]!='end':
        # --- analyst: sees it, reload, opens record
        ctx,page=await login(b,"prudential_analyst")
        try:
            await page.goto(BASE+"/my-work",wait_until="domcontentloaded")
            r=await row(page,"My work"); await expect(r).to_be_visible(); await expect(r).to_contain_text("Me")
            await page.reload(wait_until="domcontentloaded")
            r=await row(page,"My work"); await expect(r).to_be_visible()
            await page.screenshot(path=str(S/"c_analyst.png"))
            print("C1 ok: after sign-in and reload the analyst owns the item:",(await r.inner_text()).replace("\n"," | ")[:200])
            await r.get_by_role("link",name="Open item").click()
            await expect(page).to_have_url(re.compile("/supervision/examinations/caaa7361"))
            await expect(page.get_by_text("95945283").first).to_be_visible()
            print("C2 ok: the item opens its examination record")
        except Exception:
            await fail(page,S,"c"); raise
        await ctx.close()
        # --- negatives: auditor (view only), read only, institution
        ctx,page=await login(b,"auditor",quiet=True)
        try:
            st,body=await rpc(page,"supervisory_work_queue",{"_scope":"ALL","_limit":1000})
            items=json.loads(body)["items"]; un=[i for i in items if i["is_unassigned"] and i["domain_code"]!="AML_CFT"]
            print("auditor sees",len(items),"items; unassigned non-AML:",len(un))
            if un:
                me=await page.evaluate("JSON.parse(localStorage.getItem(Object.keys(localStorage).find(x=>x.endsWith('-auth-token')))).user.id")
                print("B auditor take (api):",await rpc(page,"supervisory_work_item_assign",{"_work_key":un[0]["work_key"],"_assigned_to":me}))
                await page.goto(BASE+"/my-work",wait_until="domcontentloaded")
                await page.get_by_role("button",name=re.compile("^Unassigned")).click()
                await page.get_by_role("button",name="Assign item").first.click()
                await page.get_by_role("dialog").get_by_role("button",name="Take this item myself").click()
                await expect(page.get_by_text("Item was not assigned").first).to_be_visible()
                await expect(page.get_by_text("Taking or assigning other work needs a supervisor").first).to_be_visible()
                await page.screenshot(path=str(S/"b_auditor.png"))
                print("B ok: auditor refused on screen in plain words")
        except Exception:
            await fail(page,S,"b"); raise
        await ctx.close()
        for who in ["read_only","licensee_primary_user"]:
            ctx,page=await login(b,who,quiet=True)
            print("B",who,await rpc(page,"supervisory_work_item_assign",{"_work_key":KEY,"_assigned_to":ANALYST,"_note":"probe only"}))
            await ctx.close()
    # --- supervisor takes it back (claim), persistence
    ctx,page=await login(b,"inspection_supervisor")
    try:
        await page.goto(BASE+"/my-work",wait_until="domcontentloaded")
        r=await row(page,"All work"); await r.get_by_role("button",name="Assign item").click()
        await page.get_by_role("dialog").get_by_role("button",name="Take this item myself").click()
        await expect(page.get_by_text("Item taken").first).to_be_visible()
        r=await row(page,"My work"); await expect(r).to_be_visible(); await expect(r).to_contain_text("Me")
        print("A5 ok: supervisor took the item back; it is under My work again")
    except Exception:
        await fail(page,S,"a5"); raise
    await ctx.close()
asyncio.run(run(main))
