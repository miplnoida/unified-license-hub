from lib import *
from api2 import *
SRC='641315fc-5b97-4298-bc6a-3782183c4719'
def lc(k,M,to,why="Direct call to test the server rule."):
    s,d=rj(k,'supervisory_methodology_lifecycle',{'_methodology_id':M,'_to_status':to,'_rationale':why}); return s,(d.get('message') if isinstance(d,dict) else d)
async def choose(page,d,sel,name):
    await d.locator(sel).click()
    lb=page.get_by_role("listbox"); await expect(lb.get_by_role("option",name=name,exact=True)).to_be_visible()
    await lb.get_by_role("option",name=name,exact=True).click()
async def act(page,btn,sel,text,confirm):
    await page.get_by_role("button",name=btn,exact=True).click()
    d=page.get_by_role("dialog"); await d.locator(sel).fill(text)
    await d.get_by_role("button",name=confirm).click(); await expect(d).to_be_hidden(timeout=20000)
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+SRC,wait_until="domcontentloaded")
        await page.get_by_role("button",name="New version",exact=True).click()
        d=page.get_by_role("dialog")
        await d.locator("#new-version-number").fill("12")
        await d.locator("#new-version-rationale").fill("Version 12 adds a cross-border transfer share fact with expected sources and a materiality basis.")
        await d.get_by_role("button",name="Create draft version").click()
        await expect(page).not_to_have_url(re.compile(SRC),timeout=30000)
        M=page.url.split("/")[-1].split("?")[0]; open("r_m12.txt","w").write(M); print("NEW",M)
        await page.get_by_role("tab",name="Evidence & Facts").click()
        await page.get_by_role("button",name="Add fact definition").click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        await d.locator("#f-code").fill("CROSS_BORDER_TRANSFER_SHARE"); await d.locator("#f-label").fill("Cross-border transfers as a share of total transfers"); await d.locator("#f-desc").fill("Share of the value of transfers that crossed a border in the reporting period.")
        await expect(d.locator("#f-status")).to_be_enabled()
        await choose(page,d,"#f-status","Defined"); await choose(page,d,"#f-type","percentage"); await choose(page,d,"#f-attr","Declared")
        await d.locator("#f-unit").fill("%"); await d.locator("#f-num").fill("Value of cross-border transfers"); await d.locator("#f-den").fill("Value of all transfers")
        await d.locator("#f-period").fill("Latest completed quarter"); await d.locator("#f-source").fill("RETURN, FORM")
        await d.get_by_role("button",name="Add fact definition").click(); await expect(d).to_be_hidden()
        await expect(page.get_by_role("tabpanel").get_by_text("CROSS_BORDER_TRANSFER_SHARE").first).to_be_visible(); print("fact added")
        print("NEG activate while DRAFT (maker):",lc('amlcfg',M,'ACTIVE'))
        await act(page,"Submit for Review","#review-rationale","Version 12 with the new structured fact and source expectations is ready for the approval authority.","Submit for review")
        await expect(page.get_by_role("button",name="Approve Methodology")).to_be_disabled()
        await expect(page.get_by_role("button",name="Activate",exact=True)).to_be_disabled()
        await page.screenshot(path=str(SHOTS/"g1_submitted.png"))
        print("NEG maker approves own version:",lc('amlcfg',M,'APPROVED'))
        print("NEG maker activates without approval:",lc('amlcfg',M,'ACTIVE'))
        print("NEG second config officer approves:",lc('amlcfg2',M,'APPROVED'))
        print("NEG officer / read-only / signed-out:",lc('amloff',M,'APPROVED'),lc('ro',M,'ACTIVE'),rj(None,'supervisory_methodology_lifecycle',{'_methodology_id':M,'_to_status':'ACTIVE','_rationale':'x'*12})[0])
    except Exception:
        await fail(page); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M,wait_until="domcontentloaded")
        await act(page,"Approve Methodology","#approve-rationale","Approved: the new fact, its sources and the unchanged question set were reviewed independently of the author.","Record approval")
        await expect(page.get_by_text("APPROVED",exact=True).first).to_be_visible()
        print("approved by head"); await page.screenshot(path=str(SHOTS/"g1_approved.png"))
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
