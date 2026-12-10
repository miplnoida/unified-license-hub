from lib import *
import subprocess, sys
sys.path.insert(0,'/tmp/ev39'); import api
def q(sql): return subprocess.check_output(["psql","-Atc",sql]).decode().strip()
APP="ea521721-707e-4ab2-aaff-33d6bbb851f2"
async def main(b):
    ctx,page=await login(b,'regB'); m=page.locator("main")
    await page.goto(BASE+f"/applications/{APP}", wait_until="domcontentloaded")
    await expect(m.get_by_role("heading", name="Application APP-2026-000003")).to_be_visible(timeout=30000)
    await page.wait_for_timeout(2500)
    t=" ".join((await m.inner_text()).split())
    print("applicant sees Rejected:", "Rejected" in t, "| reason shown:", "capital adequacy" in t, "| withdraw control:", await m.get_by_test_id("withdraw-application-button").count(), "| edit/continue buttons:", [x.strip() for x in await m.get_by_role("button").all_inner_texts() if x and any(k in x for k in ("Edit","Continue","Resubmit","Submit"))])
    await page.screenshot(path="shots/rj3_applicant_rejected.png")
    await page.goto(BASE+f"/applications/{APP}/continue", wait_until="domcontentloaded"); await page.wait_for_timeout(4000)
    print("continue URL ->", page.url.replace(BASE,""), "|", " ".join((await m.inner_text()).split())[:200])
    await page.goto(BASE+"/applications", wait_until="domcontentloaded"); await page.wait_for_timeout(3000)
    print("list:", " | ".join(" ".join(r.split())[:90] for r in await m.get_by_role("row").all_inner_texts())[:500])
    await ctx.storage_state(path=str(STATE/"regB.json"))
    print("NEG owner withdraw rejected:", api.call('regB','POST','/rest/v1/rpc/withdraw_application',{"_application_id":APP,"_reason":"Refusal test after rejection"}))
    print("NEG owner direct status change:", api.call('regB','PATCH',f'/rest/v1/applications?id=eq.{APP}',{"status":"draft"},prefer="return=representation"))
    print("stored:", q(f"select status from applications where id='{APP}'"), "| payments:", q("select string_agg(a.application_number||':'||p.status, ', ') from payments p join applications a on a.id=p.application_id"), "| licences:", q("select count(*) from licenses"), "| audit:", q(f"select string_agg(distinct action, ', ') from audit_logs where entity_id='{APP}'"))
asyncio.run(run(main))
