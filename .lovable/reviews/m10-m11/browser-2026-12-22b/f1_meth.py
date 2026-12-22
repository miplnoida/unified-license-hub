from asmt import *
from api2 import *
import subprocess
M=open('r_m20.txt').read().strip()
def lc(k,to,why="Direct call to test the server rule."): 
    s,d=rj(k,'supervisory_methodology_lifecycle',{'_methodology_id':M,'_to_status':to,'_rationale':why}); return s,(d.get('message') if isinstance(d,dict) else d)
async def act(page,btn,sel,text,confirm):
    await page.get_by_role("button",name=btn,exact=True).click()
    d=page.get_by_role("dialog"); await d.locator(sel).fill(text)
    await d.get_by_role("button",name=confirm).click(); await expect(d).to_be_hidden(timeout=20000)
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M,wait_until="domcontentloaded")
        print("NEG activate while DRAFT (maker):",lc('amlcfg','ACTIVE'))
        await act(page,"Submit for Review","#review-rationale","Version 2.0 with structured facts and source expectations is ready for the approval authority.","Submit for review")
        await expect(page.get_by_role("button",name="Approve Methodology")).to_be_disabled()
        await expect(page.get_by_role("button",name="Activate",exact=True)).to_be_disabled()
        print("NEG maker approves own version:",lc('amlcfg','APPROVED'))
        print("NEG maker activates without approval:",lc('amlcfg','ACTIVE'))
        print("NEG second config officer approves (no approval authority):",lc('amlcfg2','APPROVED'))
        print("NEG officer / read-only / signed-out:",lc('amloff','APPROVED'),lc('ro','ACTIVE'),rj(None,'supervisory_methodology_lifecycle',{'_methodology_id':M,'_to_status':'ACTIVE','_rationale':'x'*12})[0])
    except Exception:
        await fail(page); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M,wait_until="domcontentloaded")
        await act(page,"Approve Methodology","#approve-rationale","Approved: facts, sources and the unchanged question set were reviewed independently of the author.","Record approval")
        await expect(page.get_by_text("APPROVED",exact=True).first).to_be_visible()
        print("approved by head")
    except Exception:
        await fail(page); raise
    await ctx.close()
    print("BEFORE"); print(subprocess.run(["bash","snap.sh"],capture_output=True,text=True).stdout)
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M,wait_until="domcontentloaded")
        await act(page,"Activate","#activate-rationale","Version 2.0 enters into force for new AML/CFT assessments.","Activate version")
        await expect(page.get_by_text("ACTIVE",exact=True).first).to_be_visible()
        print("activated on screen")
        await page.screenshot(path=str(SHOTS/"f1_meth_active.png"))
    except Exception:
        await fail(page); raise
    await ctx.close()
    print("AFTER"); print(subprocess.run(["bash","snap.sh"],capture_output=True,text=True).stdout)
    ctx,page=await login(b,"amloff")
    try:
        await open_pick(page)
        mm=page.get_by_test_id("aml-policy-basis-mismatch"); await expect(mm).to_be_visible(timeout=20000)
        print("MISMATCH SHOWN:",await mm.inner_text())
        await expect(page.get_by_role("button",name="Continue")).to_be_disabled()
        await page.screenshot(path=str(SHOTS/"f1_mismatch.png"))
    except Exception:
        await fail(page); raise
asyncio.run(run(main))
