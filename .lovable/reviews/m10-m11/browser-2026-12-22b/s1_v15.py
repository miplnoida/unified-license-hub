from lib import *
from asmt import open_pick
from api2 import *
import subprocess
M14=open('r_m14.txt').read().strip(); A=open('r_a3.txt').read().strip()
def snap(): return subprocess.run(["bash","snap3.sh"],capture_output=True,text=True).stdout
def lc(k,M,to,why="Direct call to test the server rule."):
    s,d=rj(k,'supervisory_methodology_lifecycle',{'_methodology_id':M,'_to_status':to,'_rationale':why}); return s,(d.get('message') if isinstance(d,dict) else d)
async def act(page,btn,sel,text,confirm):
    await page.get_by_role("button",name=btn,exact=True).click()
    d=page.get_by_role("dialog"); await d.locator(sel).fill(text)
    await d.get_by_role("button",name=confirm).click(); await expect(d).to_be_hidden(timeout=20000)
async def main(b):
    before=snap(); print("BEFORE\n"+before)
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M14,wait_until="domcontentloaded")
        await page.get_by_role("button",name="New version",exact=True).click()
        d=page.get_by_role("dialog"); await d.locator("#new-version-number").fill("15")
        await d.locator("#new-version-rationale").fill("Version 15 is issued to confirm that earlier approved assessments keep their own version.")
        await d.get_by_role("button",name="Create draft version").click()
        await expect(page).not_to_have_url(re.compile(M14),timeout=30000)
        M=page.url.split("/")[-1].split("?")[0]; open("r_m15.txt","w").write(M); print("NEW15",M)
        await page.get_by_role("tab",name="Evidence & Facts").click()
        await expect(page.get_by_role("tabpanel").get_by_text("CROSS_BORDER_TRANSFER_SHARE").first).to_be_visible(); print("copy fix on screen: v15 carries the fact definition from v14")
        await page.screenshot(path=str(SHOTS/"s1_v15_facts.png"))
        await act(page,"Submit for Review","#review-rationale","Version 15 is ready for the approval authority.","Submit for review")
        print("NEG maker activates unapproved v15:",lc('amlcfg',M,'ACTIVE'))
    except Exception: await fail(page,"s1a"); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M,wait_until="domcontentloaded")
        await act(page,"Approve Methodology","#approve-rationale","Approved independently of the author: content equals version 14.","Record approval")
        await expect(page.get_by_text("APPROVED",exact=True).first).to_be_visible(); print("v15 approved by head")
    except Exception: await fail(page,"s1b"); raise
    await ctx.close()
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M,wait_until="domcontentloaded")
        await act(page,"Activate","#activate-rationale","Version 15 enters into force for merchant banks.","Activate version")
        await expect(page.get_by_text("ACTIVE",exact=True).first).to_be_visible(); print("v15 activated")
        await page.goto(BASE+"/admin/supervisory-methodology/"+M14,wait_until="domcontentloaded")
        await expect(page.get_by_text("SUPERSEDED",exact=True).first).to_be_visible(); print("v14 superseded, still opens")
    except Exception: await fail(page,"s1c"); raise
    await ctx.close()
    after=snap(); print("AFTER\n"+after); print("HISTORY UNCHANGED BY ACTIVATION:", before==after)
    ctx,page=await login(b,"amloff")
    try:
        await open_pick(page)
        mm=page.get_by_test_id("aml-policy-basis-mismatch"); await expect(mm).to_be_visible(timeout=20000)
        print("MISMATCH SHOWN AGAIN:",await mm.inner_text()); await expect(page.get_by_role("button",name="Continue")).to_be_disabled()
        await page.goto(BASE+"/supervision/aml/assessments/"+A,wait_until="domcontentloaded")
        hd=page.locator("main"); await expect(hd.get_by_text("SUP-AML_CFT-2026-00003").first).to_be_visible()
        await expect(hd.get_by_text(re.compile("v14")).first).to_be_visible()
        x=await hd.inner_text(); i=x.find("SUP-AML_CFT-2026-00003"); print("A3 ON SCREEN AFTER ACTIVATION:",x[i:i+420].replace("\n"," | "))
        await page.screenshot(path=str(SHOTS/"s1_a3_after.png"))
    except Exception: await fail(page,"s1d"); raise
asyncio.run(run(main))
