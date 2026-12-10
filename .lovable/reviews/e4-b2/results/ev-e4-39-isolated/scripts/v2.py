from lib import *
import re
REF=os.environ["REF"]; DO=os.environ.get("DO","look")
async def main(b):
    ctx,page=await login(b, 'reviewer')
    try:
        await page.goto(BASE+"/admin/registration-review", wait_until="domcontentloaded")
        row=page.locator("main").get_by_role("row").filter(has_text=REF)
        await row.get_by_role("button", name="Open Review").click()
        await expect(page.locator("main").get_by_text(REF).first).to_be_visible()
        await page.wait_for_function("() => !document.body.innerText.includes('Loading')", timeout=15000)
        await expect(page.get_by_role("heading", name="Applicant & Contact")).to_be_visible()
        m=page.locator("main")
        await expect(m.get_by_text("Loading workflow…")).to_have_count(0)
        if DO=="look":
            s=await page.locator("main").aria_snapshot()
            s="\n".join(l for l in s.splitlines() if "/url:" not in l and l.strip()!="- img")
            i=s.find("Declarations"); print(s[i:i+3500]); 
            btns=await page.locator("main").get_by_role("button").all_inner_texts(); print("BUTTONS:", [x.strip() for x in btns if x.strip()])
            await page.screenshot(path="shots/v2_detail.png"); return
        if DO=="approve":
            await m.get_by_placeholder(re.compile("Required for")).fill("Incorporation certificate checked against the Registrar of Co-operatives record; contact details confirmed.")
            await m.get_by_role("button", name=re.compile("^Approve")).click()
            await page.wait_for_function("() => document.querySelector('.swal2-popup,[role=alertdialog],[role=dialog]') || /approved/i.test(document.querySelector('main').innerText)", timeout=30000)
            pop=page.locator(".swal2-popup,[role=alertdialog],[role=dialog]")
            if await pop.count():
                print("POPUP:", (await pop.first.inner_text())[:400]); await page.screenshot(path=f"shots/v2_{REF}_popup.png")
                await pop.first.get_by_role("button").filter(has_text=re.compile("Approve|Confirm|Yes|OK", re.I)).last.click()
            await expect(m.get_by_text(re.compile("^Approved$", re.I)).first).to_be_visible(timeout=40000)
            await page.reload(wait_until="domcontentloaded")
            await expect(page.get_by_role("heading", name="Applicant & Contact")).to_be_visible()
            await expect(m.get_by_text(re.compile("^Approved$", re.I)).first).to_be_visible()
            await page.screenshot(path=f"shots/v2_{REF}_approved.png")
            print(REF, "approved and persisted after reload")
    except Exception:
        print("FAILED at", page.url); await snap(page, 3000); raise
asyncio.run(run(main))
