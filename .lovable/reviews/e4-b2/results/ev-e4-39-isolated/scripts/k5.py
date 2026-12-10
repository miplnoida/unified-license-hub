from lib import *
import re
APP="4411fd39-0086-49c1-957c-07e9cf160364"; WHO=os.environ.get("WHO","reviewer"); STAGE=os.environ.get("STAGE","look")
async def dump(loc, n=3000):
    s=await loc.aria_snapshot()
    print("\n".join(l for l in s.splitlines() if "/url:" not in l and l.strip()!="- img" and "link \"" not in l)[:n])
async def main(b):
    ctx,page=await login(b, WHO); page.set_default_timeout(15000)
    m=page.locator("main")
    try:
        await page.goto(BASE+f"/applications/{APP}", wait_until="domcontentloaded")
        await expect(m.get_by_role("heading", name="Application APP-2026-000001")).to_be_visible(timeout=30000)
        await page.wait_for_timeout(2500)
        if STAGE=="rfi":
            await m.get_by_role("tab", name=re.compile("RFI")).click(); await page.wait_for_timeout(2000)
            tp=m.get_by_role("tabpanel"); await dump(tp, 2000)
            cl=tp.get_by_role("button", name=re.compile("Close RFI"))
            if await cl.count():
                await tp.get_by_placeholder("Note the outcome of this RFI").fill("Explanation accepted; growth assumption is supported by the board-approved membership drive.")
                await cl.click(); await page.wait_for_timeout(3000)
                print("toasts:", await page.locator("[data-sonner-toast]").all_inner_texts())
                await page.reload(wait_until="domcontentloaded"); await expect(m.get_by_role("heading", name="Application APP-2026-000001")).to_be_visible(timeout=30000)
                await m.get_by_role("tab", name=re.compile("RFI")).click(); await page.wait_for_timeout(2000); await dump(m.get_by_role("tabpanel"), 1500)
            await page.screenshot(path=f"shots/k4_{WHO}_rfi_closed.png", full_page=True)
        if STAGE in ("step","approve"):
            await m.get_by_role("tab", name="Current Step").click(); await page.wait_for_timeout(2500)
            tp=m; t=" ".join((await m.inner_text()).split()); i=t.find("Final approval blocked"); print("BLOCKERS:", t[i:i+500] if i>=0 else "none shown"); i=t.find("Workflow Review"); print("STEP:", t[i:i+int(os.environ.get("N","1500"))])
            print("BUTTONS:", [x.strip().replace("\n"," ")[:45] for x in await m.get_by_role("button").all_inner_texts() if x.strip()])
            await page.screenshot(path=f"shots/k4_{WHO}_current_step.png", full_page=True)
        if STAGE=="approve":
            tp=m
            ap=m.get_by_role("button", name=re.compile("^Approve")).first
            print("Approve without remarks -> disabled:", await ap.is_disabled())
            ta=m.locator("textarea").first
            await ta.fill(os.environ.get("REMARK","Application reviewed; documents and projections are complete."))
            await expect(ap).to_be_enabled()
            await ap.click(); await page.wait_for_timeout(1500)
            d=page.get_by_role("dialog").or_(page.get_by_role("alertdialog")).or_(page.locator(".swal2-popup")).first
            if await d.count(): print("CONFIRM:", " ".join((await d.inner_text()).split())[:400])
            bodies=[]
            async def _b(r):
                if "perform-workflow-action" in r.url or "final" in r.url:
                    try: bodies.append((r.status, (await r.text())[:500]))
                    except Exception: pass
            page.on("response", lambda r: asyncio.ensure_future(_b(r)))
            calls=[]; page.on("response", lambda r: r.request.method=="POST" and ("/rpc/" in r.url or "/functions/" in r.url) and r.status>=200 and calls.append((r.url.split("/")[-1][:45], r.status)))
            if await d.count(): await d.get_by_role("button", name=re.compile("Approve|Confirm|Submit|Yes", re.I)).last.click()
            await page.wait_for_timeout(6000)
            page.on("response", lambda r: None)
            print("calls:", [c for c in calls if not re.search("payment_state|permission|notification_|_list|_get|can_|sec_", c[0])][:12])
            print("toasts:", await page.locator("[data-sonner-toast]").all_inner_texts()); print("SERVER:", bodies)
            t=" ".join((await m.inner_text()).split()); i=t.find("Workflow Review"); print("STEP AFTER:", t[i:i+500])
            if await page.locator(".swal2-popup").count(): print("ALERT:", (await page.locator(".swal2-popup").inner_text())[:500])
            await page.screenshot(path=f"shots/k5_{WHO}_{os.environ.get('TAG','attempt')}.png", full_page=True)
    except Exception:
        print("FAILED at", page.url); await dump(page.get_by_role("dialog").or_(m).first, 3000); raise
asyncio.run(run(main))
