from lib import *
import re
APP=os.environ.get("APP","1ecb3ebd-4d76-4615-b5a1-414cb8fa94a3"); STAGE=os.environ.get("STAGE","look")
async def dump(loc, n=3500, frm=None):
    s=await loc.aria_snapshot()
    s="\n".join(l for l in s.splitlines() if "/url:" not in l and l.strip()!="- img" and "listitem" not in l and "link \"" not in l and "Go to step" not in l)
    if frm and frm in s: s=s[s.index(frm):]
    print(s[:n])
async def main(b):
    ctx,page=await login(b, os.environ.get("WHO","regB")); page.set_default_timeout(15000)
    errs=[]; page.on("pageerror", lambda e: errs.append(str(e)[:200]))
    try:
        await page.goto(BASE+f"/applications/{APP}/continue", wait_until="domcontentloaded")
        m=page.locator("main")
        await expect(m.get_by_text("Restoring your draft...")).to_have_count(0)
        await expect(m.get_by_role("heading", name="Continue Application")).to_be_visible()
        print("resumed at:", page.url.split("step=")[-1][:10])
        if "step=review" in page.url:
            await m.get_by_role("button", name=re.compile("Continue to")).click()
            await page.wait_for_function("() => /step=payment/.test(location.href)", timeout=20000)
        await expect(m.get_by_role("heading", name=re.compile("Application Payment|Submit Application"))).to_be_visible(timeout=30000)
        if STAGE=="look":
            await dump(m, 2500, "progressbar")
            await m.get_by_role("button", name="Pay Offline").click()
            d=page.get_by_role("dialog")
            await expect(d).to_be_visible()
            await dump(d, 4000); await page.screenshot(path="shots/p2_offline_dialog.png")
        if STAGE=="pay":
            await page.screenshot(path="shots/p2_payment_step_new_session.png")
            await m.get_by_role("button", name="Pay Offline").click()
            d=page.get_by_role("dialog", name="Record offline payment")
            sub=d.get_by_role("button", name="Submit payment")
            await expect(sub).to_be_disabled()
            await d.get_by_label("Bank / institution *").fill("Bank of Saint Lucia")
            await d.get_by_label("Reference / cheque number *").fill(""+os.environ.get("REF","BT-2026-120951")+"")
            await d.get_by_label("Remarks").fill("Transfer from the co-operative operating account")
            print("without proof -> Submit payment disabled:", await sub.is_disabled())
            async with page.expect_file_chooser() as fc:
                await d.get_by_role("button", name="Proof of payment *").click()
            await (await fc.value).set_files("/tmp/ev39/bank-transfer-receipt.pdf")
            await expect(d.get_by_text("bank-transfer-receipt.pdf")).to_be_visible()
            await expect(sub).to_be_enabled()
            await d.screenshot(path="shots/p2_offline_filled.png")
            posts=[]
            page.on("response", lambda r: r.request.method=="POST" and ("/rpc/payment" in r.url or "/rpc/offline" in r.url or "/rest/v1/payments" in r.url) and posts.append((r.url.split("/rest/v1/")[-1][:50], r.status)))
            await sub.dblclick()
            await expect(d).to_have_count(0, timeout=40000)
            print("dialog closed after success; payment calls:", posts)
            await expect(m.get_by_text(re.compile("awaiting Finance verification", re.I)).first).to_be_visible()
            await dump(m, 2500, "progressbar"); await page.screenshot(path="shots/p2_declared.png")
            print("toasts:", await page.locator("[data-sonner-toast]").all_inner_texts())
            await page.reload(wait_until="domcontentloaded")
            await expect(m.get_by_text("Restoring your draft...")).to_have_count(0)
            await expect(m.get_by_text(re.compile("awaiting Finance verification", re.I)).first).to_be_visible(timeout=30000)
            print("after reload: declared state persisted; Pay Offline buttons:", await m.get_by_role("button", name="Pay Offline").count(), "| final buttons:", [x.strip() for x in await m.get_by_role("button").all_inner_texts() if re.search("Submit|Confirm|Withdraw|Pay", x)])
            await page.screenshot(path="shots/p2_declared_after_reload.png")
        if STAGE=="reconfirm":
            await expect(m.get_by_text(re.compile("awaiting Finance verification", re.I)).first).to_be_visible(timeout=30000)
            await m.get_by_role("button", name="Confirm review first").click()
            await page.wait_for_function("() => /step=review/.test(location.href)", timeout=15000)
            cb=m.get_by_role("checkbox", name=re.compile("^I have reviewed all the information"))
            await expect(cb).to_be_visible()
            fwd=[x.strip() for x in await m.get_by_role("button").all_inner_texts() if re.search("Confirm|Continue|Proceed|Submit", x)]
            print("review after payment: ticked=", await cb.is_checked(), "forward buttons:", fwd)
            await page.screenshot(path="shots/p2_review_after_payment.png")
            if not await cb.is_checked():
                await cb.check(); await m.get_by_role("button", name="Confirm & Proceed").click()
            else:
                await m.get_by_role("button", name=re.compile("Continue to")).click()
            await page.wait_for_function("() => /step=payment/.test(location.href)", timeout=20000)
            await expect(m.get_by_role("heading", name="Submit Application")).to_be_visible(timeout=30000)
            await page.wait_for_timeout(2500)
            print("final buttons:", [x.strip() for x in await m.get_by_role("button").all_inner_texts() if re.search("Submit|Confirm|Withdraw|Pay", x)], "toasts:", await page.locator("[data-sonner-toast]").all_inner_texts())
            await page.screenshot(path="shots/p2_ready_to_submit.png")
            if os.environ.get("SUBMIT")=="1":
                calls=[]
                page.on("response", lambda r: "verify-and-submit" in r.url and calls.append(r.status))
                sb=m.get_by_role("button", name="Submit Application")
                await sb.dblclick()
                await page.wait_for_function("() => !/step=payment/.test(location.href) || document.querySelector('.swal2-popup,[role=alertdialog],[role=dialog]') || /submitted/i.test(document.querySelector('main').innerText)", timeout=60000)
                pop=page.locator(".swal2-popup,[role=alertdialog],[role=dialog]")
                if await pop.count():
                    print("POPUP:", (await pop.first.inner_text())[:500]); await page.screenshot(path="shots/p2_submit_popup.png")
                    await pop.first.get_by_role("button").filter(has_text=re.compile("Submit|Confirm|Yes|OK|Continue", re.I)).last.click()
                    await page.wait_for_function("() => !/step=payment/.test(location.href) || /submitted/i.test(document.querySelector('main').innerText)", timeout=60000)
                await page.wait_for_timeout(2500)
                print("submit calls (status):", calls, "| now at:", page.url.replace(BASE,"")[:90], "| toasts:", await page.locator("[data-sonner-toast]").all_inner_texts())
                await dump(page.locator("main"), 2500); await page.screenshot(path="shots/p2_submitted.png")
        print("page errors:", errs)
    except Exception:
        print("FAILED at", page.url); await dump(page.locator("main"), 3000); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
