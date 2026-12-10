from lib import *
import re, subprocess
def q(sql): return subprocess.check_output(["psql","-Atc",sql]).decode().strip()
APP="ea521721-707e-4ab2-aaff-33d6bbb851f2"
async def act(b, who, action, remark):
    ctx,page=await login(b, who); m=page.locator("main")
    try:
        await page.goto(BASE+f"/applications/{APP}", wait_until="domcontentloaded")
        await expect(m.get_by_role("heading", name="Application APP-2026-000003")).to_be_visible(timeout=30000)
        await m.get_by_role("tab", name="Current Step").click()
        btn=m.get_by_role("button", name=re.compile("^"+action)).first
        await expect(btn).to_be_visible()
        print(who, "buttons:", [x.strip().replace("\n"," ")[:30] for x in await m.get_by_role("button").all_inner_texts() if re.search("Approve|Reject|Return|Forward", x)])
        print(who, action, "without remarks -> disabled:", await btn.is_disabled())
        if await btn.is_enabled():
            await btn.click(); await page.wait_for_timeout(1500)
            dd=page.get_by_role("dialog").or_(page.get_by_role("alertdialog")).or_(page.locator(".swal2-popup"))
            print(who, "click without remarks -> dialog opened:", await dd.count(), "| toasts:", await page.locator("[data-sonner-toast]").all_inner_texts(), "| inline:", [(t or "").strip() for t in await m.locator(".text-destructive").all_text_contents()][:4])
            if await dd.count(): await page.keyboard.press("Escape")
        await m.locator("textarea").first.fill(remark)
        await expect(btn).to_be_enabled()
        await page.screenshot(path=f"shots/rj2_{who}_before_{action.lower()}.png")
        bodies=[]
        async def _b(r):
            if "perform-workflow-action" in r.url:
                try: bodies.append((r.status, (await r.text())[:300]))
                except Exception: pass
        page.on("response", lambda r: asyncio.ensure_future(_b(r)))
        await btn.click()
        d=page.get_by_role("dialog").or_(page.get_by_role("alertdialog")).or_(page.locator(".swal2-popup")).first
        await expect(d).to_be_visible()
        print("CONFIRM:", " ".join((await d.inner_text()).split())[:300])
        async with page.expect_response(lambda r: "perform-workflow-action" in r.url, timeout=60000):
            await d.get_by_role("button", name=re.compile(action+"|Confirm|Submit|Yes|Send", re.I)).last.click()
        await page.wait_for_timeout(2500)
        print(who, "result:", bodies[:2], "| stored:", q(f"select status from applications where id='{APP}'"), "| case:", q(f"select status||' step '||coalesce(to_jsonb(w)->>'current_step_order',to_jsonb(w)->>'current_step','?') from workflow_instances w where entity_id='{APP}'"))
        await page.reload(wait_until="domcontentloaded")
        await expect(m.get_by_role("heading", name="Application APP-2026-000003")).to_be_visible(timeout=30000)
        await page.wait_for_timeout(1500)
        await page.screenshot(path=f"shots/rj2_{who}_after_{action.lower()}.png")
    except Exception:
        print("FAILED at", page.url); await snap(page, 3500); await page.screenshot(path="shots/failure.png"); raise
async def main(b):
    st=q(f"select status from applications where id='{APP}'")
    if os.environ.get("STAGE")=="review":
        await act(b,'reviewer','Approve',"Application reviewed; form, projections and bye-laws are complete. Forwarded for decision.")
    if os.environ.get("STAGE")=="reject":
        await act(b,'approver','Reject',"The three-year projections do not demonstrate the minimum capital adequacy required for a savings and credit co-operative.")
asyncio.run(run(main))
