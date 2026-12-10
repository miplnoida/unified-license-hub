from lib import *
import urllib.request, urllib.error, subprocess
def q(sql): return subprocess.run(["psql",os.environ["DATABASE_URL"],"-Atc",sql],capture_output=True,text=True).stdout.strip()
PAYA=q("select id from payments where application_id='4411fd39-0086-49c1-957c-07e9cf160364'"); PAYB=q("select id from payments where application_id='1ecb3ebd-4d76-4615-b5a1-414cb8fa94a3'")
RID=q(f"select id from payment_receipts where payment_id='{PAYA}'")
def mk(tok):
    def call(path, body, method="POST"):
        h={"apikey":os.environ["SUPABASE_ANON_KEY"],"Content-Type":"application/json","Prefer":"return=representation"}
        if tok: h["Authorization"]="Bearer "+tok
        rq=urllib.request.Request("http://127.0.0.1:8001"+path, data=(json.dumps(body).encode() if body is not None else None), headers=h, method=method)
        try:
            r=urllib.request.urlopen(rq); return r.status, r.read()[:170].decode()
        except urllib.error.HTTPError as e: return e.code, e.read()[:170].decode()
    return call
async def main(b):
    toks={}
    for who in ["regA","regB","reviewer","approver","finance"]:
        ctx,page=await login(b, who)
        for o in (await ctx.storage_state())["origins"]:
            for kv in o["localStorage"]:
                if kv["name"].startswith("sb-") and kv["name"].endswith("-auth-token"): toks[who]=json.loads(kv["value"])["access_token"]
        await ctx.close()
    toks["signed-out"]=None
    before=q("select count(*)||' receipts; '||string_agg(receipt_number||'/'||coalesce(invoice_number,'-')||'/'||amount||' '||currency||'/voided='||coalesce(voided_at::text,'no'),',') from payment_receipts")
    print("receipts before:", before)
    for who in ["signed-out","regB","regA","reviewer","approver"]:
        c=mk(toks[who])
        print(who,"| read A's receipt:", c(f"/rest/v1/payment_receipts?payment_id=eq.{PAYA}&select=receipt_number,amount", None, "GET"))
        print(who,"| issue receipt again (A, verified):", c("/rest/v1/rpc/payment_receipt_issue", {"_payment_id":PAYA}))
        print(who,"| issue receipt for unverified payment (B):", c("/rest/v1/rpc/payment_receipt_issue", {"_payment_id":PAYB}))
        print(who,"| issue invoice (A):", c("/rest/v1/rpc/issue_payment_invoice", {"_payment_id":PAYA,"_fee_breakdown":[],"_tax_amount":0}))
        print(who,"| change receipt amount:", c(f"/rest/v1/payment_receipts?id=eq.{RID}", {"amount":1}, "PATCH"))
        print(who,"| void receipt directly:", c(f"/rest/v1/payment_receipts?id=eq.{RID}", {"voided_at":"2026-12-09T00:00:00Z","voided_reason":"refusal test entry"}, "PATCH"))
        print(who,"| insert own receipt:", c("/rest/v1/payment_receipts", {"payment_id":PAYB,"issued_to_name":"refusal test entry","amount":750,"currency":"XCD"}))
        print(who,"| delete receipt:", c(f"/rest/v1/payment_receipts?id=eq.{RID}", None, "DELETE"))
    c=mk(toks["finance"])
    print("finance | wrong state: issue receipt for unverified payment (B):", c("/rest/v1/rpc/payment_receipt_issue", {"_payment_id":PAYB}))
    print("finance | wrong state: issue invoice for unverified payment (B):", c("/rest/v1/rpc/issue_payment_invoice", {"_payment_id":PAYB,"_fee_breakdown":[],"_tax_amount":0}))
    print("finance | invalid input: unknown payment:", c("/rest/v1/rpc/payment_receipt_issue", {"_payment_id":"00000000-0000-0000-0000-000000000001"}))
    print("finance | repeat issue for A (idempotent?):", c("/rest/v1/rpc/payment_receipt_issue", {"_payment_id":PAYA}))
    print("finance | direct change amount:", c(f"/rest/v1/payment_receipts?id=eq.{RID}", {"amount":1}, "PATCH"))
    print("finance | delete receipt:", c(f"/rest/v1/payment_receipts?id=eq.{RID}", None, "DELETE"))
    after=q("select count(*)||' receipts; '||string_agg(receipt_number||'/'||coalesce(invoice_number,'-')||'/'||amount||' '||currency||'/voided='||coalesce(voided_at::text,'no'),',') from payment_receipts")
    print("receipts after: ", after, "| unchanged:", before==after)
    print("audit:", q("select action||' x'||count(*) from audit_logs where action ilike '%receipt%' or action ilike '%invoice%' group by 1"))
asyncio.run(run(main))
