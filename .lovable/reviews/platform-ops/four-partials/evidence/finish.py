import asyncio, json, os, re, subprocess, secrets, requests
from pathlib import Path
from playwright.async_api import async_playwright, expect
HERE=Path(__file__).parent; SHOTS=HERE/"screenshots"
BASE="https://olras.mishainfotech.com"; SB="https://sndfttzqmbkmkcnrvpfn.supabase.co"; KEY="sb_publishable_SL2A22RiDEtLa7J5xR4htA_yk-v51Jg"
E="system_administrator@mishainfotech.com"; ORIG=os.environ["CERT_V2_DEFAULT_PASSWORD"]
expect.set_options(timeout=20_000)
def token():
    out=subprocess.run(["lovable","supabase","query",f"select recovery_token t from auth.users where email='{E}'"],capture_output=True,text=True).stdout
    return json.loads(out)[0]["t"]
def link(tok): return f"{SB}/auth/v1/verify?token={tok}&type=recovery&redirect_to={BASE}/reset-password"
def signin(pw): return requests.post(SB+"/auth/v1/token?grant_type=password",headers={"apikey":KEY,"Content-Type":"application/json"},json={"email":E,"password":pw},timeout=30).status_code
async def main():
    tf=HERE/"temp.txt"
    if tf.exists(): TEMP=tf.read_text()
    else:
        TEMP="Qa!"+secrets.token_urlsafe(12)+"7x"; tf.write_text(TEMP); os.chmod(tf,0o600)
    async with async_playwright() as p:
        b=await p.chromium.launch(headless=True)
        ctx=await b.new_context(viewport={"width":1280,"height":1800}); page=await ctx.new_page()
        try:
            await page.goto(BASE+"/forgot-password",wait_until="domcontentloaded")
            await page.locator("#reset-email").fill(E)
            await page.get_by_role("button",name="Send Reset Link",exact=True).click()
            await expect(page.get_by_text("Check Your Inbox")).to_be_visible()
            t=token(); assert t, "no link issued"; print("D1 ok: link requested")
            await page.goto(link(t),wait_until="domcontentloaded")
            await expect(page.get_by_text("Set New Password")).to_be_visible()
            upd=page.get_by_role("button",name="Update Password",exact=True)
            await page.locator("#new-password").fill(ORIG); await page.locator("#confirm-password").fill(ORIG); await upd.click()
            await expect(page.get_by_text("This is already your current password. Please choose a different one.")).to_be_visible()
            await page.screenshot(path=str(SHOTS/"D2_same_password.png")); print("D2 ok: the current password is refused as the new one")
            await page.locator("#new-password").fill("short"); await page.locator("#confirm-password").fill("short"); await upd.click()
            await expect(page.get_by_text("Password must be at least 8 characters")).to_be_visible(); print("D3 ok: a too-short password is refused")
            await page.locator("#new-password").fill(TEMP); await page.locator("#confirm-password").fill(TEMP+"x"); await upd.click()
            await expect(page.get_by_text("Passwords do not match")).to_be_visible(); print("D4 ok: mismatched confirmation is refused")
            await page.locator("#confirm-password").fill(TEMP); await upd.click()
            await expect(page.get_by_text("Password Updated")).to_be_visible()
            assert "/reset-password" in page.url
            await page.screenshot(path=str(SHOTS/"D5_updated.png")); print("D5 ok: password set from the link; page stays on reset-password")
            print("D6 old password now refused:",signin(ORIG)==400,"| new password accepted:",signin(TEMP)==200)
            await page.goto(link(t),wait_until="domcontentloaded")
            await expect(page.get_by_text("Invalid or Expired Link")).to_be_visible(); await expect(page.locator("#new-password")).to_have_count(0)
            await page.screenshot(path=str(SHOTS/"D7_reuse.png")); print("D7 ok: the used link is refused on second use")
            await page.goto(BASE+"/dashboard",wait_until="domcontentloaded")
            await expect(page).to_have_url(re.compile(r"/login")); print("D8 ok: the link left no portal session")
            await page.locator("#login-email").fill(E); await page.locator("#login-password").fill(TEMP)
            await page.locator("form").get_by_role("button",name="Sign In").click()
            await expect(page).not_to_have_url(re.compile(r"/login"),timeout=40_000); print("D9 ok: sign-in with the new password:",page.url)
            await page.goto(BASE+"/profile",wait_until="domcontentloaded")
            await page.get_by_role("tab",name="Change Password").click()
            await page.locator("#current-pw").fill(TEMP); await page.locator("#new-pw").fill(ORIG); await page.locator("#confirm-pw").fill(ORIG)
            await page.get_by_role("button",name="Update Password",exact=True).click()
            await expect(page.get_by_text("Password updated successfully.")).to_be_visible()
            print("D10 ok: original password restored on the Profile screen")
        except Exception:
            print("FAILED at",page.url.split("token=")[0]); print((await page.locator("body").aria_snapshot())[-1800:]); await page.screenshot(path=str(SHOTS/"failure.png")); raise
        finally:
            print("FINAL original password signs in:",signin(ORIG)==200,"| temporary password refused:",signin(TEMP)==400)
        await b.close()
asyncio.run(main())
