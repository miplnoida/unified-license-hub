from lib import *
import re
APP="4411fd39-0086-49c1-957c-07e9cf160364"; STAGE=os.environ.get("STAGE","look")
async def dump(loc, n=3000):
    s=await loc.aria_snapshot()
    print("\n".join(l for l in s.splitlines() if "/url:" not in l and l.strip()!="- img")[:n])
async def main(b):
    ctx,page=await login(b, "reviewer"); page.set_default_timeout(15000)
    m=page.locator("main")
    try:
        await page.goto(BASE+f"/applications/{APP}", wait_until="domcontentloaded")
        await expect(m.get_by_role("heading", name="Application APP-2026-000001")).to_be_visible(timeout=30000)
        await m.get_by_role("tab", name="RFI").click()
        await m.get_by_role("button", name="Raise RFI").click()
        d=page.get_by_role("dialog")
        await expect(d).to_be_visible()
        if STAGE=="look":
            await dump(d, 4000); await page.screenshot(path="shots/k2_rfi_dialog.png"); return
        await d.get_by_placeholder("Brief context shown to the applicant").fill("Clarification needed on the membership growth assumptions")
        await d.get_by_placeholder("What information do you need from the applicant?").fill("Please explain the basis for the projected increase from 420 to 600 members over three years.")
        rb=d.get_by_role("button", name="Raise RFI")
        await expect(rb).to_be_enabled()
        calls=[]; page.on("response", lambda r: r.request.method=="POST" and "/rpc/" in r.url and "rfi" in r.url and calls.append((r.url.split("/rpc/")[-1][:50], r.status)))
        await rb.click()
        await expect(d).to_have_count(0, timeout=30000)
        print("RFI raised; calls:", calls, "toasts:", await page.locator("[data-sonner-toast]").all_inner_texts())
        await page.wait_for_timeout(2000)
        await page.reload(wait_until="domcontentloaded")
        await expect(m.get_by_role("heading", name="Application APP-2026-000001")).to_be_visible(timeout=30000)
        await m.get_by_role("tab", name="RFI").click(); await page.wait_for_timeout(2500)
        await dump(m.get_by_role("tabpanel"), 2500); await page.screenshot(path="shots/k2_rfi_raised_after_reload.png")
    except Exception:
        print("FAILED at", page.url); await dump(page.get_by_role("dialog").or_(m).first, 3500); raise
asyncio.run(run(main))
