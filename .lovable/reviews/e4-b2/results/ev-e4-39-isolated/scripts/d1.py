from lib import *
import re, subprocess
APP="1ecb3ebd-4d76-4615-b5a1-414cb8fa94a3"
def q(sql): return subprocess.run(["psql",os.environ["DATABASE_URL"],"-Atc",sql],capture_output=True,text=True).stdout.strip()
ST=f"select status||' submitted_at='||coalesce(submitted_at::text,'-')||' instances='||(select count(*) from workflow_instances w where w.entity_id=a.id) from applications a where id='{APP}'"
async def main(b):
    STAGE=os.environ.get("STAGE","submit")
    try:
        if STAGE=="submit":
            ctx,page=await login(b, "regB"); page.set_default_timeout(15000); m=page.locator("main")
            await page.goto(BASE+f"/applications/{APP}/continue", wait_until="domcontentloaded")
            await expect(m.get_by_role("heading", name="Continue Application")).to_be_visible()
            await expect(m.get_by_text("Restoring your draft...")).to_have_count(0)
            if "step=review" in page.url: await m.get_by_role("button", name=re.compile("Continue to")).click()
            elif "step=payment" not in page.url: await m.get_by_role("button", name=re.compile("Go to step 5")).click()
            sb=m.get_by_role("button", name="Submit Application"); await expect(sb).to_be_enabled(timeout=30000)
            calls=[]; page.on("response", lambda r: "verify-and-submit" in r.url and calls.append(r.status))
            await sb.dblclick(); await page.wait_for_timeout(2500)
            pop=page.locator(".swal2-popup,[role=alertdialog],[role=dialog]")
            if await pop.count():
                print("POPUP:", " ".join((await pop.first.inner_text()).split())[:300])
                await pop.first.get_by_role("button").filter(has_text=re.compile("Submit|Confirm|Yes|OK|Continue", re.I)).last.click()
            await page.wait_for_timeout(8000)
            print("submit calls:", calls, "| now:", page.url.replace(BASE,"")[:80], "|", q(ST)); await page.screenshot(path="shots/d1_submitted.png")
        if STAGE=="reject":
            ctx,page=await login(b, "reviewer"); page.set_default_timeout(15000); m=page.locator("main")
            await page.goto(BASE+f"/applications/{APP}", wait_until="domcontentloaded")
            await expect(m.get_by_role("heading", name="Application APP-2026-000002")).to_be_visible(timeout=30000); await page.wait_for_timeout(2500)
            await m.get_by_role("tab", name="Current Step").click(); await page.wait_for_timeout(2500)
            print("BUTTONS:", [x.strip().replace("\n"," ")[:40] for x in await m.get_by_role("button").all_inner_texts() if re.search("Approve|Reject|Return|Request|Decline|Refuse", x)])
            rj=m.get_by_role("button", name=re.compile("^Reject")).first
            print("Reject without remarks -> disabled:", await rj.is_disabled())
            await m.locator("textarea").first.fill("Projected membership growth is not supported by the board resolution supplied; the application does not meet the minimum capital plan requirement.")
            await expect(rj).to_be_enabled(); await rj.click(); await page.wait_for_timeout(1500)
            d=page.get_by_role("dialog").or_(page.get_by_role("alertdialog")).or_(page.locator(".swal2-popup")).first
            if await d.count():
                print("CONFIRM:", " ".join((await d.inner_text()).split())[:400]); await page.screenshot(path="shots/d1_reject_confirm.png")
                await d.get_by_role("button", name=re.compile("Reject|Confirm|Submit|Yes", re.I)).last.click()
            await page.wait_for_timeout(7000)
            print("toasts:", await page.locator("[data-sonner-toast]").all_inner_texts(), "|", q(ST))
            await page.reload(wait_until="domcontentloaded"); await page.wait_for_timeout(4000)
            t=" ".join((await m.inner_text()).split()); print("AFTER RELOAD:", t[:400]); await page.screenshot(path="shots/d1_rejected_reviewer.png")
        if STAGE=="applicant":
            ctx,page=await login(b, "regB", fresh=True); page.set_default_timeout(15000); m=page.locator("main")
            await page.goto(BASE+"/applications", wait_until="domcontentloaded")
            row=m.get_by_role("row").filter(has_text="APP-2026-000002"); await expect(row).to_be_visible(timeout=30000)
            print("LIST:", " | ".join((await row.inner_text()).split())[:250]); await page.screenshot(path="shots/d1_applicant_list.png")
            for p in [f"/applications/{APP}", f"/applications/{APP}/continue"]:
                await page.goto(BASE+p, wait_until="domcontentloaded"); await page.wait_for_timeout(4500)
                print("==", p.replace(APP,"{id}"), "->", page.url.replace(BASE,"").replace(APP,"{id}")[:70], "|", " ".join((await m.inner_text()).split())[:450])
                print("   action buttons:", [x.strip() for x in await m.get_by_role("button").all_inner_texts() if re.search(r"^(Submit|Save|Edit|Continue|Pay|Resubmit|Withdraw|Appeal|New)", x.strip())])
            await page.screenshot(path="shots/d1_applicant_detail.png")
            print(q(ST), "| payments:", q(f"select string_agg(status||'/'||amount,',') from payments where application_id='{APP}'"), "| licences:", q("select count(*) from licenses"), "| email sent:", q("select count(*) from notification_dispatch_log where channel='email' and status not in ('skipped')"))
    except Exception:
        print("FAILED at", page.url); await page.screenshot(path="shots/failure.png"); import traceback; print("ERR:", traceback.format_exc().splitlines()[-1][:300]); print(" ".join((await page.locator("main").inner_text()).split())[:600]); sys.exit(1)
asyncio.run(run(main))
