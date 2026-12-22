from lib import *
from api2 import *
P=open('r_prog.txt').read().strip()
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-assessment-programmes/"+P,wait_until="domcontentloaded")
        await page.get_by_role("button",name="Add trigger").click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        await d.locator("#tg-code").click()
        opts=await page.get_by_role("option").all_inner_texts(); print("TRIGGERS",opts)
        await page.get_by_role("option").first.click()
        await d.locator("#tg-rationale").fill("Regular supervisory cycle trigger for the periodic programme.")
        await d.locator("button:not(:has-text('Cancel')):not(:has-text('Close'))").last.click()
        await expect(d).to_be_hidden()
        await expect(page.get_by_role("button",name="Submit for review")).to_be_visible()
        await page.get_by_role("button",name="Submit for review").click()
        await confirm_reason(page,"#programme-rationale","Programme package ready for independent approval.")
        await expect(page.get_by_text("Submit for review recorded.")).to_be_visible()
        await expect(page.get_by_role("button",name="Approve",exact=True)).to_have_count(0)
        print("maker has no Approve control; server:",rj('amlcfg','supervisory_assessment_programme_set_lifecycle',{'_set_id':P,'_to_status':'APPROVED','_rationale':'Maker attempts own approval.'}))
    except Exception:
        await fail(page); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try:
        await page.goto(BASE+"/admin/supervisory-assessment-programmes/"+P,wait_until="domcontentloaded")
        await page.get_by_role("button",name="Approve",exact=True).click()
        await confirm_reason(page,"#programme-rationale","Approved after independent review of the programme and its trigger.")
        await page.get_by_role("button",name="Activate",exact=True).click()
        await confirm_reason(page,"#programme-rationale","Activated for the 2027 supervisory cycle.")
        await expect(page.locator("main").get_by_text("Active",exact=True).first).to_be_visible()
        print("programme package ACTIVE")
        await page.screenshot(path=str(SHOTS/"b4_prog_active.png"))
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
