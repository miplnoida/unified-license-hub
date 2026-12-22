from ex import *
import ex
E=ex.setexam("exam_c"); eid=E.split("/")[-1]
async def main(b):
    cur=None
    try:
        _,ex1=await login(b,"ex1"); cur=ex1
        if "field" in sys.argv:
            p=await show(ex1,E,"Current step",100)
            await p.get_by_role("button",name="Start fieldwork").click(); await tst(ex1)
            p=await show(ex1,E,"Workpapers",300)
            await p.get_by_role("button",name="Add workpaper").first.click()
            await p.locator("#wp_area").fill("Loan classification and provisioning")
            await p.locator("#wp_obj").fill("Confirm that non-performing loans are classified and provisioned in line with the prudential standard.")
            await p.locator("#wp_pop").fill("Loans more than 90 days past due at 30 November 2026")
            await p.locator("#wp_popn").fill("140"); await p.locator("#wp_method").fill("Risk-based judgemental"); await p.locator("#wp_samp").fill("25")
            await p.locator("#wp_exc").fill("4"); await p.locator("#wp_mexc").fill("2")
            await p.locator("#wp_proc").fill("Re-performed classification for 25 sampled loans against arrears records and collateral valuations.")
            await p.locator("#wp_analysis").fill("Four loans were classified one grade better than their arrears status supports; two are material.")
            await p.locator("#wp_conc").fill("Classification controls are partially effective; provisions are understated for the exceptions.")
            await p.get_by_role("button",name="Add workpaper").last.click(); await tst(ex1)
            p=await show(ex1,E,"Workpapers",900)
        if "wp" in sys.argv:
            p=await show(ex1,E,"Workpapers",200)
            for n in ["Submit for review","Sign off as preparer"]:
                bt=p.get_by_role("button",name=n)
                if await bt.count(): await bt.first.click(); await tst(ex1); p=await show(ex1,E,"Workpapers",200)
            bt=p.get_by_role("button",name="Sign off as reviewer")
            if await bt.count(): print("ex1 reviews own workpaper (expect refusal)"); await bt.first.click(); await tst(ex1)
            _,is1=await login(b,"is1"); cur=is1
            p=await show(is1,E,"Workpapers",200)
            await p.get_by_role("button",name="Sign off as reviewer").first.click(); await tst(is1)
            p=await show(is1,E,"Workpapers",900)
            cur=ex1; p=await show(ex1,E,"Current step",1200)
    except Exception:
        await fail(cur,"t13c"); raise
asyncio.run(run(main))
