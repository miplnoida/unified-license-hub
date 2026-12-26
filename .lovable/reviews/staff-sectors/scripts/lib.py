import asyncio, json, os, re, sys
from pathlib import Path
from playwright.async_api import async_playwright, expect
expect.set_options(timeout=20_000)
BASE="http://localhost:8080"; PW="DraftDemo!2026"; SHOTS="/tmp/ss/shots"
E={"admin":"demo@example.com","A":"officer-101@qa.olras.invalid","B":"officer-102@qa.olras.invalid","C":"officer-103@qa.olras.invalid","sup":"supervisor-104@qa.olras.invalid","app":"approver-105@qa.olras.invalid","ro":"readonly-106@qa.olras.invalid","other":"officer-107@qa.olras.invalid","struct":"structure-108@qa.olras.invalid","fin":"finance-109@qa.olras.invalid","fp":"fitproper-110@qa.olras.invalid"}
for k in ["appeals","complaints","complaints-sup","conduct","conduct-other","conduct-sup","decision","enforcement","examiner","institution-a","institution-b","outofscope","readonly","supervisor","supervisor2"]: E["m-"+k]=f"m1415-{k}@qa.olras.invalid"
E["m-institution-c"]="m1415-institution-c@qa.olras.invalid"; E["ret"]="m09-returns-officer@qa.olras.invalid"; E["ret-sup"]="m09-returns-supervisor@qa.olras.invalid"; E["ret-other"]="m09-returns-other@qa.olras.invalid"; E["fp-other"]="m05-fitproper-other@qa.olras.invalid"
E["ret-1"]="m09-returns-level1@qa.olras.invalid"; E["doc"]="m17-documents@qa.olras.invalid"; E["doc-other"]="m17-documents-other@qa.olras.invalid"; E["aud"]="m19-auditor@qa.olras.invalid"; E["comm"]="m05-committee@qa.olras.invalid"
for k in ["draft-officer-one","draft-officer-two","draft-regulator-admin"]: E[k]=k+"@qa.olras.invalid"
STATE=Path("/tmp/ss/state")
UIDS={}
LAST=[]
def listeners(page, tag=""):
    LAST.append(page)
    page.on("pageerror", lambda e: print(f"PAGEERROR[{tag}]:", str(e)[:300]))
    async def onresp(r):
        if r.status>=400 and "8001/" in r.url:
            try: body=(await r.text())[:300]
            except Exception: body=""
            if "/currencies" in r.url: return
            print(f"HTTP {r.status}[{tag}]:", r.request.method, r.url.split("8001")[-1][:150], body)
    page.on("response", lambda r: asyncio.ensure_future(onresp(r)))
async def login(browser, who, fresh=False):
    email=E.get(who,who); sp=STATE/f"{re.sub('[^a-z0-9A-Z-]','_',who)}.json"
    if sp.exists() and not fresh:
        ctx=await browser.new_context(viewport={"width":1280,"height":1800}, storage_state=str(sp)); page=await ctx.new_page()
        await page.goto(BASE+"/dashboard", wait_until="domcontentloaded")
        try:
            await page.wait_for_function("()=>location.pathname.startsWith('/dashboard')&&document.querySelector('main')&&!document.querySelector('#login-email')",timeout=15000)
            listeners(page, who); await ctx.storage_state(path=str(sp)); return ctx,page
        except Exception: await ctx.close()
    ctx=await browser.new_context(viewport={"width":1280,"height":1800}); page=await ctx.new_page(); listeners(page, who)
    await page.goto(BASE+"/login", wait_until="domcontentloaded")
    await page.locator("#login-email").fill(email); await page.locator("#login-password").fill(PW)
    await page.locator("form").get_by_role("button", name="Sign In").click()
    await page.wait_for_function("() => !location.pathname.startsWith('/login') || !!document.querySelector('#login-otp') || document.querySelector('[role=alert]')", timeout=30000)
    if location_login(page.url):
        print(await page.locator("body").aria_snapshot()); raise RuntimeError("sign-in stopped for "+who)
    await expect(page.locator("main").first).to_be_visible()
    await ctx.storage_state(path=str(sp)); return ctx,page
