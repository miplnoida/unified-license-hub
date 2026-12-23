import asyncio, json, os, re, subprocess, requests
from pathlib import Path
from playwright.async_api import async_playwright, expect
HERE=Path(__file__).parent; SHOTS=HERE/"screenshots"
BASE="https://olras.mishainfotech.com"; SB="https://sndfttzqmbkmkcnrvpfn.supabase.co"; KEY="sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg"
E="system_administrator@mishainfotech.com"
expect.set_options(timeout=20_000)
def token():
    out=subprocess.run(["lovable","supabase","query",f"select recovery_token t from auth.users where email='{E}'"],capture_output=True,text=True).stdout
    return json.loads(out)[0]["t"]
def link(tok): return f"{SB}/auth/v1/verify?token={tok}&type=recovery&redirect_to={BASE}/reset-password"
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(headless=True)
        ctx=await b.new_context(viewport={"width":1280,"height":1800}); page=await ctx.new_page()
        try:
            await page.goto(BASE+"/forgot-password",wait_until="domcontentloaded")
            await page.locator("#reset-email").fill(E)
            await page.get_by_role("button",name="Send Reset Link",exact=True).click()
            await expect(page.get_by_text("Check Your Inbox")).to_be_visible()
            t=token(); assert t, "no link issued"; print("E1 ok: link requested")
            await page.goto(link(t),wait_until="domcontentloaded")
            await expect(page.get_by_role("heading",name="Set New Password")).to_be_visible(); print("E2 ok: first use opens the new-password form")
            await page.get_by_role("button",name="Sign In").first.click() if False else None
            # leave the reset page the way a person would, without setting a password
            await page.goto(BASE+"/login",wait_until="domcontentloaded")
            ctx2=await b.new_context(viewport={"width":1280,"height":1800}); p2=await ctx2.new_page()
            await p2.goto(link(t),wait_until="domcontentloaded")
            await expect(p2.get_by_role("heading",name="Invalid or Expired Link")).to_be_visible(); await expect(p2.locator("#new-password")).to_have_count(0)
            await p2.screenshot(path=str(SHOTS/"E3_reuse_other_browser.png")); print("E3 ok: second use in another browser is refused")
            await page.goto(link(t),wait_until="domcontentloaded")
            await expect(page.get_by_role("heading",name=re.compile("Invalid or Expired Link|Set New Password"))).to_be_visible()
            print("E4 second use in the same browser shows:", "refused" if await page.get_by_role("heading",name="Invalid or Expired Link").count() else "the form again (the first visit's reset session is still open)")
            await page.screenshot(path=str(SHOTS/"E4_reuse_same_browser.png"))
            print("E5 link record cleared on the server:", token()=="")
        except Exception:
            print("FAILED at",page.url.split("token=")[0]); print((await page.locator("body").aria_snapshot())[-1500:]); await page.screenshot(path=str(SHOTS/"failure.png")); raise
        await b.close()
    r=requests.post(SB+"/auth/v1/token?grant_type=password",headers={"apikey":KEY,"Content-Type":"application/json"},json={"email":E,"password":os.environ["CERT_V2_DEFAULT_PASSWORD"]},timeout=30); print("FINAL original password still signs in:",r.status_code==200)
asyncio.run(main())
