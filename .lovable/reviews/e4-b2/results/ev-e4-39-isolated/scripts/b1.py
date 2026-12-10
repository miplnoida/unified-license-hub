from lib import *
import urllib.request, urllib.error, subprocess
def q(sql): return subprocess.run(["psql",os.environ["DATABASE_URL"],"-AtF","|","-c",sql],capture_output=True,text=True).stdout.strip()
TABLES=["regulators","sectors","sub_sectors","categories","services","form_templates","workflow_templates","fee_configurations","fee_types","currencies"]
def mk(tok):
    def call(path, body, method="POST"):
        h={"apikey":os.environ["SUPABASE_ANON_KEY"],"Content-Type":"application/json","Prefer":"return=representation"}
        if tok: h["Authorization"]="Bearer "+tok
        rq=urllib.request.Request("http://127.0.0.1:8001"+path, data=(json.dumps(body).encode() if body is not None else None), headers=h, method=method)
        try:
            r=urllib.request.urlopen(rq); t=r.read().decode(); return r.status, ("0 rows" if t.strip()=="[]" else t[:90])
        except urllib.error.HTTPError as e: return e.code, e.read()[:110].decode()
    return call
async def main(b):
    toks={}
    for who in ["regA","reviewer","approver","finance"]:
        ctx,page=await login(b, who)
        for o in (await ctx.storage_state())["origins"]:
            for kv in o["localStorage"]:
                if kv["name"].startswith("sb-") and kv["name"].endswith("-auth-token"): toks[who]=json.loads(kv["value"])["access_token"]
        await ctx.close()
    toks["signed-out"]=None
    for t in TABLES:
        col=q(f"select column_name from information_schema.columns where table_name='{t}' and column_name in ('name','code','fee_name','title') order by case column_name when 'name' then 1 else 2 end limit 1")
        pk=q(f"select column_name from information_schema.columns where table_name='{t}' and column_name in ('id','code') order by case column_name when 'id' then 1 else 2 end limit 1")
        row=q(f"select {pk}, {col} from {t} order by 1 limit 1").split("|",1)
        before=q(f"select md5(string_agg(x::text,'' order by x::text)) from {t} x")
        print(f"## {t} (row {row[1][:40]!r})")
        for who in ["signed-out","regA","reviewer","approver","finance"]:
            c=mk(toks[who])
            print(f"  {who:10} same-value change: {c(f'/rest/v1/{t}?{pk}=eq.{row[0]}', {col: row[1]}, 'PATCH')} | delete of a non-existent row: {c(f'/rest/v1/{t}?{col}=eq.no-such-record-refusal-test', None, 'DELETE')} | insert without required values: {c(f'/rest/v1/{t}', {}, 'POST')}")
        print("  table unchanged:", before==q(f"select md5(string_agg(x::text,'' order by x::text)) from {t} x"))
asyncio.run(run(main))
