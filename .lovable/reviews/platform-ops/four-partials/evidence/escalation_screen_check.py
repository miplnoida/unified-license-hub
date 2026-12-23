import sys,asyncio,re; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from pathlib import Path
S=Path(__file__).parent/"screenshots"; S.mkdir(exist_ok=True)
async def main(b):
    ctx,page=await login(b,"licensing_supervisor",quiet=True)
    try:
        await page.goto(BASE+"/notifications",wait_until="domcontentloaded")
        item=page.get_by_text("Escalated: Officer Review overdue — APP-2026-002072").first
        await expect(item).to_be_visible()
        await expect(page.get_by_text(re.compile(r"APP-2026-002072 has been waiting at Officer Review for 8\.1 hour\(s\) past its deadline\. It has been escalated to you as Licensing Supervisor\.")).first).to_be_visible()
        await page.screenshot(path=str(S/"1_notice.png")); print("1 ok: escalation notice shown to the Licensing Supervisor")
        await item.click()
        await page.get_by_role("dialog").get_by_role("button",name="Open record").click()
        await expect(page).to_have_url(re.compile(r"/applications/eae4078f"),timeout=20000)
        await expect(page.get_by_text("APP-2026-002072").first).to_be_visible()
        await page.screenshot(path=str(S/"2_application.png")); print("2 ok: notice opens the application",page.url)
        await page.goto(BASE+"/dashboard",wait_until="domcontentloaded")
        await expect(page.get_by_text("Fit & Proper").first).to_be_visible(); print("3 ok: dashboard renders with the Fit & Proper tile")
    except Exception:
        await fail(page,S); raise
    await ctx.close()
    ctx,page=await login(b,"complaints_supervisor",quiet=True)
    try:
        await page.goto(BASE+"/notifications",wait_until="domcontentloaded")
        await expect(page.locator("main h1, main h2").first).to_be_visible()
        await page.wait_for_function("()=>!document.querySelector('main .animate-spin, main .animate-pulse')")
        await expect(page.get_by_text("Escalated: Officer Review overdue — APP-2026-002072")).to_have_count(0)
        print("4 ok: an unrelated supervisor did not receive the step escalation")
    except Exception:
        await fail(page,S); raise
asyncio.run(run(main))
