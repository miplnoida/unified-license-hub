from lib import *
import subprocess, sys
sys.path.insert(0,'/tmp/ev39')
def q(sql): return subprocess.check_output(["psql","-Atc",sql]).decode().strip()
APP="1ecb3ebd-4d76-4615-b5a1-414cb8fa94a3"; APP1="4411fd39-0086-49c1-957c-07e9cf160364"
async def main(b):
    ctx,page=await login(b,'regB'); m=page.locator("main")
    cA,pA=await login(b,'regA')
    await pA.goto(BASE+"/dashboard", wait_until="domcontentloaded"); await pA.wait_for_timeout(2500); await cA.storage_state(path=str(STATE/"regA.json"))
    try:
        await page.goto(BASE+f"/applications/{APP}", wait_until="domcontentloaded")
        panel=m.get_by_test_id("application-withdrawal-panel")
        await expect(panel).to_be_visible()
        await ctx.storage_state(path=str(STATE/"regB.json"))
        import api
        args=lambda a: {"_application_id":a,"_reason":"Refusal test by another account"}
        print("NEG signed-out:", api.call(None,'POST','/rest/v1/rpc/withdraw_application',args(APP)))
        print("NEG other applicant (A on B's):", api.call('regA','POST','/rest/v1/rpc/withdraw_application',args(APP)))
        print("NEG owner on approved APP-1:", api.call('regA','POST','/rest/v1/rpc/withdraw_application',args(APP1)))
        print("NEG owner, empty reason:", api.call('regB','POST','/rest/v1/rpc/withdraw_application',{"_application_id":APP,"_reason":"  "}))
        print("status after refusals:", q(f"select status from applications where id='{APP}'"), q(f"select status from applications where id='{APP1}'"))
        btn=panel.get_by_test_id("withdraw-application-button")
        await panel.get_by_test_id("withdrawal-reason").fill("No")
        await expect(btn).to_be_disabled(); print("1 ok: short reason keeps Withdraw disabled")
        await panel.get_by_test_id("withdrawal-reason").fill("The society's general meeting resolved to defer the licence application to the next financial year.")
        await panel.screenshot(path="shots/wd1_panel.png")
        await btn.click()
        ad=page.get_by_role("alertdialog")
        await expect(ad).to_contain_text("Withdraw this application?")
        print("confirm:", " ".join((await ad.inner_text()).split())[:300])
        await ad.get_by_role("button").last.click()
        st=m.get_by_test_id("application-withdrawn-state")
        await expect(st).to_be_visible()
        print("2 ok: withdrawn state shown:", " ".join((await st.inner_text()).split())[:300])
        await page.reload(wait_until="domcontentloaded")
        await expect(m.get_by_test_id("application-withdrawn-state")).to_be_visible()
        await expect(m.get_by_test_id("withdraw-application-button")).to_have_count(0)
        await page.screenshot(path="shots/wd1_withdrawn.png")
        print("3 ok: persisted after reload; stored:", q(f"select status||' | '||coalesce(data->>'withdrawn_at','-')||' | '||coalesce(data->>'withdrawal_reason','-') from applications where id='{APP}'"))
        print("workflow case:", q(f"select status from workflow_instances where entity_id='{APP}'"))
        print("NEG second withdrawal:", api.call('regB','POST','/rest/v1/rpc/withdraw_application',args(APP)))
        print("audit:", q(f"select string_agg(action,', ') from audit_logs where entity_id='{APP}' and action ilike '%withdraw%'"))
        print("email:", q("select string_agg(channel||':'||status||' x'||n,', ') from (select channel,status,count(*) n from notification_dispatch_log group by 1,2) s"))
        # staff view
        c3,p3=await login(b,'reviewer')
        await p3.goto(BASE+f"/applications/{APP}", wait_until="domcontentloaded")
        await expect(p3.locator("main").get_by_test_id("application-withdrawn-state")).to_be_visible()
        print("4 ok: reviewer sees Withdrawn state")
        await p3.screenshot(path="shots/wd1_reviewer_view.png")
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); await page.screenshot(path="shots/failure.png"); raise
asyncio.run(run(main))
