from lib import *
import re
APP="4411fd39-0086-49c1-957c-07e9cf160364"; STAGE=os.environ.get("STAGE","docs")
async def dump(page, n=3500, frm=None):
    s=await page.locator("main").aria_snapshot()
    s="\n".join(l for l in s.splitlines() if "/url:" not in l and l.strip()!="- img" and "listitem" not in l and "link \"" not in l and "Go to step" not in l)
    if frm and frm in s: s=s[s.index(frm):]
    print(s[:n])
    t=await page.locator("[data-sonner-toast]").all_inner_texts()
    if t: print("TOASTS:", t)
async def main(b):
    ctx,page=await login(b, "regA", fresh=(STAGE=="decl2"))
    page.set_default_timeout(15000)
    try:
        await page.goto(BASE+f"/applications/{APP}/continue", wait_until="domcontentloaded")
        m=page.locator("main")
        await expect(m.get_by_text("Restoring your draft...")).to_have_count(0)
        await expect(m.get_by_role("heading", name="Continue Application")).to_be_visible()
        print("resumed at:", page.url.split("step=")[-1][:20])
        if STAGE=="docs":
            await m.get_by_role("button", name="Continue").last.click()
            await page.wait_for_function("() => /step=(documents|review|payment)/.test(location.href)", timeout=15000)
            print("now:", page.url.split("step=")[-1][:20]); await dump(page, 3500, "Draft ·"); await page.screenshot(path="shots/j5_docs.png"); return
        if STAGE=="review":
            if "step=documents" in page.url:
                await m.get_by_role("button", name="Continue to Review").click()
            await page.wait_for_function("() => /step=review/.test(location.href)", timeout=15000)
            await expect(m.get_by_role("checkbox").first).to_be_visible()
            await dump(page, 5000, "progressbar"); await page.screenshot(path="shots/j5_review.png")
            print("ALL BUTTONS:", [x.strip().replace("\n"," ") for x in await m.get_by_role("button").all_inner_texts() if x.strip()])
        async def review_state(pg, tag):
            mm=pg.locator("main")
            await pg.wait_for_function("() => /step=review/.test(location.href)", timeout=15000)
            cb=mm.get_by_role("checkbox", name=re.compile("^I have reviewed all the information"))
            await expect(cb).to_be_visible()
            fwd=[x.strip().replace("\n"," ") for x in await mm.get_by_role("button").all_inner_texts() if re.search("Confirm|Continue|Proceed|Submit", x)]
            note=await mm.get_by_text(re.compile("already accepted|accepted on|Accepted", re.I)).all_inner_texts()
            print(f"[{tag}] declaration ticked={await cb.is_checked()} disabled={await cb.is_disabled()} forward buttons={fwd} note={[n.strip()[:90] for n in note][:2]}")
            await pg.screenshot(path=f"shots/j5_decl_{tag}.png")
            return cb
        if STAGE=="decl":
            cb=await review_state(page, "1_before")
            await cb.check()
            await m.get_by_role("button", name="Confirm & Proceed").click()
            await page.wait_for_function("() => /step=payment/.test(location.href)", timeout=20000)
            print("after accept ->", page.url.split("step=")[-1][:10])
            await page.goto(BASE+f"/applications/{APP}/continue", wait_until="domcontentloaded")
            await expect(m.get_by_text("Restoring your draft...")).to_have_count(0)
            await expect(m.get_by_role("heading", name="Continue Application")).to_be_visible()
            print("after reload resumed at:", page.url.split("step=")[-1][:10])
            await m.get_by_role("button", name=re.compile("Go to step 4")).click()
            await review_state(page, "2_after_reload")
            ctx2,page2=await login(b, "regA", fresh=True)
            await page2.goto(BASE+f"/applications/{APP}/continue", wait_until="domcontentloaded")
            m2=page2.locator("main")
            await expect(m2.get_by_text("Restoring your draft...")).to_have_count(0)
            await expect(m2.get_by_role("heading", name="Continue Application")).to_be_visible()
            await m2.get_by_role("button", name=re.compile("Go to step 4")).click()
            await review_state(page2, "3_new_context")
            await ctx2.close()
        if STAGE=="decl2":
            if "step=review" not in page.url: await m.get_by_role("button", name=re.compile("Go to step 4")).click()
            await review_state(page, "3_new_session_fresh_sign_in")
            await dump(page, 900, "Applicant declaration")
        if STAGE=="decl3":
            if "step=review" not in page.url: await m.get_by_role("button", name=re.compile("Go to step 4")).click()
            cb=await review_state(page, "4_before_second_accept")
            saves=[]
            page.on("response", lambda r: ("application_draft_save" in r.url or ("/applications?" in r.url and r.request.method=="PATCH")) and saves.append((r.request.method, r.url.split("/rest/v1/")[-1][:60], r.status)))
            await cb.check()
            await m.get_by_role("button", name="Confirm & Proceed").click()
            await page.wait_for_function("() => /step=payment/.test(location.href)", timeout=20000)
            await expect(m.get_by_role("button", name=re.compile("Pay Offline"))).to_be_visible(timeout=30000)
            await page.wait_for_timeout(2000)
            print("save requests seen after accepting:", saves)
            await dump(page, 3500, "progressbar"); await page.screenshot(path="shots/j5_payment_choice.png")
        async def to_review():
            for _ in range(4):
                if "step=review" in page.url: return
                if "step=forms" in page.url: await m.get_by_role("button", name="Continue", exact=True).last.click()
                elif "step=documents" in page.url: await m.get_by_role("button", name="Continue to Review").click()
                elif "step=payment" in page.url: await m.get_by_role("button", name="Back to Review").click()
                await page.wait_for_timeout(1200)
        async def open_form():
            for _ in range(3):
                if "step=forms" in page.url: break
                if "step=review" in page.url: await m.get_by_role("button", name="Back to Documents").click()
                elif "step=documents" in page.url: await m.get_by_role("button", name="Back to Forms").click()
                elif "step=payment" in page.url: await m.get_by_role("button", name="Back to Review").click()
                await page.wait_for_timeout(1200)
            await m.get_by_role("button", name="Continue", exact=True).first.click()
            await expect(m.get_by_placeholder("Number")).to_have_count(6)
        if STAGE=="change":
            nums=m.get_by_placeholder("Number")
            if "step=filling" not in page.url: await open_form()
            await m.get_by_role("button", name="Submit", exact=True).click()
            await expect(m.get_by_text(re.compile("1 / 1 Completed"))).to_be_visible(timeout=30000)
            await page.wait_for_timeout(1500)
            await to_review()
            await review_state(page, "5_after_resave_no_change")
            await open_form()
            await nums.nth(5).fill("2760000")
            await m.get_by_role("button", name="Submit", exact=True).click()
            await expect(m.get_by_text(re.compile("1 / 1 Completed"))).to_be_visible(timeout=30000)
            await page.wait_for_timeout(1500)
            await to_review()
            cb=await review_state(page, "6_after_answer_changed")
            await page.reload(wait_until="domcontentloaded")
            await expect(m.get_by_text("Restoring your draft...")).to_have_count(0)
            await expect(m.get_by_role("heading", name="Continue Application")).to_be_visible()
            await to_review()
            cb=await review_state(page, "7_after_answer_changed_and_reload")
            if not await cb.is_checked():
                await cb.check()
                await m.get_by_role("button", name="Confirm & Proceed").click()
            else:
                await m.get_by_role("button", name="Continue to Payment").click()
            await page.wait_for_function("() => /step=payment/.test(location.href)", timeout=20000)
            await expect(m.get_by_role("button", name=re.compile("Pay Offline"))).to_be_visible(timeout=30000)
            await page.wait_for_timeout(2000)
            print("on payment step")
    except Exception:
        print("FAILED at", page.url); await dump(page, 3500); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
