import asyncio, os, re, sys, json
from pathlib import Path
from playwright.async_api import async_playwright, expect
BASE="http://localhost:8080"
SHOTS=Path(__file__).parent/"screenshots"; SHOTS.mkdir(exist_ok=True)
expect.set_options(timeout=20_000)
def email(k): return f"m1213-{k}@qa.olras.invalid"
async def new_ctx(browser):
    ctx=await browser.new_context(viewport={"width":1280,"height":1800})
    return ctx
async def login(browser,key):
    ctx=await new_ctx(browser); page=await ctx.new_page()
    page.on("pageerror", lambda e: print("PAGEERROR:", str(e)[:300]))
    page.on("console", lambda m: m.type=="error" and "Failed to load resource" not in m.text and print("CONSOLE ERROR:", m.text[:300]))
    async def _resp(r):
        if r.status>=400 and ("/rest/" in r.url or "/functions/" in r.url or "/storage/" in r.url) and "currencies" not in r.url:
            try: body=(await r.text())[:400]
            except Exception: body=""
            print("HTTP",r.status,r.url.split("/_port_8001")[-1][:150],"|",body)
    page.on("response", lambda r: asyncio.ensure_future(_resp(r)))
    await page.goto(BASE+"/login", wait_until="domcontentloaded")
    await page.locator("#login-email").fill("demo@example.com" if key=="admin" else email(key))
    await page.locator("#login-password").fill("DraftDemo!2026" if key=="admin" else os.environ["CERT_V2_DEFAULT_PASSWORD"])
    await page.locator("form").get_by_role("button",name="Sign In").click()
    await expect(page).not_to_have_url(re.compile(r"/login"),timeout=30_000)
    print(f"signed in {key}:",page.url)
    return ctx,page
async def fail(page,name="failure"):
    print("FAILED at",page.url)
    try: snap=await page.locator("main").first.aria_snapshot(timeout=3000)
    except Exception: snap=await page.locator("body").aria_snapshot()
    print(snap[-2500:])
    try:
        d=page.get_by_role("dialog")
        if await d.count(): print("DIALOG:",(await d.first.aria_snapshot())[:3000])
    except Exception: pass
    await page.screenshot(path=str(SHOTS/f"{name}.png"))
async def run(fn):
    async with async_playwright() as p:
        b=await p.chromium.launch(headless=True, executable_path="/nix/store/27ns78r02fs9i181ygsgd1nng4ka060n-playwright-browsers-with-overrides/chromium_headless_shell-1255/chrome-headless-shell-linux64/chrome-headless-shell")
        try: await fn(b)
        finally: await b.close()
async def confirm_reason(page, sel, text):
    d=page.get_by_role("dialog"); await expect(d).to_be_visible()
    await d.locator(sel).fill(text)
    await d.locator("button:not(:has-text('Cancel')):not(:has-text('Close'))").last.click()
    await expect(d).to_be_hidden(timeout=20000)

async def pick(page, scope, name, option, exact=False):
    await scope.get_by_role("combobox",name=name).click()
    await page.get_by_role("option",name=option,exact=exact).first.click()
async def toast(page, text, t=20000):
    await expect(page.get_by_text(text).first).to_be_visible(timeout=t)
async def api(page, method, path, body=None):
    """Call the backend as the signed-in user (refusal checks only)."""
    return await page.evaluate("""async ([method,path,body])=>{
      const k=Object.keys(localStorage).find(x=>x.endsWith('-auth-token')); const tok=JSON.parse(localStorage.getItem(k)).access_token;
      const m=await import('/src/integrations/supabase/client.ts'); const s=m.supabase;
      const url=s.supabaseUrl+path; const r=await fetch(url,{method,headers:{'apikey':s.supabaseKey,'Authorization':'Bearer '+tok,'Content-Type':'application/json','Prefer':'return=representation'},body:body?JSON.stringify(body):undefined});
      return [r.status,(await r.text()).slice(0,4000)];}""",[method,path,body])