def location_login(u): return "/login" in u
def token(who):
    st=json.load(open(STATE/(re.sub("[^a-z0-9A-Z-]","_",who)+".json")))
    for o in st["origins"]:
        for kv in o["localStorage"]:
            if kv["name"].startswith("sb-") and kv["name"].endswith("-auth-token"): return json.loads(kv["value"])["access_token"]
def rest(who, method, path, body=None, prefer=None):
    """Direct server call with the person's own session: read-back and refusal checks only."""
    import urllib.request, urllib.error
    h={"apikey":os.environ["SUPABASE_ANON_KEY"],"Content-Type":"application/json"}
    h["Authorization"]="Bearer "+(token(who) if who else os.environ["SUPABASE_ANON_KEY"])
    if prefer: h["Prefer"]=prefer
    rq=urllib.request.Request("http://127.0.0.1:8001"+path, data=None if body is None else json.dumps(body).encode(), headers=h, method=method)
    try:
        with urllib.request.urlopen(rq) as r: t=r.read().decode(); return r.status,(json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        t=e.read().decode()
        try: t=json.loads(t)
        except Exception: pass
        return e.code,t
def rpc(who,name,args): return rest(who,"POST","/rest/v1/rpc/"+name,args)
def sql(q):
    import subprocess
    r=subprocess.run(["psql","-At","-F|","-v","ON_ERROR_STOP=1","-c",q],capture_output=True,text=True)
    if r.returncode: raise RuntimeError(r.stderr)
    return r.stdout.strip()
async def snap(page, n=4000, sel="main"):
    if sel=="main" and not await page.locator("main").count(): sel="body"
    d=page.get_by_role("dialog")
    if await d.count(): print("DIALOG:", clean(await d.first.aria_snapshot())[:n]); return
    print(clean(await page.locator(sel).first.aria_snapshot())[:n])
def clean(s): return "\n".join(l for l in s.splitlines() if "/url:" not in l and l.strip()!="- img")
async def toasts(page): return await page.locator("[data-sonner-toast], [role=status] li, li[role=status]").all_inner_texts()
async def shot(page,name): await page.screenshot(path=f"{SHOTS}/{name}.png")
def run(main):
    async def go():
        async with async_playwright() as pw:
            b=await pw.chromium.launch(headless=True)
            try: await main(b)
            except Exception:
                for c in [1]:
                    for p in LAST[-1:]:
                        print("FAILED at", p.url)
                        try: await snap(p,1100,"main" if await p.locator("main").count() else "body"); print("TOASTS", await toasts(p)); await p.screenshot(path=f"{SHOTS}/failure.png")
                        except Exception as e: print("snap failed",e)
                raise
            finally: await b.close()
    import traceback
    try: asyncio.run(go())
    except Exception as e:
        print("ERR", type(e).__name__, str(e).split("Call log")[0][:900]); print([f"{f.name}:{f.lineno} {f.line}" for f in traceback.extract_tb(e.__traceback__) if "/tmp/ss" in f.filename][-3:]); sys.exit(1)
R1='7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece'
S={"Banking":"00000000-0000-4000-8000-000000000201","Insurance":"00000000-0000-4000-8000-000000000202","Real Estate":"00000000-0000-4000-8000-000000000203"}
def uid(n): return f"00000000-0000-4000-8000-{n:012d}"
async def ctl(page,scope=None):
    """Buttons, boxes and headings only."""
    s=clean(await (scope or page.locator("main").first).aria_snapshot()); print("\n".join(l[:200] for l in s.splitlines() if re.match(r"\s*- (button|textbox|combobox|checkbox|radio|heading|tab |alert|menuitem|dialog)|\s*- 'button",l)))
async def ready(page):
    await page.wait_for_function("()=>{const m=document.querySelector('main');return m&&!/Loading|Restoring/.test(m.innerText)&&m.innerText.length>40}",timeout=25000)
E["comm2"]="m05-committee-two@qa.olras.invalid"; E["fp-sup"]="m05-fitproper-supervisor@qa.olras.invalid"; E["fp-sup-other"]="m05-fitproper-supervisor-other@qa.olras.invalid"
E["corr"]="m16-correspondence@qa.olras.invalid"; E["corr-other"]="m16-correspondence-other@qa.olras.invalid"
