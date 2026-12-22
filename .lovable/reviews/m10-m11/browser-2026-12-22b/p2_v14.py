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
async def opt(page,trigger,name):
    await trigger.click()
    lb=page.get_by_role("listbox"); await expect(lb).to_be_visible()
    await lb.get_by_role("option",name=name,exact=True).click()
M=open('r_m14.txt').read().strip()
async def main(b):
    ctx,page=await login(b,"amlcfg")
    try:
        await page.goto(BASE+"/admin/supervisory-calculation",wait_until="domcontentloaded")
        await page.locator("main").get_by_role("combobox").first.click()
        await page.get_by_role("listbox").get_by_role("option",name=re.compile(r"CERT.*v14\b")).first.click()
        await page.get_by_role("row").filter(has_text="DRAFT").get_by_role("button",name="Open").click()
        await page.get_by_role("tab",name="Fact transformation").click()
        tp=page.get_by_role("tabpanel")
        await opt(page,tp.get_by_role("combobox").first,re.compile("^CROSS_BORDER_TRANSFER_SHARE"))
        cbs=tp.get_by_role("combobox"); n=await cbs.count(); print("comboboxes",n,[(await cbs.nth(i).inner_text()) for i in range(n)])
        base=n-4
        if (await cbs.nth(base+0).inner_text())!="PERCENTAGE": await opt(page,cbs.nth(base+0),"PERCENTAGE")
        await opt(page,cbs.nth(base+1),"HIGHER_IS_HIGHER_RISK")
        await opt(page,cbs.nth(base+2),"NOT_CALCULABLE")
        await page.locator("#period-CROSS_BORDER_TRANSFER_SHARE").click()
        addb=tp.get_by_role("button",name=re.compile("band",re.I)).first
        for i,(band,lo,hi,sc) in enumerate([("LOW","0","5","10"),("HIGH","5","100","80")],1):
            await addb.click()
            await opt(page,tp.get_by_role("combobox").last,band)
            await page.get_by_label(f"Band {i} lower bound for CROSS_BORDER_TRANSFER_SHARE").fill(lo)
            await page.get_by_label(f"Band {i} upper bound for CROSS_BORDER_TRANSFER_SHARE").fill(hi)
            await page.get_by_label(f"Band {i} score for CROSS_BORDER_TRANSFER_SHARE").fill(sc)
        await page.get_by_role("button",name="Save fact transformation policy").click()
        await expect(page.get_by_text("Fact transformation policy saved.")).to_be_visible()
        await K.finish(page,"14",True)
    except Exception: await fail(page,"p2a"); raise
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
