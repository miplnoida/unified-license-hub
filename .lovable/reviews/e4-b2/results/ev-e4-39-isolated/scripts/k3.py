from lib import *
import re
APP="4411fd39-0086-49c1-957c-07e9cf160364"; STAGE=os.environ.get("STAGE","look")
async def dump(loc, n=3000):
    s=await loc.aria_snapshot()
    print("\n".join(l for l in s.splitlines() if "/url:" not in l and l.strip()!="- img" and "link \"" not in l)[:n])
async def main(b):
    ctx,page=await login(b, "regA"); page.set_default_timeout(15000)
    m=page.locator("main")
    try:
        await page.goto(BASE+"/applications", wait_until="domcontentloaded")
        row=m.get_by_role("row").filter(has_text="APP-2026-000001")
        await expect(row).to_be_visible(timeout=30000)
        print("LIST ROW:", (await row.inner_text()).replace("\n"," | ")[:200])
        await page.goto(BASE+f"/applications/{APP}", wait_until="domcontentloaded")
        await expect(m.get_by_role("heading", name="Application APP-2026-000001")).to_be_visible(timeout=30000)
        await page.wait_for_timeout(3000)
        print("TABS:", [t.strip() for t in await m.get_by_role("tab").all_inner_texts()])
        hdr=" ".join((await m.inner_text()).split()); i=hdr.find("Stage"); print("HEADER:", hdr[i:i+260])
        rfi=m.get_by_role("tab", name=re.compile("RFI|Information"))
        if await rfi.count(): await rfi.first.click(); await page.wait_for_timeout(2500); await dump(m.get_by_role("tabpanel"), 3000)
        else: await dump(m, 3500)
        await page.screenshot(path="shots/k3_applicant_rfi.png", full_page=True)
        if STAGE=="answer":
            tp=m.get_by_role("tabpanel")
            box=tp.get_by_role("textbox").first
            await box.fill("The projection follows the 2024-2026 membership drive approved by the board: about 90 new members a year from three parish outreach offices.")
            calls=[]; page.on("response", lambda r: r.request.method=="POST" and "rfi" in r.url and calls.append((r.url.split("/")[-1][:50], r.status)))
            await tp.get_by_role("button", name=re.compile("Submit|Send|Respond", re.I)).last.click()
            await page.wait_for_timeout(4000)
            print("calls:", calls, "toasts:", await page.locator("[data-sonner-toast]").all_inner_texts())
            await page.reload(wait_until="domcontentloaded")
            await expect(m.get_by_role("heading", name="Application APP-2026-000001")).to_be_visible(timeout=30000)
            await m.get_by_role("tab", name=re.compile("RFI|Information")).first.click(); await page.wait_for_timeout(2500)
            await dump(m.get_by_role("tabpanel"), 2500); await page.screenshot(path="shots/k3_applicant_rfi_answered_after_reload.png", full_page=True)
    except Exception:
        print("FAILED at", page.url); await dump(m, 3000); raise
asyncio.run(run(main))
