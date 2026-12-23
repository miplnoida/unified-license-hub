import asyncio, os, re, sys, json
from pathlib import Path
from playwright.async_api import async_playwright, expect
BASE="http://localhost:8080"
expect.set_options(timeout=20_000)
def addr(k): return k if "@" in k else f"{k}@mishainfotech.com"
async def login(browser,key,quiet=False):
    ctx=await browser.new_context(viewport={"width":1280,"height":1800}); page=await ctx.new_page()
    page.on("pageerror", lambda e: print("PAGEERROR:", str(e)[:300]))
    page.on("console", lambda m: m.type=="error" and "Failed to load resource" not in m.text and print("CONSOLE ERROR:", m.text[:300]))
    async def _resp(r):
        if r.status>=400 and ("/rest/" in r.url or "/functions/" in r.url or "/storage/" in r.url) and not quiet:
            try: body=(await r.text())[:300]
            except Exception: body=""
            print("HTTP",r.status,r.url.split(".co")[-1][:150],"|",body)
    page.on("response", lambda r: asyncio.ensure_future(_resp(r)))
    await page.goto(BASE+"/login", wait_until="domcontentloaded")
    await page.locator("#login-email").fill(addr(key))
    await page.locator("#login-password").fill(os.environ["CERT_V2_DEFAULT_PASSWORD"])
    await page.locator("form").get_by_role("button",name="Sign In").click()
    await expect(page).not_to_have_url(re.compile(r"/login"),timeout=40_000)
    print(f"signed in {key}:",page.url)
    return ctx,page
async def fail(page,shots,name="failure"):
    print("FAILED at",page.url)
    try: snap=await page.locator("main").first.aria_snapshot(timeout=3000)
    except Exception: snap=await page.locator("body").aria_snapshot()
    print(snap[-3000:])
    await page.screenshot(path=str(shots/f"{name}.png"))
async def run(fn):
    async with async_playwright() as p:
        b=await p.chromium.launch(headless=True)
        try: await fn(b)
        finally: await b.close()
async def api(page, method, path, body=None):
    """Call the backend as the signed-in user."""
    return await page.evaluate("""async ([method,path,body])=>{
      const k=Object.keys(localStorage).find(x=>x.endsWith('-auth-token')); const tok=JSON.parse(localStorage.getItem(k)).access_token;
      const base=%s; const key=%s;
      const r=await fetch(base+path,{method,headers:{'apikey':key,'Authorization':'Bearer '+tok,'Content-Type':'application/json','Prefer':'return=representation'},body:body?JSON.stringify(body):undefined});
      return [r.status,(await r.text()).slice(0,3000000)];}""" % (json.dumps(os.environ.get("SB_URL","https://sndfttzqmbkmkcnrvpfn.supabase.co")), json.dumps("sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg")),[method,path,body])
async def rpc(page,name,args=None): return await api(page,"POST","/rest/v1/rpc/"+name,args or {})
