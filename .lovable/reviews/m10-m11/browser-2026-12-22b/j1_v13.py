from lib import *
from api2 import *
import subprocess
M12=open('r_m12.txt').read().strip()
def lc(k,M,to,why="Direct call to test the server rule."):
    s,d=rj(k,'supervisory_methodology_lifecycle',{'_methodology_id':M,'_to_status':to,'_rationale':why}); return s,(d.get('message') if isinstance(d,dict) else d)
async def act(page,btn,sel,text,confirm):
    await page.get_by_role("button",name=btn,exact=True).click()
    d=page.get_by_role("dialog"); await d.locator(sel).fill(text)
    await d.get_by_role("button",name=confirm).click(); await expect(d).to_be_hidden(timeout=20000)
def snap(): return subprocess.run(["bash","snap.sh"],capture_output=True,text=True).stdout
async def main(b):
    print("BEFORE\n"+snap())
    print("NEG officer activates approved v12:",lc('amloff',M12,'ACTIVE'),"read-only:",lc('ro',M12,'ACTIVE'))
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M12,wait_until="domcontentloaded")
        await act(page,"Activate","#activate-rationale","Version 12 enters into force for new AML/CFT assessments.","Activate version")
        await expect(page.get_by_text("ACTIVE",exact=True).first).to_be_visible(); print("v12 activated on screen")
        await page.screenshot(path=str(SHOTS/"j1_v12_active.png"))
        await page.goto(BASE+"/admin/supervisory-methodology/641315fc-5b97-4298-bc6a-3782183c4719",wait_until="domcontentloaded")
        await expect(page.get_by_text("SUPERSEDED",exact=True).first).to_be_visible(); print("v11 superseded and still opens")
        await page.goto(BASE+"/admin/supervisory-methodology/"+M12,wait_until="domcontentloaded")
        await page.get_by_role("button",name="New version",exact=True).click()
        d=page.get_by_role("dialog")
        await d.locator("#new-version-number").fill("13")
        await d.locator("#new-version-rationale").fill("Version 13 applies the methodology to merchant banks with a materiality basis for cross-border exposure.")
        await d.get_by_role("button",name="Create draft version").click()
        await expect(page).not_to_have_url(re.compile(M12),timeout=30000)
        M=page.url.split("/")[-1].split("?")[0]; open("r_m13.txt","w").write(M); print("NEW13",M)
        await page.get_by_role("button",name="Edit details").click()
        d=page.get_by_role("dialog"); await expect(d.locator("#m-sector")).to_be_enabled()
        await expect(d.locator("#m-sector")).to_contain_text("Virtual Asset Business")
        await d.locator("#m-sector").click(); await page.get_by_role("option",name="Merchant Bank",exact=True).click()
        await d.locator("#m-from").fill("2026-12-22")
        await d.locator("#m-rationale").fill("Applies to merchant banks from this version.")
        await d.get_by_role("button",name="Save details").click(); await expect(d).to_be_hidden(timeout=20000); print("sector set to Merchant Bank")
        await act(page,"Submit for Review","#review-rationale","Version 13 for merchant banks is ready for the approval authority.","Submit for review")
    except Exception:
        await fail(page); raise
    await ctx.close()
    ctx,page=await login(b,"amlhead")
    try:
        await page.goto(BASE+"/admin/supervisory-methodology/"+M,wait_until="domcontentloaded")
        await act(page,"Approve Methodology","#approve-rationale","Approved: sector scope and the inherited question set were reviewed independently of the author.","Record approval")
        await expect(page.get_by_text("APPROVED",exact=True).first).to_be_visible(); print("v13 approved by head")
    except Exception:
        await fail(page); raise
    await ctx.close()
    print("AFTER v12 activation\n"+snap())
asyncio.run(run(main))
