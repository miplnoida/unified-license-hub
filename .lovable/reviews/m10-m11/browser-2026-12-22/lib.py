import asyncio, os, re, sys, json
from pathlib import Path
from playwright.async_api import async_playwright, expect
BASE="http://localhost:8080"
SHOTS=Path(__file__).parent/"screenshots"; SHOTS.mkdir(exist_ok=True)
expect.set_options(timeout=20_000)
def email(k): return f"m1011-{k}@qa.olras.invalid"
async def new_ctx(browser):
    ctx=await browser.new_context(viewport={"width":1280,"height":1800})
    return ctx
async def login(browser,key):
    ctx=await new_ctx(browser); page=await ctx.new_page()
    page.on("pageerror", lambda e: print("PAGEERROR:", str(e)[:300]))
    page.on("console", lambda m: m.type=="error" and "Failed to load resource" not in m.text and print("CONSOLE ERROR:", m.text[:300]))
    page.on("response", lambda r: r.status>=400 and ("/rest/" in r.url or "/functions/" in r.url) and print("HTTP",r.status,r.url.split("/_port_8001")[-1][:150]))
    await page.goto(BASE+"/login", wait_until="domcontentloaded")
    await page.locator("#login-email").fill("demo@example.com" if key=="admin" else email(key))
    await page.locator("#login-password").fill("DraftDemo!2026" if key=="admin" else os.environ["CERT_V2_DEFAULT_PASSWORD"])
    await page.locator("form").get_by_role("button",name="Sign In").click()
    await expect(page).not_to_have_url(re.compile(r"/login"),timeout=30_000)
    print(f"signed in {key}:",page.url)
    return ctx,page
async def fail(page,name="failure"):
    print("FAILED at",page.url)
    snap=await page.locator("body").aria_snapshot()
    print(snap[:6000])
    await page.screenshot(path=str(SHOTS/f"{name}.png"))
async def run(fn):
    async with async_playwright() as p:
        b=await p.chromium.launch(headless=True)
        try: await fn(b)
        finally: await b.close()
async def confirm_reason(page, sel, text):
    d=page.get_by_role("dialog"); await expect(d).to_be_visible()
    await d.locator(sel).fill(text)
    await d.locator("button:not(:has-text('Cancel')):not(:has-text('Close'))").last.click()
    await expect(d).to_be_hidden(timeout=20000)
