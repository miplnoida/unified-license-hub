import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from pathlib import Path
S=Path(__file__).parent/"shots"; S.mkdir(exist_ok=True)
async def main(b):
    for who in ["prudential_analyst","prudential_supervisor","inspector"]:
        ctx,page=await login(b,who,quiet=True)
        try:
            await page.goto(BASE+"/my-work",wait_until="domcontentloaded")
            await expect(page.get_by_role("heading",name="My Work",exact=True)).to_be_visible()
            await expect(page.get_by_role("button",name=re.compile("^All work"))).to_be_visible()
            btns=await page.get_by_role("button").filter(has_text=re.compile("My work|My team|Unassigned|Due soon|Overdue|High priority|Awaiting|All work")).all_inner_texts()
            print(who,"|",[x.replace("\n"," ") for x in btns])
            await page.screenshot(path=str(S/f"{who}.png"))
            st,body=await rpc(page,"supervisory_work_queue",{"_scope":"ALL","_limit":1000})
            d=json.loads(body); items=d.get("items",[])
            from collections import Counter
            print("  ALL items",len(items),Counter((i["work_type"],i["domain_code"]) for i in items).most_common(12))
            print("  entities",Counter(i["entity_name"] for i in items).most_common(8))
            st,body=await rpc(page,"supervisory_work_queue",{"_scope":"MY_WORK"})
            for i in json.loads(body)["items"][:5]: print("  MINE",i["work_key"],i["title"],i["entity_name"],i["due_date"],i["work_state"])
        except Exception:
            await fail(page,S,who); raise
        await ctx.close()
    for who in ["read_only","licensee_primary_user"]:
        ctx,page=await login(b,who,quiet=True)
        st,body=await rpc(page,"supervisory_work_queue",{"_scope":"ALL"})
        print(who,st,body[:200])
        st,body=await rpc(page,"supervisory_work_item_assign",{"_work_key":"EXAMINATION_DATA_REQUEST:00000000-0000-0000-0000-000000000000","_assigned_to":"00000000-0000-0000-0000-000000000000"})
        print(who,"assign",st,body[:200])
        await ctx.close()
asyncio.run(run(main))
