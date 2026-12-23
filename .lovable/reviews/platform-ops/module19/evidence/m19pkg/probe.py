import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
async def main(b):
    for k in ["super_admin","fit_proper_officer"]:
        try:
            ctx,page=await login(b,k,quiet=True)
            print(k,"status:",await rpc(page,"package_module_status",{"_module":"fit_and_proper"}))
            print(k,"has:",await rpc(page,"has_permission",{"_user_id":json.loads((await api(page,"GET","/auth/v1/user"))[1])["id"],"_module":"fit_and_proper","_action":"view"}))
            print(k,"unknown item:",await rpc(page,"supervisory_work_item_assign",{"_work_key":"EXAMINATION_STAGE_DECISION:00000000-0000-0000-0000-000000000001","_assigned_to":"ef43e80a-e17e-4f26-aa91-bcf0d99e3d89","_note":"not found check"}))
            print(k,"unknown job:",await rpc(page,"licensing_provisioning_replay",{"_id":"00000000-0000-0000-0000-000000000001","_justification":"not found check"}))
            await ctx.close()
        except Exception as e: print(k,"FAILED",str(e)[:200])
    ctx=await b.new_context(); page=await ctx.new_page()
    r=await page.request.get("https://sndfttzqmbkmkcnrvpfn.supabase.co/rest/v1/site_settings?select=key",headers={"apikey":"sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg"})
    print("signed-out site settings:",r.status,await r.text())
asyncio.run(run(main))
