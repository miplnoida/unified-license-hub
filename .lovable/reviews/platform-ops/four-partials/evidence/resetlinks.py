import asyncio, json, os, re, subprocess, sys, time
from pathlib import Path
from playwright.async_api import async_playwright, expect
HERE=Path(__file__).parent; SHOTS=HERE/"screenshots"; SHOTS.mkdir(exist_ok=True)
BASE="https://olras.mishainfotech.com"; SB="https://sndfttzqmbkmkcnrvpfn.supabase.co"
expect.set_options(timeout=20_000)
PHASE=sys.argv[1]
def token(email):
    out=subprocess.run(["lovable","supabase","query",f"select recovery_token t, recovery_sent_at s from auth.users where email='{email}'"],capture_output=True,text=True).stdout
    r=json.loads(out)[0]; return r["t"], r["s"]          # token never printed
def link(tok): return f"{SB}/auth/v1/verify?token={tok}&type=recovery&redirect_to={BASE}/reset-password"
async def request(page,email):
    await page.goto(BASE+"/forgot-password",wait_until="domcontentloaded")
    await page.locator("#reset-email").fill(email)
    await page.get_by_role("button",name="Send Reset Link",exact=True).click()
    await expect(page.get_by_text("Check Your Inbox")).to_be_visible()
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(headless=True)
        ctx=await b.new_context(viewport={"width":1280,"height":1800}); page=await ctx.new_page()
        try:
            if PHASE=="A":   # expiry account: request now, keep the link for later
                e="licensee_secondary_user@mishainfotech.com"; await request(page,e); t,s=token(e)
                assert t, "no reset token was issued"
                (HERE/"expiry.json").write_text(json.dumps({"t":t,"s":s,"at":time.time()})); os.chmod(HERE/"expiry.json",0o600)
                await ctx.storage_state(path=str(HERE/"expiry_state.json"))
                print("A ok: link requested for the expiry account at",s,"pkce" if t.startswith("pkce_") else "plain")
            if PHASE=="B":
                e="system_administrator@mishainfotech.com"; await request(page,e); t1,s1=token(e); assert t1
                await page.screenshot(path=str(SHOTS/"B1_sent.png")); print("B1 ok: first link requested",s1)
                btn=page.get_by_role("button",name=re.compile(r"^Resend Reset Link"))
                await expect(btn).to_be_disabled(); print("B2 ok: resend is held back during the wait")
                await expect(page.get_by_role("button",name="Resend Reset Link",exact=True)).to_be_enabled(timeout=75_000)
                await page.get_by_role("button",name="Resend Reset Link",exact=True).click()
                await expect(page.get_by_text("a new reset link has been sent")).to_be_visible()
                t2,s2=token(e); assert t2 and t2!=t1, "second request did not issue a new link"; print("B3 ok: second link requested",s2)
                await page.goto(link(t1),wait_until="domcontentloaded")
                await expect(page.get_by_text("Invalid or Expired Link")).to_be_visible(); await expect(page.locator("#new-password")).to_have_count(0)
                await page.screenshot(path=str(SHOTS/"B4_older_link.png")); print("B4 ok: the older link is refused; url",page.url.split("?")[0].split("#")[0])
                await page.goto(link(t2),wait_until="domcontentloaded")
                await expect(page.get_by_text("Set New Password")).to_be_visible()
                assert "/reset-password" in page.url, page.url
                await page.screenshot(path=str(SHOTS/"B5_form.png")); print("B5 ok: newest link opens the new-password form, not the portal")
                pw=os.environ["CERT_V2_DEFAULT_PASSWORD"]
                await page.locator("#new-password").fill(pw); await page.locator("#confirm-password").fill(pw)
                await page.locator("form").get_by_role("button").last.click()
                await expect(page.get_by_text("Password Updated")).to_be_visible()
                await page.screenshot(path=str(SHOTS/"B6_updated.png")); print("B6 ok: password set; still on",page.url.split("?")[0].split("#")[0])
                await page.goto(link(t2),wait_until="domcontentloaded")
                await expect(page.get_by_text("Invalid or Expired Link")).to_be_visible(); await expect(page.locator("#new-password")).to_have_count(0)
                await page.screenshot(path=str(SHOTS/"B7_reuse.png")); print("B7 ok: the used link is refused on second use")
                t3,_=token(e); print("B8 token cleared after use:", t3=="")
                await page.goto(BASE+"/dashboard",wait_until="domcontentloaded")
                await expect(page).to_have_url(re.compile(r"/login")); print("B9 ok: no portal session after using the link")
                await page.locator("#login-email").fill(e); await page.locator("#login-password").fill(pw)
                await page.locator("form").get_by_role("button",name="Sign In").click()
                await expect(page).not_to_have_url(re.compile(r"/login"),timeout=40_000); print("B10 ok: sign-in with the new password works:",page.url)
            if PHASE=="C":
                d=json.loads((HERE/"expiry.json").read_text()); age=(time.time()-d["at"])/60
                await ctx.close(); ctx=await b.new_context(viewport={"width":1280,"height":1800},storage_state=str(HERE/"expiry_state.json")); page=await ctx.new_page()
                await page.goto(link(d["t"]),wait_until="domcontentloaded")
                await expect(page.get_by_text(re.compile("Invalid or Expired Link|Set New Password")).first).to_be_visible()
                exp=await page.get_by_text("Invalid or Expired Link").count()
                await page.screenshot(path=str(SHOTS/"C_expiry.png"))
                print(f"C: link age {age:.0f} min ->","REFUSED as expired" if exp else "STILL VALID (form shown)", "| url has error:", "error" in page.url)
        except Exception:
            print("FAILED at",page.url.split("token=")[0]); print((await page.locator("body").aria_snapshot())[-2500:]); await page.screenshot(path=str(SHOTS/"failure.png")); raise
        await b.close()
asyncio.run(main())
