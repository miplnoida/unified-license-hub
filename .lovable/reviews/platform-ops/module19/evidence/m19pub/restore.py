import sys,asyncio,json
sys.path.insert(0,'/tmp/browser/lib')
from h import *
async def main(b):
    ctx,page=await login(b,"licensing_supervisor",quiet=True)
    print("restore:",await rpc(page,"system_subscription_package_set",{"_package":"PACKAGE_C","_overrides":{},"_reason":"Restoring Package C after a certification refusal check changed it"}))
    print("now:",await api(page,"GET","/rest/v1/system_subscription_package?select=active_package,module_overrides,updated_at"))
    u=json.loads((await api(page,"GET","/auth/v1/user"))[1])["id"]
    print("is super admin:",await rpc(page,"is_super_admin",{"_user_id":u}))
asyncio.run(run(main))
