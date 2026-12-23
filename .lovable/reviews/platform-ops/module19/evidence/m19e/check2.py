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
    ctx,page=await login(b,"system_administrator",quiet=True)
    try:
        await open_jobs(page)
        await page.get_by_role("combobox",name="Job status").click(); await page.get_by_role("option",name="Completed",exact=True).click()
        r=page.get_by_role("row").filter(has_text=APP).filter(has_text="Licence certificate")
        await expect(r).to_contain_text("Certificate service repaired")
        st,body=await rpc(page,"licensing_provisioning_task_list",{"_status":"succeeded"}); tid=[t for t in json.loads(body) if t["application_number"]==APP and t["task_key"]=="license_certificate"][0]["id"]
        print("C1 ok: another administrator sees the completed job and its reason")
    except Exception:
        await fail(page,S,"c"); raise
    await ctx.close()
    for who in ["read_only","licensee_primary_user"]:
        ctx,page=await login(b,who,quiet=True)
        print("B",who,"list",(await rpc(page,"licensing_provisioning_task_list",{}))[0],"replay",await rpc(page,"licensing_provisioning_replay",{"_id":tid,"_justification":"probe only"}),"run",(await rpc(page,"integration_operator_run_worker",{"_worker":"integration-retry-worker"}))[0],"kick",(await rpc(page,"worker_kick",{"_function_name":"integration-retry-worker"}))[0],"notify",(await rpc(page,"notify_returns_due",{}))[0])
        await ctx.close()
asyncio.run(run(main))
