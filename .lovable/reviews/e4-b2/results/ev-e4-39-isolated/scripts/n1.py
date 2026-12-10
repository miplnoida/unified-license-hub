from lib import *
import urllib.request, urllib.error
B="1ecb3ebd-4d76-4615-b5a1-414cb8fa94a3"; A="4411fd39-0086-49c1-957c-07e9cf160364"
async def main(b):
    ctx,page=await login(b, "regB")
    st=await ctx.storage_state(); tok=None
    for o in st["origins"]:
        for kv in o["localStorage"]:
            if kv["name"].startswith("sb-") and kv["name"].endswith("-auth-token"): tok=json.loads(kv["value"])["access_token"]
    def call(path, body, method="POST"):
        h={"apikey":os.environ["SUPABASE_ANON_KEY"],"Authorization":"Bearer "+tok,"Content-Type":"application/json","Prefer":"return=representation"}
        rq=urllib.request.Request("http://127.0.0.1:8001"+path, data=(json.dumps(body).encode() if body is not None else None), headers=h, method=method)
        try:
            r=urllib.request.urlopen(rq); return r.status, r.read()[:260].decode()
        except urllib.error.HTTPError as e: return e.code, e.read()[:260].decode()
    print("B submits own incomplete, unpaid draft:", call("/functions/v1/verify-and-submit", {"application_id":B, "applicationId":B}))
    print("B submits A's application:", call("/functions/v1/verify-and-submit", {"application_id":A, "applicationId":A}))
    print("B reads A's application:", call(f"/rest/v1/applications?id=eq.{A}&select=id,status", None, "GET"))
    print("B reads A's payment:", call(f"/rest/v1/payments?application_id=eq.{A}&select=id", None, "GET"))
    print("B reads A's licence:", call(f"/rest/v1/licenses?select=license_number", None, "GET"))
    print("B saves into A's application:", call("/rest/v1/rpc/application_draft_save", {"_application_id":A, "_data":{"wizard_step":"forms"}}))
    print("B answers A's RFI:", call("/rest/v1/rpc/application_rfi_submit_response", {"_item_id":"00000000-0000-0000-0000-000000000000","_response_text":"x"}))
asyncio.run(run(main))
