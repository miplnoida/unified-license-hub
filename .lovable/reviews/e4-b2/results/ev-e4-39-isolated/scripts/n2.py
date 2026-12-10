from lib import *
import urllib.request, urllib.error
PAY=os.environ["PAY"]; A="4411fd39-0086-49c1-957c-07e9cf160364"; REGC="8b44bc1a-d95a-43fc-b7bf-e2a703c355c8"; REG1="23309b89-234f-446b-81f3-39ded1499147"
def mk(tok):
    def call(path, body, method="POST"):
        h={"apikey":os.environ["SUPABASE_ANON_KEY"],"Content-Type":"application/json","Prefer":"return=representation"}
        if tok: h["Authorization"]="Bearer "+tok
        rq=urllib.request.Request("http://127.0.0.1:8001"+path, data=(json.dumps(body).encode() if body is not None else None), headers=h, method=method)
        try:
            r=urllib.request.urlopen(rq); return r.status, r.read()[:230].decode()
        except urllib.error.HTTPError as e: return e.code, e.read()[:230].decode()
    return call
async def main(b):
    toks={}
    for who in ["regA","regB","reviewer","approver"]:
        ctx,page=await login(b, who)
        for o in (await ctx.storage_state())["origins"]:
            for kv in o["localStorage"]:
                if kv["name"].startswith("sb-") and kv["name"].endswith("-auth-token"): toks[who]=json.loads(kv["value"])["access_token"]
        await ctx.close()
    toks["signed-out"]=None
    print("## PAYMENT refusals (payment already Finance-verified, EC$750)")
    for who in ["signed-out","regB","regA","reviewer","approver"]:
        c=mk(toks[who])
        print(who, "| verify:", c("/rest/v1/rpc/verify_offline_payment", {"_payment_id":PAY,"_approve":True,"_remarks":"refusal test entry","_fee_breakdown":None}))
        print(who, "| finance decide reject:", c("/rest/v1/rpc/payment_finance_decide", {"_payment_id":PAY,"_decision":"rejected","_reason":"refusal test entry only"}))
        print(who, "| direct change:", c(f"/rest/v1/payments?id=eq.{PAY}", {"amount":1,"status":"completed"}, "PATCH"))
        print(who, "| withdraw:", c("/rest/v1/rpc/offline_payment_withdraw", {"_payment_id":PAY}))
        print(who, "| second offline payment:", c("/rest/v1/rpc/submit_offline_payment", {"_application_id":A,"_amount":750,"_offline_method":"bank_transfer","_payment_date":"2026-12-09","_reference":"BT-2026-120945","_bank_name":"Bank of Saint Lucia","_remarks":None}))
        print(who, "| delete:", c(f"/rest/v1/payments?id=eq.{PAY}", None, "DELETE"))
    c=mk(toks["regA"])
    print("regA | invalid input (negative amount, no reference) on B-style call:", c("/rest/v1/rpc/submit_offline_payment", {"_application_id":A,"_amount":-5,"_offline_method":"carrier_pigeon","_payment_date":"2031-01-01","_reference":"","_bank_name":"","_remarks":None}))
    print("## REGISTRATION refusals (C pending; 1 already approved)")
    for who in ["signed-out","regA","regB","approver"]:
        c=mk(toks[who])
        print(who, "| approve pending C:", c("/functions/v1/perform-registration-workflow-action", {"registration_id":REGC,"action_type":"approve","comments":"refusal test entry"}))
        print(who, "| direct status change C:", c(f"/rest/v1/registrations?id=eq.{REGC}", {"status":"approved"}, "PATCH"))
    c=mk(toks["reviewer"])
    print("reviewer | approve already-approved 1:", c("/functions/v1/perform-registration-workflow-action", {"registration_id":REG1,"action_type":"approve","comments":"refusal test entry"}))
    print("reviewer | reject already-approved 1:", c("/functions/v1/perform-registration-workflow-action", {"registration_id":REG1,"action_type":"reject","comments":"refusal test entry"}))
    print("reviewer | invalid action on C:", c("/functions/v1/perform-registration-workflow-action", {"registration_id":REGC,"action_type":"promote","comments":"x"}))
asyncio.run(run(main))
