# T12-02 off-site review on Meridian (EXM-2026-00002): information, team, scope, independent approval
from ex import *
import ex
from t1303 import add_member
E=ex.setexam("exam_m"); eid=E.split("/")[-1]
async def main(b):
    cur=None
    try:
        _,ex2=await login(b,"ex2"); cur=ex2
        if "info" in sys.argv:
            p=await show(ex2,E,"Overview",60)
            c=ex2.get_by_test_id("offsite-review-information"); await expect(c).to_be_visible()
            await expect(c.locator("li").first).to_be_visible()
            print("INFO CARD:",(await c.inner_text()).replace("\n"," | "))
            await c.screenshot(path=str(SHOTS/"o2_info.png"))
            await c.locator("li a").first.click(); await expect(ex2).to_have_url(re.compile("/returns/filings/"))
            await expect(ex2.locator("main")).to_contain_text(re.compile("CV2-E01")); print("return opens:",ex2.url,"|",(await ex2.locator("main").inner_text()).replace("\n"," | ")[:300])
        if "team" in sys.argv:
            p=await show(ex2,E,"Team",200)
            print("add out-of-scope examiner (expect refusal or not offered)")
            await p.get_by_role("button",name="Add team member").first.click(); await p.locator("#member_user").click()
            print("  staff offered:",await ex2.get_by_role("option").all_inner_texts()); await ex2.keyboard.press("Escape")
            p=await show(ex2,E,"Team",100)
            print("add reviewer"); await add_member(ex2,p,"Examination Reviewer One","Reviewer","3")
            p=await show(ex2,E,"Team",600)
            p=await show(ex2,E,"Current step",100); await p.get_by_role("button",name="Start scoping").click(); await tst(ex2)
        if "scope" in sys.argv:
            p=await show(ex2,E,"Scoping",200)
            await p.locator("#objectives").fill("Assess capital adequacy and liquidity trends in the 2025 quarterly returns against the published 2 - Satisfactory rating.")
            await p.locator("#legal_basis").fill("Banking Act, section 22 (power to require and review returns)")
            await p.locator("#risk_areas").fill("Capital adequacy"); await p.locator("#risk_areas").press("Enter")
            await p.locator("#risk_areas").fill("Liquidity"); await p.locator("#risk_areas").press("Enter")
            await p.locator("#exclusions").fill("No on-site work; AML/CFT and market conduct are outside this review.")
            await p.locator("#methodology").fill("Desk review of the four 2025 quarterly prudential returns, trend analysis and comparison with the published rating.")
            await p.locator("#budget_days").fill("6")
            await p.get_by_role("button",name="Save",exact=True).click(); await tst(ex2,"saved")
            print("ex2 approves own scope (expect refusal)"); await p.get_by_role("button",name="Approve scope").click(); await tst(ex2)
            _,is1=await login(b,"is1"); cur=is1
            p=await show(is1,E,"Scoping",100)
            print("is1 approves scope"); await p.get_by_role("button",name="Approve scope").click(); await tst(is1)
            cur=ex2; p=await show(ex2,E,"Scoping",700)
            print("ex2 edits approved scope (expect refusal)"); await p.locator("#objectives").fill("Changed after approval."); await p.get_by_role("button",name="Save",exact=True).click(); await tst(ex2)
            p=await show(ex2,E,"Current step",1200)
    except Exception:
        await fail(cur,"o2"); raise
asyncio.run(run(main))
