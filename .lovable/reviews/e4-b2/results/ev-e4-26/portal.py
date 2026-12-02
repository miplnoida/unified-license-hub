import asyncio, re, json, datetime, traceback
from pathlib import Path
from playwright.async_api import async_playwright, expect
D = Path(__file__).parent; S = D/"screenshots"; S.mkdir(exist_ok=True); A = D/"aria"; A.mkdir(exist_ok=True)
expect.set_options(timeout=30_000)
BASE="http://localhost:8080"; PW=Path("/tmp/qa-secrets/qa-e3-primary.pw")
OWN_LIC="b69c4767-20c8-4d19-b314-e4e324ab3c81"; OWN_THREAD="b0509fae-b848-4034-ba00-d418f56b0390"
LETTER=str(D/"Authorisation_Letter_QA-E3_2026-12-02.pdf")
REPLY="We confirm the certified notice of change of registered office will be filed with the Registry by 12 December 2026."
FAILS=[]
async def settle(page):
    await expect(page.locator('main [aria-label="breadcrumb"], main h1, main h2, h1').first).to_be_visible()
    await page.wait_for_function("""() => { const t=(document.querySelector('main')||document.body).innerText; const w=window; const now=Date.now();
      if (w.__lt!==t){ w.__lt=t; w.__ls=now; return false } return now-w.__ls>1800 && !document.querySelector('.animate-spin,.animate-pulse') }""", timeout=40000)
async def dump(page, name):
    (A/f"{name}.txt").write_text(await page.locator("body").aria_snapshot())
    await page.screenshot(path=str(S/f"{name}.png"))
async def go(page, path):
    await page.goto(BASE+path, wait_until="domcontentloaded"); await settle(page)
async def toast(page, text):
    await expect(page.get_by_text(text).first).to_be_visible()
async def login(page):
    await page.goto(BASE+"/login", wait_until="domcontentloaded")
    await page.locator("#login-email").fill("qa-e3-primary@qa.olras.invalid")
    await page.locator("#login-password").fill(PW.read_text())
    await page.locator("form button[type=submit]").click()
    await expect(page).to_have_url(re.compile(r"/dashboard")); await settle(page)

async def s_profile(page):
    await go(page, "/profile")
    phone = page.locator('div.space-y-2:has(> label:text-is("Phone Number")) input')
    dept = page.locator('div.space-y-2:has(> label:text-is("Department")) input')
    await phone.fill("+1 758 452 0147"); await dept.fill("Compliance")
    await page.get_by_role("button", name="Save Changes").click()
    await toast(page, "Profile updated"); print("P1 profile saved: toast 'Profile updated'")
    await page.reload(wait_until="domcontentloaded"); await settle(page)
    await expect(phone).to_have_value("+1 758 452 0147"); await expect(dept).to_have_value("Compliance")
    print("P2 profile values persist after reload"); await dump(page, "profile_saved")
    await page.get_by_role("tab", name="Notifications").click()
    await settle(page); await dump(page, "profile_notification_prefs")
    print("P3 notification preferences tab:", re.sub(r"\s+"," ",await page.get_by_role("tabpanel").inner_text())[:600])

async def s_notifications(page):
    await go(page, "/notifications")
    unread = page.get_by_role("tab", name=re.compile(r"^Unread"))
    print("N0 unread tab before:", await unread.inner_text())
    await page.get_by_role("button", name="Mark all read").click()
    await expect(unread).to_have_text(re.compile(r"^Unread\s*0?$")); print("N1 after 'Mark all read':", repr(await unread.inner_text()))
    await page.reload(wait_until="domcontentloaded"); await settle(page)
    await expect(unread).to_have_text(re.compile(r"^Unread\s*0?$")); print("N2 unread stays cleared after reload")
    await expect(page.get_by_text("Portal access granted | QA-E3 Registration Applicant Ltd").first).to_be_visible(); print("N3 notice still listed under All")
    await dump(page, "notifications_read")
    await go(page, "/dashboard")
    await expect(page.get_by_role("link", name=re.compile(r"^Unread notifications 0"))).to_be_visible(); print("N4 dashboard shows 0 unread notifications")

