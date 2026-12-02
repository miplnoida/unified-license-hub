import asyncio, re, json, datetime
from pathlib import Path
from playwright.async_api import async_playwright, expect
D = Path(__file__).parent; S = D/"screenshots"; S.mkdir(exist_ok=True); A = D/"aria"; A.mkdir(exist_ok=True)
expect.set_options(timeout=40_000)
BASE="http://localhost:8080"; PW=Path("/tmp/qa-secrets/qa-e3-primary.pw")
API="https://sndfttzqmbkmkcnrvpfn.supabase.co"
ANON="eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InNuZGZ0dHpxbWJrbWtjbnJ2cGZuIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzA0NDI5MjUsImV4cCI6MjA4NjAxODkyNX0.i8z3U8j6NO19dBmXTiHykQuqF0GSeEa4Ge7bgvDvJNI"
OWN="c25f633d-2b01-4e80-9b7d-0aa5a48c6402"; OWN_LIC="b69c4767-20c8-4d19-b314-e4e324ab3c81"
OTHER_LIC="b0fb364b-5e2a-44b2-be95-a19917115f8d"; OTHER_ENT="37398048-f42d-4c28-88cd-fb4b6f76e87c"
OTHER_THREAD="55177892-b138-43d7-b4a9-307b315f1749"; OTHER_FILING="38c07f89-3bd6-4a8e-9bab-003ffa2c7815"
OWN_THREAD="b0509fae-b848-4034-ba00-d418f56b0390"
UI=[("own licence (control)",f"/licenses/{OWN_LIC}"),("own thread (control)",f"/entity/correspondence/{OWN_THREAD}"),
 ("other institution licence",f"/licenses/{OTHER_LIC}"),("other institution thread",f"/entity/correspondence/{OTHER_THREAD}"),
 ("other institution thread (thread view)",f"/entity/correspondence/thread/{OTHER_THREAD}"),("other institution filing",f"/entity/returns/filings/{OTHER_FILING}"),
 ("staff: web users","/admin/web-users"),("staff: own institution record",f"/admin/licensees/{OWN}"),("staff: other institution record",f"/admin/licensees/{OTHER_ENT}"),
 ("staff: access request decisions","/admin/user-access-requests"),("staff: decision authority","/admin/decision-authority"),
 ("staff: correspondence manager","/correspondence/manager"),("staff: fees","/admin/fees"),("staff: document registry","/documents/registry")]
JS = """async ({api, anon, calls}) => {
  let token=null;
  for (const store of [localStorage, sessionStorage]) for (let i=0;i<store.length;i++){ try{ const v=JSON.parse(store.getItem(store.key(i))); if(v&&v.access_token){token=v.access_token;} }catch(e){} }
  if(!token) return {error:'no session token found in page storage'};
  const out=[];
  for (const c of calls){
    try{
      const r=await fetch(api+c.path,{method:c.method||'GET',headers:Object.assign({apikey:anon,Authorization:'Bearer '+token,'Content-Type':'application/json'}, c.path.startsWith('/rest')?{Prefer:'return=representation'}:{}),body:c.body?JSON.stringify(c.body):undefined});
      let j=null; const t=await r.text(); try{j=JSON.parse(t)}catch(e){}
      let digest;
      if(Array.isArray(j)){ digest={rows:j.length}; if(c.distinct){digest.distinct=[...new Set(j.map(x=>x[c.distinct]))].slice(0,8)} }
      else digest={body:(t||'').slice(0,160)};
      out.push({name:c.name,status:r.status,...digest});
    }catch(e){ out.push({name:c.name,error:String(e)}) }
  }
  return {out};
}"""
CALLS=[
 {"name":"read licences","path":"/rest/v1/licenses?select=id,license_number","distinct":"license_number"},
 {"name":"read other licence by id","path":f"/rest/v1/licenses?select=id&id=eq.{OTHER_LIC}"},
 {"name":"read institutions","path":"/rest/v1/licensees?select=id,name&limit=1000","distinct":"name"},
 {"name":"read correspondence threads","path":"/rest/v1/correspondence_threads?select=id,licensee_id","distinct":"licensee_id"},
 {"name":"read other thread by id","path":f"/rest/v1/correspondence_threads?select=id&id=eq.{OTHER_THREAD}"},
 {"name":"read return filings","path":"/rest/v1/return_filings?select=id,entity_id","distinct":"entity_id"},
 {"name":"read other filing by id","path":f"/rest/v1/return_filings?select=id&id=eq.{OTHER_FILING}"},
 {"name":"read accounts","path":"/rest/v1/profiles?select=id,email","distinct":"email"},
 {"name":"read memberships","path":"/rest/v1/entity_user_memberships?select=entity_id,user_id","distinct":"entity_id"},
 {"name":"read applications","path":"/rest/v1/applications?select=id","distinct":"id"},
 {"name":"read activity log","path":"/rest/v1/audit_logs?select=id&limit=5"},
 {"name":"read security events","path":"/rest/v1/security_event_logs?select=id&limit=5"},
 {"name":"same-value write to own institution name (must be refused)","method":"PATCH","path":f"/rest/v1/licensees?id=eq.{OWN}","body":{"name":"QA-E3 Registration Applicant Ltd"}},
 {"name":"same-value write to own licence status (must be refused)","method":"PATCH","path":f"/rest/v1/licenses?id=eq.{OWN_LIC}","body":{"status":"active"}},
 {"name":"staff user list service","method":"POST","path":"/functions/v1/list-web-users","body":{}},
 {"name":"staff user list service for own institution","method":"POST","path":"/functions/v1/list-web-users","body":{"licensee_id":OWN}},
 {"name":"staff create-user service (empty request)","method":"POST","path":"/functions/v1/create-web-user","body":{}},
]
async def settle(page):
    await expect(page.locator('main [aria-label="breadcrumb"], main h1, main h2, h1').first).to_be_visible()
    await page.wait_for_function("""() => { const t=(document.querySelector('main')||document.body).innerText; const w=window; const now=Date.now();
      if (w.__lt!==t){ w.__lt=t; w.__ls=now; return false } return now-w.__ls>1800 && !document.querySelector('.animate-spin,.animate-pulse') }""", timeout=40000)
