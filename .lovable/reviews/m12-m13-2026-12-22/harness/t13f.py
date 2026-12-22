from ex import *
import ex
E=ex.setexam("exam_c"); eid=E.split("/")[-1]
async def prep(page,p,typ,title,due,summ):
    await p.get_by_role("button",name=re.compile("Prepare (another )?report")).first.click()
    if typ=="final":
        await p.locator("#rp_type").click(); await page.get_by_role("option",name="Final report").click()
    await p.locator("#rp_title").fill(title)
    if due: await p.locator("#rp_due").fill(due)
    await p.locator("#rp_sum").fill(summ); await p.locator("#rp_content").fill(summ+" Detailed observations are set out in the working paper EXM-2026-00003-WP-001.")
    await p.get_by_role("button",name="Prepare report").last.click(); await tst(page,"aved|repared")
def card(p,title): return p.locator("div.rounded-md.border.p-3").filter(has_text=title)
async def trans(page,to): return (await api(page,"POST","/rest/v1/rpc/examination_transition_stage",{"_examination_id":eid,"_to_stage":to}))
async def main(b):
    cur=None
    try:
        _,ex1=await login(b,"ex1"); cur=ex1; _,is1=await login(b,"is1")
        T1="Draft examination report - Coral Harbour Bank 2026"; T2="Final examination report - Coral Harbour Bank 2026"
        if "draft" in sys.argv:
            p=await show(ex1,E,"Current step",80)
            await prep(ex1,p,"draft",T1,"2027-01-31","Asset classification controls are partially effective; four exceptions in a sample of 25 loans.")
            p=await show(ex1,E,"Current step",80)
            await card(p,T1).get_by_role("button",name="Send for review").click(); await tst(ex1,"aved")
            p=await show(ex1,E,"Current step",80)
            print("ex1 approves own report (expect refusal)"); await card(p,T1).get_by_role("button",name="Approve report").click(); await tst(ex1,"prepare|differ|same")
            cur=is1; p=await show(is1,E,"Documents & reports",80)
            await card(p,T1).get_by_role("button",name="Approve report").click(); await tst(is1,"aved")
            p=await show(is1,E,"Documents & reports",80)
            await card(p,T1).get_by_role("button",name="Issue to entity").click(); await tst(is1,"aved")
            cur=ex1; p=await show(ex1,E,"Current step",80)
            await card(p,T1).locator("textarea").fill("Management accepts the classification exceptions and will book the additional provisions by 31 March 2027.")
            await card(p,T1).get_by_role("button",name="Save management response").click(); await tst(ex1,"aved")
            p=await show(ex1,E,"Current step",1500)
        if "mr" in sys.argv:
            p=await show(ex1,E,"Current step",80)
            await p.get_by_role("button",name="Record management response").click(); await tst(ex1,"Moved")
            p=await show(ex1,E,"Current step",1500)
    except Exception:
        await fail(cur,"t13f"); raise
asyncio.run(run(main))
