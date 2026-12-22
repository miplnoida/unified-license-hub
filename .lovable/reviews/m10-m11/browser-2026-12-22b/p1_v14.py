from pkg import *
from asmt import create
from api2 import *
import k1_calc_lib as K, k2_author as KA, subprocess
M13=open('r_m13.txt').read().strip()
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
        await page.goto(BASE+"/admin/supervisory-methodology/"+M13,wait_until="domcontentloaded")
        await page.get_by_role("button",name="New version",exact=True).click()
        d=page.get_by_role("dialog")
        await d.locator("#new-version-number").fill("14")
        await d.locator("#new-version-rationale").fill("Version 14 adds the cross-border transfer share fact with expected sources as the materiality basis.")
        await d.get_by_role("button",name="Create draft version").click()
        await expect(page).not_to_have_url(re.compile(M13),timeout=30000)
        M=page.url.split("/")[-1].split("?")[0]; open("r_m14.txt","w").write(M); print("NEW14",M)
        await page.get_by_role("tab",name="Evidence & Facts").click()
        await page.get_by_role("button",name="Add fact definition").click()
        d=page.get_by_role("dialog"); await expect(d).to_be_visible()
        await d.locator("#f-code").fill("CROSS_BORDER_TRANSFER_SHARE"); await d.locator("#f-label").fill("Cross-border transfers as a share of total transfers"); await d.locator("#f-desc").fill("Share of the value of transfers that crossed a border in the reporting period.")
        await expect(d.locator("#f-status")).to_be_enabled()
        await choose(page,d,"#f-status","Defined"); await choose(page,d,"#f-type","percentage"); await choose(page,d,"#f-attr","Declared")
        await d.locator("#f-unit").fill("%"); await d.locator("#f-num").fill("Value of cross-border transfers"); await d.locator("#f-den").fill("Value of all transfers")
        await d.locator("#f-period").fill("Latest completed quarter"); await d.locator("#f-source").fill("RETURN, FORM")
        await d.get_by_role("button",name="Add fact definition").click(); await expect(d).to_be_hidden()
        await expect(page.get_by_role("tabpanel").get_by_text("CROSS_BORDER_TRANSFER_SHARE").first).to_be_visible(); print("fact added on v14")
        await act(page,"Submit for Review","#review-rationale","Version 14 with the structured fact and source expectations is ready for the approval authority.","Submit for review")
        print("NEG maker approves own v14:",lc('amlcfg',M,'APPROVED')); print("NEG maker activates unapproved v14:",lc('amlcfg',M,'ACTIVE'))
        await KA.author(page,"14",True)
    except Exception: await fail(page,"p1a"); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M,wait_until="domcontentloaded")
        await act(page,"Approve Methodology","#approve-rationale","Approved: the new fact, its sources and the unchanged question set were reviewed independently of the author.","Record approval")
        await expect(page.get_by_text("APPROVED",exact=True).first).to_be_visible(); print("v14 approved by head")
        await K.approve(page,"14")
    except Exception: await fail(page,"p1b"); raise
    await ctx.close()
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M,wait_until="domcontentloaded")
        await act(page,"Activate","#activate-rationale","Version 14 enters into force for merchant banks.","Activate version")
        await expect(page.get_by_text("ACTIVE",exact=True).first).to_be_visible(); print("v14 activated")
        await page.goto(BASE+"/admin/supervisory-methodology/"+M13,wait_until="domcontentloaded")
        await expect(page.get_by_text("SUPERSEDED",exact=True).first).to_be_visible(); print("v13 superseded, still opens")
        pid=await new_version(page,open('r_pkg13.txt').read().strip(),"1.4","Version 1.4 binds methodology version 14 and its scoring set-up with the materiality rule.")
        open("r_pkg14.txt","w").write(pid); print("PKG14",pid)
        await bind(page,"Methodology",re.compile(r"AML_TECH_CERT_METHOD 14 "),"Bind methodology version 14, the version in force for merchant banks.")
        await bind(page,"Calculation policy",re.compile(r"AML_TECH_CERT_METHOD 14 calculation"),"Bind the approved scoring set-up of methodology version 14.")
        await submit(page)
    except Exception: await fail(page,"p1c"); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try: await approve_activate(page,pid); print("package 1.4 activated")
    except Exception: await fail(page,"p1d"); raise
    await ctx.close()
    ctx,page=await login(b,"amloff")
    try:
        aid=await create(page,pfrom="2026-07-01",pto="2026-12-31",note="AML/CFT risk assessment under methodology version 14 with structured facts."); open("r_a3.txt","w").write(aid); print("A3",aid)
        tp=page.get_by_role("tabpanel")
        await expect(tp.get_by_text("Loading the methodology working file")).to_have_count(0,timeout=40000)
        await expect(tp.get_by_text("Loading platform decision")).to_have_count(0,timeout=40000)
        x=await tp.aria_snapshot(); i=x.find("Governing configuration"); j=x.find("Working file completion"); print(x[i:j][:7000])
        await page.screenshot(path=str(SHOTS/"p1_a3.png"))
    except Exception: await fail(page,"p1e"); raise
asyncio.run(run(main))