async def s_access(page):
    await go(page, "/entity/profile")
    await page.get_by_role("tab", name=re.compile(r"^Key persons")).click(); await settle(page); await dump(page, "institution_key_persons")
    await page.get_by_role("tab", name=re.compile(r"^Authorised users")).click(); await settle(page); await dump(page, "institution_users")
    panel = page.get_by_role("tabpanel")
    print("U0 authorised users tab:", re.sub(r"\s+"," ",await panel.inner_text())[:500])
    await page.get_by_role("button", name="Request user change").click()
    dlg = page.get_by_role("dialog"); await expect(dlg).to_be_visible()
    submit = dlg.get_by_role("button", name="Submit request")
    await submit.click(); await toast(page, "Please attach the signed authorisation letter"); print("U1 refused without letter")
    await dlg.locator('input[type=file]').first.set_input_files(LETTER)
    await submit.click(); await toast(page, "Please give a reason"); print("U2 refused without reason")
    await dlg.locator("textarea").fill("Mr. Felix prepares the quarterly prudential returns and needs portal access to draft filings for the Primary User's sign-off.")
    await submit.click(); await toast(page, "Select a role"); print("U3 refused without role")
    await dlg.get_by_role("combobox").filter(has_text="Select role").click()
    opt = page.get_by_role("option").filter(has_not_text="Select role").first
    role = await opt.inner_text(); await opt.click(); print("   role chosen:", role)
    await submit.click(); await toast(page, "Name and email are required"); print("U4 refused without name and email")
    f = dlg.locator('div:has(> label:text-is("Full name")) input'); await f.fill("Mr. Darnell Felix")
    await dlg.locator('div:has(> label:text-is("Email")) input').fill("qa-e3-secondary@qa.olras.invalid")
    await dlg.locator('div:has(> label:text-is("Phone")) input').fill("+1 758 452 0148")
    await dlg.locator('div:has(> label:text-is("Position / title")) input').fill("Finance Officer")
    await dump(page, "access_request_form")
    await submit.click(); await toast(page, "Request submitted to the regulator"); print("U5 request submitted: toast shown")
    row = page.get_by_role("row").filter(has_text="Mr. Darnell Felix").first
    await expect(row).to_be_visible(); t1 = re.sub(r"\s+"," ",await row.inner_text()); print("U6 request listed:", t1)
    await dump(page, "access_request_submitted")
    await page.reload(wait_until="domcontentloaded"); await settle(page)
    await page.get_by_role("tab", name=re.compile(r"^Authorised users")).click()
    await expect(row).to_be_visible(); print("U7 request persists after reload:", re.sub(r"\s+"," ",await row.inner_text()))
    async with page.context.expect_page(timeout=20000) as pop:
        await row.get_by_role("button").first.click()
    lp = await pop.value; print("U8 letter opens in new tab; private signed link:", "token=" in lp.url, "| host", re.sub(r"^https://([^/]+)/.*$", r"\1", lp.url)); await lp.close()
    await row.get_by_role("button", name="Withdraw").click(); await toast(page, "Request withdrawn")
    await expect(row.get_by_role("button", name="Withdraw")).to_have_count(0); print("U9 withdrawn:", re.sub(r"\s+"," ",await row.inner_text()))
    await page.reload(wait_until="domcontentloaded"); await settle(page)
    await page.get_by_role("tab", name=re.compile(r"^Authorised users")).click()
    await expect(row).to_be_visible(); print("U10 withdrawn state persists after reload:", re.sub(r"\s+"," ",await row.inner_text()))
    await dump(page, "access_request_withdrawn")

