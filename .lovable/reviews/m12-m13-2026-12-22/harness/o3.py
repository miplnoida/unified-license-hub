# T12-02 off-site review on Meridian: information for the review, information request and response
from ex import *
import ex
from t13b import addreq, reqs
E=ex.setexam("exam_m"); eid=E.split("/")[-1]
T="Capital adequacy computation for Q4 2025"
async def main(b):
    cur=None
    try:
        _,ex2=await login(b,"ex2"); cur=ex2
        if "info" in sys.argv:
            p=await show(ex2,E,"Overview",60)
            c=ex2.get_by_test_id("offsite-review-information"); await expect(c.locator("li").first).to_be_visible()
            print("INFO CARD (ex2):",(await c.inner_text()).replace("\n"," | "))
            await c.screenshot(path=str(SHOTS/"o3_info.png"))
            for k in ["oos","pa2","inst3","inst2","ro"]:
                _,pg=await login(b,k)
                print(k,"reads review information:",(await api(pg,"POST","/rest/v1/rpc/examination_review_information",{"_examination_id":eid}))[1][:130],"| count:",(await api(pg,"POST","/rest/v1/rpc/examination_open_corrective_action_count",{"_examination_id":eid}))[1][:40])
                await pg.context.close()
        if "req" in sys.argv:
            p=await show(ex2,E,"Current step",100)
            await addreq(ex2,p,T,"Chief Financial Officer","Excel","2027-01-15","Detailed computation of the capital adequacy ratio reported in the Q4 2025 prudential return, with risk-weighted assets by class.")
            p=await show(ex2,E,"Current step",100)
            await p.locator("div.rounded-md.border.p-3").filter(has_text=T).get_by_role("button",name="Send request").click(); await tst(ex2,"issued")
            _,inst3=await login(b,"inst3"); cur=inst3
            await inst3.goto(BASE+"/notifications",wait_until="domcontentloaded")
            await expect(inst3.locator("main")).to_contain_text(re.compile("Information request|No notifications|notification",re.I))
            print("inst3 notifications page:",(await inst3.locator("main").inner_text()).replace("\n"," | ")[:600])
            await reqs(inst3,"inst3 (Meridian)")
            card=inst3.locator("[data-testid^='exam-request-']").first
            await card.get_by_role("button",name="Respond").click()
            await card.locator("textarea").fill("The capital adequacy computation for Q4 2025 is attached, with risk-weighted assets by exposure class.")
            await card.locator("input[type=file]").set_input_files("/tmp/browser/m1213/loan-portfolio-listing-2026.pdf")
            await expect(card.get_by_text("loan-portfolio-listing-2026.pdf")).to_be_visible()
            await card.get_by_role("button",name="Send response").click(); await tst(inst3,"Response sent")
            _,inst2=await login(b,"inst2"); await reqs(inst2,"inst2 (Coral, other institution)")
            cur=ex2; p=await show(ex2,E,"Data requests",600)
            card=p.locator("div.rounded-md.border.p-3").filter(has_text=T)
            await card.get_by_role("button",name=re.compile("Record|response",re.I)).first.click()
            await card.get_by_role("button",name="Fully received").click(); await tst(ex2,"recorded")
            p=await show(ex2,E,"Current step",900)
    except Exception:
        await fail(cur,"o3"); raise
asyncio.run(run(main))
