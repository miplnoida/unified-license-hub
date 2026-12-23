import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
async def main(b):
    for who in ["read_only","licensee_primary_user","system_administrator"]:
        ctx,page=await login(b,who,quiet=True)
        out=[]
        for t in ["role_migration_log","rdm_migration_decisions","application_requirement_migration_status","release_debt_register"]:
            g=await api(page,"GET",f"/rest/v1/{t}?select=*&limit=1"); d=await api(page,"DELETE",f"/rest/v1/{t}?id=eq.00000000-0000-0000-0000-000000000000"); p=await api(page,"POST",f"/rest/v1/{t}",{})
            out.append((t,"read",g[0],len(g[1])>2,"delete",d[0],"insert",p[0]))
        print(who,out)
        print(who,"package set:",await rpc(page,"system_subscription_package_set",{"_package":"PACKAGE_A","_overrides":{},"_reason":"probe only"}))
        await ctx.close()
asyncio.run(run(main))
