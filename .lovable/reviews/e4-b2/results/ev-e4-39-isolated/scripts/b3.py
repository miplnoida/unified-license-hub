from lib import *
import urllib.request, urllib.error, subprocess
def q(sql): return subprocess.run(["psql",os.environ["DATABASE_URL"],"-Atc",sql],capture_output=True,text=True).stdout.strip()
ARGS=q("select pg_get_function_identity_arguments(oid) from pg_proc where proname='config_save'")
names=[a.strip().split(" ")[0] for a in ARGS.split(",")]
def call(tok, body):
    h={"apikey":os.environ["SUPABASE_ANON_KEY"],"Content-Type":"application/json"}
    if tok: h["Authorization"]="Bearer "+tok
    rq=urllib.request.Request("http://127.0.0.1:8001/rest/v1/rpc/config_save", data=json.dumps(body).encode(), headers=h, method="POST")
    try:
        r=urllib.request.urlopen(rq); return r.status, r.read()[:160].decode()
    except urllib.error.HTTPError as e: return e.code, e.read()[:200].decode()
async def main(b):
    print("config_save args:", ARGS)
    toks={"signed-out":None}
    for who in ["regA","reviewer","approver","finance"]:
        ctx,page=await login(b, who)
        for o in (await ctx.storage_state())["origins"]:
            for kv in o["localStorage"]:
                if kv["name"].startswith("sb-") and kv["name"].endswith("-auth-token"): toks[who]=json.loads(kv["value"])["access_token"]
        await ctx.close()
    before=q("select (select count(*) from sectors)||'/'||(select count(*) from regulators)")
    for who,tok in toks.items():
        for table,row in [("sectors",{"name":"Friendly Societies","regulator_id":"22ac9416-074c-458d-a837-40e26a6c9384","status":"active"}),("regulators",{"name":"Friendly Societies Supervision Unit","code":"FSSU","status":"active"})]:
            body={}
            for n in names:
                if "table" in n: body[n]=table
                elif "data" in n or "row" in n or "payload" in n: body[n]=row
                elif "id" in n: body[n]=None
            print(f"{who:10} create {table}: {call(tok, body)}")
    print("sectors/regulators before:", before, "after:", q("select (select count(*) from sectors)||'/'||(select count(*) from regulators)"))
asyncio.run(run(main))
