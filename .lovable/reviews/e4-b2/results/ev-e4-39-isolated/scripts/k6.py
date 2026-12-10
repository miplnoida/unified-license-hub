from lib import *
import re
WHO=os.environ.get("WHO","finance"); STAGE=os.environ.get("STAGE","look")
async def dump(loc, n=3000):
    s=await loc.aria_snapshot()
    print("\n".join(l for l in s.splitlines() if "/url:" not in l and l.strip()!="- img" and "link \"" not in l)[:n])
async def main(b):
    ctx,page=await login(b, WHO); page.set_default_timeout(15000)
    m=page.locator("main")
    try:
        await page.goto(BASE+"/payments", wait_until="domcontentloaded")
        await page.wait_for_timeout(4000)
        print("URL:", page.url.replace(BASE,""), "| h1:", [x for x in await m.locator("h1").all_inner_texts()])
        rows=m.get_by_role("row"); print("rows:", await rows.count())
        row=rows.filter(has_text=re.compile("750"))
        if not await row.count(): await dump(m, 2500); await page.screenshot(path=f"shots/k6_{WHO}_payments.png"); return
        print("ROW:", (await row.first.inner_text()).replace("\n"," | ")[:300])
        await page.screenshot(path=f"shots/k6_{WHO}_payments.png")
        await row.first.get_by_role("button").last.click(); await page.wait_for_timeout(800)
        items=page.get_by_role("menuitem"); print("row actions:", await items.all_inner_texts())
        await items.filter(has_text=re.compile("Verify|View")).first.click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible(); await page.wait_for_timeout(2500)
        await dump(d, 4000); await page.screenshot(path=f"shots/k6_{WHO}_dialog.png")
        if STAGE=="verify":
            bodies=[]
            async def _b(r):
                if r.request.method=="POST" and re.search("payment|finance", r.url) and "payment_state" not in r.url:
                    try: bodies.append((r.url.split("/")[-1][:40], r.status, (await r.text())[:300]))
                    except Exception: pass
            page.on("response", lambda r: asyncio.ensure_future(_b(r)))
            ta=d.locator("textarea")
            if await ta.count(): await ta.first.fill("Transfer BT-2026-120945 for EC$750.00 matched to the bank statement of 9 December 2026.")
            await d.get_by_role("button", name=re.compile(os.environ.get("BTN","Verify|Accept|Approve"))).last.click()
            await page.wait_for_timeout(5000)
            print("SERVER:", bodies); print("toasts:", await page.locator("[data-sonner-toast]").all_inner_texts())
            if await page.locator(".swal2-popup").count(): print("ALERT:", (await page.locator(".swal2-popup").inner_text())[:400])
            await page.screenshot(path=f"shots/k6_{WHO}_after_verify.png")
            await page.reload(wait_until="domcontentloaded"); await page.wait_for_timeout(4000)
            print("ROW AFTER RELOAD:", (await m.get_by_role("row").filter(has_text=re.compile("750")).first.inner_text()).replace("\n"," | ")[:300])
    except Exception:
        print("FAILED at", page.url); await dump(page.get_by_role("dialog").or_(m).first, 3000); raise
asyncio.run(run(main))