async def s_correspondence(page):
    await go(page, f"/entity/correspondence/{OWN_THREAD}")
    txt = await page.locator("main").inner_text()
    print("C1 officer's unsent draft shown to institution:", "The Authority acknowledges your notification" in txt, "| 'Your drafts' block shown:", "Your drafts" in txt)
    box = page.get_by_role("textbox", name="Write your message…")
    await box.click(); await page.keyboard.type("Draft note: confirm filing date with the company secretary before sending.")
    await page.get_by_role("button", name="Save draft").click(); await toast(page, "Draft saved")
    await expect(page.get_by_text("Your drafts")).to_be_visible(); print("C2 own draft saved and listed under 'Your drafts'")
    await page.reload(wait_until="domcontentloaded"); await settle(page)
    drafts = page.locator('div:has(> p:text-is("Your drafts"))')
    await expect(drafts).to_contain_text("Draft note: confirm filing date"); print("C3 own draft persists after reload; block text:", re.sub(r"\s+"," ",await drafts.inner_text())[:200])
    await drafts.get_by_role("button").last.click()
    await expect(page.get_by_text("Your drafts")).to_have_count(0); print("C4 own draft discarded")
    await box.click(); await page.keyboard.type(REPLY)
    await page.get_by_role("button", name="Send", exact=True).click(); await toast(page, "Message sent"); print("C5 reply sent: toast 'Message sent'")
    await expect(page.locator("main").get_by_text(REPLY).first).to_be_visible()
    await page.reload(wait_until="domcontentloaded"); await settle(page)
    await expect(page.locator("main").get_by_text(REPLY).first).to_be_visible(); print("C6 reply shown in conversation after reload")
    await dump(page, "thread_after_reply")
    m = await page.locator("main").inner_text()
    print("C7 thread details after reply:", re.sub(r"\s+"," ", m[m.find("Category"):m.find("Category")+260]))
    await go(page, "/entity/correspondence")
    r = page.get_by_role("row").filter(has_text="COR-2026-000018"); print("C8 list row:", re.sub(r"\s+"," ",await r.inner_text()))

async def s_licence(page):
    await go(page, f"/licenses/{OWN_LIC}")
    ev = {}
    page.once("download", lambda d: ev.setdefault("download", d.suggested_filename))
    page.context.once("page", lambda p: ev.setdefault("popup", p.url[:80]))
    await page.get_by_role("button", name="Download Certificate").click()
    await page.wait_for_function("() => true"); await settle(page)
    try:
        await page.wait_for_event("download", timeout=1) if False else None
    except Exception: pass
    for _ in range(20):
        if ev: break
        await page.wait_for_timeout(500)
    toasts = await page.locator("[data-sonner-toast]").all_inner_texts()
    print("L1 certificate:", ev or "no download or new tab", "| messages:", toasts); await dump(page, "licence_certificate")

async def s_returns(page):
    await go(page, "/entity/returns")
    await page.get_by_role("tab", name="Obligations Calendar").click(); await settle(page); await dump(page, "returns_obligations")
    print("R1 obligations calendar:", re.sub(r"\s+"," ",await page.get_by_role("tabpanel").inner_text())[:400])
    await page.get_by_role("button", name="New Return").first.click(); await settle(page); await dump(page, "returns_new")
    print("R2 New Return ->", page.url.replace(BASE,""), "|", re.sub(r"\s+"," ",await page.locator("main").inner_text())[:500])
    d = page.get_by_role("dialog")
    if await d.count(): print("   dialog:", re.sub(r"\s+"," ",await d.first.inner_text())[:500])
    await go(page, "/dashboard")
    await page.get_by_role("link", name=re.compile(r"^Returns due")).click(); await settle(page); await dump(page, "dashboard_returns_due_link")
    print("R3 dashboard 'Returns due' ->", page.url.replace(BASE,""), "|", re.sub(r"\s+"," ",await page.locator("main, body").first.inner_text())[:260])
    await go(page, "/applications?type=post"); await dump(page, "applications_post")
    print("R4 post-licensing list:", re.sub(r"\s+"," ",await page.locator("main").inner_text())[:400])


