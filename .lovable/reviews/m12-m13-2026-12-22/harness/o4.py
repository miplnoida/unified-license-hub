# T12-02 off-site review on Meridian: review work, workpaper, sign-off, finding
from ex import *
import ex
E=ex.setexam("exam_m"); eid=E.split("/")[-1]
async def ftab(page,F,tab):
    await page.goto(BASE+F,wait_until="domcontentloaded")
    t=page.get_by_role("tab",name=re.compile("^"+tab)); await expect(t).to_be_visible(); await t.click()
    p=page.get_by_role("tabpanel"); await expect(p).to_be_visible(); return p
async def main(b):
    cur=None
    try:
        _,ex2=await login(b,"ex2"); cur=ex2
        if "work" in sys.argv:
            p=await show(ex2,E,"Workpapers",300)
            await p.get_by_role("button",name="Add workpaper").first.click()
            print("NEG empty workpaper: add button enabled =",await p.get_by_role("button",name="Add workpaper").last.is_enabled())
            await p.locator("#wp_area").fill("Capital adequacy - quarterly returns 2025")
            await p.locator("#wp_obj").fill("Assess the capital adequacy ratio and its trend across the four 2025 quarterly returns against the published 2 - Satisfactory rating.")
            await p.locator("#wp_pop").fill("Quarterly Capital Adequacy Returns CV2-E01-2025-Q1 to CV2-E01-2025-Q4")
            await p.locator("#wp_popn").fill("4"); await p.locator("#wp_method").fill("Full review"); await p.locator("#wp_samp").fill("4")
            await p.locator("#wp_exc").fill("1"); await p.locator("#wp_mexc").fill("1")
            await p.locator("#wp_proc").fill("Recomputed the ratio for each quarter from the returns and the computation supplied under EXM-2026-00002-RFI-001; compared quarter on quarter.")
            await p.locator("#wp_analysis").fill("The ratio fell in each quarter of 2025; the Q4 return applies a lower risk weight to one exposure class than the standard allows.")
            await p.locator("#wp_conc").fill("Capital remains above the minimum but the Q4 ratio is overstated; a finding and corrective action are required.")
            await p.get_by_role("button",name="Add workpaper").last.click(); await tst(ex2)
            p=await show(ex2,E,"Workpapers",200)
            for n in ["Submit for review","Sign off as preparer"]:
                bt=p.get_by_role("button",name=n)
                if await bt.count(): await bt.first.click(); await tst(ex2); p=await show(ex2,E,"Workpapers",200)
            bt=p.get_by_role("button",name="Sign off as reviewer")
            if await bt.count(): print("ex2 reviews own workpaper (expect refusal)"); await bt.first.click(); await tst(ex2)
            else: print("ex2 is not offered reviewer sign-off on own workpaper")
            _,is1=await login(b,"is1"); cur=is1
            p=await show(is1,E,"Workpapers",200)
            await p.get_by_role("button",name="Sign off as reviewer").first.click(); await tst(is1)
            p=await show(is1,E,"Workpapers",700)
        if "finding" in sys.argv:
            cur=ex2; p=await show(ex2,E,"Workpapers",100)
            await p.get_by_role("button",name="Raise finding").first.click()
            d=ex2.get_by_role("dialog"); await expect(d).to_be_visible()
            print("NEG empty finding"); bt=d.get_by_role("button",name=re.compile("Raise|Create")).last
            print("   raise button enabled with nothing entered:",await bt.is_enabled())
            await d.locator("#fnd_title").fill("Q4 2025 capital adequacy ratio overstated by an incorrect risk weight")
            await d.locator("#fnd_cat").fill("CAPITAL_ADEQUACY")
            await d.locator("#fnd_obs").fill("The Q4 2025 return applies a 50% risk weight to commercial real estate exposures that require 100%; the reported ratio is overstated.")
            await d.locator("#fnd_crit").fill("Prudential Standard on Capital Adequacy, schedule of risk weights")
            await d.locator("#fnd_due").fill("2027-03-31")
            await d.locator("#fnd_action").fill("Resubmit the Q4 2025 return with the correct risk weights and correct the computation for future returns.")
            await bt.click()
            await expect(ex2).to_have_url(re.compile("/supervision/findings/")); open("finding_m.txt","w").write(ex2.url.replace(BASE,"")); print("finding url:",ex2.url)
            await expect(ex2.locator("main")).to_contain_text("Q4 2025 capital adequacy"); print("finding page:",(await ex2.locator("main").inner_text()).replace("\n"," | ")[:700])
        F=open("finding_m.txt").read().strip(); fid=F.split("/")[-1]
        if "look" in sys.argv:
            for k in ["ex2","is1","ps1"]:
                _,pg=await login(b,k); cur=pg
                r=await api(pg,"GET",f"/rest/v1/supervisory_finding?select=reference,status,confidentiality,owner_id&id=eq.{fid}"); print(k,"reads finding:",r[1][:200])
                if r[1].startswith("[{"):
                    p=await ftab(pg,F,"Closure"); print(k,"closure panel:",(await p.inner_text()).replace("\n"," | ")[:500]); print("   buttons:",[x for x in await p.get_by_role("button").all_inner_texts() if x.strip()])
    except Exception:
        await fail(cur,"o4"); raise
if __name__=="__main__": asyncio.run(run(main))
