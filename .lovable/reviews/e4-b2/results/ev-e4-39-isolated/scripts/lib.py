import asyncio, json, os, sys
from pathlib import Path
from playwright.async_api import async_playwright, expect
expect.set_options(timeout=20_000)
BASE="http://localhost:8080"
CREDS=json.load(open('/tmp/ev39/creds.json'))
STATE=Path('/tmp/ev39/state'); STATE.mkdir(exist_ok=True)
def listeners(page, tag=""):
    page.on("pageerror", lambda e: print(f"PAGEERROR[{tag}]:", str(e)[:300]))
    page.on("console", lambda m: m.type == "error" and "status of 401" not in m.text and "same key" not in m.text and print(f"CONSOLE ERROR[{tag}]:", m.text[:300]))
    async def onresp(r):
        if r.status>=400 and "/_port_8001/" in r.url or (r.status>=400 and ":8001/" in r.url):
            try: body=(await r.text())[:300]
            except Exception: body=""
            if r.status==401 and "site_settings" in r.url: return
            print(f"HTTP {r.status}[{tag}]:", r.request.method, r.url.split("/_port_8001")[-1][:150], body)
    page.on("response", lambda r: asyncio.ensure_future(onresp(r)))
async def login(browser, who, fresh=False):
    sp=STATE/f"{who}.json"
    if sp.exists() and not fresh:
        ctx=await browser.new_context(viewport={"width":1280,"height":1800}, storage_state=str(sp))
        page=await ctx.new_page(); listeners(page, who)
        return ctx,page
    ctx=await browser.new_context(viewport={"width":1280,"height":1800})
    page=await ctx.new_page(); listeners(page, who)
    await page.goto(BASE+"/login", wait_until="domcontentloaded")
    await page.locator("#login-email").fill(CREDS[who]['email'])
    await page.locator("#login-password").fill(CREDS[who]['password'])
    await page.locator("form").get_by_role("button", name="Sign In").click()
    await page.wait_for_function("() => !location.pathname.startsWith('/login') || !!document.querySelector('#login-otp')", timeout=30000)
    if await page.locator("#login-otp").count():
        raise RuntimeError("2FA code requested for "+who)
    await ctx.storage_state(path=str(sp))
    return ctx,page
async def snap(page, n=4000):
    loc = page.locator("main") if hasattr(page, "goto") else page
    try:
        s=await loc.aria_snapshot()
    except Exception:
        s=await page.locator("body").aria_snapshot()
    s="\n".join(l for l in s.splitlines() if "/url:" not in l and not l.strip()=="- img")
    print(s[:n])
    try:
        d=page.get_by_role("dialog") if hasattr(page,"goto") else None
        if d is not None and await d.count(): print("DIALOG:", (await d.first.aria_snapshot())[:2500])
    except Exception: pass
async def run(fn):
    async with async_playwright() as pw:
        b=await pw.chromium.launch(headless=True)
        try:
            await fn(b)
        finally:
            await b.close()

def qa_code(email):
    """Reads the newest QA verification code through the Super Administrator's QA code-reader routine."""
    import urllib.request
    st=json.load(open(STATE/"superadmin.json"))
    tok=None
    for o in st["origins"]:
        for kv in o["localStorage"]:
            if kv["name"].startswith("sb-") and kv["name"].endswith("-auth-token"):
                tok=json.loads(kv["value"])["access_token"]
    rq=urllib.request.Request("http://127.0.0.1:8001/rest/v1/rpc/qa_registration_otp_read", data=json.dumps({"_email":email}).encode(),
        headers={"apikey":os.environ["SUPABASE_ANON_KEY"],"Authorization":"Bearer "+tok,"Content-Type":"application/json"})
    r=json.load(urllib.request.urlopen(rq))
    return r[0]["code"] if r else None
