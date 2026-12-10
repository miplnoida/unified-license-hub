from lib import *
import re
async def main(b):
    ctx=await b.new_context(viewport={"width":1280,"height":1800}); page=await ctx.new_page(); listeners(page,"primaryA"); page.set_default_timeout(15000)
    await page.goto(BASE+"/login", wait_until="domcontentloaded")
    await page.locator("#login-email").fill(CREDS['primaryA']['email'])
    pw=CREDS['primaryA']['new_password'] if os.environ.get("NEW")=="1" else CREDS['primaryA']['password']
    await page.locator("#login-password").fill(pw)
    await page.locator("form").get_by_role("button", name="Sign In").click()
    await page.wait_for_function("() => !location.pathname.startsWith('/login')", timeout=30000); await page.wait_for_timeout(3000)
    print("after sign-in:", page.url.replace(BASE,"")); 
    if os.environ.get("NEW")!="1":
        print((await page.locator("body").aria_snapshot())[:1200])
        pws=page.locator("input[type=password]"); n=await pws.count(); print("password boxes:", n)
        vals=[CREDS['primaryA']['password'],CREDS['primaryA']['new_password'],CREDS['primaryA']['new_password']] if n==3 else [CREDS['primaryA']['new_password']]*n
        for i in range(n): await pws.nth(i).fill(vals[i])
        await page.get_by_role("button", name=re.compile("Change|Update|Set|Save", re.I)).last.click()
        await page.wait_for_timeout(6000); print("after change:", page.url.replace(BASE,""), "|", " ".join((await page.locator("body").inner_text()).split())[:300])
    else:
        await ctx.storage_state(path=str(STATE/"primaryA.json"))
        await page.goto(BASE+"/post-license/new", wait_until="domcontentloaded"); await page.wait_for_timeout(5000)
        print(" ".join((await page.locator("main").inner_text()).split())[:900]); await page.screenshot(path="shots/c4_primary_postlicence_new.png")
asyncio.run(run(main))
