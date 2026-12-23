import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
async def main(b):
    for who in ["read_only","licensee_primary_user"]:
        ctx,page=await login(b,who,quiet=True)
        print(who,"worker_kick",await rpc(page,"worker_kick",{"_function_name":"integration-retry-worker"}))
        print(who,"issue_worker_token",(await rpc(page,"issue_worker_token",{"_purpose":"integration-retry-worker"}))[0])
        await ctx.close()
asyncio.run(run(main))
