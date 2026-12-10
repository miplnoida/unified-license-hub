from lib import *
import re, subprocess
def q(sql): return subprocess.check_output(["psql","-Atc",sql]).decode().strip()
NAME="Vieux Fort Fishermen's Co-operative Credit Union Ltd"
async def main(b):
    ctx,page=await login(b,'regB'); m=page.locator("main")
    errs=[]; page.on("pageerror", lambda e: errs.append(str(e)[:200]))
    try:
        app=q("select coalesce((select id::text from applications where applicant_id='3c29d4db-b2d9-40ad-83c2-2c3b70b48767' and status not in ('withdrawn','approved','rejected') limit 1),'')")
        if not app:
            await page.goto(BASE+"/applications/new", wait_until="domcontentloaded")
            for lab,opt in [("#sector","Co-operative Financial Institutions"),("#subsector","Community Co-operatives"),("#category","Savings and Credit Co-operative")]:
                cb=m.locator(lab); await expect(cb).to_be_enabled(); await cb.click()
                await page.get_by_role("option", name=opt, exact=True).click()
            await m.get_by_role("button", name="Proceed to Forms").click()
            await expect(m.get_by_text(re.compile("Step 2 of 5"))).to_be_visible()
            await page.wait_for_function("() => /applications\\/[0-9a-f-]{36}/.test(location.href) || /app(lication)?(Id|_id)?=/.test(location.href)", timeout=20000)
            app=q("select id from applications where applicant_id='3c29d4db-b2d9-40ad-83c2-2c3b70b48767' and status not in ('withdrawn','approved','rejected') order by created_at desc limit 1")
            print("1 new application after withdrawal allowed:", app, q(f"select application_number||' '||status from applications where id='{app}'"))
        print("APP", app)
        st=q(f"select coalesce(submitted_at::text,'') from applications where id='{app}'")
        if st: print("already submitted"); return
        await page.goto(BASE+f"/applications/{app}/continue", wait_until="domcontentloaded")
        await expect(m.get_by_text("Restoring your draft...")).to_have_count(0)
        await expect(m.get_by_role("heading", name="Continue Application")).to_be_visible()
        if "step=" not in page.url or "filling" in page.url or "forms" in page.url:
            sb=m.get_by_role("button", name=re.compile("^(Start|Continue|Edit|Resume)$")).first
            fld=m.get_by_text("Registered name of the co-operative").first
            await expect(fld.or_(sb).first).to_be_visible()
            if not await fld.count(): await sb.click()
            await expect(fld).to_be_visible()
            await fld.locator("xpath=following::input[1]").fill(NAME)
            nums=m.get_by_placeholder("Number"); await expect(nums).to_have_count(6)
            for i,v in enumerate(["310","1240000","365","1515000","420","1830000"]): await nums.nth(i).fill(v)
            async with page.expect_file_chooser() as fc:
                await m.get_by_role("button", name="Choose File").click()
            await (await fc.value).set_files("/tmp/ev39/certified-bye-laws.pdf")
            await expect(m.get_by_text(re.compile("certified-bye-laws", re.I)).first).to_be_visible(timeout=30000)
            await m.get_by_role("button", name="Submit", exact=True).click()
            await expect(m.get_by_text(re.compile("1 / 1 Completed"))).to_be_visible(timeout=30000)
            print("2 form completed")
            await m.get_by_role("button", name="Continue").last.click()
            await page.wait_for_function("() => /step=(documents|review)/.test(location.href)", timeout=15000)
            if "step=documents" in page.url:
                await m.get_by_role("button", name="Continue to Review").click()
            await page.wait_for_function("() => /step=review/.test(location.href)", timeout=15000)
        if "step=review" in page.url:
            cb=m.get_by_role("checkbox").first
            await expect(cb).to_be_visible()
            await cb.check(); await m.get_by_role("button", name="Confirm & Proceed").click()
            await page.wait_for_function("() => /step=payment/.test(location.href)", timeout=20000)
            print("3 declaration accepted")
        await expect(m.get_by_role("heading", name=re.compile("Application Payment|Submit Application"))).to_be_visible(timeout=30000)
        if await m.get_by_role("button", name="Pay Offline").count():
            await m.get_by_role("button", name="Pay Offline").click()
            d=page.get_by_role("dialog", name="Record offline payment")
            sub=d.get_by_role("button", name="Submit payment")
            await d.get_by_label("Bank / institution *").fill("1st National Bank St. Lucia")
            await d.get_by_label("Reference / cheque number *").fill("BT-2026-120977")
            await d.get_by_label("Remarks").fill("Transfer from the society's operating account")
            async with page.expect_file_chooser() as fc:
                await d.get_by_role("button", name="Proof of payment *").click()
            await (await fc.value).set_files("/tmp/ev39/bank-transfer-receipt.pdf")
            await expect(sub).to_be_enabled(); await sub.click()
            await expect(d).to_have_count(0, timeout=40000)
            print("4 offline payment declared")
        await expect(m.get_by_role("heading", name="Submit Application")).to_be_visible(timeout=30000)
        calls=[]; page.on("response", lambda r: "verify-and-submit" in r.url and calls.append(r.status))
        await m.get_by_role("button", name="Submit Application").click()
        await page.wait_for_function("() => !/step=payment/.test(location.href) || document.querySelector('.swal2-popup,[role=alertdialog],[role=dialog]') || /submitted/i.test(document.querySelector('main').innerText)", timeout=60000)
        pop=page.locator(".swal2-popup,[role=alertdialog],[role=dialog]")
        if await pop.count():
            await pop.first.get_by_role("button").filter(has_text=re.compile("Submit|Confirm|Yes|OK|Continue", re.I)).last.click()
        await page.wait_for_function(f"() => !/step=payment/.test(location.href) || /submitted/i.test(document.querySelector('main').innerText)", timeout=60000)
        print("5 submitted; calls:", calls, "| stored:", q(f"select application_number||' '||status||' submitted='||(submitted_at is not null) from applications where id='{app}'"), "| workflow:", q(f"select status||' v'||coalesce((to_jsonb(w)->>'workflow_version'),(to_jsonb(w)->>'version'),'?') from workflow_instances w where entity_id='{app}'"))
        await page.screenshot(path="shots/rj1_submitted.png")
        print("page errors:", errs)
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
