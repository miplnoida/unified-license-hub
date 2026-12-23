import sys,asyncio,json; sys.path.insert(0,'/tmp/browser/lib')
from h import *
from pathlib import Path
S=Path(__file__).parent/"shots"; S.mkdir(exist_ok=True)
APP="VRF-WF-303484ba"
async def open_jobs(page):
    await page.goto(BASE+"/settings/integrations",wait_until="domcontentloaded")
    await page.get_by_role("tab",name=re.compile("Retry Queue")).click()
    await page.get_by_role("tab",name="Licence set-up jobs").click()
    await expect(page.get_by_text("Portal access and licence certificate work started by an approval.")).to_be_visible()
async def main(b):
    ctx,page=await login(b,"integration_administrator",quiet=True)
    try:
        await open_jobs(page)
        r=page.get_by_role("row").filter(has_text=APP).filter(has_text="Licence certificate")
        await expect(r).to_be_visible(); await expect(r).to_contain_text("Failed – stopped")
        print("A1 ok: failed job listed:",(await r.inner_text()).replace("\n"," | ").replace("\t"," | ")[:220])
        await page.screenshot(path=str(S/"1_jobs.png"))
        st,body=await rpc(page,"licensing_provisioning_task_list",{"_status":"dead_letter"})
        tid=[t for t in json.loads(body) if t["application_number"]==APP and t["task_key"]=="license_certificate"][0]["id"]
        print("B empty reason:",await rpc(page,"licensing_provisioning_replay",{"_id":tid,"_justification":"  "}))
        print("B unknown job:",await rpc(page,"licensing_provisioning_replay",{"_id":"00000000-0000-0000-0000-000000000001","_justification":"probe only"}))
        print("B unknown worker:",await rpc(page,"integration_operator_run_worker",{"_worker":"overdue-returns-sweep"}))
        print("B direct kick:",(await rpc(page,"worker_kick",{"_function_name":"licensing-provisioning-worker"}))[0])
        await r.get_by_role("button",name="Run again").click()
        d=page.get_by_role("dialog"); await d.get_by_label("Reason").fill("abc")
        await expect(d.get_by_text("Enter a reason of at least 5 characters.")).to_be_visible()
        await expect(d.get_by_role("button",name="Run again")).to_be_disabled()
        await d.get_by_label("Reason").fill("Certificate service repaired; re-running the stopped job")
        await d.get_by_role("button",name="Run again").click()
        await expect(page.get_by_text("Job queued to run again").first).to_be_visible()
        print("A2 ok: job queued with a reason")
        await page.get_by_role("combobox",name="Job status").click(); await page.get_by_role("option",name="All jobs").click()
        r=page.get_by_role("row").filter(has_text=APP).filter(has_text="Licence certificate")
        for i in range(8):
            await page.get_by_role("button",name="Refresh").first.click()
            st,body=await rpc(page,"licensing_provisioning_task_list",{"_status":None})
            t=[x for x in json.loads(body) if x["id"]==tid][0]
            print("  poll",i,t["status"],t["attempts"])
            if t["status"] in("succeeded","dead_letter","failed"): break
            await asyncio.sleep(15)
        await page.reload(wait_until="domcontentloaded"); await open_jobs(page)
        await page.get_by_role("combobox",name="Job status").click(); await page.get_by_role("option",name="All jobs").click()
        r=page.get_by_role("row").filter(has_text=APP).filter(has_text="Licence certificate")
        await expect(r).to_contain_text("Completed"); await expect(r).to_contain_text("Certificate service repaired")
        await expect(r.get_by_role("button",name="Run again")).to_have_count(0)
        await r.screenshot(path=str(S/"2_done.png"))
        print("A3 ok: after reload the job is Completed, shows the reason, and offers no second run")
        print("B replay completed:",await rpc(page,"licensing_provisioning_replay",{"_id":tid,"_justification":"second run attempt"}))
        # retry queue run-now
        await page.get_by_role("button",name="Run worker now").click()
        await expect(page.get_by_text("Retry run started").first).to_be_visible()
        print("A4 ok: Run worker now starts the retry run")
        await page.goto(BASE+"/admin/integration-logs",wait_until="domcontentloaded")
        await expect(page.get_by_text(re.compile(r"^[1-9]\d* record\(s\)"))).to_be_visible()
        print("A5 ok: integration logs:",await page.get_by_text(re.compile(r"record\(s\)")).first.inner_text())
    except Exception:
        await fail(page,S,"a"); raise
    await ctx.close()
    ctx,page=await login(b,"system_administrator",quiet=True)
    try:
        await open_jobs(page)
        await page.get_by_role("combobox",name="Job status").click(); await page.get_by_role("option",name="Completed").click()
        r=page.get_by_role("row").filter(has_text=APP).filter(has_text="Licence certificate")
        await expect(r).to_contain_text("Certificate service repaired")
        print("C1 ok: another administrator sees the completed job and its reason")
    except Exception:
        await fail(page,S,"c"); raise
    await ctx.close()
    for who in ["read_only","licensee_primary_user"]:
        ctx,page=await login(b,who,quiet=True)
        print("B",who,"list",(await rpc(page,"licensing_provisioning_task_list",{}))[0],"replay",await rpc(page,"licensing_provisioning_replay",{"_id":tid,"_justification":"probe only"}),"run",(await rpc(page,"integration_operator_run_worker",{"_worker":"integration-retry-worker"}))[0],"kick",(await rpc(page,"worker_kick",{"_function_name":"integration-retry-worker"}))[0],"notify",(await rpc(page,"notify_returns_due",{}))[0])
        await ctx.close()
asyncio.run(run(main))