API="https://sndfttzqmbkmkcnrvpfn.supabase.co"
ANON="eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InNuZGZ0dHpxbWJrbWtjbnJ2cGZuIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzA0NDI5MjUsImV4cCI6MjA4NjAxODkyNX0.i8z3U8j6NO19dBmXTiHykQuqF0GSeEa4Ge7bgvDvJNI"
OWN="c25f633d-2b01-4e80-9b7d-0aa5a48c6402"; OTHER="37398048-f42d-4c28-88cd-fb4b6f76e87c"
JS = """async ({api, anon, calls}) => {
  let token=null;
  for (const store of [localStorage, sessionStorage]) for (let i=0;i<store.length;i++){ try{ const v=JSON.parse(store.getItem(store.key(i))); if(v&&v.access_token){token=v.access_token;} }catch(e){} }
  if(!token) return [{error:'no session token'}];
  const out=[];
  for (const c of calls){
    const r=await fetch(api+c.path,{method:'POST',headers:{apikey:anon,Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify(c.body)});
    out.push({name:c.name,status:r.status,body:(await r.text()).slice(0,220)});
  }
  return out;
}"""
async def s_accessneg(page):
    base={"_request_type":"ADD_USER","_reason":"Negative check","_full_name":"Mr. Darnell Felix","_email":"qa-e3-secondary@qa.olras.invalid"}
    calls=[
     {"name":"submit with empty letter (own institution)","path":"/rest/v1/rpc/entity_access_request_submit","body":{**base,"_entity_id":OWN,"_letter_path":""}},
     {"name":"submit with a letter path outside own institution folder","path":"/rest/v1/rpc/entity_access_request_submit","body":{**base,"_entity_id":OWN,"_letter_path":OTHER+"/letter.pdf"}},
     {"name":"submit with unknown request type","path":"/rest/v1/rpc/entity_access_request_submit","body":{**base,"_request_type":"GRANT_ADMIN","_entity_id":OWN,"_letter_path":OWN+"/missing.pdf"}},
     {"name":"review own withdrawn request (staff action)","path":"/rest/v1/rpc/entity_access_request_review","body":{"_id":"e374d685-911f-43c2-847b-133a7c98702c","_recommendation":"APPROVE","_notes":"Negative check"}},
     {"name":"decide own withdrawn request (staff action)","path":"/rest/v1/rpc/entity_access_request_decide","body":{"_id":"e374d685-911f-43c2-847b-133a7c98702c","_approve":True,"_notes":"Negative check"}},
     {"name":"withdraw an already withdrawn request","path":"/rest/v1/rpc/entity_access_request_withdraw","body":{"_id":"e374d685-911f-43c2-847b-133a7c98702c"}},
     {"name":"read another institution's self profile","path":"/rest/v1/rpc/entity_self_profile","body":{"_entity_id":OTHER}},
    ]
    for row in await page.evaluate(JS, {"api":API,"anon":ANON,"calls":calls}): print("X", json.dumps(row))

async def main():
    print("START_UTC", datetime.datetime.now(datetime.timezone.utc).isoformat())
    async with async_playwright() as p:
        b=await p.chromium.launch(headless=True)
        c=await b.new_context(viewport={"width":1280,"height":1800}, accept_downloads=True)
        page=await c.new_page()
        page.on("pageerror", lambda e: print("PAGEERROR:", e))
        await login(page)
        import sys
        steps = {"profile":s_profile,"notifications":s_notifications,"access":s_access,"correspondence":s_correspondence,"licence":s_licence,"returns":s_returns,"accessneg":s_accessneg}
        for name in (sys.argv[1:] or list(steps)):
            try:
                await steps[name](page)
            except Exception as e:
                FAILS.append(name); print(f"STEP FAILED: {name} at {page.url}\n{traceback.format_exc()[-900:]}")
                print((await page.locator("main, body").first.aria_snapshot())[:2500]); await page.screenshot(path=str(S/f"failure_{name}.png"))
                await page.keyboard.press("Escape")
        await b.close()
    print("END_UTC", datetime.datetime.now(datetime.timezone.utc).isoformat())
    if FAILS: raise SystemExit("failed steps: "+", ".join(FAILS))
asyncio.run(main())
