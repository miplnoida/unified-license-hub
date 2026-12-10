from lib import *
import re
APP="4411fd39-0086-49c1-957c-07e9cf160364"
async def dump(loc, n=3000, frm=None):
    s=await loc.aria_snapshot()
    s="\n".join(l for l in s.splitlines() if "/url:" not in l and l.strip()!="- img" and "listitem" not in l and "link \"" not in l and "Go to step" not in l)
    if frm and frm in s: s=s[s.index(frm):]
    print(s[:n])
async def main(b):
    ctx,page=await login(b, "regA"); page.set_default_timeout(15000)
    m=page.locator("main")
    # 1 list
    await page.goto(BASE+"/applications", wait_until="domcontentloaded")
    row=m.get_by_role("row").filter(has_text="APP-2026-000001")
    await expect(row).to_be_visible(timeout=30000)
    print("LIST ROW:", (await row.inner_text()).replace("\n"," | ")[:300])
    print("row buttons:", [x.strip() or (await bb.get_attribute("aria-label")) for bb in await row.get_by_role("button").all() for x in [await bb.inner_text()]])
    await page.screenshot(path="shots/j7_list_after_submit.png")
    # 2 continue URL
    for p in [f"/applications/{APP}/continue", f"/applications/{APP}/forms", f"/applications/{APP}"]:
        await page.goto(BASE+p, wait_until="domcontentloaded")
        await page.wait_for_timeout(3500)
        txt=await m.inner_text()
        edits=[x.strip() for x in await m.get_by_role("button").all_inner_texts() if re.search(r"^(Submit|Save Draft|Edit|Start|Continue|Pay Offline|Resubmit|Submit Application|Choose File|Confirm & Proceed)", x.strip())]
        inputs=await m.locator("input:not([disabled]):not([readonly]):not([type=hidden]), textarea:not([disabled]):not([readonly])").count()
        print("====", p.replace(APP,"{id}"), "->", page.url.replace(BASE,"").replace(APP,"{id}")[:80]); print("   editable inputs:", inputs, "| action buttons:", edits, "| toasts:", await page.locator("[data-sonner-toast]").all_inner_texts())
        print("   text:", " ".join(txt.split())[:260])
        await page.screenshot(path=f"shots/j7_lock_{p.strip('/').replace(APP,'app').replace('/','_')}.png")
    # 3 negative API tests as the applicant
    import urllib.request, urllib.error
    st=await ctx.storage_state(); tok=None
    for o in st["origins"]:
        for kv in o["localStorage"]:
            if kv["name"].startswith("sb-") and kv["name"].endswith("-auth-token"): tok=json.loads(kv["value"])["access_token"]
    def call(path, body, method="POST", extra=None):
        h={"apikey":os.environ["SUPABASE_ANON_KEY"],"Authorization":"Bearer "+tok,"Content-Type":"application/json"}; h.update(extra or {})
        rq=urllib.request.Request("http://127.0.0.1:8001"+path, data=json.dumps(body).encode(), headers=h, method=method)
        try:
            r=urllib.request.urlopen(rq); return r.status, r.read()[:300].decode()
        except urllib.error.HTTPError as e: return e.code, e.read()[:300].decode()
    print("NEG second submit:", call("/functions/v1/verify-and-submit", {"application_id":APP, "applicationId":APP}))
    print("NEG draft save:", call("/rest/v1/rpc/application_draft_save", {"_application_id":APP, "_data":{"forms_data":{"x":{"text_input":"changed after submission"}}}}))
    print("NEG direct update:", call(f"/rest/v1/applications?id=eq.{APP}", {"status":"draft"}, "PATCH", {"Prefer":"return=representation"}))
    print("NEG second offline payment:", call("/rest/v1/rpc/offline_payment_declare", {"_application_id":APP}))
asyncio.run(run(main))