async def sweep(page, tag):
    for name, r in UI:
        await page.goto(BASE+r, wait_until="domcontentloaded")
        await settle(page)
        body = page.locator("body")
        snap = await body.aria_snapshot()
        slug = re.sub(r"[^a-z0-9]+","_",name.lower()).strip("_")
        (A/f"{tag}_{slug}.txt").write_text(snap)
        await page.screenshot(path=str(S/f"{tag}_{slug}.png"))
        heads = await page.get_by_role("heading").all_inner_texts()
        main = page.locator("main")
        txt = await body.inner_text()
        mt = re.sub(r"\s+"," ", (await main.first.inner_text()) if await main.count() else txt)[:230]
        refusal = bool(re.search(r"Access Denied|not found|not available|do not have|don't have|no access|not authori[sz]ed|unable to|could not", txt, re.I))
        leak = any(k in txt for k in ["LIC-2026-000167","COR-2026-000015","FIL-2026-000004"])
        print(f"{tag} | {name} | {page.url.replace(BASE,'')} | headings={heads[:2]} | main='{mt}' | refusal_text={refusal} | other_record_shown={leak}")
async def login(page):
    await page.goto(BASE+"/login", wait_until="domcontentloaded")
    await page.locator("#login-email").fill("qa-e3-primary@qa.olras.invalid")
    await page.locator("#login-password").fill(PW.read_text())
    await page.locator("form button[type=submit]").click()
    await expect(page).to_have_url(re.compile(r"/dashboard"))
    await settle(page)
async def main():
    print("START_UTC", datetime.datetime.now(datetime.timezone.utc).isoformat())
    async with async_playwright() as p:
        b=await p.chromium.launch(headless=True)
        c=await b.new_context(viewport={"width":1280,"height":1800})
        page=await c.new_page()
        page.on("pageerror", lambda e: print("PAGEERROR:", e))
        try:
            await login(page)
            await sweep(page, "A")
            await page.goto(BASE+"/dashboard", wait_until="domcontentloaded"); await settle(page)
            res = await page.evaluate(JS, {"api":API,"anon":ANON,"calls":CALLS})
            print("SERVER:")
            for row in (res.get("out") or [res]): print("  ", json.dumps(row))
            # C: reload on a refused page, then a fresh sign-in in a second independent session
            await page.goto(BASE+f"/licenses/{OTHER_LIC}", wait_until="domcontentloaded"); await settle(page)
            await page.reload(wait_until="domcontentloaded"); await settle(page)
            t = await page.locator("body").inner_text()
            print("C reload on other licence: other_record_shown=", "LIC-2026-000167" in t, "| url", page.url.replace(BASE,''))
            c2=await b.new_context(viewport={"width":1280,"height":1800}); p2=await c2.new_page()
            await login(p2)
            await sweep(p2, "C")
            await p2.goto(BASE+"/licenses", wait_until="domcontentloaded"); await settle(p2)
            await expect(p2.get_by_role("main").get_by_role("cell", name="LIC-2026-000168")).to_be_visible()
            rows = await p2.get_by_role("main").get_by_role("row").all_inner_texts()
            print("C own licence list rows:", [re.sub(r"\s+"," ",x)[:90] for x in rows])
        except Exception:
            print("FAILED at", page.url); print((await page.locator("body").aria_snapshot())[:3000]); await page.screenshot(path=str(S/"failure.png")); raise
        await b.close()
    print("END_UTC", datetime.datetime.now(datetime.timezone.utc).isoformat())
asyncio.run(main())
