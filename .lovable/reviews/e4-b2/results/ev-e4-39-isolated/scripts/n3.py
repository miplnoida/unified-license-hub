from lib import *
import urllib.request, urllib.error
PAY=os.environ["PAY"]
async def main(b):
    for who in ["regB","reviewer","approver","regA"]:
        ctx,page=await login(b, who); tok=None
        for o in (await ctx.storage_state())["origins"]:
            for kv in o["localStorage"]:
                if kv["name"].startswith("sb-") and kv["name"].endswith("-auth-token"): tok=json.loads(kv["value"])["access_token"]
        await ctx.close()
        h={"apikey":os.environ["SUPABASE_ANON_KEY"],"Content-Type":"application/json","Authorization":"Bearer "+tok}
        rq=urllib.request.Request("http://127.0.0.1:8001/rest/v1/rpc/payment_finance_decide", data=json.dumps({"_payment_id":PAY,"_decision":"not_received","_reason":"refusal test entry only"}).encode(), headers=h, method="POST")
        try: r=urllib.request.urlopen(rq); print(who, r.status, r.read()[:200].decode())
        except urllib.error.HTTPError as e: print(who, e.code, e.read()[:200].decode())
asyncio.run(run(main))
