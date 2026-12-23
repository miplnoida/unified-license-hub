import sys,asyncio,json
sys.path.insert(0,'/tmp/browser/lib')
import h; h.BASE="https://olras.mishainfotech.com"
from h import *
async def main(b):
    for who in ["system_administrator","auditor","prudential_analyst"]:
        ctx,page=await login(b,who,quiet=True)
        u=json.loads((await api(page,"GET","/auth/v1/user"))[1])["id"]
        print(who,"super admin:",(await rpc(page,"is_super_admin",{"_user_id":u}))[1],"| change package:",(await rpc(page,"system_subscription_package_set",{"_package":"PACKAGE_C","_overrides":{},"_reason":"refusal check"}))[0],"| write package history:",(await api(page,"POST","/rest/v1/system_subscription_package_history",{"new_package":"PACKAGE_C","reason":"refusal check"}))[0],"| write module list:",(await api(page,"POST","/rest/v1/system_package_module",{"module_key":"x","feature_key":"x","tier":"PACKAGE_A"}))[0],"| read job list:",(await api(page,"GET","/rest/v1/system_package_job?select=job_key"))[0:2])
        await ctx.close()
    ctx=await b.new_context(); page=await ctx.new_page()
    r=await page.request.post("https://sndfttzqmbkmkcnrvpfn.supabase.co/rest/v1/rpc/system_subscription_package_set",headers={"apikey":"sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg","Content-Type":"application/json"},data=json.dumps({"_package":"PACKAGE_C","_overrides":{},"_reason":"refusal check"})); print("signed out change package:",r.status)
asyncio.run(run(main))
